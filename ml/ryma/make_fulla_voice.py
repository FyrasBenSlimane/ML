"""Fulla's voices: records every fixed sentence the app speaks with natural neural voices (Microsoft, through the free
edge-tts package; internet needed only to record). The app plays the recordings, the same on every device; a sentence
that is not recorded (one with a name or a code inside) is still read by the device's own voice.

  · Emna and Fatma's assistants (+ Fatma's care explorer) → Vivienne. The sentences are READ from their files
    (never changed): every plain string literal of a sentence, the care explorer's "label. title. story reassure".
    → assets/audio/voice/v_<hash>.mp3 + manifest.json {normalised sentence: file}
  · Richa (Ryma's part) → Ava made a teenager (French, English) and Reem, the Tunisian voice, made younger (Arabic).
    → assets/audio/ryma/richa_<line>_<fr|en|ar>.mp3, the texts of ryma_texts*.dart

Usage (from ml/ryma):  python -m pip install -U edge-tts   then   python make_fulla_voice.py
Re-run after a sentence changes: only new sentences are recorded, files nobody says any more are removed.
"""
import asyncio
import hashlib
import json
import re
import sys
from pathlib import Path

import edge_tts

ROOT = Path(__file__).resolve().parents[2]
LIB = ROOT / 'lib'
VOICE_DIR = ROOT / 'assets' / 'audio' / 'voice'
RYMA_AUDIO = ROOT / 'assets' / 'audio' / 'ryma'

FULLA_VOICE = ('fr-FR-VivienneMultilingualNeural', '+0Hz', '-4%')
RICHA_VOICE = {                                   # (voice, pitch, rate): a teenage girl
    'fr': ('en-US-AvaMultilingualNeural', '+30Hz', '+6%'),
    'en': ('en-US-AvaMultilingualNeural', '+30Hz', '+6%'),
    'ar': ('ar-TN-ReemNeural', '+25Hz', '+4%'),
}
FRIEND_FILES = ['parts/emna/questionnaire_screen.dart', 'parts/emna/caravane_chat.dart',
                'parts/fatma/fatma_chat.dart', 'parts/fatma/soin_explorer.dart']
# Richa's lines: what she says → the text keys it is made of (ryma_texts*.dart)
RICHA_LINES = {
    'q1': ['q1'], 'q2': ['q2'], 'q3': ['q3'], 'q4': ['q4'], 'q5': ['q5'],
    'ob1': ['ob1T', 'ob1B'],
    'tip0': ['tip0'], 'tip1': ['tip1'], 'tip2': ['tip2'], 'tip3': ['tip3'], 'tip4': ['tip4'],
    'checkIntro': ['checkIntro'], 'noticedT': ['noticedT'], 'courtQuinze': ['courtQuinze'], 'friendsIntro': ['friendsIntro'],
    'allOpen': ['allOpen'], 'gatesHint': ['gatesHint'], 'promiseIntro': ['promiseIntro'],
}
LANGS = ['fr', 'en', 'ar']


# ---------------------------------------------------------------- reading Dart source
_LIT = re.compile(r"""(?<![A-Za-z0-9_])(r?)('(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")""")


def literals(src):
    """Every Dart string literal as (start, end, value, has_interpolation); adjacent literals ('a' 'b') are joined."""
    out = []
    for m in _LIT.finditer(src):
        raw, body = m.group(1) == 'r', m.group(2)[1:-1]
        interp = not raw and re.search(r'(?<!\\)\$', body) is not None
        if not raw:
            body = re.sub(r'\\(.)', lambda e: {'n': ' ', 't': ' '}.get(e.group(1), e.group(1)), body)
        if out and re.fullmatch(r'\s*', src[out[-1][1]:m.start()]):
            s, _, v, i = out.pop()
            out.append((s, m.end(), v + body, i or interp))
        else:
            out.append((m.start(), m.end(), body, interp))
    return out


def clean(t):
    """The app's cleanForSpeech: no emoji or symbol, single spaces."""
    t = ''.join(c for c in t if c.isalnum() or c.isspace() or c in ".,;:!?'’()%°-")
    return re.sub(r'\s+', ' ', t).strip()


def norm(t):
    """The key the app looks up (speech_web.dart / speech_stub.dart): lower case, letters and digits only."""
    return ''.join(c for c in t.lower() if c.isalnum())


