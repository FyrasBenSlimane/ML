import 'package:flutter/material.dart';

import 'package:neuroscan/parts/emna/risk_model.dart';
import 'package:neuroscan/parts/emna/xai.dart';
import 'package:neuroscan/store.dart';
import 'package:neuroscan/theme.dart';
import 'package:neuroscan/widgets/flat.dart';

/// PARTIE EMNA — ce que le modèle propose pour une patiente, à partir de SA fiche.
class CaseProposal {
  const CaseProposal({required this.p, required this.tier, required this.prelev, required this.reasons, required this.message});
  final double? p; // probabilité du modèle BCSC (null si fiche sans variables)
  final RiskTier? tier;
  final bool prelev; // le modèle demande un prélèvement
  final List<String> reasons;
  final String message; // message proposé à la patiente (le médecin peut le modifier)
}

CaseProposal proposeFor(PatientRecord r) {
  final a = {for (final (q, v) in r.answers ?? const <(String, String)>[]) q: v};
  final vars = a['Variables BCSC'];
  final codes = vars == null ? null : FullaRiskModel.parse(vars);
  final p = codes == null ? null : FullaRiskModel.predict(codes);
  final tier = p == null ? null : FullaRiskModel.tier(p);
  final reasons = <String>[
    if (a['Boule ressentie'] == 'Oui') 'boule ressentie par la patiente',
    if (tier == RiskTier.eleve) 'risque élevé selon le modèle BCSC',
  ];
  final prelev = reasons.isNotEmpty;
  final nom = r.firstName.isEmpty ? '' : ' ${r.firstName}';
  final message = prelev
      ? 'Bonjour$nom, j’ai bien lu ta fiche, merci. Je souhaite te voir pour un examen du sein et un petit prélèvement (une ponction). '
          'C’est une précaution, pas un diagnostic. Ton rendez-vous arrive bientôt. 🌸'
      : tier == RiskTier.augmente
          ? 'Bonjour$nom, merci pour ta fiche. Certaines réponses méritent un suivi : je te propose un examen clinique et une mammographie '
              'au prochain passage de la caravane. C’est de la prévention. 🌸'
          : 'Bonjour$nom, merci d’avoir rempli ta fiche. Tes réponses ne montrent pas de signe d’alerte. '
              'Continue l’auto-palpation chaque mois et le dépistage selon ton âge. 🌸';
  return CaseProposal(p: p, tier: tier, prelev: prelev, reasons: reasons, message: message);
}

const _tierCol = {
  RiskTier.habituel: Color(0xFF2F966E),
  RiskTier.augmente: Color(0xFFDE8028),
  RiskTier.eleve: Color(0xFFD9407A),
};

/// Tableau de bord des cas reçus par la caravane : nom + ID, avis du modèle, message, prélèvements.
class CaravaneInbox extends StatefulWidget {
  const CaravaneInbox({super.key, required this.wide, required this.onOpenLab});
  final bool wide;
  final ValueChanged<String> onOpenLab;

  @override
  State<CaravaneInbox> createState() => _CaravaneInboxState();
}

class _CaravaneInboxState extends State<CaravaneInbox> {
  final _store = FullaStore.instance;
  String? _uid;

