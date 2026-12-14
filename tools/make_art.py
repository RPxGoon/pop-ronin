#!/usr/bin/env python3
"""Renders Pop Ronin's HD background layers and orb textures.

Run from the repo root:  python3 tools/make_art.py
Needs: pip install cairocffi numpy pillow

Writes PNGs into godot/art/ . Every world has four layers (sky, far, mid,
floor) plus a small JSON file with the spots the game animates on top
(neon signs, lanterns, crystal glows and so on).

World units match the game: the arena is 960 x 540, the floor line is y=492.
Layers are drawn wider than the screen so they can slide for parallax and
for the wide levels that scroll sideways (up to 1920 units wide).
"""
import json, math, os, random
import numpy as np
import cairocffi as cairo
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'art')
W, H, FLOOR = 960, 540, 492
WIDE = 1920  # widest level

# Layer setup: name -> (parallax factor for wide scroll, pixel scale, y top, y bottom, blur px)
LAYERS = {
    'sky':   (0.05, 1.6, -60, 600, 0.0),
    'far':   (0.25, 2.0, -60, 600, 1.6),
    'mid':   (0.50, 2.5, -60, 600, 0.0),
    'floor': (1.00, 2.5, 430, 600, 0.0),
}
XL = -200


def layer_xr(f):
    return 1240 + (WIDE - W) * f


# ---------------------------------------------------------------- helpers
def mulberry(a):
    s = [a & 0xffffffff]

    def imul(x, y):
        return (x * y) & 0xffffffff

    def r():
        s[0] = (s[0] + 0x6D2B79F5) & 0xffffffff
        t = s[0]
        t = imul(t ^ (t >> 15), 1 | t)
        t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xffffffff) ^ t
        return ((t ^ (t >> 14)) & 0xffffffff) / 4294967296
    return r


def hexc(h, a=1.0):
    h = h.lstrip('#')
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)


