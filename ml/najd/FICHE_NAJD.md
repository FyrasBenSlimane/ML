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
- Les valeurs WDBC sont celles du jeu d'origine, **pas encore extraites d'images** : fiabilité sur des mesures issues d'images inconnue.
- La règle « inexploitable » est un proxy de plage, pas une vraie détection de patch inutilisable.
- Reste à faire (plan de Najd, points 3 à 5) : `image_to_features()` avec OpenCV ; décalage de distribution sur Zenodo (C2/C5) ;
  détection des patchs inutilisables (C1).