  List<PatientRecord> get _cases => [for (final p in _store.patients.reversed) if (p.answers != null) p];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final cases = _cases;
        if (_uid == null || cases.every((c) => c.uid != _uid)) _uid = cases.isEmpty ? null : cases.first.uid;
        final props = {for (final c in cases) c.uid: proposeFor(c)};
        final pad = widget.wide ? 32.0 : 16.0;
        final list = _list(cases, props);
        final detail = _uid == null ? const SizedBox() : _Detail(key: ValueKey(_uid), record: _store.byUid(_uid!)!, prop: props[_uid]!, onOpenLab: widget.onOpenLab);
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 12, pad, pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 12, runSpacing: 12, children: [
              _counter('Cas reçus', cases.length, const Color(0xFFE2457F)),
              _counter('Prélèvements demandés', props.values.where((x) => x.prelev).length, const Color(0xFFD9407A)),
              _counter('Messages à envoyer', cases.where((c) => c.messages.isEmpty).length, const Color(0xFFDE8028)),
              _counter('Messages envoyés', cases.where((c) => c.messages.isNotEmpty).length, const Color(0xFF2F966E)),
            ]),
            const SizedBox(height: 18),
            if (cases.isEmpty)
              const Card2D(
                child: Column(children: [
                  Icon(Icons.inbox_rounded, size: 40, color: NsColors.sub),
                  SizedBox(height: 8),
                  Text('Aucun cas reçu pour l’instant', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                  Text('Une patiente apparaît ici dès qu’elle envoie sa fiche.', style: TextStyle(fontSize: 12, color: NsColors.sub)),
                ]),
              )
            else if (widget.wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 340, child: list),
                const SizedBox(width: 20),
                Expanded(child: detail),
              ])
            else ...[
              list,
              const SizedBox(height: 16),
              detail,
            ],
          ]),
        );
      },
    );
  }

  Widget _counter(String label, int n, Color col) => Container(
        width: 200,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
        child: Row(children: [
          Dot2D(color: col, size: 36, child: Text('$n')),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, color: NsColors.sub, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _list(List<PatientRecord> cases, Map<String, CaseProposal> props) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Cas reçus à la caravane', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: NsColors.ink)),
      const SizedBox(height: 10),
      for (final c in cases) _row(c, props[c.uid]!),
    ]);
  }

  Widget _row(PatientRecord c, CaseProposal pr) {
    final on = c.uid == _uid;
    final col = pr.tier == null ? NsColors.sub : _tierCol[pr.tier]!;
    final (status, scol) = c.messages.isNotEmpty
        ? ('message envoyé', const Color(0xFF2F966E))
        : pr.prelev
            ? ('prélèvement demandé', const Color(0xFFD9407A))
            : ('à lire', const Color(0xFFDE8028));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _uid = c.uid),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: on ? const Color(0xFFFFF0F6) : Colors.white,
            border: Border.all(color: on ? const Color(0xFFD9407A) : kLine, width: on ? 1.5 : 1),
          ),
          child: Row(children: [
            Dot2D(color: col, size: 40, child: Text(c.firstName.isEmpty ? '?' : c.firstName.characters.first.toUpperCase())),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.firstName.isEmpty ? 'Patiente' : c.firstName, style: const TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
                Text('${c.uid}${c.village.isEmpty ? '' : ' · ${c.village}'}', style: const TextStyle(fontSize: 12, color: NsColors.sub), overflow: TextOverflow.ellipsis),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: scol.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
              child: Text(status, style: TextStyle(fontSize: 10.5, color: scol, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Fiche d'un cas : réponses · avis du modèle · message proposé · prélèvements.
class _Detail extends StatefulWidget {
  const _Detail({super.key, required this.record, required this.prop, required this.onOpenLab});
  final ValueChanged<String> onOpenLab;
  final PatientRecord record;
  final CaseProposal prop;

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  late final _msg = TextEditingController(text: widget.prop.message);

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.record;
    final pr = widget.prop;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kLine)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(r.firstName.isEmpty ? 'Patiente ${r.uid}' : '${r.firstName} · ${r.uid}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: NsColors.ink)),
        Text(r.village.isEmpty ? 'village non précisé' : r.village, style: const TextStyle(color: NsColors.sub)),
        const SizedBox(height: 18),
        Wrap(spacing: 22, runSpacing: 18, children: [
          _answers(r),
          if (pr.p != null) _modelCard(r, pr),
        ]),
        const Divider(height: 36),
        _messageBox(r),
        const Divider(height: 36),
        _prelevBox(r, pr),
      ]),
    );
  }

  Widget _title(String t, [String? sub]) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: NsColors.ink)),
        if (sub != null) Text(sub, style: const TextStyle(fontSize: 12, color: NsColors.sub)),
        const SizedBox(height: 10),
      ]);

  Widget _answers(PatientRecord r) => SizedBox(
        width: 300,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _title('Fiche de la patiente', 'remplie par elle-même'),
          for (final (q, a) in r.answers ?? const <(String, String)>[])
            if (q != 'Variables BCSC' && q != 'Profil de risque (BCSC)')
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(q, style: const TextStyle(fontSize: 13, color: NsColors.sub))),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(a,
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: q == 'Boule ressentie' && a == 'Oui' ? const Color(0xFFD9407A) : NsColors.ink)),
                  ),
                ]),
              ),
        ]),
      );

  Widget _modelCard(PatientRecord r, CaseProposal pr) {
    final codes = FullaRiskModel.parse(r.answers!.firstWhere((a) => a.$1 == 'Variables BCSC').$2);
    final col = _tierCol[pr.tier]!;
    final top = FullaXai.shapM2(codes).entries.toList()..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    return SizedBox(
      width: 300,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFFBF7FC), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFEADCEF))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Réponse du modèle', style: TextStyle(fontWeight: FontWeight.w800, color: NsColors.ink)),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${(pr.p! * 100).toStringAsFixed(1)} %', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: col)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text('× ${FullaRiskModel.rr(pr.p!).toStringAsFixed(1)} la moyenne', style: const TextStyle(fontSize: 13, color: NsColors.sub)),
            ),
          ]),
          Container(
            margin: const EdgeInsets.only(top: 4, bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: col.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
            child: Text(FullaRiskModel.tierLabel(pr.tier!), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: col)),
          ),
          const Text('Ce qui pèse le plus (SHAP)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: NsColors.ink)),
          const SizedBox(height: 4),
          for (final e in top.take(3))
            Text('${e.value >= 0 ? '▲' : '▼'} ${FullaRiskModel.labels[e.key] ?? e.key}  ${e.value >= 0 ? '+' : '−'}${(e.value.abs() * 100).toStringAsFixed(1)} pts',
                style: TextStyle(fontSize: 12, color: e.value >= 0 ? const Color(0xFFD9407A) : const Color(0xFF2F966E), fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text('Aide à la décision : le médecin garde la main.', style: TextStyle(fontSize: 10.5, color: NsColors.sub)),
        ]),
      ),
    );
  }

  Widget _messageBox(PatientRecord r) {
    final sent = r.messages;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Message à la patiente', 'proposé par le modèle · vous pouvez le modifier avant l’envoi'),
      for (final m in sent)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFE8F6EF), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.text, style: const TextStyle(color: NsColors.ink)),
            const SizedBox(height: 4),
            Text('envoyé ${m.date} · ${m.seen ? 'lu par la patiente ✓✓' : 'pas encore lu'}', style: const TextStyle(fontSize: 11, color: Color(0xFF2F8F6B), fontWeight: FontWeight.w700)),
          ]),
        ),
      TextField(
        controller: _msg,
        minLines: 3,
        maxLines: 6,
        decoration: InputDecoration(
          filled: true,
          fillColor: const Color(0xFFFFF6FA),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFF6CFE0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFF6CFE0))),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 8, children: [
        Button2D(
          height: 44,
          onTap: () {
            FullaStore.instance.sendMessage(r.uid, _msg.text);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message envoyé à ${r.firstName.isEmpty ? r.uid : r.firstName}')));
          },
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.send_rounded, size: 18),
            const SizedBox(width: 8),
            Text(sent.isEmpty ? 'Envoyer à la patiente' : 'Envoyer un nouveau message'),
          ]),
        ),
        const SizedBox(width: 10),
        Button2D(outlined: true, height: 44, onTap: () => setState(() => _msg.text = widget.prop.message), child: const Text('Remettre la proposition')),
      ]),
    ]);
  }

  Widget _prelevBox(PatientRecord r, CaseProposal pr) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _title('Prélèvements de la patiente', pr.prelev ? 'demandé par le modèle : ${pr.reasons.join(' · ')}' : 'pas de prélèvement demandé par le modèle'),
      if (pr.prelev && r.samples.isEmpty)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFE4EF), borderRadius: BorderRadius.circular(14)),
          child: const Text('🔬 Prélèvement à faire : préparez-le au labo. La lame apparaîtra ensuite sur la table lumineuse, à ranger dans un bac.',
              style: TextStyle(color: Color(0xFF9C2457), fontWeight: FontWeight.w600)),
        ),
      SampleList(uid: r.uid),
      const SizedBox(height: 10),
      Button2D(
        height: 44,
        color: const Color(0xFF8A5BC9),
        onTap: () => widget.onOpenLab(r.uid),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.science_rounded, size: 18),
          SizedBox(width: 8),
          Text('Préparer le prélèvement au labo'),
        ]),
      ),
    ]);
  }
}

