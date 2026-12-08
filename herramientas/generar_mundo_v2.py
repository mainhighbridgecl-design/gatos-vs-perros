"""Mundo v2 (cuenta-a): toda la isla con el estilo del acercamiento del Pantano Pulga que eligió el dueño.

Uso:  python3 herramientas/generar_mundo_v2.py [--vista]

Mismo formato de zonas que lee juego3d/mundo/mundo_zonas.gd (ver TAREAS.md, regla de arquitectura):
    juego/datos/mundo/indice.json  +  juego/datos/mundo/<zona>.json
    "cubos": lista plana de 8 enteros por cubo: x, y, z, lado, r, g, b, clase
             (bloques del juego, esquina menor; clase 0 sólido, 1 agua, 2 lava, 3 decoración sin colisión)
Cada celda del mapa es un CUBO GRANDE de 3x3x3 bloques (el "bloque" que ve el jugador, con su cuadrícula).
Desniveles de 1 cubo grande: el jugador los sube saltando (salto base). Columnas completas desde y = 0.

Forma de la isla, regiones y río salen del concepto (herramientas/mapa_mundo_concepto.py), con 3 celdas por
cada celda del concepto (216 x 216 celdas = 648 x 648 bloques). El relieve, terrazas, caminos, árboles,
flores, piedritas, torres, casas, faro, muelle, castillo y lava siguen el estilo del acercamiento aprobado.
"""
import heapq, json, math, os, random, sys
import numpy as np
from PIL import Image
from scipy import ndimage

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "juego", "datos", "mundo")
E = 3                     # bloques por cubo grande
F = 3                     # celdas finas por celda del concepto
rnd = random.Random(11)

# ------------------------------------------------------------------ concepto (sin su render)
src = open(os.path.join(RAIZ, "herramientas", "mapa_mundo_concepto.py"), encoding="utf-8").read()
src = src[: src.index("from scipy import ndimage")]
ns = {}
exec(compile(src, "concepto", "exec"), ns)
N0 = ns["N"]; REG = ns["REG"]; land0 = ns["land"]
N = N0 * F


