"""Richa's reading room — a tiny local server the doctor panel talks to (Python standard library + the trained models).

POST /read   {"image": <base64 PNG/JPEG of a mammogram>, "point": [x, y] (optional, 0–1, the doctor's tap)}
  → the finder's heat map locates the mass (or the doctor's point is used), the square around it goes to Richa's
    eyes (3 networks averaged), Grad-CAM shows where she looked. Returns the two pictures (base64 PNG), the place,
    and P(shape) / P(margin). The DECISION is made in the app by Pinky Promise (Dart), with the age and any word the
    doctor corrects — the same network as everywhere else.
GET  /samples → a few mammograms of the CBIS-DDSM TEST set (never trained on), to try it without a file.
GET  /health  → {"ok": true, "config": …}

Usage (from ml/ryma):  python richa_server.py [config]     (default: the best configuration, see BEST)
Listens on 127.0.0.1:8766 (env RICHA_HOST / PORT change it: the cloud copy uses 0.0.0.0:7860). For research and teaching: Richa pre-reads for a doctor, she never diagnoses.
"""
import base64
import json
import os
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import cv2
import numpy as np

import richa_finder as rf
import richa_pipeline as rp
from richa_eyes import DEV, SEEDS, load

HOST = os.environ.get('RICHA_HOST', '127.0.0.1')
PORT = int(os.environ.get('PORT', 8766))
BEST = sys.argv[1] if len(sys.argv) > 1 else 'v2_b3'               # chosen on validation (notebook, section 10)
EYES = [load('concepts', s, BEST) for s in SEEDS]
FINDER = rf.load()
DEMO = Path(__file__).resolve().parent / 'richa_demo'          # 6 CBIS-DDSM test mammograms (never trained on), shipped in the repo
LOCK = threading.Lock()                                          # one reading at a time on the GPU


def _png(img):
    return base64.b64encode(cv2.imencode('.png', img)[1].tobytes()).decode()


def _jpg(img):
    return base64.b64encode(cv2.imencode('.jpg', img, [cv2.IMWRITE_JPEG_QUALITY, 92])[1].tobytes()).decode()


def _magma(cam, base):
    """Grey picture + a warm heat map on top (the same look as the notebook)."""
    col = cv2.applyColorMap((cam * 255).astype(np.uint8), cv2.COLORMAP_MAGMA)
    grey = cv2.cvtColor(base, cv2.COLOR_GRAY2BGR)
    a = (0.55 * cam)[..., None]
    return (grey * (1 - a) + col * a).astype(np.uint8)


def read(img, point=None):
    """img: full mammogram, 8-bit grey. point: (x, y) in 0–1 from the doctor, or None → the finder decides."""
    cx, cy, side, p, s, found = rp.locate(FINDER, img)
    if point is not None:                                           # the doctor knows better: her place, default size
        cx, cy, side, found = point[0] * img.shape[1], point[1] * img.shape[0], 0.0, None
    crop, side = rp.square(img, cx, cy, side)
    ps, pm, cam = rp.words(EYES, crop)
    # the pictures for the doctor: the mammogram with the finder's heat + a circle, and the square with Grad-CAM
    view_h = 900
    k = view_h / img.shape[0]
    view = cv2.resize(img, (round(img.shape[1] * k), view_h), interpolation=cv2.INTER_AREA)
    over = _magma(np.clip(cv2.resize(p, (view.shape[1], view_h)), 0, 1) * 0.9, view) if point is None else cv2.cvtColor(view, cv2.COLOR_GRAY2BGR)
    cv2.circle(over, (int(cx * k), int(cy * k)), int(side * k / 2), (180, 110, 255), 3, cv2.LINE_AA)
    return {
        'mammogram': _jpg(over), 'crop': _png(_magma(cam, crop)), 'aspect': img.shape[1] / img.shape[0],
        'center': [cx / img.shape[1], cy / img.shape[0]], 'size': side / img.shape[0],
        'finder': found, 'by': 'doctor' if point is not None else 'finder',
        'p_shape': ps.round(4).tolist(), 'p_margin': pm.round(4).tolist(), 'config': BEST,
    }

def _decode(b64):
    img = cv2.imdecode(np.frombuffer(base64.b64decode(b64.split(',')[-1]), np.uint8), cv2.IMREAD_GRAYSCALE)
    if img is None:
        raise ValueError('not an image')
    return img


class Handler(BaseHTTPRequestHandler):
    def _send(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Access-Control-Allow-Origin', '*')            # the app is served from another local port
        self.send_header('Access-Control-Allow-Headers', 'Content-Type')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        """The browser's CORS pre-check before a JSON POST: allow it, no body."""
        self.send_response(204)
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Access-Control-Allow-Headers', 'Content-Type')
        self.send_header('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
        self.end_headers()

    def do_GET(self):
        if self.path in ('/', '/health'):
            return self._send(200, {'ok': True, 'config': BEST})
        if self.path == '/samples':
            return self._send(200, {'samples': [{'id': p.stem, 'image': base64.b64encode(p.read_bytes()).decode()} for p in sorted(DEMO.glob('*.jpg'))]})
        self._send(404, {'error': 'unknown path'})

    def do_POST(self):
        if self.path != '/read':
            return self._send(404, {'error': 'unknown path'})
        try:
            q = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
            with LOCK:
                out = read(_decode(q['image']), q.get('point'))
            self._send(200, out)
        except Exception as e:                                          # a bad file must never crash the room
            self._send(400, {'error': str(e)})

    def log_message(self, *args):
        pass


if __name__ == '__main__':
    print(f"🧚 Richa's reading room · http://{HOST}:{PORT} · eyes {BEST} · {DEV}", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
