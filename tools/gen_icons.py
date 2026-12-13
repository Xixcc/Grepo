"""Flat UI icons for the shops (round badge + simple glyph). Run: python tools/gen_icons.py"""
import math
from PIL import Image, ImageDraw

S = 512          # draw size (4x supersampled)
OUT = 128
C = S // 2


def hexc(h, a=255):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


WHITE = hexc('ffffff')
INK = hexc('3a2f25')
WOOD = hexc('a8703f')
WOOD_L = hexc('d9a066')
WOOD_D = hexc('7a4c28')
STEEL = hexc('c9d2db')
STEEL_D = hexc('8c98a4')
LEAF = hexc('5fbf4a')
LEAF_D = hexc('3d8f34')
GOLD = hexc('f5c242')
GOLD_D = hexc('c98f1c')


def badge(color):
    im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((8, 8, S - 8, S - 8), fill=hexc(color))
    # soft top highlight
    hl = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    hd = ImageDraw.Draw(hl)
    hd.ellipse((40, 24, S - 40, S * 0.62), fill=(255, 255, 255, 34))
    im.alpha_composite(hl)
    return im, ImageDraw.Draw(im)


def rot(points, ang, cx=C, cy=C):
    a = math.radians(ang)
    out = []
    for x, y in points:
        x, y = x - cx, y - cy
        out.append((cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)))
    return out


def rrect(d, box, r, fill, outline=None, width=0):
    d.rounded_rectangle(box, r, fill=fill, outline=outline, width=width)


def line(d, a, b, w, fill):
    d.line([a, b], fill=fill, width=w)
    for p in (a, b):
        d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=fill)


def axe(d, head, edge):
    line(d, (170, 380), (330, 140), 34, WOOD)
    line(d, (178, 368), (205, 328), 36, WOOD_D)
    pts = rot([(270, 120), (370, 105), (395, 190), (300, 215), (285, 175)], 0)
    d.polygon(pts, fill=head)
    d.polygon([(370, 105), (395, 190), (408, 150)], fill=edge)


def tree(d, x, y, s, col=LEAF):
    d.rectangle((x - 9 * s, y, x + 9 * s, y + 46 * s), fill=WOOD_D)
    d.ellipse((x - 46 * s, y - 70 * s, x + 46 * s, y + 18 * s), fill=col)
    d.ellipse((x - 30 * s, y - 62 * s, x + 6 * s, y - 26 * s), fill=(255, 255, 255, 40))


def robot_head(d, ox=0, oy=0, s=1.0):
    def P(x, y):
        return (C + (x - C) * s + ox, C + (y - C) * s + oy)
    line(d, P(256, 120), P(256, 165), int(10 * s), INK)
    d.ellipse((*P(238, 100), *P(274, 136)), fill=hexc('ff5a4a'))
    rrect(d, (*P(150, 160), *P(362, 330)), int(40 * s), fill=hexc('f2f4f6'))
    rrect(d, (*P(172, 196), *P(340, 286)), int(26 * s), fill=hexc('2b3440'))
    for ex in (215, 297):
        d.ellipse((*P(ex - 20, 222), *P(ex + 20, 262)), fill=hexc('5fe1ff'))
    rrect(d, (*P(190, 338), *P(322, 380)), int(14 * s), fill=hexc('f29a3c'))


def plank_stack(d, n=3, col=WOOD_L):
    for i in range(n):
        y = 300 - i * 62
        rrect(d, (120 + i * 8, y, 392 - i * 8, y + 52), 14, fill=col if i % 2 == 0 else hexc('e8b47c'))
        d.line([(150 + i * 8, y + 26), (360 - i * 8, y + 26)], fill=WOOD, width=5)


def up_arrow(d, x, y, col=hexc('2f9e44')):
    d.ellipse((x - 62, y - 62, x + 62, y + 62), fill=WHITE)
    d.polygon([(x, y - 44), (x + 38, y + 2), (x + 15, y + 2), (x + 15, y + 40), (x - 15, y + 40), (x - 15, y + 2), (x - 38, y + 2)], fill=col)


def sparkle(d, x, y, r, col=WHITE):
    d.polygon([(x, y - r), (x + r * 0.25, y - r * 0.25), (x + r, y), (x + r * 0.25, y + r * 0.25), (x, y + r), (x - r * 0.25, y + r * 0.25), (x - r, y), (x - r * 0.25, y - r * 0.25)], fill=col)


