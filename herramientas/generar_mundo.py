"""Genera el mundo completo (Fase 1d) a partir del concepto elegido por el dueño.

Uso:  python3 herramientas/generar_mundo.py
Salida: juego/datos/mundo.json  (mismo formato que pantano_pulga.json + "regiones", "region", "aparicion")

Base: herramientas/mapa_mundo_concepto.py (referencias/mapa_mundial.png), grilla 72x72 escalada x3 = 216x216:
misma forma de la isla (mismos ruidos y semillas, interpolados), misma ubicación de las 6 regiones,
mismo río, mismos caminos entre regiones, mismas alturas por región.

Reglas (las mismas que usa el juego 3D):
- celda (x, z); "h" = altura de la columna; el agua (mar, río, pozas) está a h = 1 y no se pisa; la lava tampoco.
- se puede subir/bajar 1 bloque; los caminos nunca cambian más de 1 bloque entre celdas seguidas.
- un objeto bloquea las celdas donde tiene cubos a menos de 2 bloques del suelo (objetos_bloques.json).
Solo se usan bloques de arte/terreno y objetos de herramientas/objetos_bloques.json.
"""
import json, math, os, random, sys
from collections import deque

import numpy as np
from PIL import Image
from scipy import ndimage

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N0, K = 72, 3                 # concepto y factor de escala
N = N0 * K                    # 216
rnd = random.Random(8)

# ------------------------------------------------------------------ regiones (del concepto)
REGIONES = [
    # id, (x, z) en el concepto, nombre, nivel, bando
    ("bosque", (22, 56), "Bosque de los Bigotes", "Nv 1–10", "gatos"),
    ("pueblo", (24, 36), "Pueblo Tejado", "Nv 5–15", "gatos"),
    ("pantano", (42, 46), "Pantano Pulga", "Nv 20–30", "disputa"),
    ("puerto", (58, 36), "Puerto Sardina", "Nv 15–25", "disputa"),
    ("montana", (22, 16), "Montañas del Hueso", "Nv 30–40", "perros"),
    ("fort", (50, 16), "Fortaleza del Huargo", "Nv 40–50", "perros"),
]
RID = {r[0]: i for i, r in enumerate(REGIONES)}
CENTRO = {r[0]: (r[1][0] * K + 1, r[1][1] * K + 1) for r in REGIONES}


