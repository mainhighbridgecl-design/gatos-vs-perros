import random, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

random.seed(8)
N = 72                      # grid size
SS = 2; S = 13 * SS; A, B = S * 0.866, S * 0.5
V = {}                      # (x,y,z) -> color
EMIT = []                   # glow points (x,y,z,color,r)


def box(x, y, z, w, h, d, c):
    for i in range(x, x + w):
        for j in range(y, y + h):
            for k in range(z, z + d):
                V[(i, j, k)] = c


def put(x, y, z, c): V[(x, y, z)] = c


def smooth(seed, cell):
    r = np.random.RandomState(seed).rand(N // cell + 3, N // cell + 3)
    return np.array(Image.fromarray((r * 255).astype(np.uint8)).resize(((N // cell + 3) * cell,) * 2, Image.BICUBIC))[:N, :N] / 255.0

# ------------------------------------------------ regions (x,z)
REG = {
    "bosque":  ((22, 56), "Bosque de los Bigotes", "Nv 1–10", "cat"),
    "pueblo":  ((24, 36), "Pueblo Tejado", "Nv 5–15", "cat"),
    "pantano": ((42, 46), "Pantano Pulga", "Nv 20–30", "war"),
    "puerto":  ((58, 36), "Puerto Sardina", "Nv 15–25", "war"),
    "montana": ((22, 16), "Montañas del Hueso", "Nv 30–40", "dog"),
    "fort":    ((50, 16), "Fortaleza del Huargo", "Nv 40–50", "dog"),
}
keys = list(REG)
zz, xx = np.mgrid[0:N, 0:N]          # careful: array index [z, x]
isl = 1 - np.sqrt(((xx - 36) / 33.0) ** 2 + ((zz - 36) / 31.0) ** 2)
land = (isl + (smooth(1, 9) - 0.5) * 0.45 + (smooth(2, 4) - 0.5) * 0.12) > 0.08
# bay for port
land &= ~((((xx - 66) / 8.0) ** 2 + ((zz - 40) / 6.0) ** 2) < 1)
jit = (smooth(3, 12) - 0.5) * 10
dist = np.stack([np.hypot(xx - cx + jit, zz - cz - jit) for (cx, cz), *_ in REG.values()], 0)
reg = np.argmin(dist, 0)
R = {k: i for i, k in enumerate(keys)}

# heights
hgt = np.where(land, 2, 0).astype(int)
mn = smooth(5, 5)
for z in range(N):
    for x in range(N):
        if not land[z, x]: continue
        r = reg[z, x]
        if r == R["montana"]:
            d = math.hypot(x - 22, z - 16)
            hgt[z, x] = 2 + int(max(0, 11 - d * 0.55) * (0.6 + 0.6 * mn[z, x]))
        elif r == R["fort"]:
            hgt[z, x] = 3 + int(2 * mn[z, x])
        elif r == R["pantano"]:
            hgt[z, x] = 2
        else:
            hgt[z, x] = 2 + (1 if mn[z, x] > 0.62 else 0)
# beach ring
from scipy import ndimage
coast = land & ~ndimage.binary_erosion(land, iterations=2)

# river from mountains to port
river = []
pts = [(26, 22), (28, 28), (30, 33), (36, 37), (44, 38), (52, 39), (60, 40), (66, 40)]
for (a, b) in zip(pts, pts[1:]):
    for t in np.linspace(0, 1, 30):
        x = int(round(a[0] + (b[0] - a[0]) * t)); z = int(round(a[1] + (b[1] - a[1]) * t))
        for dx in (0, 1):
            river.append((x + dx, z))
riverset = set(river)

PAL = {
    "bosque": [(78, 160, 70), (92, 176, 80)], "pueblo": [(118, 190, 88), (132, 202, 98)],
    "pantano": [(86, 108, 74), (98, 120, 80)], "puerto": [(140, 190, 90), (150, 198, 100)],
    "montana": [(140, 136, 132), (156, 150, 146)], "fort": [(92, 70, 68), (106, 80, 74)],
}
WATER, WATER_L, SAND, DIRT, STONE = (66, 140, 210), (110, 176, 232), (226, 206, 150), (128, 90, 58), (120, 116, 116)

# ------------------------------------------------ terrain
for z in range(N):
    for x in range(N):
        if not land[z, x] or (x, z) in riverset:
            put(x, 0, z, WATER if (x + z) % 7 else WATER_L)
            if land[z, x]:                    # river bed bank
                pass
            continue
        h = hgt[z, x]; k = keys[reg[z, x]]
        top = PAL[k][(x * 7 + z * 3) % 5 == 0]
        if coast[z, x] and k not in ("fort", "montana"): top = SAND
        if k == "montana" and h >= 9: top = (246, 248, 252)
        side = STONE if k in ("montana", "fort") else DIRT
        for y in range(0, h - 1): put(x, y, z, side)
        put(x, h - 1, z, top)

# ------------------------------------------------ helpers for decoration

def ground(x, z): return int(hgt[z, x]) if land[z, x] and (x, z) not in riverset else 0


def tree(x, z, kind="oak"):
    g = ground(x, z)
    if g == 0: return
    if kind == "oak":
        box(x, g, z, 1, 3, 1, (120, 80, 46))
        box(x - 1, g + 3, z - 1, 3, 2, 3, (54, 132, 62)); put(x, g + 5, z, (70, 150, 70))
        if random.random() < 0.3: put(x + 1, g + 4, z + 1, (220, 70, 60))
    elif kind == "pine":
        box(x, g, z, 1, 2, 1, (100, 66, 42))
        box(x - 1, g + 2, z - 1, 3, 1, 3, (46, 100, 70)); box(x, g + 3, z, 1, 2, 1, (56, 116, 80))
        put(x, g + 5, z, (240, 244, 250))
    elif kind == "swamp":
        box(x, g, z, 1, 3, 1, (84, 70, 54)); box(x - 1, g + 3, z - 1, 3, 1, 3, (84, 104, 64)); put(x - 1, g + 2, z, (110, 140, 80))


def house(x, z, roof):
    g = ground(x, z)
    box(x, g, z, 4, 3, 4, (240, 224, 190))
    box(x - 1, g + 3, z - 1, 6, 1, 6, roof); box(x, g + 4, z, 4, 1, 4, roof); box(x + 1, g + 5, z + 1, 2, 1, 2, roof)
    put(x, g + 6, z + 1, roof); put(x + 3, g + 6, z + 1, roof)          # cat ears
    put(x + 1, g + 1, z + 4, (250, 220, 120)); put(x + 2, g, z + 4, (130, 84, 46)); put(x + 2, g + 1, z + 4, (130, 84, 46))
    put(x + 4, g + 1, z + 2, (250, 220, 120))
    EMIT.append((x + 1.5, g + 1.5, z + 4.5, (255, 210, 120), 10))


def tent(x, z, c=(150, 104, 62)):
    g = ground(x, z)
    box(x, g, z, 3, 1, 3, c); box(x, g + 1, z + 1, 3, 1, 1, c); put(x + 1, g + 2, z + 1, c)
    put(x + 1, g, z + 3, (50, 32, 26))
    box(x + 1, g + 3, z + 1, 1, 2, 1, (110, 72, 40)); put(x + 1, g + 5, z + 1, (200, 50, 46)); put(x + 2, g + 5, z + 1, (200, 50, 46))


def flag(x, z, col, h=4):
    g = ground(x, z)
    box(x, g, z, 1, h, 1, (110, 72, 40)); put(x + 1, g + h - 1, z, col); put(x + 2, g + h - 1, z, col); put(x + 1, g + h - 2, z, col)


def path(a, b, c=(196, 160, 104)):
    for t in np.linspace(0, 1, 60):
        mx, mz = (a[0] + b[0]) / 2 + (b[1] - a[1]) * 0.12, (a[1] + b[1]) / 2 - (b[0] - a[0]) * 0.12
        x = (1 - t) ** 2 * a[0] + 2 * (1 - t) * t * mx + t * t * b[0]
        z = (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * mz + t * t * b[1]
        xi, zi = int(round(x)), int(round(z))
        g = ground(xi, zi)
        if g >= 2 and (xi, g - 1, zi) in V and V[(xi, g - 1, zi)] not in ((246, 248, 252),):
            V[(xi, g - 1, zi)] = c


# paths
P = {k: v[0] for k, v in REG.items()}
for a, b in [("bosque", "pueblo"), ("pueblo", "pantano"), ("pantano", "puerto"), ("pueblo", "montana"), ("montana", "fort"), ("puerto", "fort"), ("bosque", "pantano")]:
    path(P[a], P[b])

# bridges over river
for (bx, bz) in [(29, 31), (40, 38), (55, 40)]:
    for dz in range(-1, 3):
        for dx in range(-1, 2):
            if (bx + dx, bz + dz) in riverset: put(bx + dx, 1, bz + dz, (156, 106, 60))

# decorations by region
def scatter(k, n, fn, mind=3):
    pts = []
    for _ in range(4000):
        if len(pts) >= n: break
        x, z = random.randrange(N), random.randrange(N)
        if land[z, x] and reg[z, x] == R[k] and (x, z) not in riverset and not coast[z, x] and all(abs(x - a) + abs(z - b) >= mind for a, b in pts):
            if any(abs(x - P[kk][0]) + abs(z - P[kk][1]) < 5 for kk in P): continue
            pts.append((x, z))
    for x, z in pts: fn(x, z)

scatter("bosque", 46, lambda x, z: tree(x, z, "oak"))
scatter("pueblo", 10, lambda x, z: tree(x, z, "oak"), 5)
scatter("pantano", 14, lambda x, z: tree(x, z, "swamp"), 4)
scatter("montana", 22, lambda x, z: tree(x, z, "pine"))
scatter("puerto", 8, lambda x, z: tree(x, z, "oak"), 5)
# swamp pools
for _ in range(10):
    x, z = random.randrange(N), random.randrange(N)
    if land[z, x] and reg[z, x] == R["pantano"] and (x, z) not in riverset:
        for dx in range(2):
            for dz in range(2):
                if (x + dx, 1, z + dz) in V: V[(x + dx, 1, z + dz)] = (70, 100, 90)
        EMIT.append((x + 1, 2, z + 1, (170, 255, 120), 5))
# lava in fortress region
for _ in range(7):
    x, z = random.randrange(N), random.randrange(N)
    for k in range(6):
        if 0 <= x < N and 0 <= z < N and land[z, x] and reg[z, x] == R["fort"]:
            g = ground(x, z)
            if g: V[(x, g - 1, z)] = (255, 120, 40); EMIT.append((x + 0.5, g, z + 0.5, (255, 110, 40), 7))
        x += random.choice([0, 1]); z += random.choice([0, 1, -1])
# bones
for _ in range(14):
    x, z = random.randrange(N), random.randrange(N)
    if land[z, x] and reg[z, x] == R["fort"]:
        g = ground(x, z); put(x, g, z, (240, 232, 210)); put(x + 1, g, z, (240, 232, 210))

# Pueblo Tejado houses + clock tower
px, pz = P["pueblo"]
for (dx, dz, rc) in [(-6, -4, (206, 82, 72)), (0, -6, (70, 136, 192)), (5, -2, (226, 160, 70)), (-5, 3, (150, 90, 170)), (2, 3, (206, 82, 72))]:
    house(px + dx, pz + dz, rc)
g = ground(px, pz); box(px - 1, g, pz - 1, 2, 9, 2, (236, 214, 176)); box(px - 2, g + 9, pz - 2, 4, 1, 4, (70, 136, 192)); box(px - 1, g + 10, pz - 1, 2, 1, 2, (70, 136, 192))
put(px, g + 7, pz + 1, (255, 250, 220)); EMIT.append((px + 0.5, g + 7, pz + 1.5, (255, 240, 180), 6))
flag(px + 3, pz - 9, (70, 140, 230), 5)
# guarida in bosque: big cat-head hut
bx_, bz_ = P["bosque"]
g = ground(bx_, bz_)
box(bx_ - 2, g, bz_ - 2, 5, 4, 5, (150, 100, 60)); box(bx_ - 2, g + 4, bz_ - 2, 1, 2, 1, (150, 100, 60)); box(bx_ + 2, g + 4, bz_ - 2, 1, 2, 1, (150, 100, 60))
box(bx_ - 1, g, bz_ + 3, 3, 2, 1, (60, 40, 30)); put(bx_ - 1, g + 2, bz_ + 3, (240, 200, 90)); put(bx_ + 1, g + 2, bz_ + 3, (240, 200, 90))
flag(bx_ + 4, bz_ - 3, (70, 140, 230), 5)
EMIT.append((bx_ + 0.5, g + 2, bz_ + 3.5, (255, 220, 140), 8))
# port: docks + boats + lighthouse
qx, qz = P["puerto"]
for dz in range(0, 3):
    for dx in range(0, 7):
        if (qx + 3 + dx, 0, qz + 2 + dz) in V and not land[min(N - 1, qz + 2 + dz), min(N - 1, qx + 3 + dx)]:
            if dz == 1 or dx == 0: put(qx + 3 + dx, 1, qz + 2 + dz, (156, 106, 60))
for (sx, sz) in [(qx + 10, qz + 7), (qx + 7, qz - 4)]:
    box(sx, 1, sz, 4, 1, 2, (170, 110, 60)); box(sx + 1, 2, sz, 1, 4, 1, (110, 72, 40)); box(sx + 2, 3, sz, 1, 3, 1, (250, 245, 230))
house(qx - 4, qz - 3, (70, 136, 192)); house(qx - 1, qz + 3, (70, 136, 192))
lx, lz = qx + 2, qz - 7; g = ground(lx, lz) or 2
for y in range(g, g + 9): box(lx, y, lz, 2, 1, 2, (240, 240, 240) if (y // 2) % 2 else (206, 70, 60))
box(lx, g + 9, lz, 2, 1, 2, (255, 230, 120)); EMIT.append((lx + 1, g + 9.5, lz + 1, (255, 230, 140), 14))
flag(qx - 2, qz + 8, (230, 150, 60), 4)
# fortress castle
fx, fz = P["fort"]; g = ground(fx, fz)
box(fx - 5, g, fz - 5, 11, 5, 11, (84, 70, 74))
box(fx - 4, g, fz - 4, 9, 6, 9, (96, 80, 84))
for (tx, tz) in [(-6, -6), (5, -6), (-6, 5), (5, 5)]:
    box(fx + tx, g, fz + tz, 2, 9, 2, (104, 88, 92)); box(fx + tx, g + 9, fz + tz, 2, 1, 2, (150, 40, 40))
box(fx - 1, g + 6, fz - 1, 3, 6, 3, (110, 94, 98)); box(fx - 2, g + 12, fz - 2, 5, 1, 5, (150, 40, 40))
box(fx - 1, g, fz + 6, 3, 4, 1, (40, 24, 28))
for k in range(3): EMIT.append((fx + 0.5 - 4 + k * 4, g + 4, fz + 6.5, (255, 110, 50), 9))
flag(fx, fz, (200, 50, 46), 16)
# dog camps + cat flags
for (cx, cz) in [(14, 24), (32, 22), (38, 52), (46, 42), (52, 30), (60, 26), (40, 12)]:
    if land[cz, cx] and (cx, cz) not in riverset: tent(cx, cz)
for (cx, cz) in [(30, 50), (16, 42)]:
    if land[cz, cx]: flag(cx, cz, (70, 140, 230))
# bone arch at mountains
mx_, mz_ = P["montana"]; g = ground(mx_ + 4, mz_ + 6)
box(mx_ + 4, g, mz_ + 6, 1, 4, 1, (240, 232, 210)); box(mx_ + 8, g, mz_ + 6, 1, 4, 1, (240, 232, 210)); box(mx_ + 4, g + 4, mz_ + 6, 5, 1, 1, (240, 232, 210))
# player marker (little orange cat block)
pmx, pmz = bx_ + 4, bz_ + 3; g = ground(pmx, pmz)
box(pmx, g, pmz, 1, 1, 1, (240, 156, 60)); box(pmx, g + 1, pmz, 1, 1, 1, (240, 156, 60)); put(pmx, g + 2, pmz, (255, 240, 120))
EMIT.append((pmx + 0.5, g + 2.5, pmz + 0.5, (255, 240, 150), 8))

# ------------------------------------------------ render
xs = [(x - z) * A for (x, y, z) in V]; ys = [(x + z) * B - y * S for (x, y, z) in V]
minx, maxx, miny, maxy = min(xs) - 2 * A, max(xs) + 2 * A, min(ys) - 2 * S, max(ys) + 2 * S
Wc, Hc = int(maxx - minx), int(maxy - miny)
ox, oy = -minx, -miny
img = Image.new("RGBA", (Wc, Hc), (0, 0, 0, 0)); d = ImageDraw.Draw(img)
Pp = lambda x, y, z: (ox + (x - z) * A, oy + (x + z) * B - y * S)
rnd = random.Random(1)
def sh(c, f): return tuple(max(0, min(255, int(v * f))) for v in c)
for (x, y, z) in sorted(V, key=lambda p: (p[0] + p[1] + p[2], p[1])):
    c = V[(x, y, z)]; n = 1 + rnd.uniform(-0.035, 0.035)
    if (x, y + 1, z) not in V:
        col = sh(c, n); d.polygon([Pp(x, y + 1, z), Pp(x + 1, y + 1, z), Pp(x + 1, y + 1, z + 1), Pp(x, y + 1, z + 1)], fill=col, outline=sh(col, 0.9))
    if (x + 1, y, z) not in V:
        col = sh(c, 0.66 * n); d.polygon([Pp(x + 1, y, z), Pp(x + 1, y, z + 1), Pp(x + 1, y + 1, z + 1), Pp(x + 1, y + 1, z)], fill=col, outline=sh(col, 0.9))
    if (x, y, z + 1) not in V:
        col = sh(c, 0.84 * n); d.polygon([Pp(x, y, z + 1), Pp(x + 1, y, z + 1), Pp(x + 1, y + 1, z + 1), Pp(x, y + 1, z + 1)], fill=col, outline=sh(col, 0.9))

W, H = 1920, 1080
sc = min(W * 0.98 / (Wc / SS), H * 0.95 / (Hc / SS)) / SS
mapimg = img.resize((int(Wc * sc), int(Hc * sc)), Image.LANCZOS)
offx, offy = (W - mapimg.width) // 2, (H - mapimg.height) // 2 + 30
proj = lambda x, y, z: (offx + (ox + (x - z) * A) * sc, offy + (oy + (x + z) * B - y * S) * sc)

# background ocean
bg = Image.new("RGB", (W, H)); bd = ImageDraw.Draw(bg)
for y in range(H): bd.line([(0, y), (W, y)], fill=(int(46 + y * 0.03), int(104 + y * 0.04), int(176 + y * 0.03)))
for _ in range(220):
    x, y = random.randrange(W), random.randrange(H)
    bd.line([(x, y), (x + 14, y - 3), (x + 28, y)], fill=(110, 170, 225), width=2)
bg = bg.convert("RGBA")
# soft shadow under island
shd = Image.new("RGBA", (W, H), (0, 0, 0, 0)); a = np.array(mapimg)[:, :, 3]
sm = Image.fromarray((a > 0).astype(np.uint8) * 90, "L")
shl = Image.new("RGBA", mapimg.size, (10, 30, 60, 0)); shl.putalpha(sm)
shd.paste(shl, (offx + 18, offy + 26), shl); shd = shd.filter(ImageFilter.GaussianBlur(18))
bg.alpha_composite(shd)
bg.alpha_composite(mapimg, (offx, offy))
# glows
gl = Image.new("RGB", (W, H)); gd = ImageDraw.Draw(gl)
for (x, y, z, c, r) in EMIT:
    px_, py_ = proj(x, y, z); gd.ellipse((px_ - r * 2.2, py_ - r * 2.2, px_ + r * 2.2, py_ + r * 2.2), fill=c)
gl = gl.filter(ImageFilter.GaussianBlur(14))
out = Image.fromarray(np.clip(np.asarray(bg.convert("RGB")).astype(np.int16) + (np.asarray(gl).astype(np.int16) * 0.55).astype(np.int16), 0, 255).astype(np.uint8))

# vignette
yy2, xx2 = np.mgrid[0:H, 0:W]
r = np.sqrt(((xx2 - W / 2) / (W / 2)) ** 2 + ((yy2 - H / 2) / (H / 2)) ** 2)
out = Image.fromarray((np.asarray(out).astype(np.float32) * (1 - 0.3 * np.clip(r - 0.6, 0, 1) ** 1.4)[:, :, None]).astype(np.uint8))

# ------------------------------------------------ labels & HUD
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"; FR = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
F = lambda s, b=True: ImageFont.truetype(FB if b else FR, s)
d = ImageDraw.Draw(out, "RGBA")
GOLDC = (232, 184, 74)
def panel(box_, fill=(36, 26, 46, 225)):
    d.rounded_rectangle(box_, 14, fill=fill, outline=GOLDC, width=3)

COL = {"cat": (50, 110, 200, 235), "war": (200, 120, 40, 235), "dog": (170, 40, 44, 235)}
LOFF = {"bosque": (0, 1), "pueblo": (0, 0), "pantano": (0, 8), "puerto": (0, 10), "montana": (0, 4), "fort": (0, 13)}
for k, ((x, z), name, lvl, own) in REG.items():
    g = int(hgt[z, x]) + LOFF[k][1]
    px_, py_ = proj(x, g, z)
    tw = d.textlength(name, font=F(26)) + 40
    panel((px_ - tw / 2, py_ - 30, px_ + tw / 2, py_ + 34), COL[own])
    d.text((px_, py_ - 10), name, font=F(26), fill=(255, 255, 255), anchor="mm", stroke_width=2, stroke_fill=(20, 12, 20))
    d.text((px_, py_ + 18), lvl, font=F(20, False), fill=(255, 236, 180), anchor="mm")

# player label
px_, py_ = proj(pmx + 0.5, ground(pmx, pmz) + 4, pmz + 0.5)
panel((px_ - 80, py_ - 46, px_ + 80, py_ - 12), (50, 110, 200, 235)); d.text((px_, py_ - 29), "Estás aquí", font=F(20), fill=(255, 255, 255), anchor="mm")
d.polygon([(px_ - 8, py_ - 12), (px_ + 8, py_ - 12), (px_, py_ - 2)], fill=(50, 110, 200, 235))
# title
panel((W / 2 - 230, H - 84, W / 2 + 230, H - 22)); d.text((W / 2, H - 53), "MAPA DEL MUNDO", font=F(36), fill=(255, 230, 150), anchor="mm")
# legend
panel((24, 24, 330, 286))
d.text((44, 44), "Leyenda", font=F(26), fill=(255, 230, 150))
items = [((50, 110, 200), "Territorio gato"), ((200, 120, 40), "En disputa"), ((170, 40, 44), "Territorio perro"),
         ((150, 104, 62), "Campamento perruno"), ((70, 140, 230), "Bandera gatuna"), ((255, 120, 40), "Lava (zona peligrosa)")]
for i, (c, t) in enumerate(items):
    y = 92 + i * 31
    d.rectangle((46, y, 70, y + 22), fill=c, outline=(20, 12, 20), width=2); d.text((84, y + 11), t, font=F(20, False), fill=(255, 255, 255), anchor="lm")
# war panel
panel((W - 400, 24, W - 24, 214))
d.text((W - 212, 52), "GUERRA SEMANAL", font=F(26), fill=(255, 230, 150), anchor="mm")
d.rectangle((W - 380, 80, W - 44, 112), fill=(180, 50, 50)); d.rectangle((W - 380, 80, W - 380 + 336 * 0.52, 112), fill=(70, 140, 230))
d.text((W - 372, 96), "Gatos 52 %", font=F(18), fill=(255, 255, 255), anchor="lm", stroke_width=2, stroke_fill=(20, 10, 20))
d.text((W - 52, 96), "48 % Perros", font=F(18), fill=(255, 255, 255), anchor="rm", stroke_width=2, stroke_fill=(20, 10, 20))
d.text((W - 380, 132), "Torres: 7 – 5", font=F(20, False), fill=(255, 255, 255))
d.text((W - 380, 162), "Ahora: Atardecer · Termina en 2d 14h", font=F(18, False), fill=(220, 220, 240))
# compass
cx, cy = W - 110, H - 110
d.ellipse((cx - 58, cy - 58, cx + 58, cy + 58), fill=(240, 222, 180), outline=(30, 20, 30), width=4)
d.polygon([(cx, cy - 48), (cx + 12, cy), (cx, cy + 48), (cx - 12, cy)], fill=(206, 60, 56), outline=(30, 20, 30))
d.polygon([(cx - 48, cy), (cx, cy - 12), (cx + 48, cy), (cx, cy + 12)], fill=(80, 70, 70))
d.text((cx, cy - 74), "N", font=F(24), fill=(255, 255, 255), anchor="mm", stroke_width=3, stroke_fill=(20, 10, 20))
out.save("/home/claude/Mapa del mundo bloques.png")
print("ok", len(V))
