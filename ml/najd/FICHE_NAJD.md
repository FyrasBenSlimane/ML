# Fiche Najd — ANN WDBC en feu tricolore (Dart pur)

## Objectif métier
Aider le **technicien de labo** à trier les cytoponctions (FNA) du sein : les cas « vert » sont traités plus vite,
les cas « orange » et « rouge » partent en priorité chez un spécialiste. **La décision finale reste au médecin.**
Outil d'étude, **pas un dispositif médical certifié**.

## Ce qui est exporté
- `ml/najd/gen_najd_dart.py` (lancer depuis `ml/najd` : `python3 -I gen_najd_dart.py`) → `lib/parts/najd/najd_weights.dart`.
- Réseau lu dans `ann_wdbc.keras` (zip + h5py, sans TensorFlow) : Dense 30 relu → Dropout 0,1 (ignoré en inférence) → Dense 2 softmax, p(malin) = sortie 1.
- **Scaler refait** (StandardScaler) sur le split train reproduit depuis `data.csv` (test_size=0,2, stratify, random_state=42) :
  `scaler_wdbc.joblib` n'est pas chargé (pickle = exécution de code).
- Moyenne/écart-type, poids, seuils, min/max train, métriques test, et les 114 cas test (démo).
- `lib/parts/najd/najd_model.dart` : `pMalin`, `invalid`, `feu`, textes verdict/action. Tests : `test/najd_model_test.dart` (Dart = NumPy à 1e-6).

## Métriques test (seuil 0,5, ce modèle exporté)
acc 0,9825 · recall 0,9524 · precision 1,0 · AUC 0,9964 (notebook, moyenne 10 graines : 0,9798 / 0,9452 / 1,0 / 0,9956).

## Seuils (choisis sur le TRAIN uniquement)
- `tHigh` = 0,5 (seuil de décision du modèle) : rouge si p ≥ 0,5.
- `tLow` = (plus petite p(malin) d'un malin du train) / 2 = 0,074604 / 2 = **0,0373** : aucun malin du train n'est vert ;
  la division par 2 est une marge de sécurité pour les malins moins typiques que ceux du train.
- Orange entre les deux, vert en dessous. Inexploitable si une mesure manque, est négative ou sort de [min×0,5 ; max×1,5] du train.

## Résultat sur le jeu test (114 cas)
| Feu | Cas | dont malins |
|---|---|---|
| vert | 64 | **1** |
| orange | 10 | 1 |
| rouge | 40 | 40 |
| inexploitable | 0 | — |

**Un malin du test (id 859983, p = 0,027) tombe en vert** : la marge choisie sur le train ne suffit pas pour lui.
Le second malin manqué au seuil 0,5 (id 879523, p = 0,446) est bien rattrapé en orange.

## Limites
- Seuils choisis sur les mêmes données que l'entraînement (in-sample) : la marge est arbitraire, à valider sur des données externes.
- Les valeurs WDBC sont celles du jeu d'origine ; sur de vraies photos, voir ci-dessous (bien moins bon).
- Pour la saisie des 30 valeurs, la règle « inexploitable » reste un proxy de plage.

## Photo de la lame : objectifs 3, 4 et 5 (`image_to_features.py`, `lib/parts/najd/najd_vision.dart`)
Données : Zenodo 20763900 (FNAC multicentrique, C1-C5, CC BY 4.0), 40x, 0,25 µm/pixel. Échantillon téléchargé :
24 patchs C1, 120 C2, 120 C5 (au plus 3 par lame), dans `ml/najd/zenodo/` (non versionné, 404 Mo).
Moitié des **lames** pour calibrer, l'autre moitié pour tester (aucune lame dans les deux).

- **Objectif 3 — `image_to_features()` (OpenCV)** : gris flouté (5x5), double Otsu (fond → matériel → noyaux),
  ouverture, composantes connexes ; un amas est séparé par partage des eaux sur la distance (chanfrein) ; noyau gardé
  si aire 12-450 µm² et solidité ≥ 0,80. Par noyau : rayon, texture, périmètre, aire, lissé, compacité, concavité,
  points concaves, symétrie, dimension fractale → moyenne / erreur-type / pire = 30 valeurs.
  La même chaîne est réécrite en Dart (l'app la fait tourner dans le navigateur) ; `test/najd_vision_test.dart`
  vérifie sur un patch C2 : mêmes noyaux (±2), mêmes moyennes (±8 %), même verdict que le Python.
- **Objectif 4 — décalage Zenodo** : nos mesures ne sont pas à l'échelle de WDBC. Recalage affine par mesure,
  sans étiquette : les patchs de calibration ramenés à la moyenne / l'écart-type de WDBC (essayé aussi « C2 → bénins
  WDBC » : AUC calibration 0,60 contre 0,64, écarté). **Le réseau de WDBC transféré aux photos : AUC C2/C5 = 0,70
  sur les lames test** (0,996 sur WDBC). La meilleure mesure seule plafonne à ~0,69 : nos mesures d'image sont
  plus grossières que celles de WDBC.
- **Objectif 5 — qualité et seuils** : « non exploitable » si < 8 noyaux ou image floue (variance du laplacien).
  Seuils photo recalibrés : vert < 10e centile des C5, rouge ≥ 90e centile des C2 (calibration).

| Lames test | vert | orange | rouge | non exploitable |
|---|---|---|---|---|
| C1 insuffisant (10) | 1 | 2 | 3 | **4** |
| C2 bénin (64) | **13** | 35 | 5 | 11 |
| C5 malin (58) | 3 | 31 | **14** | 10 |

Lecture : rouge = 14 malins pour 5 bénins ; vert = 13 bénins pour 3 malins ; beaucoup d'orange (avis spécialiste).
C'est un tri prudent, pas un diagnostic : **il faut réentraîner le réseau sur des mesures d'images** (prochaine étape),
et la détection des C1 par le seul nombre de noyaux n'en attrape que 4 sur 10.
