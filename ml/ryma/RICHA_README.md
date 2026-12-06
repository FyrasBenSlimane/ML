# Pinky Promise (Ryma's part): run it on any PC

Two pieces: the **app** (Flutter, the Pinky Promise model is inside it in pure Dart) and **Richa's reading room**
(a small Python server with Richa's eyes + the finder). Everything needed is in the repo: no dataset, no account.

## 1. The app
```
flutter pub get
flutter run -d chrome -t lib/parts/ryma/main_ryma.dart
```
Tap the planet → Richa's welcome (first time) → the home with 4 tabs (Home · Check · Friends · Me).

## 2. Richa's reading room (for the doctor side)
- **Windows:** double-click `ml/ryma/start_richa.bat` (installs what is missing the first time, then starts).
- **Any system:**
  ```
  cd ml/ryma
  pip install -r requirements_richa.txt
  python richa_server.py
  ```
Keep the window open. It listens on `http://127.0.0.1:8766` (this computer only).
With an NVIDIA graphics card a reading takes ~1 s; without one it still works (~10 s, lighter mode).
The weights are in `ml/ryma/richa_models/` (half precision, ~84 MB), the 6 example mammograms in `ml/ryma/richa_demo/`.

## 3. Try the whole story
1. Patient: Home → **My result** → **Send my mammogram to my doctor** → pick a file from `ml/ryma/richa_demo/`.
2. Back on the planet → **Doctor space** → **🧚 Richa's reading room** → click the mammogram:
   the finder circles the mass, Richa reads shape + margin, Grad-CAM shows where she looked, Pinky Promise gives
   the colour. Tap the image to move the place, tap a word to correct it, then decide 🟢 🟠 🔴.
3. Patient: **My result** shows the doctor's decision, gently, and the bell 🔔 has a notification.

## Notes
- Sounds (lullaby, pop, bloom) need the line `- assets/audio/ryma/` under `flutter: assets:` in `pubspec.yaml`
  (added when we integrate with the team's app); without it the app simply stays silent.
- Richa is a pre-reader for the doctor, never a diagnosis. Trained on CBIS-DDSM (all images contain a mass), so she
  always points somewhere. Scores and limits: `Fulla_ryma_richa_eyes.ipynb` (sections 9–12).
- To retrain from scratch (needs the 2 GB dataset, downloaded automatically): `python richa_data.py`,
  `python richa_eyes.py v1 v2_b3 v2_convnext`, `python richa_finder.py prep`, `python richa_finder.py train`,
  `python richa_pack.py`, then rebuild the notebook with `python build_notebook_ryma.py cells_richa.py Fulla_ryma_richa_eyes.ipynb`.
