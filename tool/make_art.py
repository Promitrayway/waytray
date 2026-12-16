"""Trayway art generator: every image in DESIGN_LANGUAGE "Art style".

Run from the project root:   python tool/make_art.py

Deterministic (fixed seeds). Everything is drawn as café paper goods printed
in two spot inks: a teal key line plate (`ink`) over tomato/butter/paper fill
plates, the two plates 1.5 dp off-register, with paper grain. Shapes are drawn
at 2-4x and downsampled with LANCZOS.

Writes assets/art/*.png, assets/art/icons/*.png, assets/art/manifest.json and
docs/art_contact_sheet.png. tool/make_store_art.py imports the helpers below.
"""
import json
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
ART = os.path.join(ROOT, 'assets', 'art')
ICONS = os.path.join(ART, 'icons')
FONTS = os.path.join(ROOT, 'assets', 'fonts')
FONT_COND = os.path.join(FONTS, 'BricolageGrotesqueCondensed-ExtraBold.ttf')
FONT_XB = os.path.join(FONTS, 'BricolageGrotesque-ExtraBold.ttf')
FONT_SB = os.path.join(FONTS, 'BricolageGrotesque-SemiBold.ttf')
FONT_REG = os.path.join(FONTS, 'BricolageGrotesque-Regular.ttf')

# ---------------------------------------------------------------- palette --
HEX = {
    'paper': '#F6EEDC', 'kraft': '#D9B98C', 'kraftDeep': '#B8925F',
    'ink': '#1F4E4D', 'inkSoft': '#44686A', 'tomato': '#D9483A',
    'butter': '#F2C14E', 'night': '#25211D', 'plum': '#7E4B73',
    'leaf': '#4C8A4A',
    # terrace floors (art only)
    'bakA': '#C98B5E', 'bakB': '#B8774D', 'fouA': '#D8D2C4', 'fouB': '#C6BEAD',
    'garA': '#7FA36B', 'garB': '#6C8F59', 'harA': '#8FA3AE', 'harB': '#7C909B',
}


def C(name, a=1.0):
    """Palette colour as an RGBA tuple; `a` is opacity 0..1 (ink tints)."""
    h = HEX[name].lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(round(a * 255)))


CLEAR = (0, 0, 0, 0)
INK = C('ink')


def font(path, size):
    return ImageFont.truetype(path, max(1, int(round(size))))


# ----------------------------------------------------------- geometry help --
def bez(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append((u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
                    u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]))
    return out


def quad(p0, p1, p2, n=20):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        out.append((u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                    u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]))
    return out


def ell_pts(cx, cy, rx, ry, rot=0.0, n=64, a0=0.0, a1=360.0):
    r = math.radians(rot)
    out = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        x, y = rx * math.cos(a), ry * math.sin(a)
        out.append((cx + x * math.cos(r) - y * math.sin(r), cy + x * math.sin(r) + y * math.cos(r)))
    return out


def blob(cx, cy, rx, ry, seed, wob=0.12, n=72, lobes=(3, 5, 7)):
    rnd = random.Random(seed)
    ph = [rnd.random() * 6.283 for _ in lobes]
    amp = [wob * rnd.uniform(0.5, 1.0) for _ in lobes]
    out = []
    for i in range(n):
        a = 6.283185 * i / n
        k = 1 + sum(am * math.sin(lb * a + p) for am, p, lb in zip(amp, ph, lobes))
        out.append((cx + rx * k * math.cos(a), cy + ry * k * math.sin(a)))
    return out


def zigzag(x0, x1, y, tooth, depth, up=False):
    pts = []
    n = max(1, int(round((x1 - x0) / tooth)))
    w = (x1 - x0) / n
    for i in range(n):
        pts.append((x0 + i * w, y))
        pts.append((x0 + (i + 0.5) * w, y - depth if up else y + depth))
    pts.append((x1, y))
    return pts


# ------------------------------------------------------------ the printer --
class Print:
    """A two-ink print: shadow plate, fill plate(s) and the teal key plate.

    Coordinates are in output pixels (floats). `k` = pixels per dp for this
    asset; the key line is `lw` px wide and the key plate sits `off` px
    (default 1.5 x 1.0 dp) off-register from the fill plate.
    """

    def __init__(self, w, h, k=3.0, ss=4, lw=None, off=None):
        self.w, self.h, self.k, self.ss = w, h, k, ss
        self.lw = lw if lw is not None else 1.35 * k
        self.off = off if off is not None else (1.5 * k, 1.0 * k)
        W, H = int(w * ss), int(h * ss)
        self.shadow = Image.new('RGBA', (W, H), CLEAR)
        self.fill = Image.new('RGBA', (W, H), CLEAR)
        self.line = Image.new('RGBA', (W, H), CLEAR)
        self.df = ImageDraw.Draw(self.fill)
        self.dl = ImageDraw.Draw(self.line)
        self.ds = ImageDraw.Draw(self.shadow, 'RGBA')

    # scaling
    def P(self, pts):
        return [(x * self.ss, y * self.ss) for x, y in pts]

    def B(self, b):
        x0, y0, x1, y1 = b
        return [min(x0, x1) * self.ss, min(y0, y1) * self.ss, max(x0, x1) * self.ss, max(y0, y1) * self.ss]

    def W(self, lw=None):
        return max(1, int(round((self.lw if lw is None else lw) * self.ss)))

    # primitive dispatch
    def _do(self, d, kind, geo, fill=None, outline=None, width=0, r=0, a0=0, a1=360):
        if kind == 'ellipse':
            d.ellipse(self.B(geo), fill=fill, outline=outline, width=width)
        elif kind == 'rect':
            if r > 0:
                d.rounded_rectangle(self.B(geo), radius=r * self.ss, fill=fill, outline=outline, width=width)
            else:
                d.rectangle(self.B(geo), fill=fill, outline=outline, width=width)
        elif kind == 'poly':
            if fill is not None:
                d.polygon(self.P(geo), fill=fill)
            if outline is not None:
                self._polyline(d, list(geo) + [geo[0]], outline, width)
        elif kind == 'chord':
            d.chord(self.B(geo), a0, a1, fill=fill, outline=outline, width=width)
        elif kind == 'pie':
            d.pieslice(self.B(geo), a0, a1, fill=fill, outline=outline, width=width)

    def _polyline(self, d, pts, color, width):
        P = self.P(pts)
        d.line(P, fill=color, width=width, joint='curve')
        rr = width / 2.0
        for x, y in (P[0], P[-1]) if len(P) > 1 else P:
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=color)

    # printed shape: fill plate + knock-out + key line
    def shape(self, kind, geo, fill=None, line=INK, lw=None, knock=True, **kw):
        if fill is not None:
            self._do(self.df, kind, geo, fill=fill, **kw)
        if knock and fill is not None:
            self._do(self.dl, kind, geo, fill=CLEAR, **kw)
        if line is not None:
            self._do(self.dl, kind, geo, outline=line, width=self.W(lw), **kw)

    def ellipse(self, b, fill=None, line=INK, lw=None, knock=True):
        self.shape('ellipse', b, fill, line, lw, knock)

    def rect(self, b, fill=None, line=INK, lw=None, knock=True, r=0):
        self.shape('rect', b, fill, line, lw, knock, r=r)

    def poly(self, pts, fill=None, line=INK, lw=None, knock=True):
        self.shape('poly', pts, fill, line, lw, knock)

    def chord(self, b, a0, a1, fill=None, line=INK, lw=None, knock=True):
        self.shape('chord', b, fill, line, lw, knock, a0=a0, a1=a1)

    def stroke(self, pts, lw=None, color=INK):
        """Key-plate line (round caps and joins)."""
        self._polyline(self.dl, pts, color, self.W(lw))

    def fstroke(self, pts, lw, color):
        """Fill-plate line (printed in the fill ink, e.g. tomato stripes)."""
        self._polyline(self.df, pts, color, self.W(lw))

    def arc(self, b, a0, a1, lw=None, color=INK, plate='line'):
        d = self.dl if plate == 'line' else self.df
        d.arc(self.B(b), a0, a1, fill=color, width=self.W(lw))

    def dot(self, x, y, r, color=INK, plate='line'):
        d = self.dl if plate == 'line' else self.df
        d.ellipse(self.B((x - r, y - r, x + r, y + r)), fill=color)

    def tube(self, pts, w, fill, line=INK, lw=None):
        """A limb / handle: filled round-capped tube with a key outline."""
        lwp = self.W(lw)
        self._polyline(self.dl, pts, line, int(w * self.ss) + 2 * lwp)
        self._polyline(self.dl, pts, CLEAR, int(w * self.ss))
        self._polyline(self.df, pts, fill, int(w * self.ss))

    def shadow_ellipse(self, b, a=0.18):
        self.ds.ellipse(self.B(b), fill=C('ink', a))

    def tint(self, kind, geo, color, **kw):
        """Blend a translucent ink tint onto the fill plate."""
        tmp = Image.new('RGBA', self.fill.size, CLEAR)
        self._do(ImageDraw.Draw(tmp), kind, geo, fill=color, **kw)
        self.fill.alpha_composite(tmp)

    def pattern(self, kind, geo, painter, **kw):
        """Fill a shape on the fill plate with a pattern; painter(draw, ss) draws
        on a full-size scratch image which is then masked to the shape."""
        mask = Image.new('L', self.fill.size, 0)
        self._do(ImageDraw.Draw(mask), kind, geo, fill=255, **kw)
        pat = Image.new('RGBA', self.fill.size, CLEAR)
        painter(ImageDraw.Draw(pat), self.ss)
        self.fill.paste(pat, (0, 0), Image.composite(pat, Image.new('RGBA', pat.size, CLEAR), mask).getchannel('A'))

    def text(self, xy, s, path, size, color, anchor='mm', plate='fill'):
        d = self.df if plate == 'fill' else self.dl
        d.text((xy[0] * self.ss, xy[1] * self.ss), s, font=font(path, size * self.ss), fill=color, anchor=anchor)

    def render(self, texture=0.05, seed=1):
        W, H = self.fill.size
        ox, oy = self.off[0] * self.ss / 2.0, self.off[1] * self.ss / 2.0
        out = self.shadow.copy()
        f = Image.new('RGBA', (W, H), CLEAR)
        f.paste(self.fill, (int(round(-ox)), int(round(-oy))))
        out.alpha_composite(f)
        l = Image.new('RGBA', (W, H), CLEAR)
        l.paste(self.line, (int(round(ox)), int(round(oy))))
        out.alpha_composite(l)
        img = out.resize((self.w, self.h), Image.LANCZOS)
        if texture:
            img = print_texture(img, texture, seed)
        return img


def print_texture(img, amount=0.05, seed=1):
    """Ink drop-out speckle: lifts a little colour toward paper, like flexo."""
    rng = np.random.default_rng(seed)
    w, h = img.size
    n = Image.fromarray((rng.random((h, w)) * 255).astype('uint8'), 'L').filter(ImageFilter.GaussianBlur(0.8))
    n = np.asarray(n, dtype=np.float32) / 255.0
    n = np.clip((n - 0.45) * 3.0, 0, 1) * amount
    a = np.asarray(img, dtype=np.float32)
    paper = np.array(C('paper')[:3], dtype=np.float32)
    a[..., :3] = a[..., :3] * (1 - n[..., None]) + paper * n[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype('uint8'), 'RGBA')


