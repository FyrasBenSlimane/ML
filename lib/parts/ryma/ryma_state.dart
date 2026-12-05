import 'package:flutter/foundation.dart';

/// RYMA'S PART — the patient's little world (sandbox, in memory only: nothing is written to Fulla's
/// shared store or database until the integration step is agreed with the group).
class PinkyFriend {
  PinkyFriend(this.name, this.streak, this.color);
  final String name;
  int streak;
  final int color;
}

class PinkyPromiseStore extends ChangeNotifier {
  PinkyPromiseStore._() {
    friends.first.streak = myStreak; // "Moi" always mirrors my own months
  }
  static final instance = PinkyPromiseStore._();

  bool promised = false;
  final Set<int> promises = {0, 2};

  /// The last 12 months: did I keep my promise? (demo history, most recent last)
  final List<bool> months = [true, true, false, true, true, true, true, false, true, true, true, false];

  /// Demo circle of friends ("Moi" is index 0 and mirrors my streak).
  final List<PinkyFriend> friends = [
    PinkyFriend('Moi', 3, 0xFF8FC2),
    PinkyFriend('Amira', 5, 0xE7B4FF),
    PinkyFriend('Sarra', 2, 0xFFBE9C),
    PinkyFriend('Inès', 7, 0xA8E6CF),
  ];

  bool appointmentKept = false;

  /// Result preview for the presentation: 0 waiting · 1 green · 2 orange · 3 red.
  int demoResult = 0;

  /// Months kept in a row. The current month still counts as "in progress": a streak only breaks once a
  /// whole month has passed without the promise.
  int get myStreak {
    var n = 0;
    final upTo = months.last ? months.length : months.length - 1;
    for (var i = upTo - 1; i >= 0 && months[i]; i--) {
      n++;
    }
    return n;
  }

  /// Months in which the whole circle bloomed = the smallest streak among friends.
  int get gardenStreak => friends.map((f) => f.streak).reduce((a, b) => a < b ? a : b);

  void makePromise() {
    promised = true;
    notifyListeners();
  }

  void togglePromise(int i) {
    promises.contains(i) ? promises.remove(i) : promises.add(i);
    notifyListeners();
  }

  void keepThisMonth() {
    months[months.length - 1] = true;
    friends.first.streak = myStreak;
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
