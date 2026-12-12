"""Generates tileable greyscale detail textures (bark, planks, roof tiles, stone, ...).

Run:  python tools/gen_textures.py
The game multiplies them with each prop's colour (see assets/shaders/toon.gdshader),
so one texture serves many colours. Free to use: everything is generated here.
"""
import math
import os
import random

from PIL import Image, ImageFilter

S = 256
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")


def periodic_noise(seed, cells):
    """Tileable value noise in [0,1]."""
    rnd = random.Random(seed)
    grid = [[rnd.random() for _ in range(cells)] for _ in range(cells)]

    def f(x, y):
        gx = x / S * cells
        gy = y / S * cells
        x0, y0 = int(gx) % cells, int(gy) % cells
        x1, y1 = (x0 + 1) % cells, (y0 + 1) % cells
        tx, ty = gx - int(gx), gy - int(gy)
        tx = tx * tx * (3 - 2 * tx)
        ty = ty * ty * (3 - 2 * ty)
        a = grid[y0][x0] * (1 - tx) + grid[y0][x1] * tx
        b = grid[y1][x0] * (1 - tx) + grid[y1][x1] * tx
        return a * (1 - ty) + b * ty

    return f


def fbm(seed, x, y, octaves=((4, 0.5), (8, 0.3), (32, 0.2))):
    return sum(periodic_noise(seed + i, c)(x, y) * w for i, (c, w) in enumerate(octaves))


def save(name, fn, blur=0.0):
    img = Image.new("L", (S, S))
    px = img.load()
    for y in range(S):
        for x in range(S):
            px[x, y] = max(0, min(255, int(fn(x, y) * 255)))
    if blur:
        img = img.filter(ImageFilter.GaussianBlur(blur))
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def build():
    n_bark = [periodic_noise(11, 64), periodic_noise(12, 8), periodic_noise(13, 16)]

    def bark(x, y):
        # vertical ridges with some wobble
        u = (x + n_bark[1](x, y) * 40) / S
        ridge = abs(math.sin(u * math.pi * 10))
        return 0.55 + 0.3 * ridge ** 0.6 + 0.15 * n_bark[0](x, y * 0.25) - 0.1 * n_bark[2](x, y)

    plank_rows = 8
    rnd = random.Random(3)
    tones = [rnd.uniform(0.75, 1.0) for _ in range(plank_rows)]
    offsets = [rnd.randint(0, S) for _ in range(plank_rows)]
    grain = periodic_noise(21, 4)
    grain2 = periodic_noise(22, 64)

    def planks(x, y):
        row = int(y / S * plank_rows)
        v = (y / S * plank_rows) % 1.0
        seam = 0.35 if v < 0.06 else 1.0
        xs = (x + offsets[row]) % S
        butt = 0.45 if xs < 3 else 1.0
        g = 0.85 + 0.15 * math.sin((y * 0.9 + grain(x, y) * 60) * 0.6) + 0.08 * grain2(x, y)
        return tones[row] * seam * butt * g

    def tiles(x, y):
        rows = 8
        r = int(y / S * rows)
        v = (y / S * rows) % 1.0
        xs = (x + (S / 16 if r % 2 else 0)) % S
        u = (xs / S * 8) % 1.0
        edge = 0.55 if v > 0.88 or u < 0.05 else 1.0
        shade = 0.75 + 0.25 * (1 - v)  # rounded shingle look
        return edge * shade * (0.9 + 0.1 * grain2(x, y))

    rnd2 = random.Random(5)
    pts = [(rnd2.random() * S, rnd2.random() * S) for _ in range(28)]

    def stone(x, y):
        d1 = d2 = 1e9
        for px, py in pts:
            for ox in (-S, 0, S):
                for oy in (-S, 0, S):
                    d = math.hypot(x - px - ox, y - py - oy)
                    if d < d1:
                        d1, d2 = d, d1
                    elif d < d2:
                        d2 = d
        crack = min(1.0, (d2 - d1) / 6.0)
        return (0.45 + 0.55 * crack) * (0.85 + 0.15 * grain2(x, y))

    def plaster(x, y):
        return 0.88 + 0.12 * fbm(31, x, y)

    def metal(x, y):
        return 0.8 + 0.12 * periodic_noise(41, 128)(x, y * 0.05) + 0.08 * periodic_noise(42, 8)(x, y)

    def cloth(x, y):
        return 0.82 + 0.1 * (math.sin(x * 0.8) * math.sin(y * 0.8)) + 0.08 * grain2(x, y)

    def dirt(x, y):
        furrow = 0.75 + 0.25 * abs(math.sin(x / S * math.pi * 6))
        return furrow * (0.75 + 0.25 * fbm(51, x, y))

    save("bark", bark)
    save("planks", planks)
    save("tiles", tiles)
    save("stone", stone, 0.5)
    save("plaster", plaster)
    save("metal", metal)
    save("cloth", cloth)
    save("dirt", dirt)