ICONS = {}


def icon(name, color):
    def deco(fn):
        ICONS[name] = (color, fn)
        return fn
    return deco


@icon('coin', '#f0b43c')
def _(d):
    d.ellipse((120, 120, 392, 392), fill=GOLD, outline=GOLD_D, width=18)
    d.ellipse((175, 175, 337, 337), outline=GOLD_D, width=12)
    sparkle(d, 320, 170, 40)


@icon('wood', '#c98b4e')
def _(d):
    rrect(d, (110, 200, 360, 330), 60, fill=WOOD)
    d.ellipse((300, 195, 420, 335), fill=WOOD_L)
    for r in (45, 28, 12):
        d.ellipse((360 - r, 265 - r, 360 + r, 265 + r), outline=WOOD, width=6)
    d.line([(150, 235), (290, 235)], fill=WOOD_D, width=8)
    d.line([(170, 290), (300, 290)], fill=WOOD_D, width=8)


@icon('plank', '#c98b4e')
def _(d):
    plank_stack(d)


@icon('fine_plank', '#b77ad1')
def _(d):
    plank_stack(d, 3, hexc('f2d2a0'))
    sparkle(d, 360, 150, 55)
    sparkle(d, 160, 170, 30)


@icon('iron_axe', '#e9a23b')
def _(d):
    axe(d, STEEL_D, STEEL)


@icon('steel_axe', '#e9a23b')
def _(d):
    axe(d, hexc('7fa7c9'), hexc('e9f3fb'))
    sparkle(d, 140, 160, 40)


@icon('chainsaw', '#e9a23b')
def _(d):
    pts = rot([(150, 220), (300, 220), (300, 330), (150, 330)], -20)
    d.polygon(pts, fill=hexc('f07d2a'))
    bar = rot([(290, 245), (430, 245), (430, 305), (290, 305)], -20)
    d.polygon(bar, fill=STEEL)
    for i in range(7):
        x = 300 + i * 20
        t = rot([(x, 238), (x + 10, 224), (x + 18, 238)], -20)
        d.polygon(t, fill=STEEL_D)
    h = rot([(120, 250), (160, 250), (160, 300), (120, 300)], -20)
    d.polygon(h, fill=INK)


@icon('sharpen', '#e9a23b')
def _(d):
    rrect(d, (110, 280, 400, 360), 24, fill=hexc('8a8f96'))
    rrect(d, (110, 280, 400, 310), 20, fill=hexc('a9aeb5'))
    d.polygon([(200, 260), (330, 150), (350, 175), (225, 280)], fill=STEEL)
    for (x, y, r) in [(360, 200, 30), (150, 210, 22), (395, 260, 18)]:
        sparkle(d, x, y, r, hexc('fff4b0'))


@icon('boots', '#e46b5d')
def _(d):
    d.polygon([(190, 120), (290, 120), (300, 300), (400, 320), (405, 380), (160, 380), (165, 300)], fill=WOOD)
    rrect(d, (150, 360, 410, 400), 14, fill=INK)
    d.line([(195, 170), (285, 170)], fill=WOOD_D, width=10)
    d.line([(195, 220), (285, 220)], fill=WOOD_D, width=10)


@icon('lungs', '#e46b5d')
def _(d):
    d.rectangle((246, 110, 266, 220), fill=hexc('f4d6d0'))
    d.line([(256, 210), (200, 250)], fill=hexc('f4d6d0'), width=16)
    d.line([(256, 210), (312, 250)], fill=hexc('f4d6d0'), width=16)
    d.ellipse((120, 190, 245, 390), fill=hexc('ff9c9c'))
    d.ellipse((267, 190, 392, 390), fill=hexc('ff9c9c'))
    d.ellipse((150, 220, 200, 280), fill=(255, 255, 255, 70))


@icon('haggle', '#d9b24a')
def _(d):
    pts = [(140, 200), (240, 110), (400, 110), (400, 290), (300, 390), (140, 390)]
    d.polygon(rot(pts, 0), fill=WHITE)
    d.ellipse((345, 140, 375, 170), fill=hexc('d9b24a'))
    d.text((180, 190), '%', fill=INK, font_size=170)