class Layer:
    def __init__(self, name):
        f, k, yt, yb, blur = LAYERS[name]
        self.name, self.f, self.k, self.yt, self.yb, self.blur = name, f, k, yt, yb, blur
        self.xl, self.xr = XL, layer_xr(f)
        self.pw = int(math.ceil((self.xr - self.xl) * k))
        self.ph = int(math.ceil((yb - yt) * k))
        self.s = cairo.ImageSurface(cairo.FORMAT_ARGB32, self.pw, self.ph)
        c = self.c = cairo.Context(self.s)
        c.scale(k, k)
        c.translate(-self.xl, -yt)
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        c.set_line_join(cairo.LINE_JOIN_ROUND)

    # canvas-like API --------------------------------------------------
    def fill(self, col):
        self.c.set_source_rgba(*col) if isinstance(col, tuple) else self.c.set_source(col)
        self.c.fill()

    def stroke(self, col, w):
        self.c.set_line_width(w)
        self.c.set_source_rgba(*col) if isinstance(col, tuple) else self.c.set_source(col)
        self.c.stroke()

    def rect(self, x, y, w, h, col):
        self.c.rectangle(x, y, w, h)
        self.fill(col)

    def circ(self, x, y, r, col):
        self.c.new_path()
        self.c.arc(x, y, r, 0, 2 * math.pi)
        self.fill(col)

    def ell(self, x, y, a, b, col):
        c = self.c
        c.save(); c.translate(x, y); c.scale(max(a, .01), max(b, .01))
        c.new_path(); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore()
        self.fill(col)

    def rr(self, x, y, w, h, r):
        c = self.c
        r = min(r, w / 2, h / 2)
        c.new_path()
        c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
        c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
        c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
        c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
        c.close_path()

    def poly(self, pts, col):
        c = self.c
        c.new_path(); c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.close_path()
        self.fill(col)

    def lg(self, y0, y1, stops, x0=None, x1=None):
        if x0 is not None:
            g = cairo.LinearGradient(x0, y0, x1, y1)
        else:
            g = cairo.LinearGradient(0, y0, 0, y1)
        for i, s in enumerate(stops):
            col = hexc(s) if isinstance(s, str) else s
            g.add_color_stop_rgba(i / (len(stops) - 1), *col)
        return g

    def glow(self, x, y, r, col, a=1.0):
        g = cairo.RadialGradient(x, y, 0, x, y, r)
        cc = hexc(col)
        g.add_color_stop_rgba(0, cc[0], cc[1], cc[2], a)
        g.add_color_stop_rgba(.35, cc[0], cc[1], cc[2], .45 * a)
        g.add_color_stop_rgba(1, cc[0], cc[1], cc[2], 0)
        self.c.new_path()
        self.c.arc(x, y, r, 0, 2 * math.pi)
        self.c.set_source(g)
        self.c.fill()

    def full(self, col):
        self.rect(self.xl, self.yt, self.xr - self.xl, self.yb - self.yt, col)

    def ridge(self, r, y, amp, seg, col):
        c = self.c
        c.new_path(); x = self.xl
        c.move_to(x, self.yb); c.line_to(x, y - r() * amp)
        while x < self.xr:
            x += seg * (.5 + r())
            c.line_to(x, y - r() * amp)
        c.line_to(self.xr, self.yb); c.close_path()
        self.fill(col)

    def smooth_ridge(self, r, y, amp, seg, col, top_col=None):
        """Soft rolling hills with a lighter rim on top."""
        c = self.c
        pts = []
        x = self.xl - seg
        while x < self.xr + seg:
            pts.append((x, y - r() * amp))
            x += seg * (.6 + r() * .8)
        c.new_path(); c.move_to(self.xl - seg, self.yb)
        c.line_to(*pts[0])
        for i in range(1, len(pts)):
            mx = (pts[i - 1][0] + pts[i][0]) / 2
            my = (pts[i - 1][1] + pts[i][1]) / 2
            c.curve_to(pts[i - 1][0], pts[i - 1][1], pts[i - 1][0], pts[i - 1][1], mx, my)
        c.line_to(pts[-1][0], pts[-1][1]); c.line_to(self.xr + seg, self.yb); c.close_path()
        self.fill(col)
        return pts

    # output -----------------------------------------------------------
    def save(self, path, grain=0.0, opaque=False):
        self.s.flush()
        buf = np.frombuffer(self.s.get_data(), dtype=np.uint8).reshape(self.ph, self.s.get_stride() // 4, 4)[:, :self.pw]
        b, g, r_, a = [buf[..., i].astype(np.float32) for i in range(4)]
        af = np.maximum(a, 1) / 255.0
        rgb = np.stack([r_ / af, g / af, b / af], -1)
        rgb = np.where(a[..., None] > 0, rgb, 0)
        if grain > 0:
            rng = np.random.default_rng(7)
            rgb += rng.normal(0, grain, rgb.shape[:2])[..., None]
        rgb = np.clip(rgb, 0, 255)
        img = np.dstack([rgb, a]).astype(np.uint8)
        im = Image.fromarray(img, 'RGBA')
        if opaque:
            im = im.convert('RGB')
        if self.blur > 0:
            im = im.filter(ImageFilter.GaussianBlur(self.blur))
        im.save(path, optimize=True)
        return im.size


# shared bits -----------------------------------------------------------
def floor_base(L, w, r):
    c = L.c
    L.rect(L.xl, FLOOR, L.xr - L.xl, L.yb - FLOOR, L.lg(FLOOR, H + 20, w['floor']))
    L.rect(L.xl, FLOOR, L.xr - L.xl, 3, hexc(w['trim'], .95))
    L.rect(L.xl, FLOOR + 3, L.xr - L.xl, 9, L.lg(FLOOR + 3, FLOOR + 12, [hexc(w['trim'], .30), hexc(w['trim'], 0)]))
    x = L.xl
    while x < L.xr:
        # tiles with a lit top edge and a soft bevel
        c.new_path(); c.move_to(x + r() * 6, FLOOR + 12); c.line_to(x, L.yb)
        L.stroke((0, 0, 0, .35), 2)
        L.rect(x + 4, FLOOR + 14, 56, 2, (1, 1, 1, .07))
        L.rect(x + 4, FLOOR + 16, 56, 18, L.lg(FLOOR + 16, FLOOR + 34, [(1, 1, 1, .035), (1, 1, 1, 0)]))
        x += 64
    # scuffs and specks for texture
    for _ in range(int((L.xr - L.xl) / 6)):
        L.circ(L.xl + r() * (L.xr - L.xl), FLOOR + 14 + r() * 44, .5 + r() * 1.3, (1, 1, 1, r() * .06))
        L.circ(L.xl + r() * (L.xr - L.xl), FLOOR + 14 + r() * 44, .5 + r() * 1.6, (0, 0, 0, r() * .12))


def crystal(L, x, y, h, a, c1, c2):
    c = L.c
    c.save(); c.translate(x, y); c.rotate(a)
    w = h * .22
    g = cairo.LinearGradient(-w, 0, w, 0)
    for st, col in ((0, c1), (.48, '#ffffff'), (.55, c1), (1, c2)):
        g.add_color_stop_rgba(st, *hexc(col, .93))
    L.poly([(-w, 0), (-w, -h * .75), (0, -h), (w, -h * .75), (w, 0)], g)
    c.new_path(); c.move_to(0, 0); c.line_to(0, -h)
    L.stroke((1, 1, 1, .35), 1)
    c.new_path(); c.move_to(-w, -h * .75); c.line_to(0, -h); c.line_to(w, -h * .75)
    L.stroke((1, 1, 1, .5), .8)
    c.restore()


def stars(L, r, n, ymax, col=(1, 1, 1)):
    for _ in range(n):
        x = L.xl + r() * (L.xr - L.xl); y = L.yt + r() * (ymax - L.yt)
        z = r() * 1.4 + .35; a = r() * .85
        if r() < .08:
            L.glow(x, y, z * 6, '#ffffff', a * .5)
        L.circ(x, y, z, (*col, a))


def stars_meta(r, n, xr, ymax):
    return [[round(XL + r() * (xr - XL), 1), round(-60 + r() * (ymax + 60), 1), round(r() * 6.28, 2)] for _ in range(n)]


# ---------------------------------------------------------------- worlds
WORLDS = [
    dict(name='Neon Skyline', floor=['#24123f', '#0a0418'], trim='#ff3fa4'),
    dict(name='Crystal Hollow', floor=['#123a40', '#05161a'], trim='#45f0ff'),
    dict(name='Sunfall Temple', floor=['#8a4a2e', '#3a1a14'], trim='#ffc44d'),
    dict(name='Abyss Lab', floor=['#164a60', '#06192a'], trim='#3dffc8'),
    dict(name='Ember Forge', floor=['#341410', '#120404'], trim='#ff6a1f'),
    dict(name='Storm Throne', floor=['#261a46', '#0b0718'], trim='#b77dff'),
    dict(name='Sakura Shrine', floor=['#5a2a3a', '#1e0c16'], trim='#ff9ec7'),
    dict(name='Frost Peak', floor=['#9fd6ee', '#3a6a8c'], trim='#cdf6ff'),
]


def build_neon(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#070119', '#1d0846', '#4e0f6e', '#c0257a', '#ff5a8e']))
    stars(s, r, 420, 320)
    s.glow(740, 112, 190, '#ff6ac8', .55)
    s.circ(740, 112, 50, s.lg(62, 162, ['#fff2fa', '#ffd0ea']))
    for x, y, q in [[722, 98, 9], [758, 124, 12], [748, 90, 5], [730, 130, 6], [765, 100, 4]]:
        s.circ(x, y, q, hexc('#d678be', .35))
    # synthwave sun stripes on the horizon
    for i in range(9):
        y = 300 + i * 24 + i * i * 1.2
        s.c.new_path(); s.c.move_to(s.xl, y); s.c.line_to(s.xr, y)
        s.stroke(hexc('#ff8cd2', .22 - i * .015), 2)
    # far skyline
    x = f.xl
    while x < f.xr:
        bw = 26 + r() * 60; bh = 110 + r() * 230; top = FLOOR - bh - 30
        f.rect(x, top, bw, bh + 140, f.lg(top, FLOOR, ['#2c1258', '#1a0a3a']))
        f.rect(x, top, 2, bh + 140, hexc('#ff3fa4', .16))
        if r() < .3:
            f.rect(x + bw / 2 - 1, top - 26, 2, 26, hexc('#2c1258'))
        wy = top + 10
        while wy < FLOOR:
            wx = x + 5
            while wx < x + bw - 5:
                if r() < .28:
                    f.rect(wx, wy, 3, 4, hexc('#ffc878', .78) if r() < .55 else hexc('#78dcff', .68))
                wx += 8
            wy += 10
        x += bw + 2 + r() * 8
    f.rect(f.xl, FLOOR - 160, f.xr - f.xl, 160, f.lg(FLOOR - 160, FLOOR, [hexc('#ff3fa4', 0), hexc('#ff3fa4', .25)]))
    # mid buildings with neon signs, tanks, antennas, fire escapes
    x = mi.xl; m['signs'] = []; m['beacons'] = []
    while x < mi.xr:
        bw = 50 + r() * 80; bh = 70 + r() * 170; top = FLOOR - bh
        mi.rect(x, top, bw, bh + 140, mi.lg(top, FLOOR, ['#1a0936', '#100522']))
        mi.rect(x, top, bw, 5, hexc('#24104a'))
        mi.rect(x, top + 5, 3, bh, (1, 1, 1, .04))
        # dim windows
        for wy in range(int(top) + 60, FLOOR - 10, 18):
            for wx in range(int(x) + 8, int(x + bw) - 10, 14):
                if r() < .18:
                    mi.rect(wx, wy, 6, 8, hexc('#ffb86b', .25) if r() < .5 else hexc('#7fd8ff', .2))
        if r() < .45 and bh > 120:  # fire escape
            ex = x + bw * .2
            for ly in range(int(top) + 60, FLOOR - 20, 34):
                mi.rect(ex, ly, bw * .5, 2, hexc('#2c1556'))
                mi.c.new_path(); mi.c.move_to(ex + 4, ly); mi.c.line_to(ex + bw * .4, ly + 34)
                mi.stroke(hexc('#2c1556'), 1.5)
        if r() < .65:
            col = random.choice(['#ff3fa4', '#45f0ff', '#ffd23f', '#8dff5a'])
            sw = bw - 16; sh = 16 + r() * 16; sy = top + 14 + r() * 40
            m['signs'].append([round(x + 8, 1), round(sy, 1), round(sw, 1), round(sh, 1), col, round(r() * 9, 2)])
            mi.rr(x + 8, sy, sw, sh, 3); mi.fill(hexc('#0b0318', .9))
            mi.rr(x + 8, sy, sw, sh, 3); mi.stroke(hexc(col, .5), 2)
            for i in range(3):
                mi.rect(x + 13 + i * (sw - 10) / 3, sy + 5, (sw - 10) / 3 - 5, sh - 10, hexc(col, .38))
        if r() < .4:  # water tank
            tx = x + bw * (.25 + r() * .4)
            mi.rect(tx - 2, top - 18, 2, 18, hexc('#22104a')); mi.rect(tx + 18, top - 18, 2, 18, hexc('#22104a'))
            mi.rr(tx - 4, top - 40, 26, 24, 4); mi.fill(hexc('#26114e'))
            mi.poly([(tx - 6, top - 40), (tx + 9, top - 52), (tx + 24, top - 40)], hexc('#2c1556'))
        elif r() < .55:
            mi.c.new_path(); mi.c.move_to(x + bw / 2, top); mi.c.line_to(x + bw / 2, top - 34)
            mi.stroke(hexc('#2a1250'), 2)
            m['beacons'].append([round(x + bw / 2, 1), round(top - 34, 1), round(r() * 6, 2)])
        x += bw + r() * 26
    mi.rect(mi.xl, FLOOR - 150, mi.xr - mi.xl, 150, mi.lg(FLOOR - 150, FLOOR, [hexc('#ff3fa4', 0), hexc('#ff3fa4', .22)]))
    floor_base(fl, WORLDS[0], r)
    for i in range(int((fl.xr - fl.xl) / 190)):
        px = fl.xl + r() * (fl.xr - fl.xl); pw = 60 + r() * 90
        fl.ell(px, FLOOR + 26 + r() * 12, pw, 6, hexc('#ff5aaa', .16))
        fl.rect(px - pw * .4, FLOOR + 24, pw * .25, 2, hexc('#78dcff', .18))


def build_crystal(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#01090c', '#042a30', '#063840', '#041820']))
    s.glow(240, 260, 300, '#2be0d0', .35); s.glow(720, 200, 280, '#9a5cff', .35); s.glow(1300, 240, 280, '#2be0d0', .25)
    f.ridge(r, FLOOR - 90, 120, 46, hexc('#05252b'))
    m['tips'] = []
    x = f.xl
    while x < f.xr:
        h = 40 + r() * 120
        f.poly([(x - 14, -60), (x + r() * 6, h), (x + 16, -60)], hexc('#03191e'))
        if r() < .4:
            m['tips'].append([round(x + 3, 1), round(h, 1)])
        x += 26 + r() * 30
    f.rect(f.xl, -60, f.xr - f.xl, 70, hexc('#031417'))
    m['cr'] = []

    def cl(x, y, n, sc):
        for i in range(n):
            col = [['#45f0ff', '#0a6c88'], ['#b98cff', '#4b2a9a'], ['#6bffd0', '#0f7a63']][int(r() * 3)]
            h = (40 + r() * 90) * sc; a = (r() - .5) * .9
            crystal(mi, x + (r() - .5) * 60 * sc, y, h, a, col[0], col[1])
            m['cr'].append([round(x, 1), round(y - h * .6, 1), round(h * .9, 1), col[0], round(r() * 6, 2)])
    for base in (0, 960):
        cl(60 + base, FLOOR + 4, 6, 1.3); cl(900 + base, FLOOR + 4, 6, 1.3)
        cl(300 + base, FLOOR + 2, 3, .8); cl(650 + base, FLOOR + 2, 4, .9); cl(480 + base, FLOOR - 130, 3, .6)
    mi.ridge(r, FLOOR + 6, 26, 40, hexc('#04161a'))
    floor_base(fl, WORLDS[1], r)
    for i in range(int((fl.xr - fl.xl) / 68)):
        crystal(fl, fl.xl + r() * (fl.xr - fl.xl), FLOOR + 3, 8 + r() * 14, (r() - .5) * 1.2, '#45f0ff', '#0a6c88')


def build_sunfall(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, FLOOR, ['#241052', '#6a2a78', '#d8506a', '#ff9a5a', '#ffd27a']))
    s.glow(480, 320, 300, '#ffd27a', .7)
    s.circ(480, 320, 92, s.lg(228, 412, ['#fff6c2', '#ffb347']))
    for i in range(5):
        s.rect(370, 330 + i * 14, 220, 3 + i * 1.5, hexc('#d8506a', .55))
    f.ridge(r, 330, 110, 60, hexc('#8a3a6a')); f.ridge(r, 380, 80, 50, hexc('#5e2350'))
    c = mi
    for base in (480, 1440):
        for i in range(7):
            w = 380 - i * 46; h = 24
            c.rect(base - w / 2, FLOOR - 30 - (i + 1) * h, w, h + 2, c.lg(FLOOR - 30 - (i + 1) * h, FLOOR - 30 - i * h, ['#4a1a3c', '#341228']))
            c.rect(base - w / 2, FLOOR - 30 - (i + 1) * h, w, 2, hexc('#ffc44d', .18))
        top = FLOOR - 30 - 7 * 24
        c.rect(base - 30, top - 40, 60, 42, hexc('#3a1430'))
        c.poly([(base - 40, top - 40), (base, top - 70), (base + 40, top - 40)], hexc('#3a1430'))
        c.rr(base - 12, top - 30, 24, 30, 10); c.fill(hexc('#ffc44d'))
        c.glow(base, top - 16, 60, '#ffc44d', .8)
    m['shrines'] = [[480, FLOOR - 30 - 7 * 24 - 16], [1440, FLOOR - 30 - 7 * 24 - 16]]
    c.rect(c.xl, FLOOR - 30, c.xr - c.xl, 40, hexc('#2a0d22'))

    def leaf(x, y, a, ln):
        cc = c.c
        cc.save(); cc.translate(x, y); cc.rotate(a)
        cc.new_path(); cc.move_to(0, 0)
        cc.curve_to(ln * .3, -ln * .3, ln * .7, -ln * .3, ln, 0)
        cc.curve_to(ln * .7, ln * .1, ln * .3, ln * .1, 0, 0)
        cc.restore(); c.fill(hexc('#1c0818'))
    for px, d in [[60, 1], [900, -1], [1150, 1], [1700, -1]]:
        cc = c.c
        cc.new_path(); cc.move_to(px - 8, FLOOR)
        cc.curve_to(px + d * 14, FLOOR - 100, px + d * 22, FLOOR - 200, px + d * 10, FLOOR - 260)
        cc.line_to(px + d * 18, FLOOR - 258)
        cc.curve_to(px + d * 30, FLOOR - 200, px + d * 22, FLOOR - 100, px + 8, FLOOR)
        cc.close_path(); c.fill(hexc('#1c0818'))
        for i in range(9):
            leaf(px + d * 12, FLOOR - 258, -1.7 + i * .4 + (r() - .5) * .2, 90 + r() * 40)
    x = c.xl
    while x < c.xr:
        for k in range(2):
            c.circ(x + r() * 20, FLOOR - 10 - r() * 30 + k * 14, 18 + r() * 16, hexc('#2a0d22' if k else '#1c0818'))
        x += 30
    floor_base(fl, WORLDS[2], r)
    x = 0
    while x < fl.xr:
        fl.c.rectangle(x + 14, FLOOR + 18, 36, 18); fl.stroke(hexc('#ffc44d', .25), 2)
        x += 64


def build_abyss(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#00507a', '#003458', '#001f3a', '#000a18']))
    for i in range(14):
        s.glow(s.xl + r() * (s.xr - s.xl), r() * 160, 120 + r() * 120, '#58c8ff', .12)
    f.ridge(r, FLOOR - 60, 140, 70, hexc('#002a46'))
    for base in (480, 1300):
        cc = f.c
        cc.new_path(); cc.arc(base, FLOOR - 40, 170, math.pi, 0); cc.arc_negative(base, FLOOR - 40, 120, 0, math.pi); cc.close_path()
        f.fill(hexc('#00213a'))
    for i in range(14):
        x = f.xl + r() * (f.xr - f.xl); h = 40 + r() * 70
        for k in range(5):
            f.c.new_path(); f.c.move_to(x, FLOOR - 40)
            f.c.curve_to(x + (k - 2) * 9, FLOOR - 40 - h * .4, x + (k - 2) * 14, FLOOR - 40 - h * .6, x + (k - 2) * 22, FLOOR - 40 - h)
            f.stroke(hexc('#003050'), 3)
    c = mi
    c.rect(c.xl, 20, c.xr - c.xl, 16, hexc('#0b2c40')); c.rect(c.xl, 46, c.xr - c.xl, 8, hexc('#0b2c40'))
    x = c.xl + 10
    while x < c.xr:
        c.rect(x, 16, 10, 24, hexc('#16465e')); c.circ(x + 5, 28, 2, hexc('#3dffc8', .4)); x += 48
    m['ports'] = []
    for x, y in [[70, 230], [890, 230], [1300, 230], [1720, 230]]:
        c.circ(x, y, 74, hexc('#0b2c40')); c.circ(x, y, 62, hexc('#16465e'))
        c.circ(x, y, 52, c.lg(y - 52, y + 52, ['#03304e', '#011422']))
        c.glow(x, y, 52, '#3dffc8', .25)
        c.ell(x - 16, y - 18, 16, 8, (1, 1, 1, .18))
        for a in np.arange(0, 6.28, .785):
            c.circ(x + math.cos(a) * 68, y + math.sin(a) * 68, 4, hexc('#2a6a86'))
        m['ports'].append([x, y])
    for x, h in [[130, 90], [804, 120], [1180, 100], [1560, 130]]:
        c.rect(x, FLOOR - h, 26, h, hexc('#0b2c40')); c.rect(x + 6, FLOOR - h + 10, 14, 4, hexc('#3dffc8'))
    fl.rect(fl.xl, FLOOR, fl.xr - fl.xl, fl.yb - FLOOR, fl.lg(FLOOR, H + 20, ['#8a7a52', '#3d3424']))
    fl.rect(fl.xl, FLOOR, fl.xr - fl.xl, 12, hexc('#1a3e52')); fl.rect(fl.xl, FLOOR, fl.xr - fl.xl, 2, hexc('#3dffc8', .8))
    x = fl.xl
    while x < fl.xr:
        fl.rect(x, FLOOR + 3, 6, 9, (0, 0, 0, .25)); x += 12
    for i in range(int((fl.xr - fl.xl) / 12)):
        fl.circ(fl.xl + r() * (fl.xr - fl.xl), FLOOR + 18 + r() * 40, 1 + r() * 2, (1, .94, .78, r() * .2))
    for i in range(int((fl.xr - fl.xl) / 120)):  # shells
        x = fl.xl + r() * (fl.xr - fl.xl); y = FLOOR + 24 + r() * 20
        fl.c.save(); fl.c.translate(x, y); fl.c.rotate(r() - .5)
        fl.c.new_path(); fl.c.arc(0, 0, 5, math.pi, 0); fl.c.close_path(); fl.fill(hexc('#f0d0b0', .5))
        fl.c.restore()


def build_ember(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#0a0202', '#260603', '#521005', '#a8300c']))
    for i in range(10):
        s.glow(s.xl + r() * (s.xr - s.xl), 60 + r() * 200, 160, '#3a0a04', .6)
    m['peaks'] = []

    def vol(x, w, h):
        f.poly([(x - w, FLOOR + 40), (x - 24, FLOOR - h), (x + 24, FLOOR - h), (x + w, FLOOR + 40)], f.lg(FLOOR - h, FLOOR, ['#2a0b07', '#140403']))
        f.glow(x, FLOOR - h, 120, '#ff6a1f', .7)
        for i in range(3):
            xx = x - 14 + i * 14; yy = FLOOR - h
            f.c.new_path(); f.c.move_to(xx, yy)
            while yy < FLOOR:
                yy += 20; xx += (r() - .5) * 24 + (i - 1) * 6; f.c.line_to(xx, yy)
            f.stroke(hexc('#ff781e', .75), 4)
        m['peaks'].append([x, FLOOR - h])
    vol(260, 260, 300); vol(760, 220, 230); vol(1250, 240, 280)
    f.ridge(r, FLOOR - 30, 40, 40, hexc('#140403'))
    c = mi
    xs = [-150, -106, -62, -18] + [W - 150 + i * 44 for i in range(4)] + [1220 + i * 44 for i in range(3)] + [1560 + i * 44 for i in range(3)]
    for i, x in enumerate(xs):
        h = 90 + r() * 170
        c.rect(x, FLOOR - h, 40, h + 30, c.lg(FLOOR - h, FLOOR, ['#2a0b08', '#150504'] if i % 2 else ['#341010', '#1a0606']))
        c.poly([(x, FLOOR - h), (x + 20, FLOOR - h - 10), (x + 40, FLOOR - h)], hexc('#3b120c'))
        c.c.new_path(); c.c.move_to(x + 10, FLOOR - h + 20); c.c.line_to(x + 18, FLOOR - h + 60); c.c.line_to(x + 12, FLOOR - h + 90)
        c.stroke(hexc('#ff6a1f', .4), 2)
    # anvils
    for x in (430, 1400):
        c.poly([(x - 40, FLOOR - 40), (x + 50, FLOOR - 40), (x + 40, FLOOR - 28), (x + 14, FLOOR - 24), (x + 18, FLOOR), (x - 18, FLOOR), (x - 14, FLOOR - 24), (x - 30, FLOOR - 28)], hexc('#1e0806'))
        c.rect(x - 40, FLOOR - 40, 90, 2, hexc('#ff6a1f', .4))
    floor_base(fl, WORLDS[4], r)
    for i in range(int((fl.xr - fl.xl) / 90)):
        x = fl.xl + r() * (fl.xr - fl.xl); y = FLOOR + 8
        fl.c.new_path(); fl.c.move_to(x, y)
        for k in range(4):
            x += (r() - .5) * 30; y += 8; fl.c.line_to(x, y)
        fl.stroke(hexc('#ff6a1f', .8), 2)


def build_storm(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#040209', '#130a2a', '#2a1652', '#3c1f62']))
    stars(s, r, 220, 260, (.86, .78, 1))

    def isl(x, y, w):
        c = f.c
        c.new_path(); c.move_to(x - w, y); c.line_to(x + w, y)
        xx = x + w
        while xx > x - w:
            xx -= 12 + r() * 16
            c.line_to(xx, y + 10 + r() * (w * .6) * (1 - abs(xx - x) / w))
        c.close_path(); f.fill(hexc('#160c2c'))
        for i in range(3):
            cx2 = x - w * .6 + r() * w * 1.2; h = 14 + r() * 30
            f.rect(cx2, y - h, 8, h, hexc('#160c2c'))
            f.circ(cx2 + 4, y - h + 6, 2, hexc('#b77dff', .6))
    isl(160, 250, 90); isl(820, 200, 80); isl(520, 140, 60); isl(1150, 230, 70); isl(1380, 160, 50)
    f.poly([(430, FLOOR), (455, 140), (480, 80), (505, 140), (530, FLOOR)], f.lg(80, FLOOR, ['#2a1a50', '#140b2a']))
    f.glow(480, 150, 50, '#b77dff', .9)
    c = mi
    for x, h in [[40, 190], [110, 130], [850, 160], [920, 220], [1240, 170], [1330, 120], [1520, 200]]:
        c.rect(x - 18, FLOOR - h, 36, h + 30, c.lg(FLOOR - h, FLOOR, ['#1a1036', '#0e0820']))
        c.rect(x - 24, FLOOR - h, 48, 12, hexc('#1d1238'))
        c.poly([(x - 18, FLOOR - h), (x - 4, FLOOR - h - 22), (x + 8, FLOOR - h - 6), (x + 18, FLOOR - h)], hexc('#1d1238'))
        c.rect(x - 2, FLOOR - h + 40, 4, 10, hexc('#b77dff', .5))
    floor_base(fl, WORLDS[5], r)
    x = 60
    while x < fl.xr:
        fl.c.new_path(); fl.c.arc(x, FLOOR + 24, 13, 0, 6.283); fl.stroke(hexc('#b77dff', .55), 1.5)
        fl.c.new_path(); fl.c.move_to(x - 9, FLOOR + 24); fl.c.line_to(x + 9, FLOOR + 24)
        fl.c.move_to(x, FLOOR + 15); fl.c.line_to(x, FLOOR + 33); fl.stroke(hexc('#b77dff', .55), 1.5)
        x += 160


def build_sakura(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#0b0624', '#24104a', '#5a2a6e', '#b2507e', '#f08aa8']))
    stars(s, r, 300, 280)
    s.glow(250, 120, 220, '#ffd7ec', .5)
    s.circ(250, 120, 58, s.lg(62, 178, ['#fffaf2', '#ffe3ee']))
    for x, y, q in [[236, 110, 10], [268, 138, 7], [262, 100, 5]]:
        s.circ(x, y, q, hexc('#e8bccd', .35))
    # misty mountain bands
    for i, (y, col) in enumerate([(300, '#3a1f5e'), (350, '#4b2566'), (400, '#5e2c6c')]):
        f.smooth_ridge(r, y, 90 - i * 20, 90, hexc(col))
        f.rect(f.xl, y - 10, f.xr - f.xl, 60, f.lg(y - 10, y + 50, [hexc('#f7b6d0', 0), hexc('#f7b6d0', .12), hexc('#f7b6d0', 0)]))
    # pagoda silhouette
    for px in (720, 1450):
        for i in range(5):
            w = 120 - i * 18; y = FLOOR - 120 - i * 46
            f.poly([(px - w, y), (px + w, y), (px + w * .7, y - 18), (px - w * .7, y - 18)], hexc('#2a1240'))
            f.rect(px - w * .5, y, w, 30, hexc('#2a1240'))
            f.rect(px - w * .3, y + 8, w * .6, 10, hexc('#ffb36b', .5))
        f.rect(px - 2, FLOOR - 120 - 5 * 46 - 50, 4, 50, hexc('#2a1240'))
    c = mi
    m['lanterns'] = []

    def blossom_tree(x, sc):
        cc = c.c
        cc.new_path(); cc.move_to(x - 10 * sc, FLOOR)
        cc.curve_to(x - 4 * sc, FLOOR - 80 * sc, x + 20 * sc, FLOOR - 120 * sc, x + 10 * sc, FLOOR - 170 * sc)
        cc.line_to(x + 22 * sc, FLOOR - 168 * sc)
        cc.curve_to(x + 34 * sc, FLOOR - 120 * sc, x + 12 * sc, FLOOR - 80 * sc, x + 12 * sc, FLOOR)
        cc.close_path(); c.fill(hexc('#2a1020'))
        for b in range(3):
            a = -2.4 + b * .9
            cc.new_path(); cc.move_to(x + 14 * sc, FLOOR - 150 * sc)
            cc.line_to(x + 14 * sc + math.cos(a) * 80 * sc, FLOOR - 150 * sc + math.sin(a) * 60 * sc)
            c.stroke(hexc('#2a1020'), 6 * sc)
        for k in range(46):
            a = r() * 6.28; d = r() ** .6 * 95 * sc
            bx = x + 14 * sc + math.cos(a) * d * 1.3; by = FLOOR - 190 * sc + math.sin(a) * d * .7
            rad = (14 + r() * 16) * sc
            col = ['#ff9ec7', '#ffb8d6', '#f07aa8', '#ffd2e4'][int(r() * 4)]
            c.circ(bx, by, rad, hexc(col, .85))
        for k in range(30):
            a = r() * 6.28; d = r() * 95 * sc
            c.circ(x + 14 * sc + math.cos(a) * d * 1.3, FLOOR - 190 * sc + math.sin(a) * d * .7 - 6, 2 + r() * 3, (1, 1, 1, .5))

    def torii(x, w, h):
        red = '#c8243c'
        c.rect(x - w / 2, FLOOR - h, 12, h, c.lg(FLOOR - h, FLOOR, [red, '#7a1020']))
        c.rect(x + w / 2 - 12, FLOOR - h, 12, h, c.lg(FLOOR - h, FLOOR, [red, '#7a1020']))
        c.rect(x - w / 2 - 14, FLOOR - h + 30, w + 28, 10, hexc(red))
        cc = c.c
        cc.new_path(); cc.move_to(x - w / 2 - 34, FLOOR - h - 8)
        cc.curve_to(x - w / 4, FLOOR - h + 2, x + w / 4, FLOOR - h + 2, x + w / 2 + 34, FLOOR - h - 8)
        cc.line_to(x + w / 2 + 30, FLOOR - h + 8); cc.line_to(x - w / 2 - 30, FLOOR - h + 8); cc.close_path()
        c.fill(hexc('#1a0610'))
        c.rect(x - 8, FLOOR - h + 8, 16, 24, hexc('#1a0610'))

    def lantern(x):
        c.rect(x - 4, FLOOR - 70, 8, 70, hexc('#3a2a36'))
        c.rect(x - 14, FLOOR - 92, 28, 22, hexc('#4a3a46'))
        c.poly([(x - 18, FLOOR - 92), (x, FLOOR - 108), (x + 18, FLOOR - 92)], hexc('#3a2a36'))
        c.rect(x - 9, FLOOR - 88, 18, 14, hexc('#ffcf7a', .9))
        m['lanterns'].append([x, FLOOR - 81])
    for x, sc in [[-60, 1.1], [180, .8], [620, .95], [1030, 1.15], [1380, .85], [1700, 1.0]]:
        blossom_tree(x, sc)
    torii(480, 220, 190); torii(1520, 200, 170)
    for x in (330, 640, 860, 1260, 1640):
        lantern(x)
    c.rect(c.xl, FLOOR - 14, c.xr - c.xl, 20, hexc('#22101c'))
    floor_base(fl, WORLDS[6], r)
    for i in range(int((fl.xr - fl.xl) / 6)):
        x = fl.xl + r() * (fl.xr - fl.xl); y = FLOOR + 6 + r() * 50
        fl.ell(x, y, 2.4, 1.4, hexc(['#ff9ec7', '#ffd2e4', '#f07aa8'][int(r() * 3)], .6))


def build_frost(L, r, m):
    s, f, mi, fl = L['sky'], L['far'], L['mid'], L['floor']
    s.full(s.lg(-60, 600, ['#020818', '#081c3e', '#123a66', '#2a6a96', '#7fc0e0']))
    stars(s, r, 380, 300)
    f.smooth_ridge(r, 330, 160, 120, hexc('#2a4a72'))
    # snowy peaks: draw sharp mountains with caps
    for i in range(int((f.xr - f.xl) / 180) + 2):
        x = f.xl + i * 180 + r() * 60; h = 180 + r() * 150; w = 120 + r() * 80
        f.poly([(x - w, FLOOR), (x, FLOOR - h), (x + w, FLOOR)], f.lg(FLOOR - h, FLOOR, ['#4a6f9c', '#1c3456']))
        f.poly([(x - w * .28, FLOOR - h * .72), (x, FLOOR - h), (x + w * .28, FLOOR - h * .72), (x + w * .1, FLOOR - h * .66), (x - w * .05, FLOOR - h * .74), (x - w * .16, FLOOR - h * .66)], hexc('#eaf6ff', .95))
        f.poly([(x, FLOOR - h), (x + w * .28, FLOOR - h * .72), (x + w * .1, FLOOR - h * .66)], hexc('#b8d6ef', .9))
    f.rect(f.xl, FLOOR - 120, f.xr - f.xl, 120, f.lg(FLOOR - 120, FLOOR, [hexc('#cdeeff', 0), hexc('#cdeeff', .3)]))
    c = mi

    def pine(x, h):
        c.rect(x - 3, FLOOR - h * .2, 6, h * .2, hexc('#1a2a2a'))
        for k in range(5):
            y = FLOOR - h * .15 - k * h * .17; w = h * (.32 - k * .055)
            c.poly([(x - w, y), (x, y - h * .3), (x + w, y)], hexc('#0f3a3a' if k % 2 else '#124444'))
            c.poly([(x - w * .55, y - h * .12), (x, y - h * .3), (x + w * .45, y - h * .14)], hexc('#eaf6ff', .9))
    for i in range(int((c.xr - c.xl) / 70)):
        x = c.xl + i * 70 + r() * 40
        if 300 < (x % 960) < 660 and r() < .7:
            continue
        pine(x, 90 + r() * 120)
    m['ice'] = []
    for x in (480, 1450):
        for k in range(5):
            h = 60 + r() * 80; a = (r() - .5) * .7
            crystal(c, x + (k - 2) * 26, FLOOR + 2, h, a, '#bdf3ff', '#3d8ab8')
        m['ice'].append([x, FLOOR - 60])
    c.smooth_ridge(r, FLOOR + 4, 22, 50, hexc('#dff2ff'))
    floor_base(fl, WORLDS[7], r)
    for i in range(int((fl.xr - fl.xl) / 40)):
        x = fl.xl + r() * (fl.xr - fl.xl)
        fl.rect(x, FLOOR + 14 + r() * 30, 20 + r() * 50, 1.5, (1, 1, 1, .25))


BUILDERS = [build_neon, build_crystal, build_sunfall, build_abyss, build_ember, build_storm, build_sakura, build_frost]


def render_worlds():
    os.makedirs(os.path.join(OUT, 'worlds'), exist_ok=True)
    for wi, b in enumerate(BUILDERS):
        r = mulberry(1234 + wi * 77)
        random.seed(wi)
        L = {k: Layer(k) for k in LAYERS}
        meta = {'name': WORLDS[wi]['name']}
        b(L, r, meta)
        info = {}
        for k, lay in L.items():
            p = os.path.join(OUT, 'worlds', f'w{wi}_{k}.png')
            size = lay.save(p, grain=2.0 if k == 'sky' else 0.0, opaque=(k == 'sky'))
            info[k] = {'x': lay.xl, 'y': lay.yt, 'w': lay.xr - lay.xl, 'h': lay.yb - lay.yt, 'f': lay.f}
        meta['layers'] = info
        with open(os.path.join(OUT, 'worlds', f'w{wi}.json'), 'w') as fh:
            json.dump(meta, fh)
        print('world', wi, WORLDS[wi]['name'], 'done')


# ---------------------------------------------------------------- orbs
def sphere_texture(base, size=512, kind='n', seed=1):
    """Glossy slime sphere, shaded per pixel for a soft HD look."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    cx = cy = size / 2
    R = size * .46
    nx = (x - cx) / R; ny = (y - cy) / R
    d2 = nx * nx + ny * ny
    inside = d2 <= 1
    nz = np.sqrt(np.clip(1 - d2, 0, 1))
    bc = np.array(hexc(base)[:3], np.float32)
    light = np.array([-.45, -.55, .7]); light /= np.linalg.norm(light)
    diff = np.clip(nx * light[0] + ny * light[1] + nz * light[2], 0, 1)
    dark = bc * .38
    col = dark[None, None, :] + (bc - dark)[None, None, :] * (diff[..., None] ** .9)
    # subsurface: bright core glow toward the bottom right (light passing through slime)
    core = np.exp(-(((nx - .15) ** 2 + (ny - .25) ** 2) / .28))
    col += (np.minimum(bc * 1.35, 1) - col) * (core[..., None] * .35)
    # wobbling inner swirl texture
    sw = (np.sin(nx * 7 + ny * 3 + rng.uniform(0, 6)) * np.sin(ny * 6 - nx * 2 + rng.uniform(0, 6)))
    col *= (1 + sw[..., None] * .045)
    # tiny trapped bubbles
    for _ in range(14):
        bx, by = rng.uniform(-.65, .65, 2); br = rng.uniform(.025, .06)
        dd = np.sqrt((nx - bx) ** 2 + (ny - by) ** 2)
        ring = np.clip(1 - np.abs(dd - br) / (.012), 0, 1) * (dd < br + .02)
        col += ring[..., None] * .22
    # rim light (fresnel) in a lighter tint
    fres = (1 - nz) ** 3
    col += (np.array([1, 1, 1]) * .5 + bc * .5 - col) * (fres[..., None] * .55)
    # specular highlights
    spec = np.exp(-(((nx + .38) / .3) ** 2 + ((ny + .48) / .17) ** 2))
    col += spec[..., None] * .9
    spec2 = np.exp(-(((nx - .45) / .08) ** 2 + ((ny - .42) / .08) ** 2))
    col += spec2[..., None] * .35
    col = np.clip(col, 0, 1)
    # dark outline + antialias edge
    dist = np.sqrt(d2)
    edge = np.clip((1 - dist) * R / 1.2, 0, 1)
    outline = np.clip(1 - (1 - dist) * R / (R * .06), 0, 1) * (dist <= 1)
    col = col * (1 - outline[..., None] * .35)
    alpha = edge
    if kind == 'g':
        # ghost: wavy skirt bottom, translucent
        wave = .8 + np.sin(nx * 9) * .1
        skirt = np.clip((wave - ny) * R / 1.2, 0, 1)
        alpha = np.where(ny > 0, np.minimum(np.clip((np.sqrt(nx * nx + np.minimum(ny, 0) ** 2) <= 1) * 1.0, 0, 1) * np.clip((1 - np.abs(nx)) * R / 1.2, 0, 1), skirt), edge)
        alpha = np.clip(alpha, 0, 1)
    img = np.dstack([col * 255, alpha * 255]).astype(np.uint8)
    im = Image.fromarray(img, 'RGBA')
    return im


def armor_overlay(size=512):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    c = cairo.Context(s)
    R = size * .46; cx = size / 2
    c.arc(cx, cx, R, 0, 6.283); c.clip()
    g = cairo.LinearGradient(0, cx - R * .2, 0, cx + R * .2)
    g.add_color_stop_rgba(0, .75, .82, .92, .85); g.add_color_stop_rgba(.5, .35, .42, .56, .85); g.add_color_stop_rgba(1, .2, .25, .35, .85)
    c.rectangle(0, cx - R * .18, size, R * .36); c.set_source(g); c.fill()
    g = cairo.LinearGradient(cx - R * .2, 0, cx + R * .2, 0)
    g.add_color_stop_rgba(0, .75, .82, .92, .85); g.add_color_stop_rgba(.5, .35, .42, .56, .85); g.add_color_stop_rgba(1, .2, .25, .35, .85)
    c.rectangle(cx - R * .18, 0, R * .36, size); c.set_source(g); c.fill()
    for a, b in [(-.6, 0), (.6, 0), (0, -.6), (0, .6), (-.6, -.6), (.6, .6), (.6, -.6), (-.6, .6)]:
        if abs(a) + abs(b) > 1 and abs(a * b) > 0.1:
            continue
        c.arc(cx + a * R, cx + b * R, R * .075, 0, 6.283)
        rg = cairo.RadialGradient(cx + a * R - 3, cx + b * R - 3, 1, cx + a * R, cx + b * R, R * .075)
        rg.add_color_stop_rgba(0, 1, 1, 1, 1); rg.add_color_stop_rgba(1, .45, .5, .6, 1)
        c.set_source(rg); c.fill()
    return surface_to_pil(s)


def surface_to_pil(s):
    s.flush()
    w, h = s.get_width(), s.get_height()
    buf = np.frombuffer(s.get_data(), np.uint8).reshape(h, s.get_stride() // 4, 4)[:, :w].astype(np.float32)
    a = buf[..., 3]
    af = np.maximum(a, 1) / 255
    rgb = np.stack([buf[..., 2] / af, buf[..., 1] / af, buf[..., 0] / af], -1)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a]).astype(np.uint8), 'RGBA')


def boss_texture(base, size=640, seed=9):
    im = sphere_texture(base, size, 'n', seed)
    return im


BOSS_COLORS = ['#ff3fa4', '#ff7ab8', '#38c8f2', '#ffb02e', '#7fd8ff', '#2ad8a0', '#ff5a1f', '#8a3fe0']


def render_orbs():
    d = os.path.join(OUT, 'orbs'); os.makedirs(d, exist_ok=True)
    cols = {'n0': '#ffd23f', 'n1': '#3ddc97', 'n2': '#2ec4ff', 'n3': '#a26bff', 'n4': '#ff4f8b',
            'a': '#8ea6c4', 't': '#38f2c8', 'v': '#ff6a2b', 'g': '#d9d2ff', 'x': '#ff9df0'}
    for i, (k, c) in enumerate(cols.items()):
        im = sphere_texture(c, 512, 'g' if k == 'g' else 'n', i + 3)
        if k == 'a':
            ov = armor_overlay(512)
            im = Image.alpha_composite(im, ov)
        im.save(os.path.join(d, f'orb_{k}.png'), optimize=True)
    for i, c in enumerate(BOSS_COLORS):
        boss_texture(c, seed=20 + i).save(os.path.join(d, f'boss_{i}.png'), optimize=True)
    print('orbs done')


if __name__ == '__main__':
    import sys
    what = sys.argv[1:] or ['worlds', 'orbs']
    if 'worlds' in what:
        render_worlds()
    if 'orbs' in what:
        render_orbs()
