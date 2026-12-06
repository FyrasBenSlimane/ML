import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// RYMA'S PART — the patient's little world (sandbox, in memory only: nothing is written to Fulla's
/// shared store or database until the integration step is agreed with the group).
///
/// TODO(integration): load / save this store through FullaStore + the PHP API, keyed by the patient's UID,
/// and send "gentle hellos" and "I noticed something" through the team's existing notifications.

/// Somebody in the friends' garden. Nobody's real name or face is ever shown: [seed] generates a
/// poetic alias ("Luciole rosée 27") and a pastel avatar (see ryma_social.dart).
class PinkyFriend {
  PinkyFriend(this.seed, this.months);
  final int seed;

  /// The last 12 months: did she do her self-check? (most recent last; the last one is the current month)
  final List<bool> months;

  int get streak => streakOf(months);
  String get code => friendCode(seed);
}

/// A mammogram the patient sent to her doctor, and the doctor's decision once Richa and Pinky Promise helped
/// (1 follow-up · 2 let's talk · 3 biopsy; null = not read yet). The patient only ever sees the decision.
class PinkyMammogram {
  PinkyMammogram(this.name, this.bytes, this.fromSeed) : sentAt = DateTime.now();
  final String name;
  final Uint8List bytes;
  final int fromSeed;
  final DateTime sentAt;
  int? decision;

  /// The patient opened the bell after the decision arrived.
  bool seen = false;
}

/// A gentle hello received from a friend (kind: 0 cheer · 1 proud · 2 little reminder).
class PinkyHello {
  PinkyHello(this.fromSeed, this.kind, {this.fresh = true});
  final int fromSeed;
  final int kind;
  bool fresh;
}

/// Months kept in a row. The current month still counts as "in progress": a streak only breaks once a
/// whole month has passed without the self-check (like Snapchat's hourglass, never a punishment).
int streakOf(List<bool> months) {
  var n = 0;
  final upTo = months.last ? months.length : months.length - 1;
  for (var i = upTo - 1; i >= 0 && months[i]; i--) {
    n++;
  }
  return n;
}

/// "PP-4821": what you give a friend so she can add you.
String friendCode(int seed) => 'PP-${1000 + seed % 9000}';

/// The same code always gives the same friend (demo: the real lookup goes through the API).
int seedFromCode(String code) => code.trim().toUpperCase().codeUnits.fold(7, (h, c) => (h * 31 + c) & 0x7fffffff);

class PinkyPromiseStore extends ChangeNotifier {
  PinkyPromiseStore._();
  static final instance = PinkyPromiseStore._();

  bool promised = false;
  final Set<int> promises = {0, 2};

  /// Me: my alias + avatar seed (shuffle any time), and my last 12 months (demo history, most recent last).
  int mySeed = 4821;
  final List<bool> months = [true, true, false, true, true, true, true, false, true, true, true, false];

  /// Demo circle of friends.
  final List<PinkyFriend> friends = [
    PinkyFriend(1207, [true, true, true, true, true, true, true, true, true, true, true, true]),
    PinkyFriend(3390, [false, true, true, false, true, true, true, true, false, true, true, false]),
    PinkyFriend(5163, [true, false, true, true, true, true, true, true, true, true, true, true]),
    PinkyFriend(7744, [true, true, true, true, false, false, true, true, true, true, false, false]),
  ];

  final List<PinkyHello> inbox = [PinkyHello(1207, 1), PinkyHello(5163, 0)];

  bool appointmentKept = false;

  /// Result preview for the presentation: 0 waiting · 1 green · 2 orange · 3 red.
  int demoResult = 0;

  /// First visit: Richa's 3-step welcome (identity, check day, privacy) — then the home.
  bool onboarded = false;

  /// The day of the month she chose for her self-check (1–28).
  int checkDay = 5;

  /// Streak freezes 🧊: a month that "rests" without breaking the flame (one per year, like a Duolingo freeze).
  int freezes = 1;
  final Set<int> frozen = {};

