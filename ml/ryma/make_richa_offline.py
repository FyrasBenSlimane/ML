"""Richa's offline readings: asks a running reading room (python richa_server.py) to read the 6 demo mammograms and
saves her real answers into the app (assets/ryma/richa_offline.json). If no server answers on the day, the doctor's
reading room still shows these true readings (marked "offline"); the doctor can still correct words and decide.

Usage (from ml/ryma, with the server running):  python make_richa_offline.py [server address]
"""
import json
import sys
import urllib.request
from pathlib import Path

BASE = sys.argv[1] if len(sys.argv) > 1 else 'http://127.0.0.1:8766'
OUT = Path(__file__).resolve().parents[2] / 'assets' / 'ryma' / 'richa_offline.json'


def call(path, body=None):
    req = urllib.request.Request(BASE + path, data=None if body is None else json.dumps(body).encode(),
                                 headers={'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=180) as r:
        return json.loads(r.read())


def main():
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')  # emojis in any Windows console
    samples = call('/samples')['samples']
    out = []
    for s in samples:
        r = call('/read', {'image': s['image']})
        print(f"{s['id']}: shape {r['p_shape']} · margin {r['p_margin']}")
        out.append({'id': s['id'], 'image': s['image'], 'reading': r})
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps({'config': out[0]['reading']['config'], 'samples': out}), encoding='utf-8')
    print(f'→ {OUT} ({OUT.stat().st_size / 1e6:.1f} MB)')


if __name__ == '__main__':
    main()
