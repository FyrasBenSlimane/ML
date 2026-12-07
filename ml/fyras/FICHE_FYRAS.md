# Fulla · Fiche de Fyras — 🩸 « Fulla Équilibre » (bilan sanguin et prévention)

## Un parcours complet, indépendant des autres
Tous les autres modèles suivent la femme **vers le diagnostic ou le traitement** :
questionnaire → mammographie (Emna, Fayçal) → masse / biopsie (Ryma, Emna) → traitement (Fatma).
Fyras a son **propre parcours, du début à la fin**, qui ne passe par aucun d'eux et ne décide d'aucune mammographie :
la **prévention par le bilan sanguin**.

```
Caravane : prise de sang (agente)  →  valeurs du labo saisies  →  modèle de Fyras
   →  profil métabolique « à surveiller » ?  →  OUI : programme Fulla Équilibre (conseils, objectifs chiffrés)
                                              →  NON : conseils habituels
   →  2e prise de sang à 3 mois  →  le changement est-il réel ou du bruit de labo ?  →  suivi dans l'app
```
Le dépistage par mammographie reste celui des recommandations nationales, **sans lien** avec ce score.

## 1 · Métier
- **Le constat** : l'insulinorésistance, l'obésité et les adipokines (leptine, résistine, adiponectine) sont associées
  au cancer du sein, surtout après la ménopause, et ce sont des facteurs **modifiables**.
  Les facteurs des autres modèles (âge, hérédité, densité, forme de la masse, grade…) ne le sont pas.
- **Qui l'utilise** : l'**agente** fait la prise de sang et suit le programme ; le **médecin** valide l'inscription ;
  la **patiente** voit son bilan et ses progrès (jamais une « probabilité de cancer »).
- **La décision propre à Fyras** : inscrire ou non la femme au **programme de prévention Fulla Équilibre**, avec
  des objectifs chiffrés (glycémie, insuline/HOMA, IMC), puis mesurer **à 3 mois** si son profil s'est amélioré.

## 2 · Objectif
- **Tâche ML** : classification binaire chez des **femmes**, `1` = profil sanguin des patientes atteintes,
  `0` = profil des témoins sains (Coimbra).
- **Sorties** :
  1. le score → **« à surveiller » / « habituel »** ;
  2. les **leviers modifiables** de cette femme : quel marqueur pèse le plus, et de combien le baisser pour sortir
     de « à surveiller » (glycémie, insuline, IMC ; l'âge n'est jamais un levier) ;
  3. au contrôle à 3 mois : **changement réel ou bruit de mesure ?**
- **L'objectif unique à Fyras : un score robuste.** Une prise de sang varie d'un jour à l'autre et d'un labo à l'autre.
  Si le score change de catégorie avec la seule erreur de mesure, le suivi à 3 mois ne veut rien dire.
  → Fyras applique le **vrai plan robuste de Taguchi** : réglages du réseau (matrice intérieure) × **bruit de
  mesure du labo** (matrice extérieure), et choisit les réglages qui gardent un score **stable**, pas seulement une AUC haute.
  Les autres parties utilisent Taguchi pour les hyperparamètres seulement, sans facteur de bruit.
- **Indicateurs** : AUC avec IC 95 % (bootstrap) ; **taux de bascule** (part des femmes qui changent de catégorie
  sous le bruit de labo) ; **plus petit changement détectable** du score entre 2 prises de sang.

## 3 · Données — Breast Cancer Coimbra (Patrício *et al.*, BMC Cancer 2018)
- Libre, sans compte : `https://archive.ics.uci.edu/static/public/451/breast+cancer+coimbra.zip` → `dataR2.csv`
  (vérifié : **116 femmes, 64 cancers, 52 témoins**, aucune valeur manquante).
- 9 variables : `Age, BMI, Glucose, Insulin, HOMA, Leptin, Adiponectin, Resistin, MCP.1` ; cible `Classification`
  (1 = sain, 2 = cancer → recoder en 0/1).
- **Bruit de labo** : coefficient de variation (CV %) analytique et biologique de chaque marqueur, à prendre dans la
  littérature (ex. bases de variabilité biologique) et à citer. C'est la matrice extérieure de Taguchi.

### Pièges déjà repérés (vérifiés sur le fichier)
1. **HOMA est calculé** : HOMA = Glucose × Insulin / 405 (écart max 0,03) → redondant, ne pas garder les trois.
2. **L'âge est à l'envers** : témoins médiane **65 ans**, cancers **53 ans** (biais de recrutement). Comparer avec / sans âge.
3. **Causalité** : prise de sang faite chez des femmes **déjà malades** → un marqueur peut être une conséquence du cancer.
   Le programme vise la santé métabolique (bénéfique de toute façon) ; on n'écrit jamais « baisser la glycémie
   évite le cancer ».
4. **Petit échantillon** : validation croisée répétée, intervalles de confiance partout (critique du 70/15/15 : citer Ryma).

## 4 · Le modèle (Google Colab)