  int get myStreak => streakOf(months);

  /// The last full month was missed and a freeze can save the flame.
  bool get canFreeze => freezes > 0 && !months[months.length - 2] && !frozen.contains(months.length - 2);

  void useFreeze() {
    if (!canFreeze) return;
    freezes--;
    frozen.add(months.length - 2);
    months[months.length - 2] = true;
    notifyListeners();
  }

  /// The next self-check date (this month's chosen day if still ahead and not done yet, else next month's).
  DateTime get nextCheck {
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month, checkDay);
    return !keptThisMonth && !thisMonth.isBefore(DateTime(now.year, now.month, now.day)) ? thisMonth : DateTime(now.year, now.month + 1, checkDay);
  }

  void finishOnboarding(int day) {
    checkDay = day;
    onboarded = true;
    notifyListeners();
  }

  void setCheckDay(int day) {
    checkDay = day;
    notifyListeners();
  }

  /// Friends (and me) who already did this month's self-check: the garden's goal.
  int get bloomedThisMonth => friends.where((f) => f.months.last).length + (keptThisMonth ? 1 : 0);

  /// What the bell shows: fresh hellos + the doctor's decisions on the mammograms I sent.
  int get unread => freshHellos + mammograms.where((m) => m.decision != null && !m.seen).length;

  void readAll() {
    for (final h in inbox) {
      h.fresh = false;
    }
    for (final m in mammograms) {
      if (m.decision != null) m.seen = true;
    }
    notifyListeners();
  }
  bool get keptThisMonth => months.last;
  int get freshHellos => inbox.where((h) => h.fresh).length;

  /// Months in a row where she AND I both kept our check — our shared 🔥, like a Snapchat streak.
  int togetherStreak(PinkyFriend f) => streakOf([for (var i = 0; i < 12; i++) months[i] && f.months[i]]);

  /// Days left in this month to keep the streak alive (the ⏳ reminder).
  int get daysLeft {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1, 0).day - now.day;
  }

  void makePromise() {
    promised = true;
    notifyListeners();
  }

  void togglePromise(int i) {
    promises.contains(i) ? promises.remove(i) : promises.add(i);
    notifyListeners();
  }

  /// "I did my self-check this month" → today's flower blooms.
  void keepThisMonth() {
    months[months.length - 1] = true;
    notifyListeners();
  }

  /// A brand-new alias and avatar (the old ones are forgotten).
  void shuffleMe() {
    mySeed = math.Random().nextInt(1 << 30);
    notifyListeners();
  }

  /// Adds the friend behind [code]; returns false if she is already here (or it is my own code).
  bool addFriend(String code) {
    final seed = seedFromCode(code);
    if (code.trim().toUpperCase() == friendCode(mySeed) || friends.any((f) => f.seed == seed)) return false;
    final rnd = math.Random(seed);
    friends.add(PinkyFriend(seed, [for (var i = 0; i < 12; i++) rnd.nextDouble() < 0.75]));
    notifyListeners();
    return true;
  }

  void readHellos() {
    for (final h in inbox) {
      h.fresh = false;
    }
    notifyListeners();
  }

  /// Mammograms sent by the patient to her doctor (newest last).
  /// TODO(integration): upload through the API and notify the doctor; here both sides share this memory.
  final List<PinkyMammogram> mammograms = [];

  void sendMammogram(String name, Uint8List bytes) {
    mammograms.add(PinkyMammogram(name, bytes, mySeed));
    demoResult = 0; // waiting for the doctor
    notifyListeners();
  }

  /// The doctor's decision reaches the patient's « Mon résultat » (gently, never as a number).
  void decide(PinkyMammogram m, int decision) {
    m.decision = decision;
    demoResult = decision;
    notifyListeners();
  }

  void keepAppointment() {
    appointmentKept = true;
    notifyListeners();
  }

  void showResult(int r) {
    demoResult = r;
    notifyListeners();
  }
}
