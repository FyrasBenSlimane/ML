import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'core/api.dart';

/// Rendez-vous fixé par le médecin (jamais de résultat médical dedans).
class Appointment {
  const Appointment(this.date, this.hour, this.transport);
  final String date, hour, transport;
}

/// Plan de soin décidé par le médecin (partie de Fatma).
/// Les étapes ne sont jamais montrées telles quelles à la patiente : elle reçoit un message doux.
class CarePlan {
  CarePlan(this.steps, this.risk, this.threshold, {this.seenByPatient = false}) : sentAt = DateTime.now();
  final List<String> steps;
  final double risk, threshold;
  final DateTime sentAt;
  bool seenByPatient;
}

/// Un prélèvement = une lame (sein gauche ou droit, une date, 5 mesures). Le médecin la trie dans un bac.
class Sample {
  Sample(this.code, this.side, this.date, this.measures, this.score, this.triage, {this.bin});
  final String code; // ex. FUL-2HMF-1
  final String side; // 'G' ou 'D'
  final String date;
  final List<double> measures;
  final double score;
  final String triage; // avis de l'IA : benin / doute / prioritaire
  /// tri du médecin : 0 biopsie évitée · 1 à discuter · 2 biopsie nécessaire · null = pas encore triée
  int? bin;
  String get sideLabel => side == 'G' ? 'sein gauche' : 'sein droit';
}

/// Message du médecin à la patiente (proposé par le modèle, validé par le médecin).
class DoctorMessage {
  DoctorMessage(this.text, this.date, {this.seen = false});
  final String text, date;
  bool seen;
}

/// Une patiente, reliée aux 3 sessions par son code unique (UID).
class PatientRecord {
  PatientRecord({required this.uid, required this.phone, this.firstName = '', this.village = '', this.language = 'Arabe tunisien'});
  final String uid, phone;
  String firstName, village, language;

  /// Réponses au questionnaire (session patiente).
  List<(String, String)>? answers;
  DateTime? answersAt;

  /// Bilans sanguins (partie de Fyras) : (« Bilan sanguin · AAAA-MM-JJ », valeurs codées). À part des réponses,
  /// pour ne pas créer de faux « formulaire rempli » ni être effacés quand la patiente remplit le questionnaire.
  List<(String, String)> bilans = [];

  /// Score calculé sur le téléphone de l'agente (session agente). Jamais montré à la patiente.
  double? score;
  /// Les 5 mesures de la ponction et le tri à deux seuils (benin / doute / prioritaire).
  List<double>? measures;
  String? triage;
  bool sentToDoctor = false;

  /// Décision du médecin (session médecin) → visible par la patiente.
  Appointment? appointment;

  /// Plan de soin (session médecin → notification douce côté patiente).
  CarePlan? carePlan;

  /// Questions envoyées par la patiente depuis la Planète Soin.
  final List<String> questions = [];

  /// Ses lames (prélèvements), dans l'ordre.
  final List<Sample> samples = [];

  /// Messages reçus du médecin (session médecin → session patiente).
  final List<DoctorMessage> messages = [];
  int get unreadMessages => messages.where((m) => !m.seen).length;

  String get label => firstName.isEmpty ? uid : '$firstName · $uid';
}

/// Mémoire de l'app + synchronisation avec la base MySQL (XAMPP) via l'API PHP.
/// L'app reste utilisable hors ligne : les envois attendent dans une file (voir Api).
class FullaStore extends ChangeNotifier {
  FullaStore._();
  static final FullaStore instance = FullaStore._();

  final Map<String, PatientRecord> _byUid = {};
  String? currentUid;

  /// Compte connecté (agente ou médecin) renvoyé par la base.
  Map<String, dynamic>? staff;
  bool get online => Api.online;
  int get pending => Api.pending;
  Timer? _sync;

  /// Synchronisation automatique toutes les 5 s (les autres sessions voient les changements).
  void startSync() {
    _sync ??= Timer.periodic(const Duration(seconds: 5), (_) => refresh());
    refresh();
  }

