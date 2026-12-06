---
title: Richa Reading Room
emoji: 🧚
colorFrom: pink
colorTo: purple
sdk: docker
app_port: 7860
pinned: false
short_description: Pinky Promise (Fulla) - Richa pre-reads a mammogram mass
---

# Richa's reading room 🧚

Part of **Pinky Promise** (Ryma's part of the Fulla student project). The app's doctor space sends a mammogram here;
a finder points at the mass, Richa's eyes (3 EfficientNet-B3, concept bottleneck trained on CBIS-DDSM) read its
**shape** and **margin**, Grad-CAM shows where she looked. The decision is made in the app by Pinky Promise and the doctor.

- `GET /health` · `GET /samples` (6 CBIS-DDSM test mammograms, never trained on) · `POST /read {"image": base64}`
- For research and teaching only. Richa pre-reads for a doctor; she never diagnoses. Please don't upload real patient data.
- Demo images: CBIS-DDSM (Lee et al., 2017, The Cancer Imaging Archive, CC BY 3.0).
