"""Composite each world's layers into a small preview used on the season cards.
Run after make_art.py:  python3 tools/make_thumbs.py"""
import json
import os
from PIL import Image

BASE = os.path.join(os.path.dirname(__file__), '..', 'godot', 'art', 'worlds')
TW, TH = 480, 270
S = TW / 960.0

for wi in range(8):
    meta = json.load(open(os.path.join(BASE, f'w{wi}.json')))
    out = Image.new('RGBA', (TW, TH), (0, 0, 0, 255))
    for k in ['sky', 'far', 'mid', 'floor']:
        L = meta['layers'][k]
        im = Image.open(os.path.join(BASE, f'w{wi}_{k}.png')).convert('RGBA')
        im = im.resize((int(L['w'] * S), int(L['h'] * S)), Image.LANCZOS)
        out.alpha_composite(im, (int(L['x'] * S), int(L['y'] * S)))
    out.convert('RGB').save(os.path.join(BASE, f'w{wi}_thumb.jpg'), quality=88)
print('thumbs ok')