@icon('seed_luck', '#6bbf59')
def _(d):
    d.polygon([(170, 220), (342, 220), (390, 400), (122, 400)], fill=hexc('c9a06a'))
    rrect(d, (160, 190, 352, 235), 20, fill=hexc('a7804c'))
    for (x, y) in [(220, 300), (290, 320), (250, 360), (320, 280)]:
        d.ellipse((x - 18, y - 26, x + 18, y + 26), fill=hexc('6b4a2a'))
    d.ellipse((230, 90, 300, 160), fill=LEAF)
    d.ellipse((290, 110, 350, 170), fill=LEAF_D)


@icon('robot', '#4e9bd8')
def _(d):
    robot_head(d)


@icon('robot_upgrade', '#4e9bd8')
def _(d):
    robot_head(d, -30, 10, 0.85)
    up_arrow(d, 370, 360)


@icon('feeder', '#4e9bd8')
def _(d):
    rrect(d, (100, 300, 412, 350), 25, fill=INK)
    for x in (130, 200, 270, 340, 382):
        d.ellipse((x - 18, 307, x + 18, 343), fill=STEEL_D)
    rrect(d, (170, 220, 330, 290), 30, fill=WOOD)
    d.ellipse((300, 218, 350, 292), fill=WOOD_L)
    d.polygon([(380, 200), (420, 250), (380, 300)], fill=WHITE)


@icon('cart', '#4e9bd8')
def _(d):
    d.polygon([(120, 190), (400, 190), (370, 320), (150, 320)], fill=WOOD)
    plank = [(150, 160, 380, 190)]
    rrect(d, plank[0], 10, fill=WOOD_L)
    for x in (190, 330):
        d.ellipse((x - 42, 300, x + 42, 384), fill=INK)
        d.ellipse((x - 16, 326, x + 16, 358), fill=STEEL)


@icon('bench', '#9b7bd1')
def _(d):
    rrect(d, (100, 250, 412, 290), 12, fill=WOOD_L)
    for x in (130, 370):
        d.rectangle((x, 290, x + 24, 390), fill=WOOD_D)
    d.ellipse((210, 150, 310, 250), fill=STEEL, outline=STEEL_D, width=10)
    d.ellipse((248, 188, 272, 212), fill=STEEL_D)


@icon('sawmill', '#9b7bd1')
def _(d):
    n = 14
    pts = []
    for i in range(n * 2):
        r = 160 if i % 2 == 0 else 125
        a = math.pi * i / n
        pts.append((C + r * math.cos(a), C + r * math.sin(a)))
    d.polygon(pts, fill=STEEL)
    d.ellipse((C - 110, C - 110, C + 110, C + 110), fill=hexc('dfe6ec'))
    d.ellipse((C - 34, C - 34, C + 34, C + 34), fill=STEEL_D)


@icon('potted_plant', '#4cc3b5')
def _(d):
    d.polygon([(170, 290), (342, 290), (320, 400), (192, 400)], fill=hexc('d9734a'))
    rrect(d, (155, 270, 357, 305), 12, fill=hexc('e98a5f'))
    for (x, y, w, h, c) in [(256, 150, 70, 130, LEAF), (190, 200, 60, 100, LEAF_D), (322, 200, 60, 100, LEAF_D)]:
        d.ellipse((x - w / 2, y - h / 2, x + w / 2, y + h / 2), fill=c)
    d.line([(256, 200), (256, 280)], fill=LEAF_D, width=10)


@icon('moss_tank', '#4cc3b5')
def _(d):
    rrect(d, (170, 120, 342, 400), 40, fill=(220, 245, 255, 255))
    rrect(d, (190, 190, 322, 380), 30, fill=LEAF)
    for (x, y) in [(230, 240), (280, 290), (240, 330)]:
        d.ellipse((x - 18, y - 18, x + 18, y + 18), fill=LEAF_D)
    rrect(d, (160, 100, 352, 140), 14, fill=STEEL_D)
    rrect(d, (160, 380, 352, 420), 14, fill=STEEL_D)


@icon('sprinkler', '#4cc3b5')
def _(d):
    rrect(d, (236, 300, 276, 410), 10, fill=STEEL_D)
    d.ellipse((216, 270, 296, 320), fill=STEEL)
    for a in (-60, -30, 0, 30, 60):
        r = math.radians(a - 90)
        for k, dist in enumerate((90, 150)):
            x, y = 256 + math.cos(r) * dist, 280 + math.sin(r) * dist
            s = 18 - k * 4
            d.ellipse((x - s, y - s * 1.3, x + s, y + s), fill=hexc('dff6ff'))