def multiply_grain(img, grain, amount=0.07):
    """Multiply the tiling grain over an image (paper surfaces)."""
    w, h = img.size
    g = Image.new('RGB', (w, h))
    for y in range(0, h, grain.height):
        for x in range(0, w, grain.width):
            g.paste(grain, (x, y))
    a = np.asarray(img, dtype=np.float32)
    gg = np.asarray(g, dtype=np.float32) / 255.0
    a[..., :3] = a[..., :3] * (1 - amount + amount * gg)
    return Image.fromarray(np.clip(a, 0, 255).astype('uint8'), img.mode)


# ------------------------------------------------------------------ files --
WRITTEN = []


def save(img, rel):
    path = os.path.join(ART, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    WRITTEN.append(rel.replace('\\', '/'))
    return img


# ================================================================== grain ===
def make_grain():
    rng = np.random.default_rng(512)
    S = 512
    fine = rng.random((S, S))
    # mid-scale clouds, blurred with wrap-around (tiles seamlessly)
    mid = rng.random((S // 8, S // 8))
    mid = np.kron(mid, np.ones((8, 8)))
    for _ in range(3):
        mid = (mid + np.roll(mid, 4, 0) + np.roll(mid, -4, 0) + np.roll(mid, 4, 1) + np.roll(mid, -4, 1)) / 5
    # fibres drawn on a 3x3 field then folded back onto one tile
    big = Image.new('L', (S * 3, S * 3), 0)
    d = ImageDraw.Draw(big)
    rnd = random.Random(77)
    for _ in range(900):
        x, y = rnd.uniform(S, 2 * S), rnd.uniform(S, 2 * S)
        a = rnd.uniform(0, math.pi)
        L = rnd.uniform(6, 26)
        d.line([(x, y), (x + L * math.cos(a), y + L * math.sin(a))], fill=rnd.randint(60, 160), width=1)
    fib = np.asarray(big, dtype=np.float32).reshape(3, S, 3, S).sum(axis=(0, 2)) / 255.0
    t = 0.55 * fine + 0.35 * (mid - mid.min()) / (mid.max() - mid.min() + 1e-9) + 0.5 * np.clip(fib, 0, 1)
    t = (t - t.min()) / (t.max() - t.min())
    t = np.clip((t - 0.25) * 0.9, 0, 0.75)
    paper = np.array(C('paper')[:3], np.float32)
    deep = np.array(C('kraftDeep')[:3], np.float32)
    rgb = paper * (1 - t[..., None]) + deep * t[..., None]
    img = Image.fromarray(rgb.astype('uint8'), 'RGB')
    save(img, 'grain.png')
    return img


# ================================================================= floors ===
FLOORS = {
    'bakery': ('bakA', 'bakB'), 'fountain': ('fouA', 'fouB'),
    'garden': ('garA', 'garB'), 'harbor': ('harA', 'harB'),
}
TW, TH = 192, 158


def floor_tile(p, name, v, y0):
    a, b = FLOORS[name]
    base, other = (a, b) if v == 0 else (b, a)
    grout = C('ink', 0.30)
    soft = C('ink', 0.16)
    p.rect((0, y0, TW, y0 + TH), fill=C(base), line=None)
    rnd = random.Random(hash((name, v)) & 0xffff)
    if name == 'bakery':
        # four terracotta quarry tiles per cell, with a printed corner glint
        for i in range(2):
            for j in range(2):
                x0, yy = i * 96, y0 + j * 79
                p.rect((x0 + 4, yy + 4, x0 + 92, yy + 75), fill=None, line=soft, lw=2.0, knock=False, r=6)
                p.fstroke([(x0 + 12, yy + 14), (x0 + 30, yy + 10)], 2.4, C('paper', 0.35))
                for _ in range(3):
                    p.dot(x0 + rnd.uniform(14, 80), yy + rnd.uniform(14, 64), 1.6, C(other, 0.9), plate='fill')
        p.stroke([(96, y0), (96, y0 + TH)], 2.2, grout)
        p.stroke([(0, y0 + 79), (TW, y0 + 79)], 2.2, grout)
    elif name == 'fountain':
        # pale stone flags, offset per variant
        cut = 70 if v == 0 else 118
        p.stroke([(cut, y0), (cut, y0 + 92)], 2.2, grout)
        p.stroke([(0, y0 + 92), (TW, y0 + 92)], 2.2, grout)
        p.stroke([(cut + 48 if v == 0 else cut - 64, y0 + 92), (cut + 48 if v == 0 else cut - 64, y0 + TH)], 2.2, grout)
        cx = 30 + rnd.uniform(0, 40)
        p.stroke(bez((cx, y0 + 20), (cx + 18, y0 + 34), (cx + 4, y0 + 48), (cx + 26, y0 + 62), 10), 1.6, soft)
        for _ in range(9):
            p.dot(rnd.uniform(8, 184), y0 + rnd.uniform(8, 150), rnd.uniform(1.4, 2.6), C(other), plate='fill')
    elif name == 'garden':
        # green decking: four planks, nail heads, grain lines in the pair colour
        ph = TH / 4.0
        for i in range(4):
            yy = y0 + i * ph
            if i:
                p.stroke([(0, yy), (TW, yy)], 2.2, grout)
            gx = rnd.uniform(20, 120)
            p.fstroke(bez((gx, yy + ph * 0.5), (gx + 20, yy + ph * 0.3), (gx + 40, yy + ph * 0.7), (gx + 64, yy + ph * 0.5), 12), 2.0, C(other))
            for nx in (10, 182):
                p.dot(nx, yy + ph / 2, 2.2, soft)
    elif name == 'harbor':
        # blue-grey boards, vertical
        bw = TW / 3.0
        for i in range(3):
            xx = i * bw
            if i:
                p.stroke([(xx, y0), (xx, y0 + TH)], 2.2, grout)
            gy = y0 + rnd.uniform(14, 70)
            p.fstroke(bez((xx + bw * 0.5, gy), (xx + bw * 0.3, gy + 24), (xx + bw * 0.7, gy + 44), (xx + bw * 0.5, gy + 70), 12), 2.0, C(other))
            p.dot(xx + bw / 2, y0 + 8, 2.2, soft)
            p.dot(xx + bw / 2, y0 + TH - 8, 2.2, soft)
        jy = y0 + (60 if v == 0 else 110)
        p.stroke([(bw, jy), (2 * bw, jy)], 2.0, soft)
    # tile edge (top + left) so the grid reads, printed faintly
    p.stroke([(0, y0 + 1), (TW, y0 + 1)], 2.4, C('ink', 0.22))
    p.stroke([(1, y0), (1, y0 + TH)], 2.4, C('ink', 0.22))


def make_floors(grain):
    for name in FLOORS:
        p = Print(TW, TH * 2, k=3, ss=3, off=(0, 0))
        for v in (0, 1):
            floor_tile(p, name, v, v * TH)
        img = p.render(texture=0.04, seed=len(name))
        img = multiply_grain(img, grain, 0.10)
        save(img, f'floor_{name}.png')


# ======================================================== standing objects ==
OW, OH = 192, 240          # standing objects; tile footprint = bottom 158 px
FOOT_TOP = OH - TH         # 82


def make_planter():
    p = Print(OW, OH)
    p.shadow_ellipse((22, 204, 172, 236))
    p.rect((34, 168, 158, 226), fill=C('kraft'), r=4)
    for x in (65, 96, 127):
        p.fstroke([(x, 176), (x, 220)], 2.4, C('kraftDeep'))
    p.rect((26, 154, 166, 172), fill=C('kraftDeep'), r=4)
    rnd = random.Random(3)
    leaves = [(60, 136, 32), (132, 138, 32), (96, 120, 40), (70, 102, 28), (122, 100, 28), (96, 86, 26), (44, 150, 20), (150, 150, 20)]
    for x, y, r in leaves:
        p.ellipse((x - r, y - r, x + r, y + r), fill=C('leaf'))
    for x, y, r in leaves:
        p.dot(x - r * 0.3, y - r * 0.35, r * 0.32, C('garA'), plate='fill')
    for x, y, c in ((72, 118, 'tomato'), (114, 96, 'butter'), (130, 132, 'tomato'), (88, 92, 'butter'), (56, 144, 'butter')):
        p.ellipse((x - 6, y - 6, x + 6, y + 6), fill=C(c), lw=2.6)
        p.dot(x, y, 2, C('paper'), plate='fill')
    return save(p.render(seed=11), 'planter.png')


def make_puddle():
    p = Print(OW, TH)
    pts = blob(96, 82, 74, 44, seed=9, wob=0.10)
    p.poly(pts, fill=C('harA'))
    p.poly(blob(88, 78, 50, 26, seed=4, wob=0.08), fill=C('harB'), line=None)
    p.fstroke(quad((54, 66), (70, 56), (92, 58)), 4, C('paper', 0.85))
    p.fstroke([(122, 102), (134, 98)], 4, C('paper', 0.85))
    p.ellipse((110, 72, 150, 88), line=C('ink', 0.7), lw=2.4)
    p.ellipse((120, 76, 140, 84), line=C('ink', 0.5), lw=2.0)
    return save(p.render(seed=12), 'puddle.png')


def table_body(p):
    p.shadow_ellipse((30, 198, 162, 236))
    p.ellipse((66, 210, 126, 228), fill=C('inkSoft'))
    p.rect((90, 168, 102, 218), fill=C('inkSoft'))
    p.ellipse((26, 128, 166, 184), fill=C('kraftDeep'))
    p.ellipse((26, 118, 166, 176), fill=C('paper'))
    p.arc((36, 125, 156, 169), 0, 360, 4.2, C('tomato'), plate='fill')
    p.fstroke(quad((50, 136), (70, 128), (96, 126)), 3, C('kraft', 0.8))


def make_tables():
    p = Print(OW, OH)
    table_body(p)
    save(p.render(seed=13), 'table.png')
    p = Print(OW, OH)
    table_body(p)
    # folded "Reserved" tent card: kraft, tomato R stamp
    p.poly([(70, 152), (82, 108), (124, 108), (130, 152)], fill=C('kraftDeep'))
    p.poly([(62, 150), (76, 104), (120, 104), (112, 150)], fill=C('kraft'))
    p.text((93, 128), 'R', FONT_COND, 34, C('tomato'))
    p.stroke([(76, 104), (120, 104)], 3.2)
    return save(p.render(seed=14), 'table_reserved.png')


def make_hatch():
    p = Print(OW, OH)
    p.shadow_ellipse((12, 206, 180, 238))
    p.rect((10, 34, 182, 214), fill=C('paper'), r=6)
    # subway tiles printed faintly on the wall
    for row, y in enumerate(range(40, 210, 18)):
        p.stroke([(14, y), (178, y)], 1.6, C('ink', 0.22))
        for x in range(14 + (0 if row % 2 else 18), 178, 36):
            p.stroke([(x, y), (x, min(y + 18, 210))], 1.6, C('ink', 0.22))
    p.rect((28, 58, 164, 150), fill=C('night'), r=10)
    # kitchen inside: a shelf with pots, two order tickets, a heat lamp
    p.fstroke([(34, 104), (158, 104)], 3, C('inkSoft'))
    p.rect((44, 86, 66, 104), fill=C('inkSoft'), lw=2.2, r=3)
    p.rect((126, 90, 150, 104), fill=C('tomato'), lw=2.2, r=3)
    for x in (58, 120):
        p.rect((x, 112, x + 16, 134), fill=C('paper'), lw=2.2)
        p.fstroke([(x + 4, 120), (x + 12, 120)], 1.6, C('ink', 0.6))
    p.stroke([(96, 58), (96, 66)], 2.4, C('fouB'))
    p.poly([(84, 66), (108, 66), (114, 80), (78, 80)], fill=C('inkSoft'), lw=2.4)
    p.chord((86, 74, 106, 88), 0, 180, fill=C('butter'), lw=2.2)
    p.rect((20, 146, 172, 162), fill=C('fouA'), r=3)
    p.fstroke([(28, 150), (164, 150)], 2.4, C('paper'))
    p.rect((20, 162, 172, 176), fill=C('inkSoft'), r=3)
    p.rect((26, 176, 166, 222), fill=C('kraft'), r=3)
    for x in (61, 96, 131):
        p.fstroke([(x, 182), (x, 216)], 2.4, C('kraftDeep'))
    # counter bell
    p.chord((144, 128, 170, 154), 180, 360, fill=C('butter'), lw=2.8)
    p.rect((142, 140, 172, 146), fill=C('inkSoft'), lw=2.4, r=2)
    p.dot(157, 127, 3, C('ink'))
    return save(p.render(seed=15), 'hatch.png')


def make_dessert_bar():
    p = Print(OW, OH)
    p.shadow_ellipse((12, 206, 180, 238))
    for x in (20, 172):
        p.rect((x - 4, 60, x + 4, 150), fill=C('inkSoft'), lw=2.6)
    p.rect((18, 150, 174, 224), fill=C('kraft'), r=4)
    p.rect((18, 168, 174, 184), fill=C('tomato'), line=None)
    p.stroke([(18, 168), (174, 168)], 2.4)
    p.stroke([(18, 184), (174, 184)], 2.4)
    p.rect((10, 138, 182, 154), fill=C('paper'), r=3)
    # striped awning with a scalloped edge (the dessert bar's shape cue)
    top = [(16, 30), (176, 30), (190, 70)]
    sc = [(2, 70)]
    awn = top + [(190, 70)]
    n = 7
    edge = []
    for i in range(n):
        x0 = 190 - i * (188 / n)
        x1 = 190 - (i + 1) * (188 / n)
        edge += ell_pts((x0 + x1) / 2, 70, (x0 - x1) / 2, 11, n=10, a0=0, a1=180)
    awning = [(16, 30), (176, 30)] + [(190, 70)] + edge + [(2, 70)]
    stripe_w = 188 / n

    def stripes(d, ss):
        for i in range(n):
            x0 = 2 + i * stripe_w
            col = C('tomato') if i % 2 == 0 else C('paper')
            d.polygon([((x0 - 6) * ss, 20 * ss), ((x0 + stripe_w - 6) * ss, 20 * ss),
                       ((x0 + stripe_w) * ss, 90 * ss), (x0 * ss, 90 * ss)], fill=col)
    p.shape('poly', awning, fill=C('paper'))
    p.pattern('poly', awning, stripes)
    # cake under a glass dome
    p.ellipse((62, 132, 126, 142), fill=C('paper'), lw=2.6)
    p.rect((76, 112, 112, 134), fill=C('butter'), lw=2.6, r=3)
    p.fstroke([(78, 122), (110, 122)], 3, C('paper'))
    p.ellipse((88, 102, 100, 114), fill=C('tomato'), lw=2.4)
    p.arc((66, 92, 122, 160), 180, 360, 2.6, C('ink', 0.8))
    p.dot(94, 90, 3.4)
    return save(p.render(seed=16), 'dessert_bar.png')


# ============================================================== characters ==
APRONS = ['teal', 'tomato', 'butter', 'gingham', 'night', 'sachet']
JW, JH = 144, 192


def apron_fill(p, pts, kind):
    base = {'teal': 'ink', 'tomato': 'tomato', 'butter': 'butter', 'gingham': 'paper',
            'night': 'night', 'sachet': 'paper'}[kind]
    p.poly(pts, fill=C(base))
    if kind == 'gingham':
        def g(d, ss):
            for x in range(0, JW, 10):
                d.rectangle([x * ss, 0, (x + 5) * ss, JH * ss], fill=C('tomato', 0.45))
            for y in range(0, JH, 10):
                d.rectangle([0, y * ss, JW * ss, (y + 5) * ss], fill=C('tomato', 0.45))
        p.pattern('poly', pts, g)
    elif kind == 'night':
        def g(d, ss):
            for x in range(2, JW, 9):
                d.rectangle([x * ss, 0, (x + 2.2) * ss, JH * ss], fill=C('butter'))
        p.pattern('poly', pts, g)
    elif kind == 'sachet':
        def g(d, ss):
            rnd = random.Random(5)
            for yy in range(0, JH, 12):
                for xx in range(0, JW, 12):
                    x = xx + (6 if (yy // 12) % 2 else 0)
                    col = C(['tomato', 'butter', 'ink'][(xx // 12 + yy // 12) % 3])
                    d.rectangle([x * ss, yy * ss, (x + 5) * ss, (yy + 7) * ss], fill=col)
        p.pattern('poly', pts, g)


def juno_frame(p, ox, frame, apron):
    def X(pts):
        return [(x + ox, y) for x, y in pts]

    def Bx(b):
        return (b[0] + ox, b[1], b[2] + ox, b[3])
    shirt, skin, hair, trous = C('paper'), C('kraft'), C('night'), C('inkSoft')
    p.shadow_ellipse(Bx((30, 176, 98, 190)))
    # back arm
    p.tube(X([(44, 98), (36, 118), (40, 136)]), 10, shirt)
    p.dot(40 + ox, 138, 5.4, skin, plate='fill')
    # legs + shoes
    if frame == 0:
        p.tube(X([(53, 140), (53, 176)]), 13, trous)
        p.tube(X([(69, 140), (69, 176)]), 13, trous)
        p.ellipse(Bx((44, 172, 64, 186)), fill=C('night'))
        p.ellipse(Bx((62, 172, 84, 186)), fill=C('night'))
    else:
        p.tube(X([(56, 140), (44, 174)]), 13, trous)
        p.tube(X([(66, 140), (80, 172)]), 13, trous)
        p.ellipse(Bx((32, 170, 54, 184)), fill=C('night'))
        p.ellipse(Bx((72, 166, 96, 180)), fill=C('night'))
    # neck + torso (round shoulders)
    p.rect(Bx((56, 72, 70, 90)), fill=skin)
    p.rect(Bx((38, 84, 86, 150)), fill=shirt, r=20)
    # apron: bib + skirt, straps, pocket
    p.stroke(X([(50, 96), (46, 86)]), 2.6)
    p.stroke(X([(76, 96), (80, 86)]), 2.6)
    apron_fill(p, X([(50, 94), (76, 94), (78, 112), (86, 112), (90, 164), (34, 164), (40, 112), (48, 112)]), apron)
    pocket_col = C('paper') if apron in ('teal', 'night') else C('ink')
    p.rect(Bx((52, 128, 72, 142)), line=pocket_col, lw=2.2, knock=False, r=2)
    p.stroke(X([(40, 112), (86, 112)]), 2.4)
    # near arm up to the tray at shoulder height
    p.tube(X([(80, 94), (100, 106), (110, 86)]), 10, shirt)
    p.ellipse(Bx((103, 78, 117, 92)), fill=skin, lw=2.6)
    # round tray (seen tilted)
    p.ellipse(Bx((82, 68, 134, 86)), fill=C('kraftDeep'), lw=3.2)
    p.ellipse(Bx((82, 63, 134, 81)), fill=C('paper'), lw=3.2)
    p.ellipse(Bx((90, 66, 126, 78)), line=C('ink', 0.55), lw=2.0, knock=False)
    # head, hair, face (facing right)
    p.ellipse(Bx((36, 38, 60, 74)), fill=hair)
    p.ellipse(Bx((33, 18, 53, 38)), fill=hair)
    p.ellipse(Bx((42, 30, 88, 76)), fill=skin)
    p.chord(Bx((38, 24, 92, 74)), 165, 345, fill=hair)
    p.dot(70 + ox, 54, 2.7)
    p.dot(81 + ox, 54, 2.7)
    p.arc(Bx((70, 54, 83, 66)), 25, 155, 2.4)
    p.tint('ellipse', Bx((80, 59, 88, 65)), C('tomato', 0.4))
    p.rect(Bx((48, 28, 58, 34)), fill=C('tomato'), lw=2.0, r=2)   # hair clip


def make_juno():
    for apron in APRONS:
        p = Print(JW * 2, JH)
        for fr in (0, 1):
            juno_frame(p, fr * JW, fr, apron)
        save(p.render(seed=20), f'juno_{apron}.png')


GW, GH = 144, 168
NECK = (72, 100)


def guest_base(p, skin, top, collar=None):
    p.rect((26, 98, 118, 196), fill=C(top), r=30)
    p.rect((64, 82, 80, 102), fill=C(skin))
    if collar:
        p.poly([(60, 98), (84, 98), (72, 116)], fill=C(collar))


def guest_face(p, skin, glasses=False):
    p.ellipse((46, 36, 98, 88), fill=C(skin))
    p.dot(62, 64, 2.8)
    p.dot(82, 64, 2.8)
    p.arc((65, 64, 79, 76), 25, 155, 2.4)
    p.tint('ellipse', (52, 68, 60, 74), C('tomato', 0.35))
    p.tint('ellipse', (84, 68, 92, 74), C('tomato', 0.35))
    if glasses:
        p.ellipse((53, 56, 70, 72), line=INK, lw=2.4, knock=False)
        p.ellipse((74, 56, 91, 72), line=INK, lw=2.4, knock=False)
        p.stroke([(70, 63), (74, 63)], 2.4)


def make_guests():
    specs = []
    # 0: short crop + glasses, leaf cardigan over a paper shirt
    def g0(p):
        guest_base(p, 'kraft', 'leaf', collar='paper')
        for y in (124, 144):
            p.dot(76, y, 3, C('butter'), plate='fill')
        guest_face(p, 'kraft', glasses=True)
        p.chord((44, 30, 100, 82), 180, 360, fill=C('night'))
        p.poly([(58, 40), (86, 34), (96, 50)], fill=C('night'), line=None)
    # 1: round puff hair, butter jumper with a ribbed collar
    def g1(p):
        p.ellipse((28, 12, 116, 84), fill=C('night'))
        guest_base(p, 'bakB', 'butter')
        p.arc((58, 92, 86, 110), 0, 180, 3.0)
        guest_face(p, 'bakB')
        p.chord((44, 22, 100, 70), 180, 360, fill=C('night'), line=None)
    # 2: long plum hair with a fringe, blue striped tee
    def g2(p):
        p.rect((40, 38, 104, 126), fill=C('plum'), r=26)
        torso = (26, 98, 118, 196)
        p.rect(torso, fill=C('harA'), r=30)

        def st(d, ss):
            for y in range(104, 200, 12):
                d.rectangle([0, y * ss, GW * ss, (y + 5) * ss], fill=C('paper'))
        p.pattern('rect', torso, st, r=30)
        p.rect((64, 82, 80, 102), fill=C('bakA'))
        p.rect((40, 92, 52, 130), fill=C('plum'), r=6)
        p.rect((92, 92, 104, 130), fill=C('plum'), r=6)
        guest_face(p, 'bakA')
        p.chord((42, 30, 102, 84), 185, 355, fill=C('plum'))
    # 3: tomato beanie with pompom, inkSoft hoodie with drawstrings
    def g3(p):
        p.ellipse((40, 86, 104, 112), fill=C('inkSoft'))
        guest_base(p, 'kraftDeep', 'inkSoft')
        p.stroke([(64, 104), (62, 130)], 2.6, C('paper'))
        p.stroke([(80, 104), (82, 130)], 2.6, C('paper'))
        guest_face(p, 'kraftDeep')
        p.chord((44, 22, 100, 76), 180, 360, fill=C('tomato'))
        p.rect((42, 42, 102, 54), fill=C('tomato'), r=4)
        for x in range(50, 100, 8):
            p.fstroke([(x, 44), (x, 52)], 1.6, C('paper', 0.6))
        p.ellipse((63, 8, 81, 26), fill=C('paper'))
    # 4: top bun, tomato scarf, green coat
    def g4(p):
        guest_base(p, 'kraft', 'garB')
        p.stroke([(72, 110), (72, 168)], 2.4)
        guest_face(p, 'kraft')
        p.ellipse((60, 12, 84, 36), fill=C('kraftDeep'))
        p.chord((44, 30, 100, 82), 180, 360, fill=C('kraftDeep'))
        p.ellipse((50, 90, 94, 108), fill=C('tomato'))
        p.rect((78, 100, 90, 134), fill=C('tomato'), r=3)
        p.fstroke([(80, 126), (88, 126)], 2.0, C('paper'))
    # 5: grey side hair, moustache, round glasses, plum cardigan
    def g5(p):
        guest_base(p, 'bakB', 'plum', collar='paper')
        for y in (124, 144):
            p.dot(76, y, 3, C('paper'), plate='fill')
        guest_face(p, 'bakB', glasses=True)
        p.ellipse((40, 46, 56, 74), fill=C('fouB'))
        p.ellipse((88, 46, 104, 74), fill=C('fouB'))
        p.chord((50, 30, 94, 58), 200, 340, fill=C('fouB'), line=None)
        p.ellipse((62, 70, 73, 76), fill=C('fouB'), lw=2.0)
        p.ellipse((71, 70, 82, 76), fill=C('fouB'), lw=2.0)
    for i, fn in enumerate((g0, g1, g2, g3, g4, g5)):
        p = Print(GW, GH)
        fn(p)
        save(p.render(seed=30 + i), f'guest_{i}.png')
    # VIP bow-tie overlay: same 144x168 frame, sits on any guest's neck
    p = Print(GW, GH)
    x, y = NECK
    p.poly([(x - 18, y - 9), (x - 18, y + 9), (x, y)], fill=C('butter'))
    p.poly([(x + 18, y - 9), (x + 18, y + 9), (x, y)], fill=C('butter'))
    p.ellipse((x - 5, y - 5, x + 5, y + 5), fill=C('butter'))
    save(p.render(seed=37), 'vip_bowtie.png')


def make_cat():
    CW, CH = 144, 120
    p = Print(CW * 2, CH)
    cream, ginger = C('paper'), C('bakA')
    # frame 0: sitting, facing right
    p.shadow_ellipse((32, 104, 106, 118))
    p.tube(bez((86, 108), (110, 106), (116, 86), (104, 74), 16), 9, ginger)
    p.ellipse((38, 56, 98, 112), fill=cream)
    for y in (70, 82):
        p.fstroke(quad((42, y), (52, y - 6), (60, y + 2)), 4, ginger)
    p.ellipse((50, 104, 66, 114), fill=cream, lw=2.6)
    p.ellipse((68, 104, 84, 114), fill=cream, lw=2.6)
    p.poly([(56, 38), (58, 12), (76, 28)], fill=ginger)
    p.poly([(80, 28), (96, 12), (98, 40)], fill=ginger)
    p.ellipse((50, 22, 102, 68), fill=cream)
    p.chord((50, 22, 102, 68), 200, 340, fill=ginger, line=None)
    p.dot(68, 46, 2.6)
    p.dot(84, 46, 2.6)
    p.poly([(74, 52), (78, 52), (76, 55)], fill=C('tomato'), line=None)
    p.arc((70, 52, 77, 59), 20, 160, 2.0)
    p.arc((75, 52, 82, 59), 20, 160, 2.0)
    for dy in (-2, 3):
        p.stroke([(88, 54 + dy), (100, 52 + dy * 1.6)], 1.4, C('ink', 0.7))
        p.stroke([(64, 54 + dy), (52, 52 + dy * 1.6)], 1.4, C('ink', 0.7))
    # frame 1: mid-hop to the right
    o = CW
    p.shadow_ellipse((o + 44, 106, o + 100, 116), a=0.12)
    p.tube(bez((o + 34, 58), (o + 18, 48), (o + 14, 34), (o + 20, 20), 16), 9, ginger)
    p.tube([(o + 40, 70), (o + 24, 88)], 9, cream)
    p.tube([(o + 92, 70), (o + 112, 84)], 9, cream)
    p.ellipse((o + 26, 44, o + 104, 82), fill=cream)
    for x in (44, 58, 72):
        p.fstroke(quad((o + x, 48), (o + x + 6, 56), (o + x, 64)), 4, ginger)
    p.poly([(o + 92, 22), (o + 96, 0), (o + 108, 16)], fill=ginger)
    p.poly([(o + 112, 16), (o + 126, 2), (o + 128, 26)], fill=ginger)
    p.ellipse((o + 86, 12, o + 134, 56), fill=cream)
    p.chord((o + 86, 12, o + 134, 56), 200, 340, fill=ginger, line=None)
    p.dot(o + 104, 34, 2.6)
    p.dot(o + 118, 34, 2.6)
    p.ellipse((o + 108, 40, o + 116, 48), line=INK, lw=2.0, knock=False)   # "mrrp" o-mouth
    save(p.render(seed=40), 'cat.png')


# =================================================================== food ===
def plate_base(p, b=(10, 40, 86, 80)):
    p.shadow_ellipse((b[0] + 4, b[1] + 10, b[2] + 2, b[3] + 6))
    p.ellipse(b, fill=C('paper'))
    x0, y0, x1, y1 = b
    p.ellipse((x0 + 10, y0 + 6, x1 - 10, y1 - 6), line=C('ink', 0.5), lw=1.8, knock=False)


def food_print():
    return Print(96, 96, k=3, lw=3.4, off=(3.6, 2.4))


def make_food():
    p = food_print()
    plate_base(p, (8, 34, 88, 78))
    save(p.render(seed=50), 'plate.png')

    # quick cup: takeaway coffee with a tomato sleeve
    p = food_print()
    p.shadow_ellipse((24, 76, 74, 92))
    body = [(28, 30), (68, 30), (63, 86), (33, 86)]
    p.poly(body, fill=C('paper'))
    p.poly([(30, 46), (66, 46), (64, 68), (32, 68)], fill=C('tomato'))
    p.ellipse((40, 51, 56, 63), fill=C('paper'), lw=2.4)
    p.rect((22, 22, 74, 32), fill=C('ink'), r=4)
    p.rect((32, 16, 64, 24), fill=C('ink'), r=3)
    p.stroke(bez((44, 12), (38, 6), (50, 2), (44, -6), 10), 2.6)
    p.stroke(bez((56, 12), (50, 6), (62, 2), (56, -6), 10), 2.6)
    save(p.render(seed=51), 'quick_cup.png')

    # noodles
    p = food_print()
    p.shadow_ellipse((14, 70, 86, 90))
    p.chord((12, 30, 84, 90), 0, 180, fill=C('tomato'))
    p.ellipse((12, 40, 84, 60), fill=C('paper'))
    p.ellipse((18, 43, 78, 58), fill=C('butter'), lw=2.2)
    for i in range(4):
        x = 24 + i * 12
        p.stroke(bez((x, 56), (x + 4, 46), (x - 2, 46), (x + 6, 44), 8), 2.0, C('ink', 0.7))
    p.dot(60, 49, 4.5, C('leaf'), plate='fill')
    p.stroke([(46, 50), (86, 14)], 3.4, C('kraftDeep'))
    p.stroke([(54, 52), (92, 22)], 3.4, C('kraftDeep'))
    p.stroke([(46, 50), (86, 14)], 1.6)
    p.stroke([(54, 52), (92, 22)], 1.6)
    p.fstroke([(22, 76), (74, 76)], 2.4, C('paper', 0.8))
    save(p.render(seed=52), 'dish_noodles.png')

    # croissant
    p = food_print()
    plate_base(p)
    segs = []
    for a, r in ((200, 8), (228, 12), (270, 16), (312, 12), (340, 8)):
        t = math.radians(a)
        segs.append(((48 + 27 * math.cos(t), 74 + 30 * math.sin(t)), r))
    for i in (0, 4, 1, 3, 2):
        (x, y), r = segs[i]
        p.ellipse((x - r, y - r * 0.85, x + r, y + r * 0.85), fill=C('butter'))
        p.fstroke(quad((x - r * 0.5, y - r * 0.1), (x, y - r * 0.55), (x + r * 0.5, y - r * 0.1)), 2.2, C('kraftDeep'))
    save(p.render(seed=53), 'dish_croissant.png')

    # fruit cup
    p = food_print()
    p.shadow_ellipse((22, 76, 76, 92))
    p.poly([(20, 38), (76, 38), (66, 86), (30, 86)], fill=C('paper'))
    for x, y, c in ((32, 40, 'tomato'), (48, 34, 'butter'), (64, 40, 'leaf'), (40, 30, 'leaf'), (58, 28, 'tomato')):
        p.ellipse((x - 10, y - 10, x + 10, y + 10), fill=C(c), lw=2.4)
    p.ellipse((20, 33, 76, 44), line=INK, lw=2.6, knock=False)
    for x, y, c in ((36, 62, 'tomato'), (52, 70, 'butter'), (60, 56, 'leaf')):
        p.dot(x, y, 6, C(c, 0.7), plate='fill')
    p.stroke([(28, 52), (34, 80)], 2.4, C('paper'))
    save(p.render(seed=54), 'dish_fruitCup.png')

    # toast with a butter pat
    p = food_print()
    plate_base(p)
    bread = [(24, 66), (24, 34)] + ell_pts(36, 30, 12, 10, n=12, a0=180, a1=270) + \
        ell_pts(60, 30, 12, 10, n=12, a0=270, a1=360) + [(72, 34), (72, 66)]
    p.poly(bread, fill=C('kraftDeep'))
    inner = [(30, 62), (30, 37)] + ell_pts(38, 34, 8, 6, n=10, a0=180, a1=270) + \
        ell_pts(58, 34, 8, 6, n=10, a0=270, a1=360) + [(66, 37), (66, 62)]
    p.poly(inner, fill=C('kraft'), line=None)
    p.rect((40, 42, 56, 54), fill=C('butter'), lw=2.4, r=2)
    p.fstroke([(42, 45), (50, 45)], 1.8, C('paper'))
    save(p.render(seed=55), 'dish_toast.png')

    # soup
    p = food_print()
    p.shadow_ellipse((14, 70, 86, 90))
    p.chord((12, 30, 84, 90), 0, 180, fill=C('paper'))
    p.fstroke(quad((18, 70), (48, 82), (78, 70)), 3, C('tomato', 0.7))
    p.ellipse((12, 40, 84, 60), fill=C('paper'))
    p.ellipse((18, 43, 78, 58), fill=C('tomato'), lw=2.2)
    p.dot(38, 49, 3, C('paper', 0.8), plate='fill')
    p.dot(52, 52, 2.4, C('leaf'), plate='fill')
    p.stroke([(56, 48), (84, 22)], 4.6, C('inkSoft'))
    p.ellipse((50, 44, 62, 54), fill=C('inkSoft'), lw=2.2)
    for x in (32, 46):
        p.stroke(bez((x, 36), (x - 5, 28), (x + 5, 22), (x, 14), 10), 2.2, C('ink', 0.8))
    save(p.render(seed=56), 'dish_soup.png')

    # cake slice
    p = food_print()
    plate_base(p)
    p.poly([(20, 52), (64, 66), (64, 44), (20, 34)], fill=C('paper'))
    p.poly([(64, 66), (80, 52), (80, 32), (64, 44)], fill=C('kraft'))
    p.poly([(20, 34), (64, 44), (80, 32), (40, 24)], fill=C('paper'))
    p.poly([(20, 43), (64, 55), (64, 49), (20, 38)], fill=C('butter'), line=None)
    p.fstroke([(64, 55), (80, 43)], 3, C('butter'))
    p.ellipse((44, 18, 60, 34), fill=C('tomato'), lw=2.4)
    p.stroke([(52, 19), (55, 13)], 2.0, C('leaf'))
    save(p.render(seed=57), 'dish_cake.png')


DISHES = ['noodles', 'croissant', 'fruitCup', 'toast', 'soup', 'cake']


# ================================================================== icons ===
class Icon:
    """One-ink teal stroke icon, 96x96, ~2.5 dp stroke."""

    def __init__(self, size=96, ss=4, lw=7.0):
        self.s, self.ss, self.lw = size, ss, lw
        self.img = Image.new('RGBA', (size * ss, size * ss), CLEAR)
        self.d = ImageDraw.Draw(self.img)

    def _P(self, pts):
        return [(x * self.ss, y * self.ss) for x, y in pts]

    def _B(self, b):
        return [b[0] * self.ss, b[1] * self.ss, b[2] * self.ss, b[3] * self.ss]

    def line(self, pts, lw=None, closed=False):
        w = int((lw or self.lw) * self.ss)
        pts = list(pts) + ([pts[0]] if closed else [])
        P = self._P(pts)
        self.d.line(P, fill=INK, width=w, joint='curve')
        r = w / 2
        for x, y in P:
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=INK)

    def ellipse(self, b, knock=True, lw=None, fill=False):
        if knock:
            self.d.ellipse(self._B(b), fill=CLEAR)
        if fill:
            self.d.ellipse(self._B(b), fill=INK)
        else:
            self.line(ell_pts((b[0] + b[2]) / 2, (b[1] + b[3]) / 2, (b[2] - b[0]) / 2, (b[3] - b[1]) / 2, n=72), lw)

    def rrect(self, b, r, knock=True, lw=None):
        w = int((lw or self.lw) * self.ss)
        if knock:
            self.d.rounded_rectangle(self._B(b), radius=r * self.ss, fill=CLEAR)
        hw = w / 2 / self.ss
        bb = (b[0] - hw, b[1] - hw, b[2] + hw, b[3] + hw)
        self.d.rounded_rectangle(self._B(bb), radius=(r + hw) * self.ss, outline=INK, width=w)

    def poly(self, pts, knock=True, lw=None):
        if knock:
            self.d.polygon(self._P(pts), fill=CLEAR)
        self.line(pts, lw, closed=True)

    def dot(self, x, y, r):
        self.d.ellipse(self._B((x - r, y - r, x + r, y + r)), fill=INK)

    def arc(self, cx, cy, rx, ry, a0, a1, lw=None):
        self.line(ell_pts(cx, cy, rx, ry, n=48, a0=a0, a1=a1), lw)

    def save(self, name):
        img = self.img.resize((self.s, self.s), Image.LANCZOS)
        return save(img, f'icons/{name}.png')


def make_icons():
    I = Icon()
    I.rrect((12, 22, 84, 66), 10)
    for x in (20, 40, 60):
        I.rrect((x, 30, x + 12, 42), 2, lw=5)
    I.line([(12, 52), (84, 52)], lw=5)
    I.ellipse((18, 58, 38, 78))
    I.ellipse((58, 58, 78, 78))
    I.save('bus')

    I = Icon()
    I.poly([(22, 44), (24, 14), (42, 30), (54, 30), (72, 14), (74, 44)])
    I.ellipse((20, 26, 76, 80))
    I.dot(38, 52, 4)
    I.dot(58, 52, 4)
    I.line([(44, 62), (48, 66), (52, 62)], lw=4)
    for dy in (0, 8):
        I.line([(8, 58 + dy), (26, 60 + dy)], lw=3.5)
        I.line([(88, 58 + dy), (70, 60 + dy)], lw=3.5)
    I.save('cat')

    I = Icon()
    I.line(ell_pts(42, 40, 26, 34, n=40, a0=0, a1=180) + [(16, 40), (68, 40)], closed=False)
    I.line([(16, 40), (68, 40)])
    I.arc(70, 54, 10, 10, -80, 100)
    I.line([(10, 82), (80, 82)])
    for x in (32, 50):
        I.line(bez((x, 30), (x - 5, 22), (x + 5, 16), (x, 8), 10), lw=5)
    I.save('cup')

    I = Icon()
    I.poly(blob(48, 66, 36, 16, seed=9, wob=0.08, n=48))
    I.poly([(48, 10)] + ell_pts(48, 34, 10, 10, n=20, a0=-30, a1=210)[::1] + [(48, 10)])
    I.save('puddle')

    I = Icon()
    I.poly([(12, 30), (12, 66), (44, 48)])
    I.poly([(84, 30), (84, 66), (52, 48)])
    I.ellipse((40, 40, 56, 56))
    I.save('vip')

    I = Icon()
    I.line([(14, 16), (82, 16), (90, 40), (6, 40), (14, 16)])
    for i in range(4):
        x0 = 6 + i * 21
        I.arc(x0 + 10.5, 40, 10.5, 9, 0, 180, lw=6)
    I.line([(16, 52), (16, 86)])
    I.line([(80, 52), (80, 86)])
    I.line([(10, 86), (86, 86)])
    I.save('dessert')

    I = Icon()
    I.ellipse((12, 26, 84, 50))
    I.line([(48, 50), (48, 78)])
    I.line([(30, 80), (66, 80)])
    I.save('table')

    I = Icon()
    I.arc(48, 40, 18, 22, 180, 360)
    I.line([(30, 40), (30, 44)])
    I.line([(66, 40), (66, 44)])
    I.rrect((18, 44, 78, 84), 8)
    I.dot(48, 60, 5)
    I.line([(48, 60), (48, 72)], lw=5)
    I.save('padlock')

    I = Icon()
    I.rrect((26, 20, 40, 76), 4)
    I.rrect((56, 20, 70, 76), 4)
    I.save('pause')

    I = Icon()
    I.line([(22, 48), (76, 48)])
    I.line([(44, 24), (20, 48), (44, 72)])
    I.save('back')

    I = Icon()
    I.poly([(12, 38), (28, 38), (48, 20), (48, 76), (28, 58), (12, 58)])
    I.arc(52, 48, 14, 16, -50, 50, lw=6)
    I.arc(52, 48, 28, 30, -50, 50, lw=6)
    I.save('sound')

    I = Icon()
    I.ellipse((14, 60, 36, 80))
    I.ellipse((54, 54, 76, 74))
    I.line([(36, 70), (36, 22), (76, 14), (76, 64)])
    I.line([(36, 34), (76, 26)])
    I.save('music')

    I = Icon()
    I.rrect((32, 14, 64, 82), 7)
    I.line([(42, 72), (54, 72)], lw=5)
    I.line([(20, 30), (12, 38), (20, 48), (12, 58), (20, 66)], lw=5)
    I.line([(76, 30), (84, 38), (76, 48), (84, 58), (76, 66)], lw=5)
    I.save('vibration')

    I = Icon()
    I.ellipse((46, 26, 84, 64))
    I.line([(10, 34), (34, 34)])
    I.line([(18, 46), (38, 46)])
    I.line([(10, 58), (34, 58)])
    I.line([(54, 78), (78, 78)], lw=5)
    I.save('motion')

    I = Icon()
    I.poly(ell_pts(48, 48, 24, 34, rot=35, n=48)[:-1])
    I.line(bez((34, 28), (52, 38), (44, 58), (62, 68), 16), lw=5)
    I.save('bean')

    I = Icon()
    I.ellipse((8, 40, 88, 72))
    I.ellipse((28, 48, 68, 64), lw=5)
    I.save('saucer')

    I = Icon()
    I.ellipse((10, 30, 44, 64))
    I.dot(27, 47, 5)
    I.line([(44, 47), (86, 47)])
    I.line([(72, 47), (72, 62)])
    I.line([(84, 47), (84, 58)])
    I.save('key')

    I = Icon()
    I.rrect((24, 18, 72, 78), 2)
    I.line(zigzag(24, 72, 18, 8, 6, up=True), lw=4)
    I.line(zigzag(24, 72, 78, 8, 6), lw=4)
    I.ellipse((38, 36, 58, 56), lw=5)
    I.line([(32, 66), (64, 66)], lw=4)
    I.save('sachet')

    I = Icon()
    I.line([(48, 50), (48, 86)])
    I.ellipse((28, 12, 68, 52))
    I.dot(40, 26, 4)
    I.save('pin')

    I = Icon()
    wire = bez((6, 18), (30, 44), (66, 44), (90, 18), 24)
    I.line(wire, lw=5)
    for t in (0.2, 0.5, 0.8):
        x, y = wire[int(t * 24)]
        I.line([(x, y), (x, y + 8)], lw=5)
        I.poly(ell_pts(x, y + 20, 9, 12, n=28)[:-1])
    I.save('lights')

    I = Icon()
    I.poly([(22, 70), (64, 28), (78, 42), (36, 84)])
    I.line([(54, 38), (68, 52)], lw=5)
    I.line(bez((12, 30), (24, 14), (34, 34), (46, 16), 16), lw=5)
    I.save('chalk')

    # dish icons
    I = Icon()
    I.line(ell_pts(48, 50, 36, 32, n=40, a0=0, a1=180))
    I.line([(12, 50), (84, 50)])
    for x in (30, 44, 58):
        I.line(bez((x, 50), (x - 4, 40), (x + 6, 36), (x + 2, 28), 10), lw=5)
    I.line([(56, 40), (86, 10)], lw=5)
    I.line([(66, 44), (90, 22)], lw=5)
    I.save('dish_noodles')

    I = Icon()
    pts = ell_pts(48, 64, 40, 34, n=36, a0=200, a1=340) + ell_pts(48, 64, 18, 16, n=24, a0=340, a1=200)[::1]
    I.poly(pts)
    for a in (238, 270, 302):
        r = math.radians(a)
        I.line([(48 + 20 * math.cos(r), 64 + 18 * math.sin(r)), (48 + 36 * math.cos(r), 64 + 31 * math.sin(r))], lw=5)
    I.save('dish_croissant')

    I = Icon()
    I.poly([(16, 40), (80, 40), (68, 84), (28, 84)])
    I.ellipse((22, 18, 44, 40))
    I.ellipse((48, 14, 72, 38))
    I.line([(60, 14), (66, 4)], lw=5)
    I.save('dish_fruitCup')

    I = Icon()
    I.line([(20, 82), (20, 34)] + ell_pts(34, 30, 14, 14, n=14, a0=180, a1=270) +
           ell_pts(62, 30, 14, 14, n=14, a0=270, a1=360) + [(76, 34), (76, 82), (20, 82)])
    I.rrect((36, 46, 60, 64), 3, lw=5)
    I.save('dish_toast')

    I = Icon()
    I.line(ell_pts(48, 52, 38, 30, n=40, a0=0, a1=180))
    I.line([(10, 52), (86, 52)])
    I.line([(64, 52), (88, 22)], lw=5)
    for x in (30, 46):
        I.line(bez((x, 42), (x - 5, 32), (x + 5, 26), (x, 14), 10), lw=5)
    I.save('dish_soup')

    I = Icon()
    I.poly([(12, 50), (12, 80), (84, 80), (84, 50), (60, 30)])
    I.line([(12, 50), (84, 50)])
    I.line([(12, 64), (84, 64)], lw=5)
    I.ellipse((52, 12, 72, 32))
    I.save('dish_cake')


# =================================================================== Pass ===
def make_pass_bg(grain):
    W, H = 1080, 1920
    p = Print(W, H, k=3, ss=2, lw=3.0, off=(4.5, 3.0))
    p.rect((0, 0, W, H), fill=C('paper'), line=None)
    # subway tiles: 3:1 bricks printed in teal line
    tw, th = 144, 54
    for row, y in enumerate(range(0, H, th)):
        sx = -(tw // 2) if row % 2 else 0
        for x in range(sx, W, tw):
            p.rect((x + 4, y + 4, x + tw - 4, y + th - 4), line=C('ink', 0.30), lw=2.4, knock=False, r=8)
            p.fstroke([(x + 14, y + 12), (x + 40, y + 12)], 2.6, C('fouA', 0.9))
    # heat lamps: two hoods at the very top edge
    for cx in (300, 780):
        p.poly([(cx - 70, -10), (cx + 70, -10), (cx + 100, 52), (cx - 100, 52)], fill=C('ink'))
        p.chord((cx - 54, 30, cx + 54, 86), 0, 180, fill=C('butter'), lw=3)
        p.stroke([(cx, -10), (cx, -40)], 6)
    # steel rails at 26 % and 62 % with brackets and a soft ink shadow
    for fy in (0.26, 0.62):
        y = int(H * fy)
        p.shadow_ellipse((-40, y + 14, W + 40, y + 44), a=0.12)
        for bx in (90, W // 2, W - 90):
            p.rect((bx - 14, y - 20, bx + 14, y + 40), fill=C('inkSoft'), r=4)
        p.rect((-10, y - 14, W + 10, y + 18), fill=C('fouB'), r=6)
        p.fstroke([(0, y - 6), (W, y - 6)], 4, C('paper'))
        p.fstroke([(0, y + 10), (W, y + 10)], 3, C('inkSoft', 0.4))
    # pass shelf at the foot (footer band)
    y = int(H * 0.935)
    p.rect((-10, y, W + 10, H + 10), fill=C('fouB'), line=INK)
    p.fstroke([(0, y + 10), (W, y + 10)], 4, C('paper'))
    img = p.render(texture=0.03, seed=60).convert('RGBA')
    # heat-lamp warm light falloff (the only gradient: real light)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    glow = np.zeros((H, W), np.float32)
    for cx in (300, 780):
        d = np.sqrt(((xx - cx) / 1.25) ** 2 + (yy - 60) ** 2)
        glow = np.maximum(glow, np.clip(1 - d / 980.0, 0, 1) ** 2.2)
    a = np.asarray(img, dtype=np.float32)
    warm = np.array(C('butter')[:3], np.float32)
    k = (glow * 0.42)[..., None]
    a[..., :3] = a[..., :3] * (1 - k) + (a[..., :3] * warm / 255.0) * k + warm * k * 0.25
    img = Image.fromarray(np.clip(a, 0, 255).astype('uint8'), 'RGBA')
    img = multiply_grain(img, grain, 0.07).convert('RGB')
    save(img, 'pass_bg.png')


def make_ticket_back(grain):
    p = Print(300, 500, k=2, ss=3, lw=2.6, off=(3, 2))
    body = [(0, 0), (300, 0)] + zigzag(300, 0, 486, 18, 12)[::1]
    pts = [(0, 0), (300, 0), (300, 486)] + zigzag(0, 300, 486, 18, 12)[::-1][1:] + [(0, 486)]
    p.poly(pts, fill=C('kraft'), line=None)
    p.fstroke([(0, 168), (300, 168)], 2.4, C('kraftDeep'))
    p.fstroke([(0, 172), (300, 172)], 1.6, C('paper', 0.5))
    for y in range(230, 460, 36):
        p.fstroke([(34, y), (266, y)], 2.0, C('kraftDeep', 0.55))
    p.text((150, 96), 'TRAYWAY', FONT_COND, 46, C('kraftDeep'))
    p.text((150, 136), 'KITCHEN PASS', FONT_SB, 16, C('kraftDeep'))
    img = multiply_grain(p.render(texture=0.04, seed=61), grain, 0.12)
    save(img, 'ticket_back.png')


def make_clip():
    p = Print(90, 60, k=2, lw=2.6, off=(3, 2))
    p.shadow_ellipse((18, 44, 74, 58), a=0.15)
    p.rect((14, 4, 76, 34), fill=C('kraftDeep'), r=6)
    p.fstroke([(20, 10), (70, 10)], 2.4, C('kraft'))
    p.ellipse((32, 26, 58, 52), fill=C('fouB'))
    p.fstroke(quad((38, 34), (44, 30), (50, 32)), 2.4, C('paper'))
    save(p.render(seed=62), 'clip.png')


def make_bus():
    p = Print(240, 150, k=2, lw=3.0, off=(3, 2))
    p.shadow_ellipse((14, 122, 230, 146))
    p.rect((12, 22, 226, 120), fill=C('tomato'), r=18)
    p.rect((30, 12, 190, 24), fill=C('paper'), r=4)
    for i in range(5):
        x = 24 + i * 32
        p.rect((x, 36, x + 24, 64), fill=C('paper'), r=5)
        p.ellipse((x + 6, 48, x + 18, 60), fill=C('ink', 0.85), line=None)
        p.chord((x + 4, 56, x + 20, 72), 180, 360, fill=C('ink', 0.85), line=None)
    p.rect((188, 34, 220, 72), fill=C('paper'), r=6)
    p.rect((168, 76, 186, 112), fill=C('paper'), r=3)
    p.stroke([(177, 76), (177, 112)], 2.4)
    p.text((92, 90), 'TOUR', FONT_COND, 30, C('paper'))
    p.fstroke([(12, 104), (226, 104)], 4, C('paper'))
    p.ellipse((212, 86, 228, 100), fill=C('butter'), lw=2.6)
    p.arc((198, 74, 214, 86), 20, 160, 2.4)
    for cx in (62, 182):
        p.ellipse((cx - 20, 102, cx + 20, 142), fill=C('night'))
        p.ellipse((cx - 8, 114, cx + 8, 130), fill=C('fouB'), lw=2.4)
    save(p.render(seed=63), 'bus.png')


def make_string_lights():
    W, H = 600, 80
    p = Print(W, H, k=2, lw=2.6, off=(3, 2))
    wire = []
    for s in (0, 300):
        seg = quad((s, 8), (s + 150, 52), (s + 300, 8), 40)
        wire += seg if not wire else seg[1:]
    bulbs = []
    for i, x in enumerate(range(25, 600, 50)):
        j = min(range(len(wire)), key=lambda t: abs(wire[t][0] - x))
        bulbs.append((x, wire[j][1], ['butter', 'paper', 'tomato'][i % 3]))
    glow = Image.new('RGBA', (W * p.ss, H * p.ss), CLEAR)
    gd = ImageDraw.Draw(glow)
    for x, y, c in bulbs:
        r = 18 * p.ss
        gd.ellipse([x * p.ss - r, (y + 18) * p.ss - r, x * p.ss + r, (y + 18) * p.ss + r], fill=C('butter', 0.55))
    glow = glow.filter(ImageFilter.GaussianBlur(9 * p.ss))
    p.shadow.alpha_composite(glow)
    p.stroke(wire, 2.6)
    for x, y, c in bulbs:
        p.rect((x - 5, y, x + 5, y + 9), fill=C('ink'), lw=2.0, r=2)
        p.poly(ell_pts(x, y + 19, 8, 11, n=24)[:-1], fill=C(c), lw=2.4)
        p.dot(x - 3, y + 15, 2.0, C('paper', 0.9), plate='fill')
    save(p.render(seed=64), 'string_lights.png')


def make_tin(grain):
    S = 900
    p = Print(S, S, k=3, ss=3, lw=5.0, off=(4.5, 3.0))
    p.shadow_ellipse((40, 60, 880, 892), a=0.18)
    p.ellipse((20, 20, 880, 880), fill=C('tomato'))
    p.ellipse((96, 96, 804, 804), fill=C('fouB'))
    p.ellipse((118, 118, 782, 782), fill=C('fouA'), line=None)
    p.chord((96, 96, 804, 804), 200, 340, fill=C('fouB'), line=None)
    p.ellipse((140, 140, 760, 760), fill=C('paper'))
    p.ellipse((170, 170, 730, 730), line=C('ink', 0.25), lw=3, knock=False)
    p.fstroke(ell_pts(450, 450, 405, 405, n=8, a0=205, a1=235), 7, C('paper', 0.8))
    img = p.render(texture=0.04, seed=65)
    # printed lettering around the rim (paper ink on the tomato band)
    unit = 'TRAYWAY  ·  CAFÉ SUGAR  ·  ROOFTOP TERRACE  ·  '
    f = font(FONT_COND, 40)
    R = 372
    circ = 2 * math.pi * R
    reps = max(1, int(circ // sum(f.getlength(ch) for ch in unit)))
    text = unit * reps
    widths = [f.getlength(ch) for ch in text]
    stretch = circ / sum(widths)
    letters = Image.new('RGBA', (S, S), CLEAR)
    acc = 0.0
    for ch, w in zip(text, widths):
        w *= stretch
        a = math.radians(-90 + (acc + w / 2) / circ * 360)
        acc += w
        g = Image.new('RGBA', (60, 60), CLEAR)
        ImageDraw.Draw(g).text((30, 30), ch, font=f, fill=C('paper'), anchor='mm')
        g = g.rotate(-math.degrees(a) - 90, resample=Image.BICUBIC)
        letters.alpha_composite(g, (int(450 + R * math.cos(a) - 30), int(450 + R * math.sin(a) - 30)))
    img.alpha_composite(letters)
    img = multiply_grain(img, grain, 0.06)
    save(img, 'tin.png')


# ================================================================ sachets ===
SACHETS = ['first_plate', 'full_tray', 'streak5', 'streak8', 'bus6', 'no_huffs', 'cat_friend', 'cups10', 'vip10',
           'bakery', 'fountain', 'garden', 'harbor', 'saucers30', 'saucers129', 'night1000', 'regular7', 'kitted']
SACHET_INK = ['tomato', 'butter', 'tomato', 'tomato', 'tomato', 'leaf', 'butter', 'tomato', 'butter',
              'bakA', 'fouB', 'garA', 'harA', 'butter', 'butter', 'ink', 'leaf', 'plum']


def sachet_motif(p, sid, cx, cy):
    t, b, pa = C('tomato'), C('butter'), C('paper')
    if sid == 'first_plate':
        p.ellipse((cx - 36, cy - 16, cx + 36, cy + 22), fill=pa)
        p.ellipse((cx - 22, cy - 8, cx + 22, cy + 14), line=C('ink', 0.5), lw=2.2, knock=False)
        p.text((cx, cy + 2), '1', FONT_COND, 30, t)
    elif sid == 'full_tray':
        p.ellipse((cx - 40, cy - 6, cx + 40, cy + 24), fill=C('kraftDeep'))
        p.ellipse((cx - 40, cy - 12, cx + 40, cy + 18), fill=pa)
        for dx in (-20, 0, 20):
            p.ellipse((cx + dx - 11, cy - 18, cx + dx + 11, cy), fill=[t, b, C('leaf')][(dx + 20) // 20])
    elif sid in ('streak5', 'streak8'):
        fl = [(cx, cy - 40)] + bez((cx, cy - 40), (cx + 34, cy - 6), (cx + 30, cy + 30), (cx, cy + 30), 12)[1:] + \
            bez((cx, cy + 30), (cx - 30, cy + 30), (cx - 30, cy - 4), (cx - 10, cy - 16), 12)[1:]
        p.poly(fl, fill=t)
        p.poly([(cx, cy - 6), (cx + 14, cy + 12), (cx + 8, cy + 26), (cx - 8, cy + 26), (cx - 12, cy + 12)], fill=b, line=None)
        p.text((cx, cy + 16), sid[-1], FONT_COND, 26, C('night'))
    elif sid == 'bus6':
        p.rect((cx - 40, cy - 20, cx + 40, cy + 16), fill=t, r=8)
        for i in range(3):
            p.rect((cx - 32 + i * 20, cy - 12, cx - 18 + i * 20, cy), fill=pa, lw=2.2, r=2)
        p.rect((cx + 26, cy - 12, cx + 36, cy + 2), fill=pa, lw=2.2, r=2)
        for dx in (-22, 22):
            p.ellipse((cx + dx - 9, cy + 8, cx + dx + 9, cy + 26), fill=C('night'))
        p.text((cx, cy - 34), '6', FONT_COND, 22, C('ink'))
    elif sid == 'no_huffs':
        p.ellipse((cx - 34, cy - 34, cx + 34, cy + 34), fill=b)
        p.dot(cx - 12, cy - 6, 4)
        p.dot(cx + 12, cy - 6, 4)
        p.arc((cx - 16, cy - 8, cx + 16, cy + 20), 20, 160, 3.4)
    elif sid == 'cat_friend':
        p.poly([(cx - 30, cy - 10), (cx - 26, cy - 44), (cx - 6, cy - 24)], fill=C('bakA'))
        p.poly([(cx + 30, cy - 10), (cx + 26, cy - 44), (cx + 6, cy - 24)], fill=C('bakA'))
        p.ellipse((cx - 34, cy - 30, cx + 34, cy + 30), fill=pa)
        p.chord((cx - 34, cy - 30, cx + 34, cy + 30), 210, 330, fill=C('bakA'), line=None)
        p.dot(cx - 12, cy, 3.4)
        p.dot(cx + 12, cy, 3.4)
        p.poly([(cx - 4, cy + 8), (cx + 4, cy + 8), (cx, cy + 13)], fill=t, line=None)
    elif sid == 'cups10':
        p.poly([(cx - 22, cy - 26), (cx + 22, cy - 26), (cx + 16, cy + 34), (cx - 16, cy + 34)], fill=pa)
        p.poly([(cx - 20, cy - 8), (cx + 20, cy - 8), (cx + 18, cy + 14), (cx - 18, cy + 14)], fill=t)
        p.rect((cx - 28, cy - 34, cx + 28, cy - 24), fill=C('ink'), r=3)
        p.text((cx, cy + 3), '10', FONT_COND, 18, pa)
    elif sid == 'vip10':
        p.poly([(cx - 40, cy - 20), (cx - 40, cy + 20), (cx, cy)], fill=b)
        p.poly([(cx + 40, cy - 20), (cx + 40, cy + 20), (cx, cy)], fill=b)
        p.ellipse((cx - 10, cy - 10, cx + 10, cy + 10), fill=b)
    elif sid == 'bakery':
        segs = [((cx - 26, cy + 6), 12), ((cx - 14, cy - 4), 14), ((cx, cy - 8), 16), ((cx + 14, cy - 4), 14), ((cx + 26, cy + 6), 12)]
        for (x, y), r in segs:
            p.ellipse((x - r, y - r * 0.8, x + r, y + r * 0.8), fill=b)
    elif sid == 'fountain':
        p.ellipse((cx - 40, cy + 8, cx + 40, cy + 30), fill=C('harA'))
        p.rect((cx - 6, cy - 16, cx + 6, cy + 16), fill=pa)
        p.ellipse((cx - 22, cy - 22, cx + 22, cy - 10), fill=C('harA'))
        for s in (-1, 1):
            p.stroke(quad((cx, cy - 26), (cx + s * 26, cy - 46), (cx + s * 34, cy + 6)), 2.6, C('ink', 0.8))
    elif sid == 'garden':
        p.chord((cx - 40, cy - 36, cx + 40, cy + 20), 180, 360, fill=C('leaf'))
        p.stroke([(cx, cy - 8), (cx, cy + 30)], 3)
        p.arc((cx, cy + 22, cx + 14, cy + 36), 0, 180, 3)
        for x, y in ((cx - 30, cy + 8), (cx + 30, cy + 2), (cx - 16, cy + 24)):
            p.poly([(x, y - 8)] + ell_pts(x, y, 5, 5, n=10, a0=-20, a1=200)[1:], fill=C('harA'), lw=2.0)
    elif sid == 'harbor':
        p.ellipse((cx - 10, cy - 40, cx + 10, cy - 20), line=INK, lw=4, knock=False)
        p.stroke([(cx, cy - 20), (cx, cy + 34)], 5)
        p.stroke([(cx - 20, cy - 10), (cx + 20, cy - 10)], 5)
        p.arc((cx - 32, cy - 2, cx + 32, cy + 38), 10, 170, 5, C('ink'))
        p.fstroke(ell_pts(cx, cy + 18, 32, 20, n=24, a0=10, a1=170), 9, C('harA'))
    elif sid == 'saucers30':
        for i in range(4):
            y = cy + 22 - i * 14
            p.ellipse((cx - 36, y - 9, cx + 36, y + 9), fill=[b, t, b, t][i])
        p.text((cx, cy - 36), '30', FONT_COND, 22, C('ink'))
    elif sid == 'saucers129':
        p.rect((cx - 40, cy - 40, cx + 40, cy + 36), fill=C('kraft'), r=4)
        for y in (cy - 14, cy + 12):
            p.stroke([(cx - 40, y), (cx + 40, y)], 3)
        for row, y in enumerate((cy - 22, cy + 4, cy + 28)):
            for i in range(3):
                x = cx - 24 + i * 24
                p.ellipse((x - 10, y - 4, x + 10, y + 4), fill=b if (i + row) % 2 == 0 else t, lw=2.0)
    elif sid == 'night1000':
        p.ellipse((cx - 32, cy - 32, cx + 32, cy + 32), fill=b)
        p.ellipse((cx - 14, cy - 40, cx + 46, cy + 22), fill=C(SACHET_INK[15]), line=None)
        for x, y in ((cx + 22, cy + 22), (cx + 34, cy - 30), (cx - 30, cy + 30)):
            p.dot(x, y, 3, pa, plate='fill')
    elif sid == 'regular7':
        p.rect((cx - 34, cy - 30, cx + 34, cy + 34), fill=pa, r=4)
        p.rect((cx - 34, cy - 30, cx + 34, cy - 14), fill=t, r=4)
        for x in (cx - 18, cx + 18):
            p.stroke([(x, cy - 38), (x, cy - 24)], 4)
        p.text((cx, cy + 12), '7', FONT_COND, 34, C('ink'))
    elif sid == 'kitted':
        p.poly([(cx - 40, cy + 20), (cx - 40, cy - 6), (cx - 12, cy - 14), (cx + 6, cy + 2), (cx + 40, cy + 8), (cx + 40, cy + 20)], fill=t)
        p.rect((cx - 42, cy + 18, cx + 42, cy + 28), fill=pa, r=3)
        for x in (cx - 24, cx - 14, cx - 4):
            p.stroke([(x, cy - 6), (x + 6, cy - 2)], 2.4, C('paper'))


def make_sachets():
    for sid, band in zip(SACHETS, SACHET_INK):
        p = Print(180, 240, k=3, lw=3.2, off=(4, 2.6))
        p.shadow_ellipse((20, 214, 164, 238), a=0.12)
        body = [(16, 30), (164, 30), (164, 210), (16, 210)]
        top = [(16, 30)] + zigzag(16, 164, 8, 9, -0.1, up=False)[0:0] + [(164, 30)]
        outline = zigzag(16, 164, 12, 9.25, 5, up=True) + [(164, 228)] + zigzag(164, 16, 228, 9.25, 5)[1:] + [(16, 12)]
        p.poly(outline, fill=C('paper'))
        # crimped ends printed in the sachet's ink with crimp lines
        for y0, y1 in ((8, 34), (206, 232)):
            def crimp(d, ss, y0=y0, y1=y1):
                d.rectangle([0, y0 * ss, 180 * ss, y1 * ss], fill=C(band))
                for x in range(20, 164, 6):
                    d.line([(x * ss, (y0 + 4) * ss), (x * ss, (y1 - 4) * ss)], fill=C('paper', 0.35), width=int(1.6 * ss))
            p.pattern('poly', outline, crimp)
        p.stroke([(16, 34), (164, 34)], 2.4)
        p.stroke([(16, 206), (164, 206)], 2.4)
        p.text((90, 54), 'SUGAR', FONT_COND, 16, C('inkSoft'))
        p.ellipse((32, 72, 148, 188), fill=None, line=C('ink', 0.35), lw=2.2, knock=False)
        sachet_motif(p, sid, 90, 130)
        save(p.render(seed=70 + SACHETS.index(sid)), f'sachet_{sid}.png')


# ======================================================== terrace tickets ===
LAYOUTS = {
    'bakery': ['###H###', '...S...', '.......', '.T...T.', '.......', '..#.#..', '.......', '.T...T.', '.......', '..T#T..'],
    'fountain': ['###H###', '...S...', '.T...T.', '...#...', '.T.#.T.', '...#...', '.T...T.', '.......', 'T.....T', '...T...'],
    'garden': ['###H###', '...S...', '.T.~.T.', '..~.~..', 'T.....T', '.#.~.#.', 'T..~..T', '..~.~..', '.T...T.', '...T...'],
    'harbor': ['#H###D#', '.S.....', '.T...T.', '.......', 'T.#.#.T', '.......', '.T.~.T.', '...#...', 'T.....T', '..T.T..'],
}


def read_layouts():
    """Prefer the source of truth in lib/data/layouts.dart (layout A strings)."""
    path = os.path.join(ROOT, 'lib', 'data', 'layouts.dart')
    out = dict(LAYOUTS)
    try:
        import re
        src = open(path, encoding='utf-8').read()
        for t in LAYOUTS:
            m = re.search(r"'%s_a':\s*\[([^\]]*)\]" % t, src)
            if m:
                rows = re.findall(r"'([^']*)'", m.group(1))
                if len(rows) == 10 and all(len(r) == 7 for r in rows):
                    out[t] = rows
    except OSError:
        pass
    return out


def make_terrace_tickets():
    lay = read_layouts()
    for t, rows in lay.items():
        a, b = FLOORS[t]
        p = Print(240, 180, k=2, lw=1.8, off=(1.8, 1.2))
        cw, ch = 16.0, 13.76
        x0, y0 = 120 - 3.5 * cw, 90 - 5 * ch + 2
        p.shadow_ellipse((x0 - 6, y0 + 10 * ch - 4, x0 + 7 * cw + 6, y0 + 10 * ch + 10), a=0.14)
        p.rect((x0, y0, x0 + 7 * cw, y0 + 10 * ch), fill=C(a))
        for r, row in enumerate(rows):
            for c, ch_ in enumerate(row):
                x, y = x0 + c * cw, y0 + r * ch
                if (r + c) % 2:
                    p.rect((x, y, x + cw, y + ch), fill=C(b), line=None)
        for r, row in enumerate(rows):
            for c, k in enumerate(row):
                x, y = x0 + c * cw, y0 + r * ch
                mx, my = x + cw / 2, y + ch / 2
                if k == '#':
                    p.rect((x + 1.5, y + 3, x + cw - 1.5, y + ch - 0.5), fill=C('kraft'), lw=1.4, r=1.5)
                    p.ellipse((mx - 6, y - 3, mx + 6, y + 8), fill=C('leaf'), lw=1.4)
                elif k == 'H':
                    p.rect((x + 0.5, y + 1, x + cw - 0.5, y + ch - 1), fill=C('butter'), lw=1.6, r=1.5)
                    p.rect((x + 4, y + 3, x + cw - 4, y + 8), fill=C('night'), line=None)
                elif k == 'D':
                    p.rect((x + 0.5, y + 1, x + cw - 0.5, y + ch - 1), fill=C('paper'), lw=1.6, r=1.5)
                    p.rect((x + 0.5, y + 1, x + cw - 0.5, y + 5), fill=C('tomato'), lw=1.4)
                elif k == 'T':
                    p.ellipse((mx - 6, my - 5, mx + 6, my + 5), fill=C('tomato'), lw=1.6)
                elif k == '~':
                    p.poly(blob(mx, my, 6.5, 4.2, seed=r * 7 + c, wob=0.12, n=20), fill=C('harA'), lw=1.4)
                elif k == 'S':
                    p.ellipse((mx - 4, my - 4, mx + 4, my + 4), fill=C('ink'), lw=1.4)
        p.rect((x0, y0, x0 + 7 * cw, y0 + 10 * ch), line=INK, lw=2.0, knock=False)
        save(p.render(texture=0.03, seed=80), f'ticket_{t}.png')


# ===================================================================== logo ===
def draw_logo(W=1200, H=400, k=4.0):
    """Wordmark: teal pass, tomato pass offset (2, 2) dp, tomato tray swoosh."""
    ss = 3
    size = 300
    f = font(FONT_COND, size * ss)
    word = 'Trayway'
    bb = f.getbbox(word)
    tw = bb[2] - bb[0]
    x = (W * ss - tw) / 2 - bb[0] - 30 * ss
    y = 18 * ss - bb[1] + 20 * ss
    off = int(2 * k * ss)
    teal = Image.new('RGBA', (W * ss, H * ss), CLEAR)
    tom = Image.new('RGBA', (W * ss, H * ss), CLEAR)
    ImageDraw.Draw(teal).text((x, y), word, font=f, fill=INK)
    ImageDraw.Draw(tom).text((x + off, y + off), word, font=f, fill=C('tomato'))
    # tray swoosh under the word, ending in a little tray held up at the right
    sw = Image.new('RGBA', (W * ss, H * ss), CLEAR)
    d = ImageDraw.Draw(sw)
    pts = bez((120, 318), (430, 372), (860, 364), (1046, 292), 60)
    widths = [8 + 22 * math.sin(math.pi * i / 60) ** 0.8 for i in range(61)]
    for i in range(60):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        w = widths[i] * ss
        d.line([(x0 * ss, y0 * ss), (x1 * ss, y1 * ss)], fill=C('tomato'), width=int(w))
        d.ellipse([x1 * ss - w / 2, y1 * ss - w / 2, x1 * ss + w / 2, y1 * ss + w / 2], fill=C('tomato'))
    # the tray (paper + teal key line, misregistered) and a cup on it
    tray = Image.new('RGBA', (W * ss, H * ss), CLEAR)
    td = ImageDraw.Draw(tray)
    tline = Image.new('RGBA', (W * ss, H * ss), CLEAR)
    tl = ImageDraw.Draw(tline)
    cx, cy = 1088, 290
    S = lambda b: [v * ss for v in b]
    td.ellipse(S((cx - 74, cy - 14, cx + 74, cy + 22)), fill=C('tomato'))
    td.ellipse(S((cx - 74, cy - 22, cx + 74, cy + 14)), fill=C('paper'))
    td.rounded_rectangle(S((cx - 22, cy - 62, cx + 22, cy - 6)), radius=10 * ss, fill=INK)
    td.ellipse(S((cx - 34, cy - 16, cx + 34, cy + 4)), fill=C('butter'))
    td.rounded_rectangle(S((cx - 22, cy - 62, cx + 22, cy - 10)), radius=10 * ss, fill=INK)
    for b in ((cx - 74, cy - 22, cx + 74, cy + 14), (cx - 34, cy - 16, cx + 34, cy + 4)):
        tl.ellipse(S(b), outline=INK, width=int(5 * ss))
    tl.arc(S((cx + 12, cy - 50, cx + 40, cy - 22)), -90, 90, fill=INK, width=int(6 * ss))
    for sx in (cx - 8, cx + 8):
        st = bez((sx, cy - 72), (sx - 8, cy - 86), (sx + 8, cy - 96), (sx, cy - 110), 12)
        tl.line([(a * ss, b * ss) for a, b in st], fill=INK, width=int(5 * ss), joint='curve')
    out = Image.new('RGBA', (W * ss, H * ss), CLEAR)
    out.alpha_composite(sw)
    out.alpha_composite(tom)
    out.alpha_composite(teal)
    out.alpha_composite(tray)
    sh = Image.new('RGBA', tline.size, CLEAR)
    sh.paste(tline, (int(4 * ss), int(3 * ss)))
    out.alpha_composite(sh)
    return out.resize((W, H), Image.LANCZOS)


def make_logo():
    save(print_texture(draw_logo(), 0.04, 90), 'logo.png')


def make_receipt_edge():
    p = Print(360, 18, k=3, off=(0, 0))
    pts = [(0, 0), (360, 0)] + zigzag(360, 0, 6, 18, 12)
    p.poly(pts, fill=C('paper'), line=None)
    save(p.render(texture=0, seed=91), 'receipt_edge.png')


# ===================================================== manifest + sheet ====
CONVENTIONS = {
    'px_per_dp': 'board sprites are drawn at 3 px per dp (192 px tile = 64 dp)',
    'floor_<terrace>.png': '192x316 sheet: plain tile y 0..158, alternate tile y 158..316; opaque',
    'standing objects': 'planter, table, table_reserved, hatch, dessert_bar are 192x240; the tile '
                        'footprint is the bottom 192x158 (y 82..240): draw at (tileLeft, tileTop - 82 px@3x). '
                        'puddle.png is 192x158 = exactly the tile',
    'table top centre': '(96, 148) in table.png; seat a guest by putting guest bottom-centre (72,168) '
                        'at table (96, 150) and drawing the guest BEFORE the table',
    'juno_<apron>.png': '288x192 = 2 frames (walk A, walk B) of 144x192 side by side; facing RIGHT '
                        '(flip x for left); feet / ground contact at (60, 184) in each frame; '
                        'tray centre at (108, 72)',
    'guest_<n>.png': '144x168, facing front; neck at (72, 100); vip_bowtie.png is a 144x168 overlay '
                     'drawn on top of any guest at the same origin',
    'cat.png': '288x120 = 2 frames of 144x120 (sit, hop), facing right; ground at (72, 112)',
    'icons/*.png': '96x96 teal stroke on transparent (tintable)',
    'dish_<id>.png / plate.png / quick_cup.png': '96x96, object resting at bottom-centre (48, ~84)',
    'pass_bg.png': '1080x1920 opaque; rails at y 499 (26 %) and 1190 (62 %); heat-lamp glow at top',
    'receipt_edge.png': '360x18 paper zig-zag (18 px teeth), tiles horizontally, teeth point down',
    'string_lights.png': '600x80, tiles horizontally (wire period 300 px)',
}


def write_manifest():
    files = []
    for rel in sorted(set(WRITTEN)):
        with Image.open(os.path.join(ART, rel)) as im:
            files.append({'file': rel, 'width': im.width, 'height': im.height})
    data = {'generator': 'tool/make_art.py', 'count': len(files), 'conventions': CONVENTIONS, 'files': files}
    with open(os.path.join(ART, 'manifest.json'), 'w', encoding='utf-8') as fh:
        json.dump(data, fh, indent=2)
    return files


def contact_sheet(files):
    cell, lab, cols = 230, 26, 8
    rows = math.ceil(len(files) / cols)
    W, H = cols * cell + 20, rows * (cell + lab) + 80
    sheet = Image.new('RGB', (W, H), C('paper')[:3])
    d = ImageDraw.Draw(sheet)
    d.text((14, 16), 'Trayway — art contact sheet (tool/make_art.py)', font=font(FONT_XB, 30), fill=INK)
    fl = font(FONT_SB, 13)
    for i, f in enumerate(files):
        cx, cy = 10 + (i % cols) * cell, 70 + (i // cols) * (cell + lab)
        # checker so transparency reads
        for yy in range(0, cell - 10, 12):
            for xx in range(0, cell - 10, 12):
                if (xx // 12 + yy // 12) % 2:
                    d.rectangle([cx + 5 + xx, cy + 5 + yy, cx + 5 + min(xx + 11, cell - 11), cy + 5 + min(yy + 11, cell - 11)],
                                fill=(236, 226, 204))
        im = Image.open(os.path.join(ART, f['file'])).convert('RGBA')
        sc = min((cell - 16) / im.width, (cell - 16) / im.height, 2.0)
        im = im.resize((max(1, int(im.width * sc)), max(1, int(im.height * sc))), Image.LANCZOS)
        sheet.paste(im, (cx + (cell - im.width) // 2, cy + (cell - im.height) // 2), im)
        d.text((cx + 6, cy + cell - 2), f"{f['file']}  {f['width']}x{f['height']}", font=fl, fill=INK)
    out = os.path.join(ROOT, 'docs', 'art_contact_sheet.png')
    sheet.save(out, optimize=True)
    return out


def main():
    random.seed(2026)
    os.makedirs(ICONS, exist_ok=True)
    grain = make_grain()
    make_floors(grain)
    make_planter()
    make_puddle()
    make_tables()
    make_hatch()
    make_dessert_bar()
    make_juno()
    make_guests()
    make_cat()
    make_food()
    make_icons()
    make_pass_bg(grain)
    make_ticket_back(grain)
    make_clip()
    make_bus()
    make_string_lights()
    make_tin(grain)
    make_sachets()
    make_terrace_tickets()
    make_logo()
    make_receipt_edge()
    files = write_manifest()
    sheet = contact_sheet(files)
    for keep in (os.path.join(ART, '.keep'), os.path.join(ICONS, '.keep')):
        if os.path.exists(keep):
            os.remove(keep)
    print(f'wrote {len(files)} images + manifest.json; contact sheet {os.path.relpath(sheet, ROOT)}')


if __name__ == '__main__':
    main()