def ruido(seed, cel):
    """Igual que smooth() del concepto (72x72, índice [z, x]) y luego interpolado a 216x216."""
    r = np.random.RandomState(seed).rand(N0 // cel + 3, N0 // cel + 3)
    a = np.array(Image.fromarray((r * 255).astype(np.uint8)).resize(((N0 // cel + 3) * cel,) * 2, Image.BICUBIC))[:N0, :N0] / 255.0
    return np.array(Image.fromarray(a.astype(np.float32), "F").resize((N, N), Image.BICUBIC))


# coordenadas del concepto en el centro de cada celda nueva; arrays con índice [z, x] como el concepto
zz, xx = np.mgrid[0:N, 0:N].astype(float)
ux, uz = (xx + 0.5) / K - 0.5, (zz + 0.5) / K - 0.5

# ------------------------------------------------------------------ isla
isl = 1 - np.sqrt(((ux - 36) / 33.0) ** 2 + ((uz - 36) / 31.0) ** 2)
tierra = (isl + (ruido(1, 9) - 0.5) * 0.45 + (ruido(2, 4) - 0.5) * 0.12) > 0.08
tierra &= ~((((ux - 66) / 8.0) ** 2 + ((uz - 40) / 6.0) ** 2) < 1)          # bahía del puerto
etq, n = ndimage.label(tierra)
tierra = etq == (np.argmax(np.bincount(etq.ravel())[1:]) + 1)                # solo la isla principal
tierra = ndimage.binary_fill_holes(tierra)
tierra[:3, :] = tierra[-3:, :] = tierra[:, :3] = tierra[:, -3:] = False        # mar en el borde

jit = (ruido(3, 12) - 0.5) * 10
dist = np.stack([np.hypot(ux - cx + jit, uz - cz - jit) for _, (cx, cz), *_ in REGIONES], 0)
reg = np.argmin(dist, 0)
mn = ruido(5, 5)

# ------------------------------------------------------------------ alturas (fórmulas del concepto)
h = np.ones((N, N), int)
for z in range(N):
    for x in range(N):
        if not tierra[z, x]:
            continue
        r = REGIONES[reg[z, x]][0]
        if r == "montana":
            d = math.hypot(ux[z, x] - 22, uz[z, x] - 16)
            h[z, x] = 2 + int(max(0, 11 - d * 0.55) * (0.6 + 0.6 * mn[z, x]))
        elif r == "fort":
            h[z, x] = 3 + int(2 * mn[z, x])
        elif r == "pantano":
            h[z, x] = 2
        else:
            h[z, x] = 2 + (1 if mn[z, x] > 0.62 else 0)

costa = tierra & ~ndimage.binary_erosion(tierra, iterations=2 * K)


def suavizar():
    """Fuera de las montañas, ninguna celda queda más de 1 bloque sobre un vecino de tierra (se baja)."""
    cambio = True
    while cambio:
        cambio = False
        for z in range(1, N - 1):
            for x in range(1, N - 1):
                if not tierra[z, x] or REGIONES[reg[z, x]][0] == "montana":
                    continue
                m = min(h[z + dz, x + dx] for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)) if tierra[z + dz, x + dx])
                if h[z, x] > m + 1:
                    h[z, x] = m + 1
                    cambio = True


# playas a h = 2 (salvo en montaña y fortaleza, que caen en acantilado al mar)
for z in range(N):
    for x in range(N):
        if costa[z, x] and REGIONES[reg[z, x]][0] not in ("montana", "fort"):
            h[z, x] = 2

# ------------------------------------------------------------------ río (mismos puntos del concepto)
RIO_PTS = [(26, 22), (28, 28), (30, 33), (36, 37), (44, 38), (52, 39), (60, 40), (66, 40)]
rio = np.zeros((N, N), bool)
for (a, b) in zip(RIO_PTS, RIO_PTS[1:]):
    for t in np.linspace(0, 1, 120):
        cx, cz = (a[0] + (b[0] - a[0]) * t + 0.5) * K, (a[1] + (b[1] - a[1]) * t) * K + 1
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                if dx * dx + dz * dz <= 4:
                    xi, zi = int(round(cx)) + dx, int(round(cz)) + dz
                    if 0 <= xi < N and 0 <= zi < N:
                        rio[zi, xi] = True
rio &= tierra
# valle del río: la orilla baja de a 1 bloque hacia el agua
d_rio = ndimage.distance_transform_cdt(~rio, metric="taxicab")
for z in range(N):
    for x in range(N):
        if tierra[z, x] and not rio[z, x]:
            h[z, x] = min(h[z, x], 1 + d_rio[z, x])
suavizar()

agua = ~tierra | rio
tipo = np.empty((N, N), object)
for z in range(N):
    for x in range(N):
        if agua[z, x]:
            tipo[z, x] = "agua"
            h[z, x] = 1
            continue
        r = REGIONES[reg[z, x]][0]
        if r == "montana":
            tipo[z, x] = "nieve" if h[z, x] >= 9 else "piedra"
        elif r == "fort":
            tipo[z, x] = "suelo_fortaleza"
        elif r == "pantano":
            tipo[z, x] = "pantano"
        else:
            tipo[z, x] = "pasto"
        if costa[z, x] and r not in ("montana", "fort"):
            tipo[z, x] = "arena"

# ------------------------------------------------------------------ caminos (mismas uniones del concepto)
UNIONES = [("bosque", "pueblo"), ("pueblo", "pantano"), ("pantano", "puerto"), ("pueblo", "montana"),
           ("montana", "fort"), ("puerto", "fort"), ("bosque", "pantano")]
camino, puente = set(), set()


def trazar(a, b):
    """Curva del concepto (cuadrática con el mismo desvío) en celdas de 216, sin saltos diagonales."""
    a = (a[0] / K, a[1] / K)
    b = (b[0] / K, b[1] / K)
    mx, mz = (a[0] + b[0]) / 2 + (b[1] - a[1]) * 0.12, (a[1] + b[1]) / 2 - (b[0] - a[0]) * 0.12
    pts = []
    for t in np.linspace(0, 1, 2000):
        x = (1 - t) ** 2 * a[0] + 2 * (1 - t) * t * mx + t * t * b[0]
        z = (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * mz + t * t * b[1]
        c = (int(round(x * K)), int(round(z * K)))
        if not pts or c != pts[-1]:
            if pts and c[0] != pts[-1][0] and c[1] != pts[-1][1]:
                pts.append((c[0], pts[-1][1]))
            pts.append(c)
    return pts


trazas = [trazar(CENTRO[a], CENTRO[b]) for a, b in UNIONES]
for traza in trazas:
    # 1) puentes donde el camino cruza agua (río, bahía): a la altura de la orilla de partida
    i = 0
    while i < len(traza):
        x, z = traza[i]
        if agua[z, x] and i > 0:
            j = i
            while j < len(traza) and agua[traza[j][1], traza[j][0]]:
                j += 1
            ini = traza[i - 1]
            fin = traza[min(j, len(traza) - 1)]
            hp = max(2, min(h[ini[1], ini[0]], h[fin[1], fin[0]]))
            for k in range(i, j):
                puente.add(traza[k])
                h[traza[k][1], traza[k][0]] = hp
            i = j
        else:
            i += 1
    # 2) escalones de 1 bloque a lo largo del camino
    prev = None
    for (x, z) in traza:
        if (x, z) in puente:
            prev = h[z, x]
            continue
        if prev is not None:
            h[z, x] = int(np.clip(h[z, x], prev - 1, prev + 1))
        prev = h[z, x]
        camino.add((x, z))
# camino de 2 de ancho (el vecino +x / +z a la misma altura), sin tocar agua ni puentes
for (x, z) in list(camino):
    for (dx, dz) in ((1, 0), (0, 1)):
        c = (x + dx, z + dz)
        if c not in camino and c not in puente and not agua[c[1], c[0]] and abs(h[c[1], c[0]] - h[z, x]) <= 1:
            camino.add(c)
            h[c[1], c[0]] = h[z, x]
for (x, z) in puente:
    tipo[z, x] = "madera_puente"
    # puente de 2 de ancho sobre el agua
    for (dx, dz) in ((1, 0), (0, 1)):
        c = (x + dx, z + dz)
        if agua[c[1], c[0]] and c not in puente:
            tipo[c[1], c[0]] = "madera_puente"
            h[c[1], c[0]] = h[z, x]
for (x, z) in camino:
    if not agua[z, x]:
        tipo[z, x] = "camino"


def pisable_tipo(x, z):
    return tipo[z, x] not in ("agua", "lava")


# ------------------------------------------------------------------ muelle del Puerto Sardina (madera sobre el mar)
qx, qz = CENTRO["puerto"]
x = qx
while x < N - 4 and tierra[qz, x]:
    x += 1
for k in range(0, 10):
    for dz in (0, 1):
        if x + k < N - 3 and agua[qz + dz, x + k]:
            tipo[qz + dz, x + k] = "madera_puente"
            h[qz + dz, x + k] = 2
# camino desde el centro del puerto hasta el muelle
for xx_ in range(qx, x):
    for dz in (0, 1):
        if not agua[qz + dz, xx_]:
            tipo[qz + dz, xx_] = "camino"
            h[qz + dz, xx_] = 2
            camino.add((xx_, qz + dz))

# ------------------------------------------------------------------ pozas del pantano y lava de la fortaleza
ocupado = set()                       # celdas reservadas (objetos y su margen)
cerca_camino = set()
for (x, z) in camino | puente:
    for dx in range(-2, 3):
        for dz in range(-2, 3):
            cerca_camino.add((x + dx, z + dz))
especiales = set()                    # pozas y lava
for _ in range(400):
    if len(especiales) >= 10 * 9:
        break
    x, z = rnd.randrange(N), rnd.randrange(N)
    if REGIONES[reg[z, x]][0] != "pantano":
        continue
    celdas = [(x + dx, z + dz) for dx in range(3) for dz in range(3)]
    if all(tierra[c[1], c[0]] and not rio[c[1], c[0]] and tipo[c[1], c[0]] == "pantano" and c not in cerca_camino for c in celdas):
        for c in celdas:
            tipo[c[1], c[0]] = "agua"
            h[c[1], c[0]] = 1
            agua[c[1], c[0]] = True
            especiales.add(c)
for _ in range(10):                   # ríos de lava (concepto: 7 de 6 celdas; aquí más largos por la escala)
    for _ in range(200):
        x, z = rnd.randrange(N), rnd.randrange(N)
        if REGIONES[reg[z, x]][0] == "fort" and tipo[z, x] == "suelo_fortaleza" and (x, z) not in cerca_camino:
            break
    for k in range(18):
        if 0 < x < N - 1 and 0 < z < N - 1 and tipo[z, x] == "suelo_fortaleza" and REGIONES[reg[z, x]][0] == "fort" \
                and (x, z) not in cerca_camino and math.hypot(x - CENTRO["fort"][0], z - CENTRO["fort"][1]) > 12:
            tipo[z, x] = "lava"
            especiales.add((x, z))
        x += rnd.choice([0, 1])
        z += rnd.choice([0, 1, -1])

# ------------------------------------------------------------------ objetos
with open(os.path.join(RAIZ, "herramientas", "objetos_bloques.json"), encoding="utf-8") as f:
    DEFS = json.load(f)
objetos = []


def libre(c, r, margen=1):
    for dx in range(-r - margen, r + margen + 1):
        for dz in range(-r - margen, r + margen + 1):
            n2 = (c[0] + dx, c[1] + dz)
            if not (3 <= n2[0] < N - 3 and 3 <= n2[1] < N - 3):
                return False
            dentro = abs(dx) <= r and abs(dz) <= r
            if n2 in ocupado or (dentro and (n2 in camino or n2 in puente or n2 in especiales)):
                return False
            if not pisable_tipo(*n2) or tipo[n2[1], n2[0]] == "madera_puente":
                return False
            if dentro and h[n2[1], n2[0]] != h[c[1], c[0]]:
                return False
    return True


def poner(nombre, c):
    n = int(DEFS[nombre]["huella"]) if nombre in DEFS else 1
    r = n // 2
    objetos.append({"tipo": nombre, "x": c[0], "z": c[1], "huella": n})
    for dx in range(-r - 1, r + 2):
        for dz in range(-r - 1, r + 2):
            ocupado.add((c[0] + dx, c[1] + dz))


def aplanar(c, r, alto):
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            x, z = c[0] + dx, c[1] + dz
            if pisable_tipo(x, z) and tipo[z, x] != "madera_puente":
                h[z, x] = alto


def cerca_libre(c, r, radio=12, aplanar_si=True):
    """Busca la celda más cercana a c donde cabe un objeto de huella 2r+1 (aplanando el suelo si hace falta)."""
    mejores = sorted(((dx * dx + dz * dz, (c[0] + dx, c[1] + dz)) for dx in range(-radio, radio + 1) for dz in range(-radio, radio + 1)))
    for _, p in mejores:
        if not (3 <= p[0] < N - 3 and 3 <= p[1] < N - 3) or not tierra[p[1], p[0]]:
            continue
        if libre(p, r):
            return p
        if aplanar_si:
            # aplanar solo si toda la huella es tierra pisable sin caminos y con poca diferencia de altura
            cel = [(p[0] + dx, p[1] + dz) for dx in range(-r, r + 1) for dz in range(-r, r + 1)]
            if all(pisable_tipo(*q) and q not in camino and q not in puente and q not in especiales and q not in ocupado
                   and tipo[q[1], q[0]] != "madera_puente" and abs(h[q[1], q[0]] - h[p[1], p[0]]) <= 1 for q in cel):
                aplanar(p, r, h[p[1], p[0]])
                if libre(p, r):
                    return p
    return None


# apariciones: gatos en el Bosque, perros en la Fortaleza (junto al camino, en el centro de la región)
aparicion = {}
for lado, rg in (("gatos", "bosque"), ("perros", "fort")):
    c = CENTRO[rg]
    p = min(camino, key=lambda q: (q[0] - c[0]) ** 2 + (q[1] - c[1]) ** 2)
    aparicion[lado] = {"x": p[0], "z": p[1]}
    for dx in range(-2, 3):
        for dz in range(-2, 3):
            ocupado.add((p[0] + dx, p[1] + dz))
inicio = aparicion["gatos"]

# muñeco de entrenamiento junto a la aparición de los gatos
pm = cerca_libre((inicio["x"] + 4, inicio["z"] + 1), 0, 8)
poner("muneco_entrenamiento", pm)
for dx in range(-5, 6):                 # claro alrededor del muñeco: que ninguna copa lo tape
    for dz in range(-5, 6):
        ocupado.add((pm[0] + dx, pm[1] + dz))

# torres de captura: una por región en disputa, junto a su centro
for rg in ("puerto", "pantano"):
    p = cerca_libre(CENTRO[rg], 1, 14)
    poner("torre_captura", p)

# casas gatunas del Pueblo Tejado y del Puerto (posiciones del concepto x3)
CASAS = [("pueblo", (-6, -4), "casa_gatuna_roja"), ("pueblo", (0, -6), "casa_gatuna_azul"), ("pueblo", (5, -2), "casa_gatuna_naranja"),
         ("pueblo", (-5, 3), "casa_gatuna_morada"), ("pueblo", (2, 3), "casa_gatuna_roja"),
         ("puerto", (-4, -3), "casa_gatuna_azul"), ("puerto", (-1, 3), "casa_gatuna_azul")]
for rg, (dx, dz), nombre in CASAS:
    c = CENTRO[rg]
    p = cerca_libre((c[0] + dx * K + 1, c[1] + dz * K + 1), 1, 6)
    if p:
        poner(nombre, p)

# carpas perrunas (campamentos del concepto x3) y empalizadas alrededor de la aparición de los perros
for (cx, cz) in [(14, 24), (32, 22), (38, 52), (46, 42), (52, 30), (60, 26), (40, 12)]:
    p = cerca_libre((cx * K + 1, cz * K + 1), 1, 5)
    if p:
        poner("carpa_perruna", p)
pf = (aparicion["perros"]["x"], aparicion["perros"]["z"])
for k in range(48):
    a = 2 * math.pi * k / 48
    c = (int(round(pf[0] + 11 * math.cos(a))), int(round(pf[1] + 11 * math.sin(a))))
    if libre(c, 0, 0) and c not in cerca_camino:
        poner("empalizada_hueso", c)
        for dx in range(-1, 2):            # deja pegadas las empalizadas vecinas
            for dz in range(-1, 2):
                ocupado.discard((c[0] + dx, c[1] + dz))
        ocupado.add(c)

# faroles a lo largo de los caminos
for traza in trazas:
    for i, c in enumerate(traza):
        if i % 24 == 12 and c not in puente:
            for d in ((-2, 0), (0, -2), (2, 0), (0, 2)):
                n2 = (c[0] + d[0], c[1] + d[1])
                if libre(n2, 0) and n2 not in camino and abs(h[n2[1], n2[0]] - h[c[1], c[0]]) <= 1:
                    poner("farol", n2)
                    break

# árboles, arbustos y rocas: densidad del Pantano Pulga (20 árboles, 30 arbustos y 18 rocas en 40x40)
celdas_tierra = [(x, z) for z in range(N) for x in range(N) if tierra[z, x] and pisable_tipo(x, z)]
rnd.shuffle(celdas_tierra)
PESO = {"bosque": 2.0, "pueblo": 0.6, "puerto": 0.5, "pantano": 1.0, "montana": 1.0, "fort": 0.0}
meta_arboles = int(len(celdas_tierra) * 20 / 1600)
total = sum(PESO[REGIONES[reg[z, x]][0]] for x, z in celdas_tierra)
cuota = {k: 0 for k in PESO}
for x, z in celdas_tierra:
    cuota[REGIONES[reg[z, x]][0]] += 1
cuota = {k: int(meta_arboles * PESO[k] * cuota[k] / total) for k in cuota}
puestos = {k: 0 for k in PESO}
arboles = 0
for c in celdas_tierra:
    rg = REGIONES[reg[c[1], c[0]]][0]
    if puestos[rg] >= cuota[rg] or c in cerca_camino or tipo[c[1], c[0]] not in ("pasto", "nieve", "piedra", "pantano"):
        continue
    if not libre(c, 1):
        continue
    hh = h[c[1], c[0]]
    if rg == "montana":
        t = "arbol_pino_nevado" if hh >= 8 else "arbol_pino"
    elif rg == "bosque":
        t = rnd.choice(["arbol_roble", "arbol_roble", "arbol_abedul", "arbol_pino"])
    else:
        t = rnd.choice(["arbol_roble", "arbol_abedul", "arbol_roble", "arbol_pino"])
    poner(t, c)
    puestos[rg] += 1
    arboles += 1
for nombre, por_1600 in (("arbusto", 30), ("roca", 18)):
    meta = int(len(celdas_tierra) * por_1600 / 1600)
    k = 0
    for c in celdas_tierra:
        if k >= meta:
            break
        if tipo[c[1], c[0]] in ("agua", "lava", "madera_puente", "camino", "suelo_fortaleza") or c in ocupado or c in cerca_camino:
            continue
        objetos.append({"tipo": nombre, "x": c[0], "z": c[1], "huella": 1})
        ocupado.add(c)
        k += 1

# ------------------------------------------------------------------ validación (mismas reglas del juego 3D)
bloq = set()
for o in objetos:
    if o["tipo"] == "muneco_entrenamiento":
        bloq.add((o["x"], o["z"]))
        continue
    r = int(o["huella"]) // 2
    for cubo in DEFS[o["tipo"]]["cubos"]:
        if int(cubo[1]) < 2:
            bloq.add((o["x"] + int(cubo[0]) - r, o["z"] + int(cubo[2]) - r))


def pisable(c):
    x, z = c
    return 0 <= x < N and 0 <= z < N and pisable_tipo(x, z) and c not in bloq


ini = (inicio["x"], inicio["z"])
vis = {ini}
cola = deque([ini])
while cola:
    a = cola.popleft()
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        b = (a[0] + d[0], a[1] + d[1])
        if b not in vis and pisable(b) and abs(int(h[b[1], b[0]]) - int(h[a[1], a[0]])) <= 1:
            vis.add(b)
            cola.append(b)
errores = []
assert not any(tipo[z, x] in ("agua", "lava") for x, z in vis), "se puede pisar agua o lava"
for rid, *_ in REGIONES:
    c = CENTRO[rid]
    cerca = min(camino, key=lambda q: (q[0] - c[0]) ** 2 + (q[1] - c[1]) ** 2)
    total_r = sum(1 for x, z in celdas_tierra if REGIONES[reg[z, x]][0] == rid)
    alcanz = sum(1 for x, z in vis if REGIONES[reg[z, x]][0] == rid)
    print(f"  {rid:8s} centro alcanzable: {cerca in vis}  celdas alcanzables {alcanz}/{total_r}")
    if cerca not in vis:
        errores.append("región sin conexión: " + rid)
pp = (aparicion["perros"]["x"], aparicion["perros"]["z"])
if pp not in vis:
    errores.append("aparición de perros sin conexión")
for o in objetos:
    if o["tipo"] in ("torre_captura", "muneco_entrenamiento"):
        r = int(o["huella"]) // 2 + 1
        vecinos = [(o["x"] + dx, o["z"] + dz) for dx in range(-r, r + 1) for dz in range(-r, r + 1)]
        if not any(v in vis for v in vecinos):
            errores.append(f"{o['tipo']} en ({o['x']}, {o['z']}) sin acceso")
if errores:
    print("ERROR:", *errores, sep="\n  ")
    sys.exit(1)

# ------------------------------------------------------------------ salida
region = [[int(reg[z, x]) if tierra[z, x] else -1 for z in range(N)] for x in range(N)]
datos = {
    "nombre": "Mundo",
    "ancho": N, "largo": N,
    "inicio": inicio,
    "aparicion": aparicion,
    "alturas": [[int(h[z, x]) for z in range(N)] for x in range(N)],
    "tipos": [[str(tipo[z, x]) for z in range(N)] for x in range(N)],
    "objetos": objetos,
    "regiones": [{"id": r[0], "nombre": r[2], "nivel": r[3], "bando": r[4], "x": CENTRO[r[0]][0], "z": CENTRO[r[0]][1]} for r in REGIONES],
    "region": region,
}
with open(os.path.join(RAIZ, "juego", "datos", "mundo.json"), "w", encoding="utf-8") as f:
    json.dump(datos, f, ensure_ascii=False, separators=(",", ":"))
cuenta = {}
for o in objetos:
    cuenta[o["tipo"]] = cuenta.get(o["tipo"], 0) + 1
print("ok", N, "x", N, "tierra", len(celdas_tierra), "alcanzables", len(vis), "objetos", len(objetos), cuenta)
print("aparición gatos", inicio, "perros", aparicion["perros"], "altura máx", int(h.max()))