def suave(seed, cel):
    r = np.random.RandomState(seed).rand(N // cel + 3, N // cel + 3)
    im = Image.fromarray((r * 255).astype(np.uint8)).resize(((N // cel + 3) * cel,) * 2, Image.BICUBIC)
    return np.array(im, dtype=float)[:N, :N] / 255.0          # [z, x]


def ampliar(a):
    im = Image.fromarray(a.astype(np.float32), mode="F").resize((N, N), Image.BICUBIC)
    return np.array(im)


# isla fina: borde suavizado + ruido fino de costa
isla = (ampliar(ndimage.gaussian_filter(land0.astype(float), 0.8)) + (suave(21, 6) - 0.5) * 0.25) > 0.45
isla = ndimage.binary_opening(isla, iterations=2)
lab, n = ndimage.label(isla)
if n > 1:
    tam = ndimage.sum(isla, lab, range(1, n + 1))
    isla = lab == (1 + int(np.argmax(tam)))
zz, xx = np.mgrid[0:N, 0:N]
CENT = {k: (cx * F + 1, cz * F + 1) for k, ((cx, cz), *_r) in REG.items()}
jit = (suave(23, 30) - 0.5) * 24
dist = {k: np.hypot(xx - cx + jit, zz - cz - jit) for k, (cx, cz) in CENT.items()}
claves = list(REG)
region = np.array(claves)[np.argmin(np.stack([dist[k] for k in claves]), 0)]     # [z, x] -> clave

nA, nB, nC, nD = suave(31, 30), suave(32, 12), suave(33, 6), suave(34, 4)


def alt_region(k):
    if k == "bosque":
        return 2.0 + 3.6 * nB + 1.6 * (nA - 0.5)
    if k == "pueblo":
        return 2.6 + 2.0 * (nA - 0.5) + 1.6 * (nB - 0.5)
    if k == "pantano":
        return 2.0 + 2.2 * (nB - 0.5) + 0.8 * (nC - 0.5)
    if k == "puerto":
        return 2.4 + 2.4 * (nB - 0.5)
    if k == "montana":
        cx, cz = CENT["montana"]
        d = np.hypot(xx - cx, zz - cz)
        return 3.4 + 2.0 * nB + 13.0 * np.clip(1 - d / 72.0, 0, 1) ** 0.8 * (0.6 + 0.7 * nA)
    if k == "fort":
        return 3.2 + 2.4 * nB
    return 2.0


pesos = {k: np.exp(-(dist[k] / 26.0) ** 2) + 1e-6 for k in claves}
tot = sum(pesos.values())
alt = sum(pesos[k] * alt_region(k) for k in claves) / tot
# costa: baja en terrazas hasta la playa
dmar = ndimage.distance_transform_edt(isla)
alt = np.minimum(alt, 1 + dmar / 1.6)
H = np.where(isla, np.clip(np.round(alt), 1, 16), 0).astype(int)

# ------------------------------------------------------------------ río con valle
rio = np.zeros((N, N), bool)
pts = [(x * F + 1, z * F + 1) for (x, z) in [(26, 22), (28, 28), (30, 33), (36, 37), (44, 38), (52, 39), (60, 40), (66, 40), (72, 40)]]
seg = []
for a, b in zip(pts, pts[1:]):
    for t in np.linspace(0, 1, 60):
        seg.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
seg = np.array(seg)
drio = np.full((N, N), 999.0)
for (sx, sz) in seg[::2]:
    drio = np.minimum(drio, np.hypot(xx - sx, zz - sz))
ancho = 1.6 + (np.clip((xx - pts[0][0]) / (pts[-1][0] - pts[0][0]), 0, 1)) * 1.2
rio = (drio <= ancho) & (zz > 0)
valle = np.clip(2 + (drio - ancho) // 2, 1, 99).astype(int)
H = np.where(isla & ~rio, np.minimum(H, np.maximum(valle, 2)), H)

# pozas del pantano
pozas = isla & (region == "pantano") & (nD > 0.74) & (H <= 2) & ~rio
H[pozas] = 1

# ------------------------------------------------------------------ hitos (centros en celdas finas)
TORRE_P = (CENT["pantano"][0], CENT["pantano"][1] + 4)
CAST = (CENT["fort"][0], CENT["fort"][1] - 2)
PUEBLO = CENT["pueblo"]
FARO = None
for r in range(4, 60):                                            # costa este del puerto más cercana al centro
    cands = [(x, z) for x in range(N) for z in range(CENT["puerto"][1] - 6, CENT["puerto"][1] + 7)
             if isla[z, x] and not rio[z, x] and dmar[z, x] <= 2 and x > CENT["puerto"][0]]
    if cands:
        FARO = min(cands, key=lambda c: abs(c[0] - CENT["puerto"][0]) + abs(c[1] - CENT["puerto"][1]))
        break
TORRE_PU = (CENT["puerto"][0] - 8, CENT["puerto"][1])


def meseta(c, r1, h1, r2=None, h2=None):
    d = np.hypot(xx - c[0], zz - c[1])
    m = isla & ~rio & (d < r1)
    H[m] = h1
    if r2:
        m2 = isla & ~rio & (d >= r1) & (d < r2)
        H[m2] = np.minimum(np.maximum(H[m2], h2), h2)


meseta(TORRE_P, 5.5, 5, 8.5, 4)
meseta(TORRE_P, 5.5, 5, 11.5, 3) if False else None
meseta(CAST, 13, 5, 16, 4)
meseta(PUEBLO, 9, 3)
meseta(TORRE_PU, 3.5, 3)

# lava de la fortaleza: vetas y charcos, fuera del castillo
lava = isla & (region == "fort") & ~rio & ((np.abs(nC - 0.5) < 0.035) | (nD > 0.86)) & (np.hypot(xx - CAST[0], zz - CAST[1]) > 17)

# ------------------------------------------------------------------ caminos (A*, escalones de 1 cubo)
APAR_G = (CENT["bosque"][0], CENT["bosque"][1] - 4)
APAR_P = (CAST[0], CAST[1] + 19)
NODOS = {"bosque": APAR_G, "pueblo": PUEBLO, "pantano": (TORRE_P[0] - 6, TORRE_P[1] + 6), "puerto": (TORRE_PU[0], TORRE_PU[1] + 5),
         "fort": APAR_P, "montana": CENT["montana"]}
ARISTAS = [("bosque", "pueblo"), ("bosque", "pantano"), ("pueblo", "montana"), ("pueblo", "pantano"),
           ("pantano", "puerto"), ("puerto", "fort"), ("montana", "fort")]
camino = np.zeros((N, N), bool)
puente = np.zeros((N, N), bool)
prohibido = np.hypot(xx - CAST[0], zz - CAST[1]) < 15


def libre_nodo(c):
    x, z = c
    for r in range(0, 20):
        for dx in range(-r, r + 1):
            for dz in range(-r, r + 1):
                a, b = x + dx, z + dz
                if 0 <= a < N and 0 <= b < N and isla[b, a] and not rio[b, a] and not lava[b, a] and not pozas[b, a]:
                    return (a, b)
    return c


NODOS = {k: libre_nodo(v) for k, v in NODOS.items()}


def astar(a, b):
    ab = {a: 0}
    prev = {}
    pq = [(0, a)]
    while pq:
        f, c = heapq.heappop(pq)
        if c == b:
            break
        g = ab[c]
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n_ = (c[0] + dx, c[1] + dz)
            x, z = n_
            if not (0 <= x < N and 0 <= z < N) or not isla[z, x] or lava[z, x]:
                continue
            if prohibido[z, x] and np.hypot(x - CAST[0], z - CAST[1]) > 3 and not (abs(x - CAST[0]) <= 1 and z > CAST[1]):
                continue
            costo = 1 + 2.5 * abs(int(H[z, x]) - int(H[c[1], c[0]])) + (3 if rio[z, x] else 0) + (2 if pozas[z, x] else 0)
            ng = g + costo
            if ng < ab.get(n_, 1e18):
                ab[n_] = ng
                prev[n_] = c
                heapq.heappush(pq, (ng + abs(x - b[0]) + abs(z - b[1]), n_))
    ruta = [b]
    while ruta[-1] != a:
        ruta.append(prev[ruta[-1]])
    return ruta[::-1]


for (u, v) in ARISTAS:
    ruta = astar(NODOS[u], NODOS[v])
    hs = [int(H[z, x]) if not rio[z, x] else 2 for (x, z) in ruta]
    for i in range(1, len(hs)):                     # escalones de máximo 1 cubo
        hs[i] = max(min(hs[i], hs[i - 1] + 1), hs[i - 1] - 1)
    for i in range(len(hs) - 2, -1, -1):
        hs[i] = max(min(hs[i], hs[i + 1] + 1), hs[i + 1] - 1)
    for (x, z), h in zip(ruta, hs):
        if rio[z, x]:
            puente[z, x] = True
            continue
        for dx, dz in ((0, 0), (1, 0), (0, 1)):
            a, b = x + dx, z + dz
            if 0 <= a < N and 0 <= b < N and isla[b, a] and not rio[b, a] and not lava[b, a] and (dx == 0 and dz == 0 or not camino[b, a]):
                H[b, a] = max(h, 1)
                camino[b, a] = True
                pozas[b, a] = False
puente &= rio

# ------------------------------------------------------------------ colores
VAR = random.Random(5)
PASTO = {"bosque": [(78, 160, 70), (92, 176, 80)], "pueblo": [(112, 188, 86), (126, 200, 96)], "pantano": [(100, 172, 80), (112, 182, 88)],
         "puerto": [(134, 192, 90), (146, 200, 100)], "montana": [(104, 160, 80), (118, 170, 88)], "fort": [(92, 70, 68), (106, 80, 74)]}
TIERRA, PIEDRA, PIEDRA_C, NIEVE = (128, 90, 58), (120, 116, 116), (150, 148, 146), (246, 248, 252)
ARENA, CAMINO_C, AGUA, AGUA_C, POZA = (226, 206, 150), (198, 162, 108), (66, 140, 210), (110, 176, 232), (70, 100, 90)
MADERA, MADERA_C, LAVA_C = (150, 104, 62), (176, 124, 72), (255, 120, 40)


def var(c, k=0.035):
    f = 1 + VAR.uniform(-k, k)
    return tuple(max(0, min(255, int(v * f))) for v in c)


# ------------------------------------------------------------------ armado de columnas (cubos grandes)
col = {}                    # (cx, cy, cz) -> (color, clase)   en celdas
deco = []                   # (bx, by, bz, color)  cubos de 1 bloque sin colisión (clase 3)
luces = []                  # (bx, by, bz, r, g, b, alcance)


def poner(cx, cy, cz, c, cl=0):
    col[(cx, cy, cz)] = (c, cl)


for z in range(N):
    for x in range(N):
        if not isla[z, x]:
            poner(x, 0, z, AGUA_C if (x * 3 + z * 7) % 11 == 0 else AGUA, 1)
            continue
        k = region[z, x]
        if rio[z, x] and not puente[z, x]:
            poner(x, 0, z, AGUA_C if (x + z) % 9 == 0 else AGUA, 1)
            continue
        if puente[z, x]:
            poner(x, 0, z, AGUA, 1)
            poner(x, 1, z, MADERA_C)
            continue
        h = int(H[z, x])
        if pozas[z, x]:
            poner(x, 0, z, POZA, 1)
            continue
        if camino[z, x]:
            top = CAMINO_C
        elif lava[z, x]:
            top = LAVA_C
        elif k == "montana" and h >= 11:
            top = NIEVE
        elif k == "montana" and h >= 8:
            top = PIEDRA_C
        elif dmar[z, x] < 2.5 and h <= 2 and k != "fort":
            top = ARENA
        elif (drio[z, x] < ancho[z, x] + 1.2) and h <= 2:
            top = ARENA
        else:
            top = PASTO[k][(x * 7 + z * 3) % 5 == 0]
        lado = PIEDRA if k in ("montana", "fort") else TIERRA
        for y in range(h):
            if y == h - 1:
                poner(x, y, z, var(top), 2 if lava[z, x] else 0)
            else:
                poner(x, y, z, var(PIEDRA if (h - y) > 3 else lado))
        if lava[z, x] and rnd.random() < 0.08:
            luces.append((x * E + 1.5, h * E + 1, z * E + 1.5, 255, 150, 60, 3.0))

ocupado_obj = np.zeros((N, N), bool)


def suelo(x, z):
    return int(H[z, x])


def libre(x, z, r=1, plano=True):
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            a, b = x + dx, z + dz
            if not (0 <= a < N and 0 <= b < N) or not isla[b, a] or rio[b, a] or camino[b, a] or lava[b, a] or pozas[b, a] or ocupado_obj[b, a]:
                return False
            if plano and H[b, a] != H[z, x]:
                return False
    return True


def marcar(x, z, r):
    ocupado_obj[max(0, z - r):z + r + 1, max(0, x - r):x + r + 1] = True


# ---- torre de captura (estilo del acercamiento)
def torre(cx, cz):
    g = suelo(cx, cz)
    for dx in range(3):
        for dz in range(3):
            for y in range(g, g + 7):
                poner(cx - 1 + dx, y, cz - 1 + dz, var((132, 132, 138)) if y < g + 6 else (160, 160, 166))
    for (dx, dz) in [(0, 0), (2, 0), (0, 2), (2, 2)]:
        poner(cx - 1 + dx, g + 7, cz - 1 + dz, (176, 176, 182))
    poner(cx, g, cz + 1, (40, 26, 26)); poner(cx, g + 1, cz + 1, (40, 26, 26))
    deco.append(((cx) * E + 1, (g + 8) * E, (cz) * E + 1, (110, 80, 50)))
    deco.append(((cx) * E + 1, (g + 8) * E + 1, (cz) * E + 1, (110, 80, 50)))
    deco.append(((cx) * E + 2, (g + 8) * E + 1, (cz) * E + 1, (220, 50, 46)))
    luces.append((cx * E + 1.5, (g + 2) * E, (cz + 2) * E + 0.5, 255, 200, 120, 4.0))
    marcar(cx, cz, 3)


# ---- casa gatuna (paredes crema, techo de color, puerta y ventanas con luz)
def casa(cx, cz, techo):
    g = suelo(cx, cz)
    for dx in range(3):
        for dz in range(3):
            for y in range(g, g + 2):
                poner(cx - 1 + dx, y, cz - 1 + dz, var((236, 220, 186)))
            poner(cx - 1 + dx, g + 2, cz - 1 + dz, var(techo))
    for dx in range(3):
        poner(cx - 1 + dx, g + 3, cz, var(techo))
    poner(cx - 1, g + 4, cz, techo); poner(cx + 1, g + 4, cz, techo)          # orejas de gato en el techo
    poner(cx, g, cz + 1, (130, 84, 46))
    deco.append(((cx + 1) * E + 1, (g + 1) * E + 1, (cz + 1) * E + 3, (255, 220, 130)))
    luces.append(((cx) * E + 1.5, (g + 1) * E + 1, (cz + 2) * E + 0.5, 255, 210, 120, 3.0))
    marcar(cx, cz, 2)


# ---- árboles del acercamiento
def arbol(cx, cz, tipo):
    g = suelo(cx, cz)
    if tipo == "roble":
        for y in range(g, g + 3):
            poner(cx, y, cz, var((124, 84, 50)))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for y in (g + 3, g + 4):
                    poner(cx + dx, y, cz + dz, var((52, 128, 60)))
        poner(cx, g + 5, cz, var((70, 150, 72)))
        for _ in range(rnd.randint(1, 3)):                                   # frutos rojos
            fx, fz = rnd.choice([(2, 0), (0, 2), (2, 1), (1, 2)])
            deco.append(((cx - 1) * E + fx * E + rnd.randint(0, 2), (g + 3) * E + rnd.randint(1, 4), (cz - 1) * E + fz * E + 2 + (1 if fz == 2 else 0) * 0, (220, 56, 52)))
    elif tipo == "abedul":
        for y in range(g, g + 4):
            poner(cx, y, cz, var((230, 226, 214)))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                poner(cx + dx, g + 4, cz + dz, var((120, 180, 70)))
        poner(cx, g + 5, cz, var((150, 204, 90)))
    elif tipo == "pino":
        for y in range(g, g + 2):
            poner(cx, y, cz, var((100, 66, 42)))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                poner(cx + dx, g + 2, cz + dz, var((40, 96, 66)))
        poner(cx, g + 3, cz, var((40, 96, 66)))
        poner(cx, g + 4, cz, NIEVE if g >= 8 else var((60, 120, 80)))
    elif tipo == "pantano":
        for y in range(g, g + 3):
            poner(cx, y, cz, var((84, 70, 54)))
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                poner(cx + dx, g + 3, cz + dz, var((84, 104, 64)))
        deco.append(((cx - 1) * E + 1, (g + 3) * E - 1, (cz) * E + 1, (110, 140, 80)))
    marcar(cx, cz, 1)


# ---- castillo de la Fortaleza del Huargo
def castillo(cx, cz):
    g = 5
    MURO, MURO_C, ROJO = (84, 70, 74), (106, 90, 92), (200, 40, 44)
    x0, x1, z0, z1 = cx - 9, cx + 9, cz - 7, cz + 7
    for x in range(x0, x1 + 1):
        for z in range(z0, z1 + 1):
            borde = x in (x0, x1) or z in (z0, z1)
            puerta = z == z1 and abs(x - cx) <= 1
            if borde and not puerta:
                for y in range(g, g + 4):
                    poner(x, y, z, var(MURO))
                if (x + z) % 2 == 0:
                    poner(x, g + 4, z, var(MURO_C))
    for (tx, tz) in [(x0, z0), (x1, z0), (x0, z1), (x1, z1)]:              # torres de esquina con techo rojo
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for y in range(g, g + 7):
                    poner(tx + dx, y, tz + dz, var(MURO))
                poner(tx + dx, g + 7, tz + dz, var(ROJO))
        poner(tx, g + 8, tz, ROJO)
    for dx in range(-3, 4):                                                    # torre del homenaje
        for dz in range(-3, 3):
            for y in range(g, g + 9):
                poner(cx + dx, y, cz - 1 + dz, var(MURO))
            poner(cx + dx, g + 9, cz - 1 + dz, var(ROJO))
    for dx in (-1, 0, 1):
        poner(cx + dx, g, cz + 2, (40, 24, 24)); poner(cx + dx, g + 1, cz + 2, (40, 24, 24))
        poner(cx + dx, g + 2, cz + 2, (40, 24, 24))
    luces.append((cx * E + 1.5, (g + 2) * E, (cz + 3) * E, 255, 140, 60, 6.0))
    for x in (cx - 2, cx + 2):
        luces.append((x * E + 1.5, (g + 3) * E, (z1 + 1) * E, 255, 170, 80, 4.0))
    ocupado_obj[z0 - 1:z1 + 2, x0 - 1:x1 + 2] = True


# ---- faro y muelle del puerto
def faro(cx, cz):
    g = suelo(cx, cz)
    for y in range(g, g + 9):
        c = (236, 60, 56) if ((y - g) // 2) % 2 == 0 else (246, 244, 240)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                if abs(dx) + abs(dz) < 2 or y < g + 2:
                    poner(cx + dx, y, cz + dz, var(c, 0.02))
    poner(cx, g + 9, cz, (255, 236, 140))
    poner(cx, g + 10, cz, (200, 40, 44))
    luces.append((cx * E + 1.5, (g + 9) * E + 1.5, cz * E + 1.5, 255, 236, 150, 10.0))
    marcar(cx, cz, 2)


def muelle(cx, cz, largo=9):
    for i in range(largo):
        x = cx + i
        if 0 <= x < N and not isla[cz, x]:
            for z in (cz, cz + 1):
                poner(x, 0, z, (110, 80, 54))
                poner(x, 1, z, var(MADERA_C))
    luces.append(((cx + largo - 1) * E + 1.5, 2 * E + 1, cz * E + 1.5, 255, 210, 120, 4.0))


# ---- campamento perruno: carpas y empalizada de hueso
def carpa(cx, cz):
    g = suelo(cx, cz)
    for dx in range(3):
        poner(cx - 1 + dx, g, cz, var(MADERA)); poner(cx - 1 + dx, g, cz + 1, var(MADERA))
        poner(cx - 1 + dx, g + 1, cz, var((130, 90, 54)))
    poner(cx, g + 2, cz, (200, 50, 46))
    marcar(cx, cz, 2)


# ------------------------------------------------------------------ colocar hitos
torre(*TORRE_P)
torre(*TORRE_PU)
castillo(*CAST)
if FARO:
    faro(*FARO)
    # muelle desde la costa más cercana al sur del faro
    for dz in range(3, 12):
        z = FARO[1] + dz
        xs = [x for x in range(FARO[0] - 6, N - 1) if isla[z, x] and not isla[z, x + 1]]
        if xs:
            muelle(xs[0] + 1, z)
            break
COLORES_TECHO = [(206, 82, 72), (70, 136, 192), (226, 160, 70), (150, 90, 170), (90, 170, 120)]
puestas = 0
for ang in np.linspace(0, 2 * math.pi, 11)[:-1]:
    for rr in (7, 8, 9, 10):
        x = int(PUEBLO[0] + rr * math.cos(ang)); z = int(PUEBLO[1] + rr * math.sin(ang))
        if 0 < x < N - 1 and 0 < z < N - 1 and libre(x, z, 1):
            casa(x, z, COLORES_TECHO[puestas % len(COLORES_TECHO)]); puestas += 1
            break
for (dx, dz) in [(-8, 6), (8, 5), (6, -10)]:                                  # casas del puerto (techo azul)
    x, z = CENT["puerto"][0] + dx, CENT["puerto"][1] + dz
    if libre(x, z, 1):
        casa(x, z, (70, 136, 192))
camp = (CAST[0] + 20, CAST[1] + 12)
for (dx, dz) in [(0, 0), (5, 1), (2, 5), (7, 6)]:
    x, z = camp[0] + dx, camp[1] + dz
    if 0 < x < N - 1 and 0 < z < N - 1 and libre(x, z, 1):
        carpa(x, z)
for t in np.linspace(0, math.pi * 1.3, 30):                                    # empalizada de hueso
    x, z = int(camp[0] + 4 + 9 * math.cos(t + 2.3)), int(camp[1] + 3 + 8 * math.sin(t + 2.3))
    if 0 <= x < N and 0 <= z < N and isla[z, x] and not camino[z, x] and not lava[z, x] and not ocupado_obj[z, x]:
        g = suelo(x, z)
        poner(x, g, z, var(MADERA)); poner(x, g + 1, z, (240, 232, 210))

# árboles por región (densidad moderada)
DENS = {"bosque": 0.011, "pueblo": 0.003, "pantano": 0.006, "puerto": 0.003, "montana": 0.008, "fort": 0.0}
celdas = [(x, z) for z in range(2, N - 2) for x in range(2, N - 2) if isla[z, x]]
rnd.shuffle(celdas)
for (x, z) in celdas:
    k = region[z, x]
    if rnd.random() > DENS[k] * 9:
        continue
    if not libre(x, z, 1):
        continue
    if any(np.hypot(x - a, z - b) < 6 for (a, b) in [APAR_G, APAR_P, NODOS["pantano"]]):
        continue
    h = suelo(x, z)
    if k == "montana":
        t = "pino"
    elif k == "pantano":
        t = "pantano" if rnd.random() < 0.25 else rnd.choice(["roble", "roble", "abedul"])
    elif h >= 7:
        t = "pino"
    else:
        t = rnd.choice(["roble", "roble", "abedul"])
    if k == "montana" and h >= 12:
        continue
    arbol(x, z, t)

# flores, piedritas y pasto (decoración de 1 bloque, sin colisión)
FLORES = [(255, 236, 110), (255, 160, 190), (250, 250, 255), (190, 160, 255)]
for (x, z) in celdas:
    k = region[z, x]
    if camino[z, x] or lava[z, x] or ocupado_obj[z, x] or rio[z, x] or pozas[z, x]:
        continue
    h = suelo(x, z)
    if k == "montana" and h >= 11:
        continue
    for _ in range(2):
        r = rnd.random()
        ox, oz = rnd.randint(0, 2), rnd.randint(0, 2)
        b = (x * E + ox, h * E, z * E + oz)
        if k == "fort":
            if r < 0.06:
                deco.append(b + ((70, 60, 60),))
            continue
        if r < 0.07:
            deco.append(b + ((150, 150, 156),))
        elif r < 0.17:
            deco.append(b + (rnd.choice(FLORES),))
        elif r < 0.25:
            deco.append(b + ((64, 140, 64),))

# ------------------------------------------------------------------ apariciones y muñeco
def centro(c):
    return {"x": c[0] * E + 1, "z": c[1] * E + 1, "y": suelo(*c) * E}


MUNECO = libre_nodo((APAR_G[0] + 3, APAR_G[1] + 2))
for r in range(1, 12):
    hall = None
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            a, b = APAR_G[0] + 3 + dx, APAR_G[1] + 2 + dz
            if isla[b, a] and not camino[b, a] and not rio[b, a] and not pozas[b, a] and not ocupado_obj[b, a] and H[b, a] == H[APAR_G[1], APAR_G[0]]:
                hall = (a, b)
                break
        if hall:
            break
    if hall:
        MUNECO = hall
        break
ocupado_obj[MUNECO[1], MUNECO[0]] = True

# ------------------------------------------------------------------ zonas
ZONAS = {
    "montana": (0, 0, 36, 27), "pueblo": (0, 27, 36, 20), "bosque": (0, 47, 36, 25),
    "fort": (36, 0, 36, 28), "puerto": (36, 28, 36, 15), "pantano": (36, 43, 36, 29),
}
DATOS = {k: dict(nombre=n, nivel=nv, bando={"cat": "gatos", "war": "disputa", "dog": "perros"}[o]) for k, ((_c), n, nv, o) in REG.items()}


def zona_de_celda(x, z):
    for k, (x0, z0, w, l) in ZONAS.items():
        if x0 * F <= x < (x0 + w) * F and z0 * F <= z < (z0 + l) * F:
            return k
    return None


def armar():
    salida = {k: {"cubos": [], "luces": []} for k in ZONAS}
    for (x, y, z), (c, cl) in col.items():
        k = zona_de_celda(x, z)
        if k:
            salida[k]["cubos"] += [x * E, y * E, z * E, E, int(c[0]), int(c[1]), int(c[2]), cl]
    for (bx, by, bz, c) in deco:
        k = zona_de_celda(int(bx) // E, int(bz) // E)
        if k:
            salida[k]["cubos"] += [int(bx), int(by), int(bz), 1, int(c[0]), int(c[1]), int(c[2]), 3]
    for l in luces:
        k = zona_de_celda(int(l[0]) // E, int(l[2]) // E)
        if k:
            salida[k]["luces"].append([round(float(v), 2) for v in l[:3]] + [int(v) for v in l[3:6]] + [round(float(l[6]), 2)])
    zonas = {}
    for k, (x0, z0, w, l) in ZONAS.items():
        d = dict(id=k, **DATOS[k], origen={"x": x0 * F * E, "z": z0 * F * E}, ancho=w * F * E, largo=l * F * E, escala=E,
                 cubos=salida[k]["cubos"], luces=salida[k]["luces"], uniones=[], aparicion={}, objetos=[])
        zonas[k] = d
    zonas[zona_de_celda(*APAR_G)]["aparicion"]["gatos"] = centro(APAR_G)
    zonas[zona_de_celda(*APAR_P)]["aparicion"]["perros"] = centro(APAR_P)
    m = centro(MUNECO)
    zonas[zona_de_celda(*MUNECO)]["objetos"].append({"tipo": "muneco_entrenamiento", "x": m["x"], "z": m["z"], "y": m["y"], "huella": 1})
    # uniones: celdas de camino a ambos lados de cada borde entre zonas
    for z in range(N):
        for x in range(N):
            if not camino[z, x]:
                continue
            a = zona_de_celda(x, z)
            for dx, dz in ((1, 0), (0, 1)):
                b_ = zona_de_celda(x + dx, z + dz) if x + dx < N and z + dz < N else None
                if b_ and b_ != a and camino[z + dz, x + dx]:
                    zonas[a]["uniones"].append({"x": x * E + 1, "z": z * E + 1, "hacia": b_, "otra_x": (x + dx) * E + 1, "otra_z": (z + dz) * E + 1})
    return zonas


def validar():
    """Celdas pisables (no agua, lava, poza ni edificio/tronco); se pasa a una vecina si el desnivel es <= 1 cubo."""
    alto = {}
    bloque = set()
    for (x, y, z), (c, cl) in col.items():
        if cl in (1, 2):
            bloque.add((x, z))
    tope = {}
    for (x, y, z) in col:
        if y == 0 or (x, y - 1, z) in col:
            pass
    for z in range(N):
        for x in range(N):
            y = 0
            while (x, y, z) in col:
                y += 1
            tope[(x, z)] = y
    def pisable(c):
        x, z = c
        return 0 <= x < N and 0 <= z < N and c not in bloque and (tope[c] == suelo(x, z) or camino[z, x] or puente[z, x]) and tope[c] > 0
    ini = APAR_G
    vis = {ini}
    cola = [ini]
    while cola:
        c = cola.pop()
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n_ = (c[0] + dx, c[1] + dz)
            if n_ not in vis and pisable(n_) and abs(tope[n_] - tope[c]) <= 1:
                vis.add(n_)
                cola.append(n_)
    faltan = [k for k, c in NODOS.items() if c not in vis]
    return len(vis), faltan, APAR_P in vis


def main():
    zonas = armar()
    os.makedirs(SALIDA, exist_ok=True)
    for k, d in zonas.items():
        with open(os.path.join(SALIDA, k + ".json"), "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, separators=(",", ":"))
    indice = {"nombre": "Mundo", "inicio": zonas[zona_de_celda(*APAR_G)]["aparicion"]["gatos"],
              "zonas": [{"id": k, "archivo": k + ".json", "nombre": d["nombre"], "nivel": d["nivel"], "bando": d["bando"],
                         "origen": d["origen"], "ancho": d["ancho"], "largo": d["largo"]} for k, d in zonas.items()]}
    with open(os.path.join(SALIDA, "indice.json"), "w", encoding="utf-8") as f:
        json.dump(indice, f, ensure_ascii=False, indent=1)
    n, faltan, perros = validar()
    tam = sum(os.path.getsize(os.path.join(SALIDA, k + ".json")) for k in zonas) / 1e6
    print(f"cubos grandes {len(col)}  decoración {len(deco)}  luces {len(luces)}  archivos {tam:.1f} MB")
    print(f"celdas alcanzables desde los gatos: {n}; nodos sin llegar: {faltan or 'ninguno'}; base perros alcanzable: {perros}")
    if faltan or not perros:
        sys.exit(1)


if __name__ == "__main__":
    main()