  /// Récupère toutes les patientes depuis la base et met à jour la mémoire.
  Future<void> refresh() async {
    await Api.flush();
    final r = await Api.get('patients');
    if (r == null || r['ok'] != true) {
      notifyListeners();
      return;
    }
    for (final raw in (r['patients'] as List)) {
      _merge(Map<String, dynamic>.from(raw as Map));
    }
    notifyListeners();
  }

  static double? _d(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

  void _merge(Map<String, dynamic> j) {
    final uid = j['uid'] as String;
    final p = _byUid.putIfAbsent(uid, () => PatientRecord(uid: uid, phone: '${j['phone']}'));
    p.firstName = '${j['first_name'] ?? ''}';
    p.village = '${j['village'] ?? ''}';
    p.language = '${j['language'] ?? p.language}';
    final ans = (j['answers'] as List?) ?? const [];
    final bl = (j['bilans'] as List?) ?? const [];
    if (bl.isNotEmpty) p.bilans = [for (final b in bl) ('${(b as Map)['date_key']}', '${b['data']}')];
    if (ans.isNotEmpty) {
      final all = [for (final a in ans) ('${(a as Map)['question']}', '${a['answer']}')];
      // anciens bilans rangés dans les réponses (avant la table bilans) : on les déplace
      final old = [for (final a in all) if (a.$1.startsWith(_bilanPrefix)) a];
      if (bl.isEmpty && old.isNotEmpty) p.bilans = old;
      final rest = [for (final a in all) if (!a.$1.startsWith(_bilanPrefix)) a];
      p.answers = rest.isEmpty ? null : rest;
    }
    final an = j['analysis'] as Map?;
    if (an != null) {
      p.score = _d(an['score']);
      p.triage = '${an['triage']}';
      p.sentToDoctor = true;
      p.measures = [for (final k in ['worst_perimeter', 'worst_smoothness', 'worst_texture', 'radius_error', 'worst_concavity']) _d(an[k]) ?? 0];
    }
    final ap = j['appointment'] as Map?;
    if (ap != null) p.appointment = Appointment('${ap['date_label']}', '${ap['hour']}', '${ap['transport']}');
    final cp = j['care_plan'] as Map?;
    if (cp != null) {
      p.carePlan = CarePlan([for (final x in (cp['steps'] as List? ?? const [])) '$x'], _d(cp['risk']) ?? 0, _d(cp['threshold']) ?? 0.5,
          seenByPatient: cp['seen_by_patient'] == true || cp['seen_by_patient'] == 1);
    }
    final ss = (j['samples'] as List?) ?? const [];
    if (ss.isNotEmpty) {
      const bins = ['evitee', 'discuter', 'necessaire'];
      p.samples
        ..clear()
        ..addAll([
          for (final x in ss.cast<Map>())
            Sample('${x['code']}', '${x['side']}', '${x['date_label']}',
                [for (final k in ['worst_perimeter', 'worst_smoothness', 'worst_texture', 'radius_error', 'worst_concavity']) _d(x[k]) ?? 0],
                _d(x['score']) ?? 0, '${x['triage']}',
                bin: x['doctor_bin'] == null ? null : bins.indexOf('${x['doctor_bin']}')),
        ]);
    }
    final ms = (j['messages'] as List?) ?? const [];
    if (ms.isNotEmpty) {
      p.messages
        ..clear()
        ..addAll([
          for (final m in ms.cast<Map>())
            DoctorMessage('${m['text']}', '${m['created_at'] ?? ''}'.split(' ').first, seen: m['seen'] == true || m['seen'] == 1 || m['seen'] == '1'),
        ]);
    }
    final qs = (j['questions'] as List?) ?? const [];
    p.questions
      ..clear()
      ..addAll([for (final q in qs) '${(q as Map)['text']}']);
  }

  /// Connexion agente / médecin. Renvoie un message d'erreur, ou null si c'est bon.
  /// Hors ligne (XAMPP éteint) : connexion de démonstration acceptée.
  Future<String?> loginStaff(String identifiant, String password, String role) async {
    final r = await Api.post('login_staff', {'identifiant': identifiant, 'password': password, 'role': role});
    if (r == null) {
      if (Api.online) return _serverError;
      staff = {'nom': 'Mode hors ligne', 'role': role};
      offlineDemo = true;
      return null;
    }
    if (r['ok'] != true) return '${r['error'] ?? 'Connexion refusée'}';
    staff = Map<String, dynamic>.from(r['user'] as Map);
    offlineDemo = false;
    return null;
  }

  /// Vrai quand la dernière connexion s'est faite sans le serveur (XAMPP éteint) : mode démo hors ligne.
  bool offlineDemo = false;

  /// Vrai quand la patiente vient de choisir son code secret (fiche créée avant les codes secrets).
  bool pinJustSet = false;

  static const _serverError = 'Le serveur Fulla a répondu par une erreur. Si la base date d’avant décembre 2026, '
      'importe backend/maj_auth.sql dans phpMyAdmin.';

  /// Inscription de la patiente avec son code secret à 4 chiffres. Renvoie null si c'est bon,
  /// sinon (code, message) avec code = exists · invalid · server.
  Future<(String, String)?> signupPatient(String phone,
      {required String firstName, required String village, required String language, required String pin}) async {
    final uid = uidFor(phone);
    final r = await Api.post('patient_signup',
        {'uid': uid, 'phone': phone, 'first_name': firstName, 'village': village, 'language': language, 'pin': pin});
    if (r == null) {
      if (Api.online) return ('server', _serverError);
      _offlinePatient(phone, firstName: firstName, village: village, language: language);
      return null;
    }
    if (r['ok'] != true) return ('${r['code'] ?? 'server'}', '${r['error'] ?? 'Inscription refusée'}');
    _enterPatient(r);
    return null;
  }

  /// Connexion de la patiente : téléphone + code secret. Renvoie null si c'est bon,
  /// sinon (code, message) avec code = unknown · wrong · locked · invalid · server.
  Future<(String, String)?> loginPatientPin(String phone, String pin) async {
    final r = await Api.post('patient_login', {'uid': uidFor(phone), 'pin': pin});
    if (r == null) {
      if (Api.online) return ('server', _serverError);
      _offlinePatient(phone);
      return null;
    }
    if (r['ok'] != true) return ('${r['code'] ?? 'server'}', '${r['error'] ?? 'Connexion refusée'}');
    _enterPatient(r);
    return null;
  }

  /// Création d'un compte agente / médecin (immédiate). Renvoie null si c'est bon, sinon (code, message).
  Future<(String, String)?> signupStaff(
      {required String role, required String email, required String password, required String name, required String service}) async {
    final r = await Api.post('staff_signup', {'role': role, 'identifiant': email, 'password': password, 'nom': name, 'service': service});
    if (r == null) {
      if (Api.online) return ('server', _serverError);
      staff = {'nom': name, 'role': role, 'service': service};
      offlineDemo = true;
      return null;
    }
    if (r['ok'] != true) return ('${r['code'] ?? 'server'}', '${r['error'] ?? 'Création refusée'}');
    staff = Map<String, dynamic>.from(r['user'] as Map);
    offlineDemo = false;
    return null;
  }

  /// Code secret oublié : le personnel l'efface ; la patiente en choisit un nouveau à sa prochaine connexion.
  /// Renvoie un message d'erreur, ou null si c'est fait.
  Future<String?> resetPin(String uid) async {
    final r = await Api.post('patient_pin_reset', {'uid': uid});
    if (r == null) return Api.online ? _serverError : 'Serveur Fulla injoignable : réessayez quand il est allumé.';
    return r['ok'] == true ? null : '${r['error'] ?? 'Impossible de remettre le code à zéro'}';
  }

  void _enterPatient(Map<String, dynamic> r) {
    final p = Map<String, dynamic>.from(r['patient'] as Map);
    _merge(p);
    currentUid = p['uid'] as String;
    pinJustSet = r['new_pin'] == true;
    offlineDemo = false;
    notifyListeners();
  }

  /// Serveur éteint : on entre quand même (démo), la fiche reste dans l'app.
  void _offlinePatient(String phone, {String? firstName, String? village, String? language}) {
    final uid = uidFor(phone);
    final p = _byUid.putIfAbsent(uid, () => PatientRecord(uid: uid, phone: phone));
    if (firstName != null && firstName.isNotEmpty) p.firstName = firstName;
    if (village != null && village.isNotEmpty) p.village = village;
    if (language != null) p.language = language;
    currentUid = uid;
    pinJustSet = false;
    offlineDemo = true;
    notifyListeners();
  }

  PatientRecord? get current => currentUid == null ? null : _byUid[currentUid];
  List<PatientRecord> get patients => _byUid.values.toList();
  PatientRecord? byUid(String uid) => _byUid[uid.trim().toUpperCase()];

  /// Même téléphone → même code : la patiente retrouve toujours son espace.
  static String uidFor(String phone) {
    const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    var h = 7;
    for (final c in (digits.isEmpty ? 'fulla' : digits).codeUnits) {
      h = (h * 131 + c) % 1000000007;
    }
    final b = StringBuffer('FUL-');
    for (var i = 0; i < 4; i++) {
      b.write(alphabet[h % alphabet.length]);
      h ~/= alphabet.length;
    }
    return b.toString();
  }

  PatientRecord loginPatient(String phone, {String? firstName, String? village, String? language}) {
    final uid = uidFor(phone);
    final p = _byUid.putIfAbsent(uid, () => PatientRecord(uid: uid, phone: phone));
    if (firstName != null && firstName.isNotEmpty) p.firstName = firstName;
    if (village != null && village.isNotEmpty) p.village = village;
    if (language != null) p.language = language;
    currentUid = uid;
    notifyListeners();
    Api.send('login_patient', {'uid': uid, 'phone': phone, 'first_name': firstName ?? '', 'village': village ?? '', 'language': language ?? ''})
        .then((_) => refresh());
    return p;
  }

  void saveAnswers(String uid, List<(String, String)> answers) {
    final p = _byUid[uid];
    if (p == null) return;
    p.answers = answers;
    p.answersAt = DateTime.now();
    notifyListeners();
    Api.send('answers', {'uid': uid, 'answers': [for (final (q, a) in answers) [q, a]]});
  }

  static const _bilanPrefix = 'Bilan sanguin · '; // = Bilan.prefix (partie de Fyras)

  /// Enregistre tous les bilans sanguins d'une patiente (partie de Fyras), sans toucher à ses réponses.
  void saveBilans(String uid, List<(String, String)> bilans) {
    final p = _byUid[uid];
    if (p == null) return;
    p.bilans = bilans;
    notifyListeners();
    Api.send('bilans', {'uid': uid, 'bilans': [for (final (k, v) in bilans) [k, v]]});
  }

  void saveScore(String uid, double score, {List<double>? measures, String triage = 'doute'}) {
    final p = _byUid[uid];
    if (p == null) return;
    p.score = score;
    p.measures = measures;
    p.triage = triage;
    p.sentToDoctor = true;
    notifyListeners();
    if (measures != null) {
      Api.send('analysis', {'uid': uid, 'values': measures, 'score': score, 'triage': triage, 'agent_id': staff?['id']});
    }
  }

  /// Ajoute une lame (le médecin a saisi les 5 mesures, l'IA a calculé score et triage).
  Sample? addSample(String uid, String side, List<double> measures, double score, String triage) {
    final p = _byUid[uid];
    if (p == null) return null;
    final now = DateTime.now();
    final date = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    final code = '$uid-${p.samples.length + 1}';
    final s = Sample(code, side, date, measures, score, triage);
    p.samples.add(s);
    // la dernière lame sert aussi d'analyse principale de la fiche (XAI, niveau du cas)
    p.score = score;
    p.measures = measures;
    p.triage = triage;
    p.sentToDoctor = true;
    notifyListeners();
    Api.send('sample', {'code': code, 'uid': uid, 'side': side, 'date': date, 'values': measures, 'score': score, 'triage': triage});
    Api.send('analysis', {'uid': uid, 'values': measures, 'score': score, 'triage': triage});
    return s;
  }

  /// Le médecin range une lame dans un bac (ou la remet sur la table : bin = null).
  void setSampleBin(String uid, String code, int? bin) {
    final p = _byUid[uid];
    if (p == null) return;
    for (final s in p.samples) {
      if (s.code == code) s.bin = bin;
    }
    notifyListeners();
    const bins = ['evitee', 'discuter', 'necessaire'];
    Api.send('sample_bin', {'code': code, 'bin': bin == null ? null : bins[bin]});
  }

  /// Le médecin envoie un message à la patiente (visible dans sa session).
  void sendMessage(String uid, String text) {
    final p = _byUid[uid];
    if (p == null || text.trim().isEmpty) return;
    final now = DateTime.now();
    final date = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    p.messages.add(DoctorMessage(text.trim(), date));
    notifyListeners();
    Api.send('message', {'uid': uid, 'text': text.trim()});
  }

  /// La patiente a lu ses messages.
  void markMessagesSeen(String uid) {
    final p = _byUid[uid];
    if (p == null || p.unreadMessages == 0) return;
    for (final m in p.messages) {
      m.seen = true;
    }
    notifyListeners();
    Api.send('messages_seen', {'uid': uid});
  }

  void setAppointment(String uid, Appointment a) {
    final p = _byUid[uid];
    if (p == null) return;
    p.appointment = a;
    notifyListeners();
    Api.send('appointment', {'uid': uid, 'date': a.date, 'hour': a.hour, 'transport': a.transport});
  }

  void sendCarePlan(String uid, CarePlan plan) {
    final p = _byUid[uid];
    if (p == null) return;
    p.carePlan = plan;
    notifyListeners();
    Api.send('care_plan', {'uid': uid, 'steps': plan.steps, 'risk': plan.risk, 'threshold': plan.threshold});
  }

  void markCarePlanSeen(String uid) {
    final p = _byUid[uid];
    if (p?.carePlan == null || p!.carePlan!.seenByPatient) return;
    p.carePlan!.seenByPatient = true;
    notifyListeners();
    Api.send('care_plan_seen', {'uid': uid});
  }

  void askQuestion(String uid, String q) {
    final p = _byUid[uid];
    if (p == null || q.trim().isEmpty) return;
    p.questions.add(q.trim());
    notifyListeners();
    Api.send('question', {'uid': uid, 'text': q.trim()});
  }

  void logout() {
    currentUid = null;
    staff = null;
    offlineDemo = false;
    pinJustSet = false;
    notifyListeners();
  }

  /// Score de démonstration à partir des réponses (illustration, pas le vrai modèle).
  static double demoScoreFromAnswers(List<(String, String)>? a) {
    if (a == null) return 0.3;
    var z = -2.2;
    for (final (q, r) in a) {
      final ql = q.toLowerCase();
      final yes = r.startsWith('Oui');
      if (ql.contains('boule') && yes) z += 3.2;
      if (ql.contains('boule') && r.startsWith('Je ne sais')) z += 1.2;
      if (ql.contains('peau') && yes) z += 1.4;
      if (ql.contains('coulement') && yes) z += 1.2;
      if (ql.contains('famille') && yes) z += 0.9;
    }
    return 1 / (1 + math.exp(-z));
  }
}