@icon('tree_farm', '#5dae4c')
def _(d):
    d.polygon([(110, 230), (256, 120), (402, 230)], fill=WHITE)
    d.rectangle((130, 230, 382, 400), fill=(230, 250, 235, 255))
    for x in (130, 256, 382):
        d.line([(x, 230), (x, 400)], fill=hexc('3f7d4f'), width=10)
    d.line([(110, 230), (402, 230)], fill=hexc('3f7d4f'), width=12)
    tree(d, 193, 330, 0.9)
    tree(d, 319, 330, 0.9)


@icon('farm_plot', '#5dae4c')
def _(d):
    rrect(d, (100, 300, 412, 400), 20, fill=hexc('7a5233'))
    for x in (160, 256, 352):
        tree(d, x, 300, 0.85)
    d.text((330, 90), '+', fill=WHITE, font_size=150)


@icon('fertilizer', '#5dae4c')
def _(d):
    d.polygon([(160, 170), (352, 170), (380, 400), (132, 400)], fill=hexc('e8dcc2'))
    rrect(d, (150, 140, 362, 185), 18, fill=hexc('cbb894'))
    d.ellipse((205, 230, 307, 350), fill=LEAF)
    d.line([(256, 240), (256, 345)], fill=LEAF_D, width=10)
    up_arrow(d, 380, 380)


@icon('gate', '#5dae4c')
def _(d):
    for x in (130, 360):
        rrect(d, (x, 140, x + 30, 400), 8, fill=WOOD_D)
    d.arc((130, 80, 390, 300), 180, 360, fill=WOOD_D, width=24)
    for x in range(170, 350, 36):
        rrect(d, (x, 220, x + 24, 390), 6, fill=WOOD_L)
    sparkle(d, 256, 150, 40)


# ---------------------------------------------------------------- chapter 3 (city garden)

@icon('metal', '#7d8b99')
def _(d):
    for i, (x, y) in enumerate([(150, 300), (262, 300), (206, 210)]):
        pts = [(x, y + 40), (x + 40, y), (x + 140, y), (x + 100, y + 40)]
        d.polygon(pts, fill=STEEL if i != 2 else hexc('e2e8ee'))
        d.polygon([(x, y + 40), (x + 100, y + 40), (x + 100, y + 90), (x, y + 90)], fill=STEEL_D)
        d.polygon([(x + 100, y + 40), (x + 140, y), (x + 140, y + 50), (x + 100, y + 90)], fill=hexc('76828e'))
    sparkle(d, 360, 170, 36)


@icon('beam', '#c98b4e')
def _(d):
    for k in range(3):
        y = 190 + k * 70
        d.polygon(rot([(110, y), (400, y), (400, y + 52), (110, y + 52)], -8), fill=WOOD_L if k % 2 == 0 else hexc('e6b47a'))
        d.polygon(rot([(110, y + 52), (400, y + 52), (400, y + 64), (110, y + 64)], -8), fill=WOOD_D)


@icon('laser_cutter', '#3c86c8')
def _(d):
    d.polygon(rot([(130, 230), (300, 230), (300, 320), (130, 320)], -25), fill=hexc('eef2f6'))
    d.polygon(rot([(150, 215), (280, 215), (280, 240), (150, 240)], -25), fill=hexc('2f6fb0'))
    d.polygon(rot([(300, 258), (340, 258), (340, 292), (300, 292)], -25), fill=STEEL_D)
    line(d, rot([(340, 275)], -25)[0], rot([(460, 275)], -25)[0], 18, hexc('7ff3ff'))
    sparkle(d, 400, 150, 34, hexc('bff9ff'))


@icon('magnet', '#c94a3d')
def _(d):
    d.arc((150, 130, 362, 342), 180, 360, fill=hexc('e0473b'), width=70)
    rrect(d, (150, 230, 220, 360), 6, fill=hexc('e0473b'))
    rrect(d, (292, 230, 362, 360), 6, fill=hexc('e0473b'))
    rrect(d, (150, 340, 220, 400), 6, fill=STEEL)
    rrect(d, (292, 340, 362, 400), 6, fill=STEEL)