def leaf_poly(cx, cy, length, width, angle):
    """Pointed leaf outline (list of points) centred at the stem end."""
    pts = []
    for i in range(13):
        t = i / 12
        w = math.sin(t * math.pi) ** 0.8 * width
        pts.append((t * length, w))
    for i in range(12, -1, -1):
        t = i / 12
        w = math.sin(t * math.pi) ** 0.8 * width
        pts.append((t * length, -w))
    ca, sa = math.cos(angle), math.sin(angle)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def build_foliage():
    """RGBA leaf-cluster cards for tree crowns (alpha-tested in the foliage shader)."""
    from PIL import ImageDraw
    big = 1024
    # broad leaves: a round cluster of overlapping leaves, darker towards the back
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd = random.Random(77)
    for i in range(120):
        a = rnd.random() * math.tau
        r = (rnd.random() ** 0.6) * big * 0.36
        cx = big / 2 + math.cos(a) * r
        cy = big / 2 + math.sin(a) * r
        ang = a + rnd.uniform(-0.9, 0.9)
        length = rnd.uniform(110, 170)
        tone = int(255 * (0.55 + 0.45 * (i / 120)) * rnd.uniform(0.85, 1.0))
        d.polygon(leaf_poly(cx - math.cos(ang) * length * 0.5, cy - math.sin(ang) * length * 0.5, length, length * 0.32, ang), fill=(tone, tone, tone, 255))
        # midrib
        d.line([(cx - math.cos(ang) * length * 0.45, cy - math.sin(ang) * length * 0.45),
                (cx + math.cos(ang) * length * 0.4, cy + math.sin(ang) * length * 0.4)], fill=(int(tone * 0.7),) * 3 + (255,), width=4)
    img = img.resize((512, 512), Image.LANCZOS)
    img.save(os.path.join(OUT, "leaves.png"))
    print("wrote leaves")
    # needles: a dense round tuft of short strokes, for pines
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rnd = random.Random(78)
    for k in range(900):
        a = rnd.random() * math.tau
        r = (rnd.random() ** 0.5) * big * 0.33
        px = big / 2 + math.cos(a) * r
        py = big / 2 + math.sin(a) * r
        na = a + rnd.uniform(-0.6, 0.6)
        nl = rnd.uniform(60, 110)
        tone = int(255 * (0.5 + 0.5 * k / 900) * rnd.uniform(0.85, 1.0))
        d.line([(px, py), (px + math.cos(na) * nl, py + math.sin(na) * nl)], fill=(tone, tone, tone, 255), width=11)
    img = img.resize((512, 512), Image.LANCZOS)
    img.save(os.path.join(OUT, "needles.png"))
    print("wrote needles")


if __name__ == "__main__":
    import sys
    if "foliage" not in sys.argv:
        build()
    build_foliage()