/// Lames d'une patiente (préparées par le médecin au labo, triées sur la table lumineuse).
class SampleList extends StatelessWidget {
  const SampleList({super.key, required this.uid});
  final String uid;

  @override
  Widget build(BuildContext context) {
    const bins = [('biopsie évitée', Color(0xFF2F966E)), ('à discuter', Color(0xFFDE8028)), ('biopsie nécessaire', Color(0xFFD9407A))];
    const ia = {'benin': ('bénin', Color(0xFF2F966E)), 'doute': ('doute', Color(0xFFDE8028)), 'prioritaire': ('suspect', Color(0xFFD9407A))};
    final samples = FullaStore.instance.byUid(uid)?.samples ?? const <Sample>[];
    if (samples.isEmpty) return const Text('Aucune lame pour l’instant.', style: TextStyle(fontSize: 12.5, color: NsColors.sub));
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Column(children: [
        for (final x in samples)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: const Color(0xFFF9F4FA), borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              const Icon(Icons.crop_portrait_rounded, color: Color(0xFF8A5BC9)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.code, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: NsColors.ink)),
                  Text('${x.sideLabel} · ${x.date}', style: const TextStyle(fontSize: 11.5, color: NsColors.sub)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('IA : ${ia[x.triage]?.$1 ?? x.triage}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: ia[x.triage]?.$2 ?? NsColors.sub)),
                Text(x.bin == null ? 'à trier sur la table' : 'bac : ${bins[x.bin!].$1}',
                    style: TextStyle(fontSize: 11.5, color: x.bin == null ? NsColors.sub : bins[x.bin!].$2, fontWeight: x.bin == null ? FontWeight.w400 : FontWeight.w700)),
              ]),
            ]),
          ),
      ]),
    );
  }
}
