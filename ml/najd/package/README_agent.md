# Package modèle ANN WDBC : instructions pour l'agent IA

## Contexte
- Objectif : classer bénin / malin à partir de 30 mesures (WDBC, 569 patientes).
- Étape 1 d'un projet : ANN choisi par étude comparative (validation croisée 5 plis, test final sur 114 patientes).
- Suite prévue : feu tricolore, puis image_to_features() avec OpenCV.
- Outil d'étude, pas une décision médicale.

## Fichiers
- ann_wdbc.keras : modèle (softmax 2 sorties).
- scaler_wdbc.joblib : StandardScaler, OBLIGATOIRE avant chaque prédiction.
- config_modele.json : configuration, ordre des 30 colonnes, métriques test, versions.
- resultats_hyperparametres.csv, etude_hyperparametres.png : étude comparative (si présents).
- data.csv : données d'origine (supprimer id et Unnamed: 32 ; M=1, B=0).

## Utilisation
import joblib; from tensorflow import keras
model = keras.models.load_model('ann_wdbc.keras'); scaler = joblib.load('scaler_wdbc.joblib')
p_malin = model.predict(scaler.transform(X))[:, 1]   # X (n, 30), colonnes dans l'ordre du JSON

## Points d'attention
1. L'ordre des 30 colonnes est critique (sinon prédictions fausses sans erreur).
2. Jamais de prédiction sans le scaler.
3. Seuils du feu tricolore : à choisir sur train/validation, jamais sur le jeu test.
4. Modèle entraîné sur les valeurs d'origine de WDBC : fiabilité sur des valeurs extraites d'images inconnue.
5. Versions : TensorFlow 2.21.0, scikit-learn 1.6.1.
6. Ne pas relancer l'étude complète : réentraîner seulement avec BEST.