### Validation
- Validation croisée stratifiée **5 plis × 10 répétitions**, **imbriquée** pour le réglage (pas de score optimiste).
- Log des marqueurs asymétriques (insuline, leptine, MCP-1) + standardisation, appris **dans le pli d'entraînement**.

### Réseau de neurones (méthode de l'article et de l'équipe)
| Élément | Choix |
|---|---|
| Architecture | **n marqueurs (4 à 8) → 1 couche cachée H sigmoïde → 1 sortie sigmoïde** (article : 31 → 15 → 2 softmax, équivalent pour 2 classes) |
| Perte | entropie croisée binaire pondérée (n0/n1) |
| Apprentissage | rétropropagation + descente de gradient sur tout le lot, taux α |
| Arrêt | arrêt précoce sur l'AUC de validation (patience 50) |
| Référence | régression logistique ; glycémie seule |

### Taguchi robuste : matrice intérieure L9 × matrice extérieure de bruit
**Intérieure (ce qu'on règle)** — L9, 4 facteurs × 3 niveaux :
| Facteur | 1 | 2 | 3 |
|---|---|---|---|
| A · neurones cachés H | 3 | 8 | 15 (article) |
| B · taux α | 0,05 | 0,2 | 0,8 |
| C · époques max | 300 | 1000 | 3000 |
| D · panneau sanguin | économique : âge, IMC, glycémie, insuline | + résistine | complet (sans HOMA) |

**Extérieure (ce qu'on ne contrôle pas)** — bruit ajouté aux valeurs de validation :
| Facteur de bruit | niveaux |
|---|---|
| N1 · erreur glycémie / insuline | CV bas · CV haut |
| N2 · erreur adipokines (leptine, résistine, adiponectine, MCP-1) | CV bas · CV haut |
| N3 · IMC (pesée sur le terrain) | ± 0 · ± 1 kg/m² |
→ L4 (3 facteurs à 2 niveaux), chaque case répétée sur 20 tirages de bruit.

- Pour chaque essai intérieur : AUC sous chaque condition de bruit → **S/N « plus grand = mieux »** (bon ET stable),
  et taux de bascule → S/N « plus petit = mieux ». Effets principaux, meilleur réglage, essai de confirmation.
- Résultat attendu à discuter : le réglage le plus robuste n'est pas forcément celui qui a la meilleure AUC sans bruit.

### Leviers modifiables (sortie pour l'agente et la patiente)
- Pour une femme « à surveiller » : le plus petit changement d'**un** marqueur modifiable (glycémie, insuline, IMC)
  qui la fait passer en « habituel », et s'il est réaliste (ex. IMC −2 oui, glycémie −60 mg/dL non).
- SHAP : réutiliser le code d'Emna (`ml/Fulla_XAI.ipynb`) pour les 2 marqueurs qui pèsent le plus.

### Contrôle à 3 mois
- Plus petit changement détectable du score = à partir de la variabilité de mesure (matrice extérieure).
- Dans l'app : « votre profil s'est amélioré » seulement si la baisse dépasse ce seuil ; sinon « stable ».

## 5 · Tâches (dans l'ordre)
- [ ] 0 · Notebook Colab `Fulla_fyras_equilibre.ipynb` (+ `cells_fyras.py`), téléchargement auto du zip UCI.
- [ ] 1 · Contrôle du fichier vs documentation, statistiques par classe, table des CV % de labo (sources citées).
- [ ] 2 · Pièges : HOMA redondant, âge inversé, causalité, petit échantillon.
- [ ] 3 · Prétraitement dans les plis, validation croisée 10 × 5 stratifiée imbriquée.
- [ ] 4 · Références : glycémie seule, régression logistique.
- [ ] 5 · Taguchi robuste (L9 intérieur × L4 de bruit) : S/N, effets principaux, confirmation.
- [ ] 6 · Modèle final : AUC ± IC, taux de bascule, avec / sans âge ; seuil « à surveiller ».
- [ ] 7 · Leviers modifiables (contrefactuel limité aux marqueurs modifiables) + SHAP (code d'Emna).
- [ ] 8 · Plus petit changement détectable pour le contrôle à 3 mois.
- [ ] 9 · Export `fyras_model.json` (poids, transformations, seuil, CV %, changement détectable, fond SHAP)
      → `gen_fyras_dart.py` → `lib/parts/fyras/`.
- [ ] 10 · App (parcours propre) : agente « prise de sang » (saisie) · médecin « valider l'inscription » ·
      patiente « mon équilibre » (objectifs + courbe des bilans successifs).
- [ ] 11 · Backend `backend/maj_fyras.sql` : table `bilans_sanguins` (uid, date, valeurs, score, niveau, programme 0/1).
- [ ] 12 · Limites honnêtes : 116 femmes au Portugal, cas déjà diagnostiqués, témoins plus âgés, association et non
      causalité, CV % tirés de la littérature, ne remplace jamais le dépistage.

Notebook : `Fulla_fyras_equilibre.ipynb`, construit depuis `cells_fyras.py` avec
`python ../ryma/build_notebook_ryma.py cells_fyras.py Fulla_fyras_equilibre.ipynb` (≈ 40 s, testé aussi sur Google Colab).
