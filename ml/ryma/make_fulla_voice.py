"""Fulla's welcome voice: records the login screen's spoken explanations with a natural French neural voice
(Microsoft Denise, through the free edge-tts package; internet needed only to record). The app then plays the same
clear female voice on every device (assets/audio/voice/*.mp3), instead of whatever voice the browser has (often an
English male voice on PCs without a French voice installed).

Usage (from ml/ryma):  python -m pip install edge-tts   then   python make_fulla_voice.py
"""
import asyncio
import sys
from pathlib import Path

import edge_tts

OUT = Path(__file__).resolve().parents[2] / 'assets' / 'audio' / 'voice'
VOICE = 'fr-FR-DeniseNeural'          # clear, warm French female voice
RATE = '-6%'                          # a little slower: easier to follow
CLIPS = {                             # the exact sentences of lib/screens/login_screen.dart
    'login_signup': 'Bienvenue sur Fulla. Écris ton prénom, ton numéro de téléphone et ton village, coche la case d’accord, '
                    'puis touche Créer mon espace. Ton numéro te donne ton code Fulla, sans mot de passe.',
    'login_back': 'Bon retour sur Fulla. Écris ton numéro de téléphone, puis touche Entrer.',
}


async def main():
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    OUT.mkdir(parents=True, exist_ok=True)
    for name, text in CLIPS.items():
        path = OUT / f'{name}.mp3'
        await edge_tts.Communicate(text, VOICE, rate=RATE).save(str(path))
        print(f'{path.name}: {path.stat().st_size // 1024} KB')


if __name__ == '__main__':
    asyncio.run(main())
