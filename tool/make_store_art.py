"""Trayway launcher icon and Play store art.

Run from the project root:
    python tool/make_store_art.py

Outputs:
    assets/icon/app_icon.png              1024x1024 full icon (foreground composited on tomato #D9483A)
    assets/icon/app_icon_foreground.png   1024x1024 adaptive foreground, transparent (flutter_launcher_icons
                                          insets it 16 %; background colour comes from pubspec.yaml)
    store/icon-512.png                    512x512 Play store icon (same composite)
    store/feature-graphic.png             1024x500 Play feature graphic
    web/icons/Icon-192.png, Icon-512.png, Icon-maskable-192.png, Icon-maskable-512.png, web/favicon.png
                                          (only if web/ exists)

Icon: Juno's serving tray carried in mid-stride, seen in 3/4 perspective and tipped a few degrees; the
name "Trayway" is printed across the tray's cream well in Bricolage Grotesque Condensed ExtraBold (teal
key pass with the tomato pass off-register, the house print style), handle slots cut right through the
kraft rim, a teal cup on a butter saucer riding the back rim with steam, and the dotted route line Juno
draws sweeping in under the tray and out to an arrowhead. Sun from the top left: cream rim light on the
rim, soft blurred ink shadow under the tray, radial cream glow behind it.

Feature graphic: a diagonal split. Upper left is the café order ticket (cream paper, torn zigzag edge
running corner to corner) carrying the title and one tagline; lower right is the sunlit terracotta
terrace seen at an angle, with Juno (tomato apron) stepping across the tear with a tray, the dotted route
running from the ticket into the terrace to a waiting table, guests and Biscuit the cat, string lights
strung along the tear.

Requires assets/art/ from tool/make_art.py.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_art import (ART, C, CLEAR, FONT_COND, FONT_SB, INK, ROOT, bez, font,  # noqa: E402
                      print_texture)

ICON_DIR = os.path.join(ROOT, 'assets', 'icon')
STORE_DIR = os.path.join(ROOT, 'store')
WEB_DIR = os.path.join(ROOT, 'web')
BG = C('tomato')


# ------------------------------------------------------------------ helpers --
def radial_glow(w, h, cx, cy, r, color, alpha, ry=None):
    """Radial falloff to fully transparent (never a filled square)."""
    ry = ry or r
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx - cx) / r) ** 2 + ((yy - cy) / ry) ** 2)
    a = np.clip(1 - d, 0, 1) ** 1.8 * alpha
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = color[:3]
    img[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(img, 'RGBA')


def soft_shadow(mask, dx, dy, blur, color, alpha):
    """Blurred ink shadow from an L/alpha mask."""
    sh = Image.new('L', mask.size, 0)
    sh.paste(mask, (int(dx), int(dy)))
    sh = sh.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * alpha))
    out = Image.new('RGBA', mask.size, color[:3] + (0,))
    out.putalpha(sh)
    return out


def shifted(img, dx, dy):
    out = Image.new('RGBA', img.size, CLEAR)
    out.paste(img, (int(round(dx)), int(round(dy))))
    return out


def tint(mask, color):
    """Solid colour layer shaped by an alpha mask."""
    out = Image.new('RGBA', mask.size, color[:3] + (0,))
    out.putalpha(mask.point(lambda v: int(v * color[3] / 255)))
    return out


def perspective_coeffs(src, dst):
    """Coefficients for Image.transform(PERSPECTIVE): maps output (dst) -> input (src)."""
    m = []
    for (x, y), (u, v) in zip(dst, src):
        m.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        m.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    a = np.array(m, dtype=np.float64)
    b = np.array([c for p in src for c in p], dtype=np.float64)
    return np.linalg.solve(a, b).tolist()


def ink_word(word, path, size, ss, k_off, teal=INK, second=None):
    """Lettering in the house print: teal key pass over a tomato pass offset (k_off, k_off)."""
    second = second or C('tomato')
    f = font(path, size * ss)
    bb = f.getbbox(word)
    w, h = bb[2] - bb[0] + int(k_off * ss) + 8 * ss, bb[3] - bb[1] + int(k_off * ss) + 8 * ss
    img = Image.new('RGBA', (w, h), CLEAR)
    d = ImageDraw.Draw(img)
    d.text((4 * ss - bb[0] + k_off * ss, 4 * ss - bb[1] + k_off * ss), word, font=f, fill=second)
    d.text((4 * ss - bb[0], 4 * ss - bb[1]), word, font=f, fill=teal)
    return img.resize((w // ss, h // ss), Image.LANCZOS)


# ===================================================================== icon ==
def flat_tray(FW, FH, ss=2):
    """The tray seen straight down, as a flat card: kraft rim, cream well, slots, name."""
    W, H = FW * ss, FH * ss
    s = lambda *v: [x * ss for x in v]
    rim = Image.new('RGBA', (W, H), CLEAR)
    d = ImageDraw.Draw(rim)
    lw = 9
    d.rounded_rectangle(s(0, 0, FW, FH), radius=78 * ss, fill=C('kraft'))
    # kraft grain lines along the rim ends (wood-ish card)
    for i, y in enumerate(range(40, FH - 30, 34)):
        d.line(s(26, y, 78, y + 6), fill=C('kraftDeep', 0.55), width=3 * ss)
        d.line(s(FW - 78, y + 4, FW - 26, y - 2), fill=C('kraftDeep', 0.55), width=3 * ss)
    # cream well
    well = (92, 34, FW - 92, FH - 34)
    d.rounded_rectangle(s(*well), radius=46 * ss, fill=C('paper'))
    # handle slots cut through (transparent)
    for x in (44, FW - 44):
        d.rounded_rectangle(s(x - 15, FH / 2 - 62, x + 15, FH / 2 + 62), radius=15 * ss, fill=CLEAR)
    # key plate: teal line art, printed off-register (+3, +2)
    key = Image.new('RGBA', (W, H), CLEAR)
    k = ImageDraw.Draw(key)
    k.rounded_rectangle(s(lw / 2, lw / 2, FW - lw / 2, FH - lw / 2), radius=76 * ss, outline=INK, width=lw * ss)
    k.rounded_rectangle(s(*well), radius=46 * ss, outline=INK, width=6 * ss)
    for x in (44, FW - 44):
        k.rounded_rectangle(s(x - 15, FH / 2 - 62, x + 15, FH / 2 + 62), radius=15 * ss, outline=INK, width=6 * ss)
    # soft inner shade along the well's top edge (the rim lip shades it)
    shade = Image.new('L', (W, H), 0)
    ImageDraw.Draw(shade).rounded_rectangle(s(well[0], well[1], well[2], well[1] + 26), radius=20 * ss, fill=70)
    shade = shade.filter(ImageFilter.GaussianBlur(10 * ss))
    wm = Image.new('L', (W, H), 0)
    ImageDraw.Draw(wm).rounded_rectangle(s(*well), radius=46 * ss, fill=255)
    shade = Image.fromarray(np.minimum(np.asarray(shade), np.asarray(wm)))
    out = rim
    out.alpha_composite(tint(shade, C('kraftDeep')))
    # the name, printed big across the well
    word = ink_word('Trayway', FONT_COND, 226, 2, 9)
    word = word.resize((word.width * ss, word.height * ss), Image.LANCZOS)
    wx = (W - word.width) // 2 + 2 * ss
    wy = (H - word.height) // 2 + 6 * ss
    out.alpha_composite(word, (wx, wy))
    out.alpha_composite(shifted(key, 3 * ss, 2 * ss))
    # re-cut slots so the key pass shift does not fill them
    a = np.asarray(out).copy()
    m = Image.new('L', (W, H), 0)
    for x in (44, FW - 44):
        ImageDraw.Draw(m).rounded_rectangle(s(x - 12, FH / 2 - 59, x + 12, FH / 2 + 59), radius=12 * ss, fill=255)
    a[np.asarray(m) > 128] = 0
    return Image.fromarray(a, 'RGBA')


def cup_layer(S, cx, base_y, sc):
    """Teal cup on a butter saucer, with steam; base_y = saucer centre."""
    ss = 2
    L = Image.new('RGBA', (S * ss, S * ss), CLEAR)
    key = Image.new('RGBA', (S * ss, S * ss), CLEAR)
    d, k = ImageDraw.Draw(L), ImageDraw.Draw(key)
    P = lambda pts: [(x * ss, y * ss) for x, y in pts]
    B = lambda x0, y0, x1, y1: [x0 * ss, y0 * ss, x1 * ss, y1 * ss]
    u = sc
    # saucer
    d.ellipse(B(cx - 118 * u, base_y - 30 * u, cx + 118 * u, base_y + 34 * u), fill=C('kraftDeep'))
    d.ellipse(B(cx - 118 * u, base_y - 38 * u, cx + 118 * u, base_y + 26 * u), fill=C('butter'))
    k.ellipse(B(cx - 118 * u, base_y - 38 * u, cx + 118 * u, base_y + 26 * u), outline=INK, width=int(8 * u * ss))
    k.ellipse(B(cx - 58 * u, base_y - 18 * u, cx + 58 * u, base_y + 8 * u), outline=C('ink', 0.5), width=int(5 * u * ss))
    # handle
    hb = B(cx + 40 * u, base_y - 150 * u, cx + 116 * u, base_y - 70 * u)
    k.arc(hb, -100, 100, fill=INK, width=int(22 * u * ss))
    # cup body
    top, bot = base_y - 176 * u, base_y - 6 * u
    body = [(cx - 82 * u, top), (cx + 82 * u, top), (cx + 74 * u, bot - 40 * u)] + \
        bez((cx + 74 * u, bot - 40 * u), (cx + 56 * u, bot + 6 * u), (cx - 56 * u, bot + 6 * u),
            (cx - 74 * u, bot - 40 * u), 20)
    d.polygon(P(body), fill=INK)
    d.ellipse(B(cx - 82 * u, top - 22 * u, cx + 82 * u, top + 22 * u), fill=C('night'))
    d.ellipse(B(cx - 70 * u, top - 15 * u, cx + 70 * u, top + 15 * u), fill=(120, 72, 44, 255))
    # rim light on the cup (sun top-left) and a band
    hl = bez((cx - 60 * u, top + 30 * u), (cx - 66 * u, top + 80 * u), (cx - 60 * u, bot - 60 * u),
             (cx - 44 * u, bot - 30 * u), 16)
    d.line(P(hl), fill=C('paper', 0.8), width=int(14 * u * ss), joint='curve')
    k.ellipse(B(cx - 82 * u, top - 22 * u, cx + 82 * u, top + 22 * u), outline=INK, width=int(8 * u * ss))
    # steam
    for dx in (-30, 26):
        st = bez((cx + dx * u, top - 40 * u), (cx + (dx - 26) * u, top - 80 * u), (cx + (dx + 26) * u, top - 120 * u),
                 (cx + dx * u, top - 168 * u), 18)
        k.line(P(st), fill=C('paper'), width=int(13 * u * ss), joint='curve')
    out = L
    out.alpha_composite(shifted(key, 3 * ss, 2 * ss))
    return out.resize((S, S), Image.LANCZOS)


def route_layer(S, pts, r0, r1, every=1):
    """The dotted route Juno draws: cream dots, teal pass off-register, arrowhead at the end."""
    ss = 2
    L = Image.new('RGBA', (S * ss, S * ss), CLEAR)
    d = ImageDraw.Draw(L)
    key = Image.new('RGBA', (S * ss, S * ss), CLEAR)
    k = ImageDraw.Draw(key)
    # resample to even spacing
    seg = [0.0]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        seg.append(seg[-1] + math.hypot(x1 - x0, y1 - y0))
    total = seg[-1]
    gap = 62.0
    n = int(total / gap)
    j = 0
    dots = []
    for i in range(n + 1):
        t = i * gap
        while j < len(seg) - 2 and seg[j + 1] < t:
            j += 1
        f = (t - seg[j]) / max(1e-6, seg[j + 1] - seg[j])
        x = pts[j][0] + (pts[j + 1][0] - pts[j][0]) * f
        y = pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f
        dots.append((x, y, r0 + (r1 - r0) * i / max(1, n)))
    for x, y, r in dots[:-1]:
        k.ellipse([(x - r + 5) * ss, (y - r + 4) * ss, (x + r + 5) * ss, (y + r + 4) * ss], fill=INK)
        d.ellipse([(x - r) * ss, (y - r) * ss, (x + r) * ss, (y + r) * ss], fill=C('paper'))
    # arrowhead along the last direction
    (xa, ya), (xb, yb) = pts[-6], pts[-1]
    ang = math.atan2(yb - ya, xb - xa)
    L0 = r1 * 3.4
    tip = (xb + math.cos(ang) * L0 * 0.4, yb + math.sin(ang) * L0 * 0.4)
    left = (xb + math.cos(ang + 2.4) * L0, yb + math.sin(ang + 2.4) * L0)
    right = (xb + math.cos(ang - 2.4) * L0, yb + math.sin(ang - 2.4) * L0)
    tri = [tip, left, (xb - math.cos(ang) * L0 * 0.15, yb - math.sin(ang) * L0 * 0.15), right]
    k.polygon([((x + 5) * ss, (y + 4) * ss) for x, y in tri], fill=INK)
    d.polygon([(x * ss, y * ss) for x, y in tri], fill=C('paper'))
    out = key
    out.alpha_composite(L)
    return out.resize((S, S), Image.LANCZOS)


def icon_foreground(S=1024):
    """Adaptive foreground, content inside a circle of radius ~0.46 S (canvas is inset 16 % by the tool)."""
    FW, FH = 860, 380
    tray_flat = flat_tray(FW, FH)
    # perspective: back edge narrower and higher (3/4 view from above)
    back_y, front_y = 372, 668
    dst = [(178, back_y), (846, back_y), (928, front_y), (96, front_y)]
    src = [(0, 0), (tray_flat.width, 0), (tray_flat.width, tray_flat.height), (0, tray_flat.height)]
    tray = tray_flat.transform((S, S), Image.PERSPECTIVE, perspective_coeffs(src, dst), Image.BICUBIC)
    a = tray.getchannel('A')
    # tray thickness: the rim's side face below the top surface
    side = Image.new('RGBA', (S, S), CLEAR)
    for dy in range(4, 34, 2):
        side.alpha_composite(tint(shifted(Image.merge('RGBA', [a] * 4), 0, dy).getchannel('A'), C('kraftDeep')))
    side.alpha_composite(tint(shifted(Image.merge('RGBA', [a] * 4), 3, 34).getchannel('A'), C('ink')), (0, 0))
    side = Image.alpha_composite(tint(shifted(Image.merge('RGBA', [a] * 4), 3, 36).getchannel('A'), INK), side)
    # rim light: thin cream line along the back/left edge (sun from top-left)
    edge = np.asarray(a, dtype=np.float32)
    up = np.zeros_like(edge)
    up[6:, 4:] = edge[:-6, :-4]
    rl = np.clip(edge - up, 0, 255) * 0.85
    rim_light = tint(Image.fromarray(rl.astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), C('paper'))

    group = Image.new('RGBA', (S, S), CLEAR)
    group.alpha_composite(side)
    group.alpha_composite(tray)
    group.alpha_composite(rim_light)
    group.alpha_composite(cup_layer(S, 640, 398, 0.8))
    group = group.rotate(5.5, resample=Image.BICUBIC, center=(S / 2, S / 2))

    # route: comes in bottom-left, ducks under the tray, sweeps out bottom-right to an arrowhead
    route = bez((128, 900), (190, 600), (690, 1000), (850, 772), 90)
    out = Image.new('RGBA', (S, S), CLEAR)
    out.alpha_composite(radial_glow(S, S, 430, 430, 470, C('butter'), 0.55))
    out.alpha_composite(route_layer(S, route, 13, 25))
    out.alpha_composite(soft_shadow(group.getchannel('A'), 18, 46, 22, C('night'), 0.38))
    out.alpha_composite(group)
    return print_texture(out, 0.025, 11)


def tomato_card(S=1024):
    """Background card: tomato with a soft sunlit radial from the top-left (used for the full icon only)."""
    card = Image.new('RGBA', (S, S), BG)
    card.alpha_composite(radial_glow(S, S, S * 0.28, S * 0.22, S * 0.95, (238, 104, 76, 255), 0.55))
    card.alpha_composite(radial_glow(S, S, S * 0.85, S * 0.92, S * 0.7, (150, 40, 34, 255), 0.35))
    return card


def make_icon():
    os.makedirs(ICON_DIR, exist_ok=True)
    os.makedirs(STORE_DIR, exist_ok=True)
    fg = icon_foreground(1024)
    fg.save(os.path.join(ICON_DIR, 'app_icon_foreground.png'), optimize=True)
    full = tomato_card(1024)
    s = int(1024 * 0.92)
    full.alpha_composite(fg.resize((s, s), Image.LANCZOS), ((1024 - s) // 2, (1024 - s) // 2))
    full = full.convert('RGB')
    full.save(os.path.join(ICON_DIR, 'app_icon.png'), optimize=True)
    full.resize((512, 512), Image.LANCZOS).save(os.path.join(STORE_DIR, 'icon-512.png'), optimize=True)
    return fg, full


def make_web_icons(fg, full):
    icons = os.path.join(WEB_DIR, 'icons')
    if not os.path.isdir(WEB_DIR):
        return []
    os.makedirs(icons, exist_ok=True)
    # maskable: content must sit in the centre 80 % circle -> foreground at ~70 % on the card
    mask_full = tomato_card(1024)
    s = int(1024 * 0.74)
    mask_full.alpha_composite(fg.resize((s, s), Image.LANCZOS), ((1024 - s) // 2, (1024 - s) // 2))
    mask_full = mask_full.convert('RGB')
    out = []
    for name, img, px in (('Icon-192.png', full, 192), ('Icon-512.png', full, 512),
                          ('Icon-maskable-192.png', mask_full, 192), ('Icon-maskable-512.png', mask_full, 512)):
        img.resize((px, px), Image.LANCZOS).save(os.path.join(icons, name), optimize=True)
        out.append('web/icons/' + name)
    full.resize((32, 32), Image.LANCZOS).save(os.path.join(WEB_DIR, 'favicon.png'), optimize=True)
    out.append('web/favicon.png')
    return out


# ========================================================== feature graphic ==
def hires_sprites(scale, makers):
    """Re-run make_art's sprite painters at `scale`x resolution (crisp, not upscaled PNGs).

    Temporarily swaps make_art.Print for a subclass that renders larger and make_art.save for a
    collector, so nothing in assets/art/ is touched. Returns {relative name: image}.
    """
    import make_art
    got = {}
    base = make_art.Print

    class Hi(base):
        def __init__(self, w, h, **kw):
            kw['ss'] = 3 * scale
            super().__init__(w, h, **kw)

        def render(self, texture=0.05, seed=1):
            self.w, self.h = int(self.w * scale), int(self.h * scale)
            return super().render(texture, seed)

    orig_save = make_art.save
    make_art.Print = Hi
    make_art.save = lambda img, rel: got.__setitem__(rel, img) or img
    try:
        for m in makers:
            getattr(make_art, m)()
    finally:
        make_art.Print = base
        make_art.save = orig_save
    return got


def fit(im, h):
    return im.resize((max(1, int(im.width * h / im.height)), int(h)), Image.LANCZOS)


def drop(g, im, x, y, sh=(12, 10, 9, 0.30)):
    """Paste a sprite with a soft contact shadow thrown down-right (sun from the top left)."""
    dx, dy, blur, a = sh
    layer = Image.new('RGBA', g.size, CLEAR)
    layer.alpha_composite(im, (int(x), int(y)))
    g.alpha_composite(soft_shadow(layer.getchannel('A'), dx, dy, blur, C('night'), a))
    g.alpha_composite(layer)


def dotted(g, pts, r, gap, color, key=None):
    ss = 2
    L = Image.new('RGBA', (g.width * ss, g.height * ss), CLEAR)
    d = ImageDraw.Draw(L)
    acc, last = gap, pts[0]
    for p in pts:
        acc += math.hypot(p[0] - last[0], p[1] - last[1])
        last = p
        if acc >= gap:
            acc = 0.0
            x, y = p
            if key:
                d.ellipse([(x - r + 3) * ss, (y - r + 2) * ss, (x + r + 3) * ss, (y + r + 2) * ss], fill=key)
            d.ellipse([(x - r) * ss, (y - r) * ss, (x + r) * ss, (y + r) * ss], fill=color)
    g.alpha_composite(L.resize(g.size, Image.LANCZOS))


def make_feature_graphic():
    """Diagonal split: the guest-check ticket (title) torn corner to corner, the sunlit terrace below it."""
    os.makedirs(STORE_DIR, exist_ok=True)
    W, H = 1024, 500
    spr = hires_sprites(2, ['make_juno', 'make_tables', 'make_cat', 'make_guests', 'make_food'])

    # --- terrace: terracotta floor receding to the top right, warm afternoon sun --------------------
    tile = Image.open(os.path.join(ART, 'floor_bakery.png')).convert('RGBA')
    flat = Image.new('RGBA', (1536, 1264), CLEAR)
    for y in range(0, flat.height, tile.height):
        for x in range(0, flat.width, tile.width):
            flat.alpha_composite(tile, (x, y))
    dst = [(330, -120), (1220, -150), (1300, 560), (-120, 560)]
    floor = flat.transform((W, H), Image.PERSPECTIVE,
                           perspective_coeffs([(0, 0), (1536, 0), (1536, 1264), (0, 1264)], dst), Image.BICUBIC)
    g = Image.new('RGBA', (W, H), C('bakB'))
    g.alpha_composite(floor)
    g.alpha_composite(radial_glow(W, H, 900, 120, 560, C('butter'), 0.42, ry=380))
    g.alpha_composite(radial_glow(W, H, 1010, 500, 380, C('night'), 0.22, ry=200))

    # the table Juno is heading for, with its guest; Biscuit the cat sitting in the way
    guest = fit(spr['guest_1.png'], 168)
    table = fit(spr['table.png'], 236)
    drop(g, guest, 868, 132)
    drop(g, table, 838, 200, sh=(0, 0, 1, 0))
    cat = fit(spr['cat.png'].crop((0, 0, spr['cat.png'].width // 2, spr['cat.png'].height)), 92)
    drop(g, cat, 712, 392, sh=(8, 6, 6, 0.25))

    # the drawn route: starts on the ticket like a pen line, crosses the tear, hops over Biscuit to the table
    route = bez((248, 380), (360, 470), (520, 500), (650, 462), 60) + \
        bez((650, 462), (690, 372), (810, 350), (884, 404), 50)[1:]
    dotted(g, route[25:], 6.5, 24, INK)

    # --- the guest-check ticket: cream paper torn along the diagonal ----------------------------------
    p0, p1 = (180, 540), (1060, 40)
    L = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
    tx_, ty_ = (p1[0] - p0[0]) / L, (p1[1] - p0[1]) / L
    nx, ny = ty_, -tx_                           # normal pointing up-left (into the paper)
    teeth = []
    n = int(L / 9)
    for i in range(n + 1):
        t = i / n
        z = 6 if i % 2 else -6
        teeth.append((p0[0] + (p1[0] - p0[0]) * t + nx * z, p0[1] + (p1[1] - p0[1]) * t + ny * z))
    poly = [(-50, -50), (p1[0] + 60, -50)] + teeth[::-1] + [(-50, H + 60)]
    mask = Image.new('L', (W * 2, H * 2), 0)
    ImageDraw.Draw(mask).polygon([(x * 2, y * 2) for x, y in poly], fill=255)
    mask = mask.resize((W, H), Image.LANCZOS)
    paper = Image.new('RGBA', (W, H), C('paper'))
    grain = Image.open(os.path.join(ART, 'grain.png')).convert('RGB')
    pa = np.asarray(paper, dtype=np.float32)
    gr = np.tile(np.asarray(grain, dtype=np.float32) / 255.0, (2, 3, 1))[:H, :W]
    pa[..., :3] *= (0.92 + 0.08 * gr)
    paper = Image.fromarray(pa.astype(np.uint8), 'RGBA')
    pd = ImageDraw.Draw(paper)
    pd.line([(56, 0), (56, H)], fill=C('tomato', 0.45), width=3)           # guest-check margin rule
    for y in (40, 46):
        pd.line([(56, y), (W, y)], fill=C('ink', 0.16), width=2)
    paper.putalpha(mask)
    g.alpha_composite(soft_shadow(mask, 7, 9, 8, C('night'), 0.5))
    g.alpha_composite(paper)
    dotted(g, route[:27], 6.5, 24, INK)        # the pen-line half of the route, on the paper

    # title and one tagline on the ticket
    title = ink_word('Trayway', FONT_COND, 178, 3, 7)
    tx, ty = 92, 74
    g.alpha_composite(title, (tx, ty))
    ImageDraw.Draw(g).text((tx + 6, ty + title.height + 12), 'Draw the route. Serve the rooftop.',
                           font=font(FONT_SB, 31), fill=C('ink'))

    # --- Juno, stepping off the ticket onto the terrace, cake held high --------------------------------
    jun = spr['juno_tomato.png']
    jun = fit(jun.crop((jun.width // 2, 0, jun.width, jun.height)), 300)
    jx, jy = 598, 182
    g.alpha_composite(radial_glow(W, H, jx + 150, jy + 90, 210, C('butter'), 0.40))
    drop(g, jun, jx, jy, sh=(20, 8, 10, 0.32))
    cake = fit(spr['dish_cake.png'], 96)
    s = 300 / 192.0
    g.alpha_composite(cake, (int(jx + 108 * s - cake.width / 2), int(jy + 74 * s - cake.height * 0.80)))

    out = print_texture(g, 0.02, 5).convert('RGB')
    out.save(os.path.join(STORE_DIR, 'feature-graphic.png'), optimize=True)
    old = os.path.join(STORE_DIR, 'feature_graphic.png')
    if os.path.exists(old):
        os.remove(old)
    return out


def main(argv):
    fg, full = make_icon()
    web = make_web_icons(fg, full)
    make_feature_graphic()
    print('wrote assets/icon/app_icon.png, assets/icon/app_icon_foreground.png, store/icon-512.png, '
          'store/feature-graphic.png' + (', ' + ', '.join(web) if web else ''))


if __name__ == '__main__':
    main(sys.argv[1:])
