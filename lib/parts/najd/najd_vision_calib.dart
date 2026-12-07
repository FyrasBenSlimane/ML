// GÉNÉRÉ par ml/najd/image_to_features.py — ne pas modifier à la main.
// Recalage Zenodo → WDBC (objectif 4) et seuils de qualité (objectif 5), calculés sur la moitié « calibration »
// des lames ; résultats sur l'autre moitié dans ml/najd/FICHE_NAJD.md.
part of 'najd_vision.dart';

class _VC {
  static const a = [3.17258, 1.57602, 2.58764, 8.52468, 1.19708, 0.250872, 1.40948, 1.687, 1.49769, 0.695048, 1.14868, 1.79838, 0.88873, 4.41437, 1.87688, 0.222909, 3.42603, 1.03133, 1.38138, 1.3032, 2.38666, 1.33752, 1.67774, 5.88421, 0.784004, 0.214116, 4.37163, 1.18746, 1.4223, 0.718183];
  static const b = [-0.913856, 6.20684, -3.73794, -88.0524, 0.0726128, -0.0134827, 0.0722538, -0.0400709, 0.0709533, 0.027275, -0.0666361, 0.222423, -0.622698, -25.4008, 0.00321617, 0.00376245, -0.0287113, 0.0020932, 0.006579, -0.000777891, -3.05615, 8.61361, -10.6826, -427.232, 0.101315, -0.0188978, -0.34939, -0.0444855, 0.0675868, 0.024965];
  static const minNuclei = 8;
  static const minSharpness = 8.57757;
  static const tLow = 0.00634588;
  static const tHigh = 0.9984533081220963;
  static const workMpp = 0.25;
  static const maxSide = 1024;
  static const areaUm2 = (12.0, 450.0);
  static const solidity = 0.8;
}