@icon('cutter', '#4e9bd8')
def _(d):
    robot_head(d, -40, 20, 0.8)
    d.ellipse((300, 250, 440, 390), fill=STEEL, outline=STEEL_D, width=10)
    for i in range(12):
        a = math.radians(i * 30)
        x, y = 370 + math.cos(a) * 76, 320 + math.sin(a) * 76
        d.ellipse((x - 12, y - 12, x + 12, y + 12), fill=STEEL_D)
    d.ellipse((350, 300, 390, 340), fill=INK)


@icon('lumber_factory', '#8a6d4f')
def _(d):
    rrect(d, (110, 230, 402, 400), 10, fill=hexc('b9c2ca'))
    for k in range(3):
        x = 110 + k * 97
        d.polygon([(x, 230), (x + 97, 230), (x + 97, 160)], fill=hexc('d36b3c'))
    rrect(d, (330, 110, 370, 230), 6, fill=STEEL_D)
    for k in range(3):
        rrect(d, (140, 300 + k * 30, 300, 322 + k * 30), 6, fill=WOOD_L)


@icon('electrolysis', '#4cc3b5')
def _(d):
    rrect(d, (150, 320, 362, 410), 18, fill=STEEL)
    for x in (170, 272):
        rrect(d, (x, 130, x + 70, 330), 30, fill=(205, 240, 255, 255))
        for k, y in enumerate((190, 240, 285)):
            r = 12 - k * 2
            d.ellipse((x + 35 - r, y - r, x + 35 + r, y + r), fill=WHITE)
    d.text((215, 345), 'O2', fill=INK, font_size=56)


