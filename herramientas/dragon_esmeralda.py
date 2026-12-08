"""Dragón Esmeralda (jefe de la Montaña): el diseño vóxel del dragón verde, sin el aliento de fuego ni el piso.
Deja el modelo en `m` (voxel_base.Model). Lo usa herramientas/exportar_monstruos.py.
"""
import importlib.util, sys, io, contextlib, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R = __import__("os").path.dirname(__import__("os").path.abspath(__file__))
spec = importlib.util.spec_from_file_location("vx", R + "/voxel_base.py"); vx = importlib.util.module_from_spec(spec); spec.loader.exec_module(vx)
sys.argv = ["x"]
spec2 = importlib.util.spec_from_file_location("pj", R + "/personajes_v2.py"); pj = importlib.util.module_from_spec(spec2)
with contextlib.redirect_stdout(io.StringIO()): spec2.loader.exec_module(pj)

V1, V2, V3, VD, VL = (52, 160, 84), (40, 140, 72), (66, 178, 96), (24, 92, 50), (120, 210, 120)
ORO, ORO_D, ORO_L = (248, 200, 76), (206, 146, 42), (255, 226, 140)
ROJO, ROJO_D, ROJO_L, ROJO_O = (212, 38, 46), (150, 20, 34), (246, 88, 70), (110, 14, 28)
MARFIL, MARFIL_D, NEGRO = (246, 236, 204), (206, 190, 150), (30, 26, 28)
OJO, PUPILA = (255, 236, 80), (40, 20, 10)
FUEGO = [(255, 252, 214), (255, 226, 90), (255, 160, 44), (236, 76, 32)]
m = vx.Model()

def bola(cx, cy, cz, rx, ry, rz, fn):
    for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
        for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
            for z in range(math.floor(cz - rz), math.ceil(cz + rz) + 1):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 + ((z - cz) / rz) ** 2 <= 1:
                    m.v[(x, y, z)] = fn(x, y, z, cy)

