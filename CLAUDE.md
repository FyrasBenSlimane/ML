# Fulla — notes pour Claude (à lire avant tout travail)

App Flutter (paquet `neuroscan`) de dépistage du cancer du sein, faite par un groupe de 6. Branche commune : `fulla`.

## Qui possède quoi — règle n°1

| Dossier | Propriétaire |
|---|---|
| `lib/parts/emna/` | Emna (formulaire, caravane, table lumineuse) |
| `lib/parts/fatma/` | Fatma (Planète Soin, plan de soin) |
| `lib/parts/faycal/` | Fayçal (Planète Racines, double lecture) |
| `lib/parts/ryma/`, `ml/ryma/`, `assets/ryma/`, `assets/audio/ryma/` | Ryma (Pinky Promise, Richa) |
| `lib/screens/`, `lib/widgets/`, `lib/main.dart`, `lib/store.dart`, `lib/theme.dart`, `lib/session.dart`, `backend/` | commun |

- Ne modifie **jamais** le dossier d'un autre membre sans que cette personne le demande. Dans le tien et dans le commun : oui.
- Avant de pousser : `git pull` sur `fulla`, puis `flutter analyze lib` doit afficher **0 erreur**.

## Après chaque `git pull` — à faire automatiquement

1. **Serveur PHP** : recopie `backend/fulla_api/api.php` dans `C:\xampp\htdocs\fulla_api\api.php`.
   Ne remplace **pas** `config.php` de htdocs (il contient les réglages locaux de la base).
2. **Base de données** : rien à faire. `api.php` met la base à jour tout seul au premier appel
   (colonnes du code secret, voir `ensure_schema`). Nouvelle installation : importer `backend/fulla.sql` dans phpMyAdmin.
   Vérifier : http://localhost/fulla_api/api.php?action=ping → `{"ok":true,...}`.
3. `flutter pub get` si `pubspec.yaml` a changé.

## Lancer l'app

```
flutter run -d chrome --dart-define=MAPBOX_ACCESS_TOKEN=pk.xxxxx
```
- Le jeton Mapbox est donné par Emna ; **ne jamais l'écrire dans le code ni le committer**.
- Autre adresse de serveur : `--dart-define=FULLA_API=http://<ip>/fulla_api/api.php`.
- Démo : `medecin@fulla.tn` / `agente@fulla.tn`, mot de passe `fulla2026`. La patiente crée son espace avec son
  téléphone + un **code secret à 4 chiffres** (5 erreurs → bloquée 15 min ; un médecin peut le remettre à zéro).
- Serveur éteint → l'app entre en « mode démo hors ligne » et renvoie les données au retour du réseau.

## À savoir

- **Couleurs** : passer par `NsColors` (`lib/theme.dart`). Le mode sombre (`FullaTheme`) ne s'applique qu'aux écrans
  qui l'acceptent (`FullaDarkScope` : connexion, Pinky Promise) ; le thème de l'app reste clair, donc vos écrans
  ne changent pas.
- **Voix** : les phrases fixes des assistantes (`_chat.say('...')`, `speakNow`) sont enregistrées avec une voix
  naturelle (`assets/audio/voice/`). Si tu changes ou ajoutes une phrase, relance :
  `python -m pip install -U edge-tts` puis `python ml/ryma/make_fulla_voice.py` (sinon la voix de l'appareil la lit).
- **Assets** : un dossier listé dans `pubspec.yaml` n'inclut pas ses sous-dossiers. Les fichiers `assets/ryma/*.onnx`
  (≈ 87 Mo) sont les réseaux de Richa qui tournent dans l'app : ne pas les supprimer.
- Textes de l'app en français ; la partie de Ryma est en FR / EN / AR (`context.tr('clé')`).
