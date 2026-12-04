// GÉNÉRÉ par le notebook Fulla_entrainement.ipynb — ne pas modifier à la main.
// Réseau 5 → 10 (sigmoïde) → 1 (sigmoïde), entraîné sur WDBC par rétropropagation + descente de gradient.
import 'dart:math';

enum Triage { benin, doute, prioritaire }

class FullaModel {
  static const featuresEn = ["worst perimeter", "worst smoothness", "worst texture", "radius error", "worst concavity"];
  static const labels = ["Pire périmètre", "Pire lissé", "Pire texture", "Variabilité du rayon", "Pire concavité"];
  static const hints = ["taille de la cellule", "régularité du contour", "contraste des tons de gris", "écart de taille entre noyaux", "creux dans le contour"];
  static const int k = 5, hidden = 10;
  static const List<double> mean = [107.76892339544513, 0.13211225672877847, 25.80652173913043, 0.4085051759834369, 0.27357293374741204];
  static const List<double> std = [33.89533135577209, 0.02327554806322956, 6.154825442167763, 0.28577874818547466, 0.20910011460133587];
  static const List<double> minV = [50.41, 0.07117, 12.02, 0.1115, 0.0];
  static const List<double> maxV = [251.2, 0.2226, 49.54, 2.873, 1.252];
  static const List<double> w1 = [1.7074577171924772, -0.8023536914910225, -1.0909434979817507, 1.2610853337490648, -2.7358853266381877, -2.617232501303327, 1.0443867356099819, 0.8724774424488134, -0.8665571550750855, 0.8342221577250952, 0.5806481889117338, 0.21357911411201844, -0.2792862238371855, 0.5859041524904713, -0.7530035093948212, -0.7809139888749747, 0.2832313235731612, -0.14980195247099784, 0.015710681014476122, 0.2866087341436933, 0.1336009648828863, -0.5007233267440583, -0.18106235591901992, 0.21773096233772793, -0.5162903952189615, -0.46734470081993545, 0.465447361898915, 0.8055789999867244, -0.08022016253637666, 0.49950340900804435, 1.4975986731890953, -0.33749350831364305, -0.7647137798791367, -0.06556801505183663, 0.004012279992316671, -0.010821944960961165, 0.2035064146879405, 0.008920180769779774, -0.7946750022509519, 0.7711724478353155, -0.08182060208181965, 0.23860715987339023, -0.8972555054873631, 0.04029806716682006, -0.33430394467906055, -0.22940099296276376, 0.4248973900171391, 0.44045999906337313, 0.1570355307147363, 0.024657558138656267];
  static const List<double> b1 = [0.003431402861895, -0.1757225962009225, -0.26771175365806105, -0.04485788770978157, 0.3338517006714184, 0.3738632091145944, 0.04839766466024458, 0.22923581474299137, -0.09392359047319387, 0.14742437325825147];
  static const List<double> w2 = [2.9962332844609523, -0.741071395370662, -1.6227285011021233, 1.4139808024703426, -3.034137139071897, -2.89770107078874, 1.4406228912969936, 1.2546825277853717, -1.0046845529938708, 1.6063439618065456];
  static const double b2 = 0.26491819713693593;
  static const double tLow = 0.03947516481290004, tHigh = 0.5;
  static const Map<String, List<double>> examples = {
    'benin': [86.43, 0.1249, 26.98, 0.2864, 0.256],
    'malin': [211.5, 0.1199, 23.87, 1.291, 0.3794],
    'doute': [114.2, 0.122, 17.93, 0.3428, 0.2151],
  };

  static double _sig(double z) => 1 / (1 + exp(-z.clamp(-40.0, 40.0)));

  static double predict(List<double> x) {
    final z = List<double>.generate(k, (i) => (x[i] - mean[i]) / std[i]);
    var out = b2;
    for (var j = 0; j < hidden; j++) {
      var a = b1[j];
      for (var i = 0; i < k; i++) {
        a += z[i] * w1[i * hidden + j];
      }
      out += _sig(a) * w2[j];
    }
    return _sig(out);
  }

  static Triage triage(double p) => p < tLow ? Triage.benin : (p > tHigh ? Triage.prioritaire : Triage.doute);
}