def escamas(x, y, z, cy):
    # vientre de placas doradas por debajo, escamas verdes en 3 tonos y franja dorsal oscura
    if y < cy - 2 and abs(x) <= 6:
        return ORO_L if (y + z) % 4 == 0 else (ORO if (z // 2) % 2 else ORO_D)
    if abs(x) <= 1 and y > cy + 4:
        return VD
    k = (x * 7 + y * 13 + z * 5) % 9
    return V3 if k == 0 else (V2 if k in (1, 2, 3) else V1)

# ---- cuerpo (un poco más chico que la versión anterior)
bola(0, 26, 14, 11, 10, 18, escamas)
bola(0, 30, 26, 10, 10, 8, escamas)                       # pecho
for s in (-1, 1):
    bola(s * 9, 30, 24, 5, 6, 6, escamas)                 # hombros
    bola(s * 9, 24, 2, 6, 7, 7, escamas)                  # caderas
# ---- cuello en S
for i in range(16):
    t = i / 15
    cz = 30 + 14 * t; cy = 32 + 26 * t - 4 * math.sin(t * math.pi); r = 6.5 - 2 * t
    bola(0, cy, cz, r, r, r, escamas)
    if i % 2 == 0:
        m.box(-1, round(cy + r), round(cz), 2, 3, 2, ROJO); m.put(0, round(cy + r) + 3, round(cz), ROJO_L)
# ---- cabeza (más grande en proporción y con más forma)
HX, HY, HZ = 0, 60, 46
bola(HX, HY, HZ, 7, 6.5, 7.5, escamas)
for z in range(HZ + 3, HZ + 16):                          # hocico superior que se afina
    w = 5 - (z - HZ - 3) // 4
    h = 5 - (z - HZ - 3) // 6
    m.box(-w, HY - 1, z, 2 * w + 1, h, 1, V1)
    m.box(-w, HY - 1 + h, z, 2 * w + 1, 1, 1, VD)
    m.put(0, HY + h, z, ROJO if z % 2 else ROJO_D)        # cresta roja sobre el hocico
for z in range(HZ + 2, HZ + 14):                          # mandíbula abierta
    w = 4 - (z - HZ - 2) // 4
    yy = HY - 6 - (z - HZ) // 5
    m.box(-w, yy, z, 2 * w + 1, 2, 1, ORO)
    m.box(-w + 1, yy + 2, z, 2 * w - 1, 1, 1, ROJO_O)     # interior de la boca
m.box(-1, HY - 4, HZ + 6, 3, 1, 5, ROJO_L)                # lengua
for z in range(HZ + 5, HZ + 15, 2):                       # dientes arriba y abajo
    for x in (-4, 4):
        m.put(x if z < HZ + 12 else x // 2 * 1, HY - 2, z, MARFIL); m.put(x if z < HZ + 12 else x // 2, HY - 3, z, MARFIL)
        m.put(x // 2 + (1 if x > 0 else -1), HY - 6 - (z - HZ) // 5 + 2, z, MARFIL)
m.box(-3, HY + 2, HZ + 15, 2, 1, 1, NEGRO); m.box(2, HY + 2, HZ + 15, 2, 1, 1, NEGRO)   # narices
for s in (-1, 1):
    ex = s * 6 + (0 if s > 0 else -1)
    # ojo grande almendrado en el costado (cara +x visible), un vóxel por fuera de la cabeza
    xo = s * 6
    RIM, IR1, IR2, IR3, BR = (14, 52, 30), (226, 118, 20), (255, 190, 40), (255, 234, 120), (255, 255, 252)
    filas = [  # de arriba (dy=4) hacia abajo (dy=0); columnas dz 0..6 desde la nuca hacia el hocico
        "..RRR..",
        ".RIJJBR",
        "RIJPJJR",
        "RIJPJIR",
        ".RIJIR.",
        "..RRR..",
    ]
    col = {"R": RIM, "I": IR1, "J": IR2, "P": PUPILA, "B": BR, "K": IR3}
    for fy, fila in enumerate(filas):
        for dz, ch in enumerate(fila):
            if ch == ".":
                continue
            for xx in (xo, xo - s):
                m.v[(xx, HY + 6 - fy, HZ + 1 + dz)] = col[ch]
    for dz in range(-1, 9):                                                              # ceja en ángulo sobre el ojo
        for xx in (xo, xo - s):
            m.v[(xx, HY + 7 + (1 if dz < 2 else 0), HZ + 1 + dz)] = VD
    for dz in range(0, 8):                                                               # relleno detrás del ojo para que no flote
        for dy in range(0, 7):
            m.v.setdefault((xo - 2 * s, HY + dy, HZ + 1 + dz), V1)
    for i in range(12):                                   # cuernos curvos con dos tonos
        m.box(s * (4 + i // 3) - (1 if s < 0 else 0), HY + 5 + i // 2 - i // 5, HZ - 1 - i, 2, 2, 2, MARFIL if i < 9 else MARFIL_D)
    for k in range(4):                                    # gola de púas rojas en la mejilla
        m.box(s * 7 - (0 if s > 0 else 0), HY - 3 + k * 2, HZ - 2 - k * 2, 1, 1, 3, ROJO if k % 2 else ROJO_L)
# ---- patas con músculo, escamas y garras
for (px, pz, r, alto) in [(-10, 1, 5.5, 17), (10, 1, 5.5, 17), (-9, 26, 4.5, 18), (9, 26, 4.5, 18)]:
    bola(px, alto, pz, r, r + 2, r, escamas)
    bola(px, alto - 7, pz + 1, r * 0.75, 4, r * 0.75, escamas)
    m.box(round(px - r / 2), 2, round(pz - r / 2) + 1, round(r), alto - 10, round(r), VD)
    m.box(round(px - r / 2) - 1, 0, round(pz - r / 2), round(r) + 2, 2, round(r) + 3, V1)
    for dx in range(round(px - r / 2), round(px + r / 2) + 1, 2):
        m.box(dx, 0, round(pz + r / 2) + 3, 1, 2, 2, MARFIL); m.put(dx, 0, round(pz + r / 2) + 5, MARFIL_D)
# ---- púas grandes del lomo
for z in range(-2, 30, 3):
    y0 = 26 + int(10 * math.sqrt(max(0, 1 - ((z - 14) / 18) ** 2)))
    h = 3 + (2 if 8 < z < 22 else 0)
    m.box(-1, y0, z, 2, h, 2, ROJO); m.box(0, y0 + h, z, 1, 1, 1, ROJO_L)
# ---- cola larga con púas y punta de pala
pts = []
for i in range(28):
    t = i / 27
    cx = 12 * math.sin(t * 2.3); cz = -4 - 30 * t; cy = 22 - 13 * t + 3 * math.sin(t * 6)
    r = 6.5 - 5.3 * t
    bola(cx, cy, cz, r, r, r, escamas)
    if i % 3 == 0:
        m.box(round(cx) - 1, round(cy + r), round(cz), 2, 3 if i < 18 else 2, 2, ROJO)
tx, ty, tz = round(12 * math.sin(2.3)), 9, -36
for dx in range(-5, 6):
    for dz in range(-7, 1):
        dd = abs(dx) + abs(dz + 3)
        if dd <= 5:
            m.box(tx + dx, ty, tz + dz, 1, 2, 1, ROJO if dd < 3 else (ROJO_L if dd < 4 else ROJO_D))

# ---- alas (más chicas, con huesos, dedos, venas y degradé de la membrana)
def linea(a, b, col, g=1):
    n = int(max(abs(b[k] - a[k]) for k in range(3))) + 1
    for i in range(n + 1):
        t = i / n
        x, y, z = (a[k] + (b[k] - a[k]) * t for k in range(3))
        for dx in range(g):
            for dy in range(g):
                m.v[(round(x) + dx, round(y) + dy, round(z))] = col
def tri(a, b, c, col_fn):
    n = 60
    for i in range(n + 1):
        for j in range(n + 1 - i):
            u, w = i / n, j / n
            p = tuple(round(a[k] + (b[k] - a[k]) * u + (c[k] - a[k]) * w) for k in range(3))
            if p not in m.v:
                m.v[p] = col_fn(u, w)
def memb(u, w):
    t = u + w                                   # 0 cerca del hueso base, 1 en el borde
    if (int(u * 12) + int(w * 12)) % 7 == 0:
        return ROJO_O                           # venas
    return ROJO_D if t < 0.35 else (ROJO if t < 0.8 else ROJO_L)
for s in (-1, 1):
    hombro = (s * 10, 34, 22); codo = (s * 24, 50, 18); mun = (s * 34, 68, 13)
    dedos = [(s * 58, 60, 8), (s * 60, 42, 6), (s * 52, 26, 8), (s * 38, 18, 12)]
    base = (s * 22, 22, 16)
    tri(mun, (s * 50, 72, 10), dedos[0], memb)
    for k in range(1, len(dedos)):
        tri(mun, dedos[k - 1], dedos[k], memb)
    tri(mun, dedos[-1], base, memb); tri(codo, mun, base, memb); tri(hombro, codo, base, memb)
    linea(hombro, codo, VD, 2); linea(codo, mun, VD, 2)
    for dd in dedos:
        linea(mun, dd, VD, 1); m.put(round(dd[0]), round(dd[1]), round(dd[2]), MARFIL)
    m.box(round(mun[0]) - 1, round(mun[1]), round(mun[2]), 2, 3, 2, MARFIL)

