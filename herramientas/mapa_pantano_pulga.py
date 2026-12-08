"""Pantano Pulga: el mapa de referencia aprobado (imagen «PANTANO PULGA – Mundo abierto · PvP · Torre del Puente»).

Es exactamente el mismo código que dibujó esa imagen, sin la parte de render: deja
  hm[x, z]   altura de cada columna (en cubos grandes)
  isl[x, z]  tierra / mar
  river, pathset ("path" / "bridge")
  BLK {(x, y, z): (color_lados, color_arriba)}   cubos grandes (los de adentro de las columnas vienen recortados)
  DECOR [(x, y, z, tamaño, color)]               adornos en unidades de 9 por cubo grande
generar_mundo_v2.py lo estampa tal cual dentro de la zona del pantano.
"""
import math, random
import numpy as np
from PIL import Image

BS = 4
random.seed(21)

# =============================================================== WORLD
GX, GZ = 64, 56
GRASS, DIRT, PATH, WATER, SAND, STONE = (104, 176, 82), (130, 92, 60), (198, 162, 108), (70, 146, 214), (222, 204, 150), (132, 132, 138)
SNOW = (244, 246, 252)
TOWER = (34, 24)
def smooth(seed, cell, n=(GX, GZ)):
    r = np.random.RandomState(seed).rand(n[0] // cell + 3, n[1] // cell + 3)
    return np.array(Image.fromarray((r * 255).astype(np.uint8)).resize(((n[1] // cell + 3) * cell, (n[0] // cell + 3) * cell), Image.BICUBIC))[:n[0], :n[1]] / 255.0
N1 = smooth(11, 10); N2 = smooth(12, 4)
hm = np.zeros((GX, GZ), int)
for x in range(GX):
    for z in range(GZ):
        h = 3 + 5 * (N1[x, z] - 0.35) + 1.2 * (N2[x, z] - 0.5)
        h += 9 * max(0, 1 - math.hypot(x - 6, z - 8) / 14)
        h += 6 * max(0, 1 - math.hypot(x - 22, z - 2) / 10)
        h += 5 * max(0, 1 - math.hypot(x - 60, z - 30) / 9)
        hm[x, z] = int(max(2, min(15, round(h))))
for x in range(GX):
    for z in range(GZ):
        dd = math.hypot(x - TOWER[0] - 1, z - TOWER[1] - 1)
        if dd < 8: hm[x, z] = 6
        elif dd < 11: hm[x, z] = 5 if hm[x, z] > 5 else max(hm[x, z], 4)
        if (x + z) > (TOWER[0] + TOWER[1] + 8) and dd < 22: hm[x, z] = min(hm[x, z], 4 if dd < 16 else 5)
for x in range(GX):
    for z in range(GZ):
        if math.hypot(x - 52, z - 10) < 8: hm[x, z] = 7
for x in range(GX):
    for z in range(GZ):
        if math.hypot(x - 11, z - 46) < 8: hm[x, z] = 3
river = set()
RP = [(0, 32), (10, 34), (20, 40), (28, 46), (40, 50), (52, 48), (63, 52)]
for (a, b) in zip(RP, RP[1:]):
    for t in np.linspace(0, 1, 60):
        x = a[0] + (b[0] - a[0]) * t; z = a[1] + (b[1] - a[1]) * t
        for dx in range(-1, 2):
            for dz in range(-1, 1):
                xi, zi = int(x + dx), int(z + dz)
                if 0 <= xi < GX and 0 <= zi < GZ: river.add((xi, zi))
for (x, z) in list(river):
    for dx in range(-3, 4):
        for dz in range(-3, 4):
            xi, zi = x + dx, z + dz
            if 0 <= xi < GX and 0 <= zi < GZ and (xi, zi) not in river:
                d_ = max(abs(dx), abs(dz))
                hm[xi, zi] = min(hm[xi, zi], 1 + d_)
for (x, z) in river: hm[x, z] = 1
PATHS = [((54, 20), (41, 25)), ((30, 44), (34, 33)), ((12, 42), (28, 30)), ((40, 22), (48, 14))]
pathset = {}
for (a, b) in PATHS:
    ha, hb = hm[a], hm[b]
    for t in np.linspace(0, 1, 80):
        x = a[0] + (b[0] - a[0]) * t; z = a[1] + (b[1] - a[1]) * t
        hh = int(round(ha + (hb - ha) * t))
        for dx in (0, 1):
            for dz in (0, 1):
                xi, zi = int(x) + dx, int(z) + dz
                if 0 <= xi < GX and 0 <= zi < GZ:
                    if (xi, zi) in river: pathset[(xi, zi)] = "bridge"; continue
                    hm[xi, zi] = hh; pathset[(xi, zi)] = "path"
isl = np.zeros((GX, GZ), bool)
NE = smooth(13, 6)
for x in range(GX):
    for z in range(GZ):
        isl[x, z] = (1 - math.hypot((x - 32) / 34, (z - 28) / 30) + (NE[x, z] - 0.5) * 0.3) > 0.02

def gnd(x, z):
    if not (0 <= x < GX and 0 <= z < GZ): return 2 * BS
    if pathset.get((x, z)) == "bridge": return 2 * BS
    return int(hm[x, z]) * BS

HOUSES = [(8, 42, (206, 82, 72)), (13, 47, (70, 136, 192)), (6, 49, (226, 160, 70)), (14, 41, (150, 90, 170))]
TENTS = [(48, 6), (54, 7), (50, 12), (56, 12)]

# ---- build blocks (big cubes, textured faces)
BSZ = 9
BLK = {}
DECOR = []
def cube(bx, by, bz, col, top=None, var=0.06):
    BLK[(bx, by, bz)] = (col, top or col)
rnd = random.Random(3)
for x in range(GX):
    for z in range(GZ):
        if not isl[x, z]: continue
        p = pathset.get((x, z))
        if (x, z) in river and p != "bridge":
            cube(x, 0, z, (110, 80, 54), WATER); continue
        if p == "bridge":
            cube(x, 0, z, (110, 80, 54), WATER); cube(x, 1, z, (156, 106, 60), (176, 124, 72)); continue
        h = int(hm[x, z])
        near_w = any((x + dx, z + dz) in river for dx in (-1, 0, 1) for dz in (-1, 0, 1))
        if p == "path": top = PATH
        elif near_w and h <= 2: top = SAND
        elif h >= 11: top = SNOW
        elif h >= 9: top = (150, 150, 152)
        else: top = GRASS
        for y in range(h):
            if y < h - 1:
                vis = False
                for (nx, nz) in ((x + 1, z), (x, z + 1)):
                    if not (0 <= nx < GX and 0 <= nz < GZ) or not isl[nx, nz] or hm[nx, nz] <= y or (nx, nz) in river: vis = True
                if not vis: continue
            side = STONE if (h >= 8 or (h - y) > 3) else DIRT
            cube(x, y, z, side, top if y == h - 1 else side)
def free(x, z, r=1):
    if math.hypot(x - TOWER[0] - 1, z - TOWER[1] - 1) < 8.5: return False
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            xi, zi = x + dx, z + dz
            if not (0 <= xi < GX and 0 <= zi < GZ) or not isl[xi, zi] or (xi, zi) in river or (xi, zi) in pathset: return False
            if hm[xi, zi] != hm[x, z]: return False
    return hm[x, z] < 11
def tree(x, z, kind):
    g = int(hm[x, z])
    if kind == "oak":
        for y in range(g, g + 3): cube(x, y, z, (124, 84, 50), (150, 104, 62))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for y in (g + 3, g + 4): cube(x + dx, y, z + dz, (52, 128, 60), (70, 150, 72))
        cube(x, g + 5, z, (60, 140, 66), (84, 166, 80))
        if rnd.random() < 0.5: DECOR.append(((x + 1) * BSZ + 1, (g + 4) * BSZ + 3, (z + 1) * BSZ + 1, 3, (220, 60, 56)))
    elif kind == "pine":
        for y in range(g, g + 2): cube(x, y, z, (100, 66, 42), (120, 80, 50))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1): cube(x + dx, g + 2, z + dz, (40, 96, 66), (54, 112, 76))
        cube(x, g + 3, z, (40, 96, 66), (54, 112, 76)); cube(x, g + 4, z, (46, 104, 70), (240, 244, 250) if g >= 7 else (60, 120, 80))
    else:
        for y in range(g, g + 4): cube(x, y, z, (230, 226, 214), (236, 232, 220))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1): cube(x + dx, g + 4, z + dz, (120, 180, 70), (150, 204, 90))
        cube(x, g + 5, z, (130, 190, 76), (160, 214, 100))
# los árboles se anotan (TREES, TREE_KEYS, TREE_DECOR) para que el juego los cambie por árboles chicos
TREES, TREE_KEYS, TREE_DECOR = [], set(), set()
_tree_orig = tree
def tree(x, z, kind):
    antes, nd = set(BLK), len(DECOR)
    _tree_orig(x, z, kind)
    TREE_KEYS.update(set(BLK) - antes)
    TREE_DECOR.update(range(nd, len(DECOR)))
    TREES.append((x, z, kind))
placed = []
for _ in range(6000):
    x, z = rnd.randrange(1, GX - 1), rnd.randrange(1, GZ - 1)
    if not free(x, z, 1): continue
    if any(abs(x - a) + abs(z - b) < 3 for a, b in placed): continue
    dd = math.hypot(x - TOWER[0] - 1, z - TOWER[1] - 1)
    if (x + z) > (TOWER[0] + TOWER[1] + 4) and dd < 20: continue
    if any(math.hypot(x - hx, z - hz) < 4 for hx, hz, _c in HOUSES) or any(math.hypot(x - tx_, z - tz_) < 3 for tx_, tz_ in TENTS): continue
    h = hm[x, z]
    kind = "pine" if h >= 7 else rnd.choice(["oak", "oak", "birch"])
    tree(x, z, kind); placed.append((x, z))
    if len(placed) > 150: break
for _ in range(1600):
    x, z = rnd.randrange(GX), rnd.randrange(GZ)
    if not isl[x, z] or (x, z) in river or (x, z) in pathset or BLK.get((x, int(hm[x, z]), z)): continue
    if math.hypot(x - TOWER[0] - 1, z - TOWER[1] - 1) < 2.5: continue
    g = int(hm[x, z]) * BSZ
    if hm[x, z] >= 11: continue
    ox_, oz_ = rnd.randint(0, 5), rnd.randint(0, 5)
    r = rnd.random()
    if r < 0.18: DECOR.append((x * BSZ + ox_, g, z * BSZ + oz_, 4, (64, 140, 64)))
    elif r < 0.28: DECOR.append((x * BSZ + ox_, g, z * BSZ + oz_, 3, (150, 150, 156)))
    elif r < 0.65: DECOR.append((x * BSZ + ox_, g, z * BSZ + oz_, 1.4, rnd.choice([(255, 236, 110), (255, 160, 190), (250, 250, 255), (190, 160, 255)])))
    else: DECOR.append((x * BSZ + ox_, g, z * BSZ + oz_, 1.6, (80, 158, 66)))
for (x, z, rc) in HOUSES:
    g = int(hm[x, z])
    for dx in range(3):
        for dz in range(3):
            for y in range(g, g + 2): cube(x + dx, y, z + dz, (236, 220, 186), (236, 220, 186))
            cube(x + dx, g + 2, z + dz, rc, rc)
    for dx in range(3): cube(x + dx, g + 3, z + 1, rc, rc)
    cube(x, g + 4, z + 1, rc, rc); cube(x + 2, g + 4, z + 1, rc, rc)
    cube(x + 1, g, z + 2, (130, 84, 46), (130, 84, 46))
for (x, z) in TENTS:
    g = int(hm[x, z])
    for dx in range(3):
        cube(x + dx, g, z, (150, 104, 62)); cube(x + dx, g, z + 1, (150, 104, 62)); cube(x + dx, g + 1, z, (130, 90, 54))
    cube(x + 1, g + 2, z, (200, 50, 46))
for t in np.linspace(0, math.pi * 1.2, 26):
    x, z = int(52 + 8 * math.cos(t + math.pi * 0.4)), int(10 + 7 * math.sin(t + math.pi * 0.4))
    if 0 <= x < GX and 0 <= z < GZ and isl[x, z]:
        g = int(hm[x, z]); cube(x, g, z, (150, 100, 58), (150, 100, 58)); cube(x, g + 1, z, (150, 100, 58), (240, 232, 210))
tx, tz = TOWER; g = 6
for dx in range(3):
    for dz in range(3):
        for y in range(g, g + 7): cube(tx + dx, y, tz + dz, STONE, (160, 160, 166))
for (dx, dz) in [(0, 0), (2, 0), (0, 2), (2, 2)]: cube(tx + dx, g + 7, tz + dz, (160, 160, 166), (176, 176, 182))
cube(tx + 1, g, tz + 2, (40, 26, 26), (40, 26, 26)); cube(tx + 1, g + 1, tz + 2, (40, 26, 26), (40, 26, 26))

