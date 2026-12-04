import 'package:flutter/material.dart';

class NsColors {
  static const pink = Color(0xFFE2457F);
  static const pinkSoft = Color(0xFFFFC4DC);
  static const ink = Color(0xFF34203F);
  static const sub = Color(0xFF78648A);
  static const space = Color(0xFF0E0618);
}

/// Position utilisée si le GPS est refusé ou indisponible (ex. émulateur).
const double kFallbackLat = 36.806; // Tunis
const double kFallbackLon = 10.181;