def friend_sentences():
    found = {}
    for rel in FRIEND_FILES:
        src = (LIB / rel).read_text(encoding='utf-8')
        for _, _, v, interp in literals(src):
            t = clean(v)
            if interp or '/' in v or len(t.split()) < 3 or not re.search(r'[a-zà-ÿ]', t):
                continue
            found[norm(t)] = t
        # the care explorer reads "label. title. story reassure" of each care
        for block in re.findall(r'CareModeInfo\((.*?)\n\s*\),', src, re.S):
            f = {k: v for k in ('label', 'title', 'story', 'reassure')
                 for s, e, v, _ in literals(block) if re.search(rf'\b{k}:\s*$', block[:s])}
            if len(f) == 4:
                t = clean(f"{f['label']}. {f['title']}. {f['story']} {f['reassure']}")
                found[norm(t)] = t
    return found


def ryma_texts():
    """{key: (fr, en, ar)} from Ryma's text tables: the literals after 'key': ( up to the closing parenthesis."""
    table = {}
    for p in [*(LIB / 'parts' / 'ryma').glob('ryma_texts*.dart'), LIB / 'parts' / 'ryma' / 'ryma_i18n.dart']:
        src = p.read_text(encoding='utf-8')
        for m in re.finditer(r"^\s*'(\w+)':\s*\(", src, re.M):
            rest, vals, pos = src[m.end():m.end() + 4000], [], 0
            for s, e, v, _ in literals(rest):
                if ')' in rest[pos:s]:
                    break
                vals.append(v)
                pos = e
            if len(vals) == 3:
                table[m.group(1)] = tuple(vals)
    return table


# ---------------------------------------------------------------- recording
async def record(text, voice, pitch, rate, path, sem):
    if path.exists():
        return False
    async with sem:
        for attempt in range(3):
            try:
                await edge_tts.Communicate(text, voice, pitch=pitch, rate=rate).save(str(path))
                return True
            except Exception as e:                                   # network hiccup: try again
                path.unlink(missing_ok=True)
                if attempt == 2:
                    print(f'  ✗ {path.name}: {type(e).__name__}: {text[:60]}')
                await asyncio.sleep(1.5)
    return False


async def main():
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    sem = asyncio.Semaphore(4)
    VOICE_DIR.mkdir(parents=True, exist_ok=True)

    sentences = friend_sentences()
    if '--dry' in sys.argv:                                          # show what would be recorded, record nothing
        for t in sentences.values():
            print('  ·', t)
        texts = ryma_texts()
        for line, keys in RICHA_LINES.items():
            print(f'  🧚 {line}:', ' | '.join('. '.join(texts[k][i] for k in keys) if all(k in texts for k in keys) else '???' for i in range(3)))
        print(len(sentences), 'sentences')
        return
    clips = {k: f'v_{hashlib.sha1(k.encode()).hexdigest()[:10]}.mp3' for k in sentences}
    voice, pitch, rate = FULLA_VOICE
    new = await asyncio.gather(*[record(t, voice, pitch, rate, VOICE_DIR / clips[k], sem) for k, t in sentences.items()])
    clips = {k: f for k, f in clips.items() if (VOICE_DIR / f).exists()}
    for old in VOICE_DIR.glob('v_*.mp3'):
        if old.name not in clips.values():
            old.unlink()
    (VOICE_DIR / 'manifest.json').write_text(json.dumps({'voice': voice, 'clips': clips}, ensure_ascii=False, indent=0), encoding='utf-8')
    print(f'Emna & Fatma: {len(clips)} sentences ({sum(new)} new) → {VOICE_DIR.relative_to(ROOT)}')

    texts, jobs = ryma_texts(), []
    for line, keys in RICHA_LINES.items():
        for li, lang in enumerate(LANGS):
            missing = [k for k in keys if k not in texts]
            if missing:
                print(f'  ✗ Richa {line}: unknown text {missing}')
                continue
            t = clean('. '.join(texts[k][li].rstrip('.') for k in keys) if len(keys) > 1 else texts[keys[0]][li])
            jobs.append(record(t, *RICHA_VOICE[lang], RYMA_AUDIO / f'richa_{line}_{lang}.mp3', sem))
    new = await asyncio.gather(*jobs)
    print(f'Richa: {len(jobs)} lines ({sum(new)} new) → {RYMA_AUDIO.relative_to(ROOT)}')


if __name__ == '__main__':
    asyncio.run(main())