def pod(d, cx, w, h, top, tree_s):
    """A glass pod with a tree inside: plinth, glass, cap."""
    rrect(d, (cx - w // 2 - 18, top + h, cx + w // 2 + 18, top + h + 46), 10, fill=hexc('5b636b'))
    d.rectangle((cx - w // 2 - 18, top + h + 10, cx + w // 2 + 18, top + h + 22), fill=hexc('f2c230'))
    rrect(d, (cx - w // 2, top, cx + w // 2, top + h), 30, fill=(215, 245, 255, 150), outline=hexc('9fd8ec'), width=8)
    tree(d, cx, top + h - 46 * tree_s - 10, tree_s)
    rrect(d, (cx - w // 2 - 12, top - 26, cx + w // 2 + 12, top + 8), 10, fill=hexc('5b636b'))


@icon('tree_pod', '#6fb36b')
def _(d):
    pod(d, 256, 170, 220, 110, 1.1)


@icon('tree_dome', '#3f8a5a')
def _(d):
    rrect(d, (90, 350, 422, 404), 12, fill=hexc('5b636b'))
    d.rectangle((90, 362, 422, 376), fill=hexc('f2c230'))
    d.chord((110, 110, 402, 420), 180, 360, fill=(215, 245, 255, 150), outline=hexc('9fd8ec'), width=8)
    d.rectangle((110, 262, 402, 352), fill=(215, 245, 255, 150))
    d.line([(110, 262), (110, 352)], fill=hexc('9fd8ec'), width=8)
    d.line([(402, 262), (402, 352)], fill=hexc('9fd8ec'), width=8)
    tree(d, 256, 250, 1.6)


@icon('plasma_saw', '#7a4fd0')
def _(d):
    line(d, (150, 390), (280, 220), 40, hexc('3a3f47'))
    rrect(d, (230, 130, 420, 250), 40, fill=hexc('b48cff'))
    d.ellipse((300, 150, 380, 230), fill=hexc('f0e6ff'))
    for k in range(6):
        a = math.radians(k * 60)
        line(d, (340, 190), (340 + math.cos(a) * 90, 190 + math.sin(a) * 90), 10, hexc('e6d6ff'))
    sparkle(d, 150, 160, 40, hexc('f0e6ff'))


@icon('salvage_drone', '#5f7d95')
def _(d):
    rrect(d, (176, 220, 336, 290), 24, fill=WHITE)
    for x in (130, 382):
        line(d, (256, 250), (x, 200), 14, INK)
        d.ellipse((x - 62, 186, x + 62, 214), fill=hexc('2b3440'))
    rrect(d, (226, 290, 286, 330), 8, fill=GOLD)
    line(d, (256, 330), (256, 372), 8, INK)
    d.arc((216, 352, 296, 420), 0, 180, fill=STEEL_D, width=14)


@icon('algae_reactor', '#2f9e60')
def _(d):
    rrect(d, (130, 340, 382, 410), 16, fill=STEEL)
    for x in (150, 262):
        rrect(d, (x, 120, x + 100, 345), 40, fill=hexc('5fd37a'))
        for k, y in enumerate((170, 230, 290)):
            r = 14 - k * 3
            d.ellipse((x + 50 - r, y - r, x + 50 + r, y + r), fill=(255, 255, 255, 200))
    d.text((212, 350), 'O2', fill=INK, font_size=56)


@icon('bio_refinery', '#8aa13a')
def _(d):
    rrect(d, (100, 360, 412, 410), 10, fill=hexc('8c98a4'))
    for x in (130, 220):
        rrect(d, (x, 190, x + 80, 365), 24, fill=STEEL)
        d.rectangle((x, 250, x + 80, 280), fill=hexc('4caf50'))
    rrect(d, (320, 110, 370, 365), 14, fill=STEEL_D)
    line(d, (210, 220), (320, 220), 14, INK)
    d.polygon([(330, 70), (360, 70), (345, 40)], fill=hexc('7fd35b'))


@icon('biofuel', '#6aa33a')
def _(d):
    rrect(d, (170, 140, 342, 400), 30, fill=hexc('4caf50'))
    rrect(d, (210, 100, 302, 150), 12, fill=hexc('3d8f34'))
    d.polygon([(256, 200), (300, 280), (256, 340), (212, 280)], fill=hexc('d9f99d'))


def rocket_base(d, upto):
    body = hexc('f4f5f7')
    if upto >= 1:
        rrect(d, (120, 380, 392, 420), 10, fill=hexc('9aa1a8'))
        rrect(d, (360, 110, 392, 380), 4, fill=hexc('e8743a'))
    if upto >= 2:
        d.polygon([(206, 330), (176, 390), (226, 380)], fill=hexc('e8743a'))
        d.polygon([(306, 330), (336, 390), (286, 380)], fill=hexc('e8743a'))
        rrect(d, (216, 320, 296, 380), 10, fill=hexc('4b525a'))
    if upto >= 3:
        rrect(d, (216, 210, 296, 325), 10, fill=body)
        d.rectangle((216, 260, 296, 278), fill=hexc('e8743a'))
    if upto >= 4:
        rrect(d, (220, 150, 292, 214), 10, fill=body)
        d.rectangle((220, 175, 292, 186), fill=hexc('3b6fd0'))
    if upto >= 5:
        d.polygon([(220, 152), (292, 152), (256, 80)], fill=body)
        d.ellipse((244, 110, 268, 134), fill=hexc('3b6fd0'))


@icon('rocket_pad', '#5c6f86')
def _(d):
    rocket_base(d, 1)
    for k in range(3):
        d.rectangle((150 + k * 70, 340, 190 + k * 70, 380), fill=hexc('f2c230'))


@icon('rocket_engine', '#5c6f86')
def _(d):
    rocket_base(d, 2)


@icon('rocket_tank', '#5c6f86')
def _(d):
    rocket_base(d, 3)


@icon('rocket_body', '#5c6f86')
def _(d):
    rocket_base(d, 4)


@icon('rocket_capsule', '#3b5a8a')
def _(d):
    rocket_base(d, 5)


@icon('rocket_fuel', '#3f8a5a')
def _(d):
    rocket_base(d, 5)
    for k, (x, y) in enumerate(((330, 250), (360, 220), (345, 290))):
        d.ellipse((x - 26 + k * 4, y - 26, x + 26, y + 26), fill=(255, 255, 255, 200))
    sparkle(d, 160, 150, 36, hexc('d9f99d'))


def render(name):
    color, fn = ICONS[name]
    im, d = badge(color)
    fn(d)
    im = im.resize((OUT, OUT), Image.LANCZOS)
    im.save(f'assets/icons/{name}.png')


if __name__ == '__main__':
    for n in ICONS:
        render(n)
    # contact sheet for checking
    names = list(ICONS)
    sheet = Image.new('RGBA', (OUT * 6, OUT * ((len(names) + 5) // 6)), (247, 242, 232, 255))
    for i, n in enumerate(names):
        sheet.alpha_composite(Image.open(f'assets/icons/{n}.png'), ((i % 6) * OUT, (i // 6) * OUT))
    sheet.save('build/icons_sheet.png')
    print(len(names), 'icons')
