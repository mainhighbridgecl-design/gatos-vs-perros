"""Genera el mapa de prueba "Pantano Pulga" (40x40) y una vista previa.

Uso:  python3 herramientas/generar_mapa.py
Salida: juego/datos/pantano_pulga.json  y  referencias/preview_pantano_pulga.png

Coordenadas: celda (x, z) en el suelo; "h" = altura de la columna en bloques
(la cara superior del último bloque está a la altura h). El agua y el puente
cuentan como superficie a su altura, pero el agua no es transitable.
"""
import json, math, os, random
import numpy as np
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 40
TORRE = (28, 10)          # centro de la meseta de la torre
INICIO = (6, 32)          # aparición del jugador
MUNECO = (10, 33)          # muñeco de entrenamiento
rnd = random.Random(7)


def ruido(seed, cel):
    r = np.random.RandomState(seed).rand(N // cel + 3, N // cel + 3)
    im = Image.fromarray((r * 255).astype(np.uint8)).resize(((N // cel + 3) * cel,) * 2, Image.BICUBIC)
    return np.array(im)[:N, :N] / 255.0


A, B = ruido(3, 8), ruido(4, 4)
h = np.zeros((N, N), int)
for x in range(N):
    for z in range(N):
        v = 3.0 + 3.4 * (A[x, z] - 0.5) + 0.8 * (B[x, z] - 0.5)
        v += 8.0 * max(0, 1 - math.hypot(x - 37, z - 1) / 12)    # montaña NE
        v += 5.0 * max(0, 1 - math.hypot(x - 3, z - 3) / 10)     # colina NO
        v += 3.0 * max(0, 1 - math.hypot(x - 36, z - 30) / 8)    # loma SE
        h[x, z] = int(max(2, min(11, round(v))))

# meseta de la torre (h=6) con anillo de terraza (h=5, 4)
for x in range(N):
    for z in range(N):
        d = math.hypot(x - TORRE[0], z - TORRE[1])
        if d < 4.6:
            h[x, z] = 6
        elif d < 6.6:
            h[x, z] = max(min(h[x, z], 5), 5)
        elif d < 8.4:
            h[x, z] = max(min(h[x, z], 4), 4)

# zona de inicio y aldea baja (h=2) + pantano al sur (h=2, bloques de pantano)
for x in range(N):
    for z in range(N):
        if math.hypot(x - INICIO[0] - 2, z - INICIO[1] + 1) < 6:
            h[x, z] = 2

# río: entra por el norte, baja en curva hacia el sur
rio = set()
PR = [(15, 0), (16, 8), (19, 16), (18, 24), (21, 32), (24, 39)]
for a, b in zip(PR, PR[1:]):
    for t in np.linspace(0, 1, 40):
        cx, cz = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        for dx in (-1, 0, 1):
            xi, zi = int(round(cx)) + dx, int(round(cz))
            if 0 <= xi < N and 0 <= zi < N:
                rio.add((xi, zi))
for (x, z) in list(rio):
    for dx in range(-3, 4):
        for dz in range(-3, 4):
            xi, zi = x + dx, z + dz
            if 0 <= xi < N and 0 <= zi < N and (xi, zi) not in rio:
                h[xi, zi] = min(h[xi, zi], 1 + max(abs(dx), abs(dz)))
for c in rio:
    h[c] = 1

# caminos: inicio -> puente -> terrazas -> torre (escalones de 1 bloque)
camino, puente = set(), set()
RUTA = [INICIO, (12, 28), (18, 27), (24, 24), (26, 18), (27, 14)]


def linea(a, b):
    n = max(abs(b[0] - a[0]), abs(b[1] - a[1]))
    for i in range(n + 1):
        yield (round(a[0] + (b[0] - a[0]) * i / n), round(a[1] + (b[1] - a[1]) * i / n))


traza = []
for a, b in zip(RUTA, RUTA[1:]):
    for c in linea(a, b):
        if not traza or traza[-1] != c:
            if traza and abs(c[0] - traza[-1][0]) + abs(c[1] - traza[-1][1]) == 2:
                traza.append((c[0], traza[-1][1]))      # sin saltos en diagonal
            traza.append(c)

# alturas del camino: escalera continua (máx. 1 bloque por paso)
idx_p = [i for i, c in enumerate(traza) if c in rio]
for i in idx_p:
    puente.add(traza[i])
hp = 2
alt = [0] * len(traza)
ini, fin = idx_p[0], idx_p[-1]
for i in range(ini, fin + 1):
    alt[i] = hp
prev = hp
for i in range(ini - 1, -1, -1):            # hacia el inicio
    nh = prev + max(-1, min(1, h[traza[i]] - prev))
    alt[i] = nh
    prev = nh
resto = len(traza) - 1 - fin                  # hacia la torre: rampa pareja hasta h=6
for k, i in enumerate(range(fin + 1, len(traza))):
    alt[i] = hp + round((6 - hp) * (k + 1) / resto)
for c, nh in zip(traza, alt):
    if c in puente:
        continue
    h[c] = nh
    camino.add(c)
# ensanchar el camino a 2 celdas donde se pueda (misma altura)
ts = set(traza)
for c, nh in zip(traza, alt):
    if c in puente:
        continue
    for d in ((1, 0), (0, 1)):
        n2 = (c[0] + d[0], c[1] + d[1])
        if 0 <= n2[0] < N and 0 <= n2[1] < N and n2 not in rio and n2 not in ts and n2 not in camino and abs(h[n2] - nh) <= 1:
            h[n2] = nh
            camino.add(n2)
for c in puente:
    h[c] = hp          # el puente se dibuja sobre el agua a la altura de la orilla
# la torre queda conectada: entrada al borde de la meseta
for c in linea((27, 14), TORRE):
    h[c] = max(h[c], min(6, h[c]))

# tipo de bloque superior
tipo = [["pasto"] * N for _ in range(N)]
for x in range(N):
    for z in range(N):
        if (x, z) in puente:
            tipo[x][z] = "madera_puente"
        elif (x, z) in rio:
            tipo[x][z] = "agua"
        elif (x, z) in camino:
            tipo[x][z] = "camino"
        elif h[x, z] >= 9:
            tipo[x][z] = "nieve"
        elif h[x, z] >= 8:
            tipo[x][z] = "piedra"
        elif math.hypot(x - TORRE[0], z - TORRE[1]) < 4.6:
            tipo[x][z] = "suelo_fortaleza"
        elif z > 33 and x < 16 and h[x, z] <= 2:
            tipo[x][z] = "pantano"
        elif any((x + dx, z + dz) in rio for dx in (-1, 0, 1) for dz in (-1, 0, 1)) and h[x, z] <= 2:
            tipo[x][z] = "arena"

# objetos (huella 1x1 o 3x3; "celda" = centro)
ocupado = set()
objetos = []


def libre(c, r):
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            n2 = (c[0] + dx, c[1] + dz)
            if not (0 <= n2[0] < N and 0 <= n2[1] < N):
                return False
            if n2 in ocupado or n2 in camino or n2 in rio or n2 in puente:
                return False
            if h[n2] != h[c]:
                return False
    return True


def poner(nombre, c, huella):
    r = huella // 2
    objetos.append({"tipo": nombre, "x": c[0], "z": c[1], "huella": huella})
    for dx in range(-1, 2):
        for dz in range(-1, 2):
            ocupado.add((c[0] + dx, c[1] + dz))
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            ocupado.add((c[0] + dx, c[1] + dz))


poner("torre_captura", TORRE, 3)
for c in [INICIO, MUNECO]:
    for dx in range(-1, 2):
        for dz in range(-1, 2):
            ocupado.add((c[0] + dx, c[1] + dz))
objetos.append({"tipo": "muneco_entrenamiento", "x": MUNECO[0], "z": MUNECO[1], "huella": 1})
# faroles a lo largo del camino
for i, c in enumerate(traza):
    if i % 7 == 3 and c not in puente:
        for d in ((-1, 0), (0, -1), (1, 1)):
            n2 = (c[0] + d[0], c[1] + d[1])
            if 0 <= n2[0] < N and 0 <= n2[1] < N and n2 not in camino and n2 not in rio and n2 not in ocupado and h[n2] == h[c]:
                poner("farol", n2, 1)
                break
# cofre en una terraza
for c in [(33, 14), (31, 17), (22, 13)]:
    if libre(c, 0):
        poner("cofre", c, 1)
        break
# árboles grandes (3x3), luego arbustos y rocas
celdas = [(x, z) for x in range(1, N - 1) for z in range(1, N - 1)]
rnd.shuffle(celdas)
arboles = 0
for c in celdas:
    if arboles >= 46:
        break
    if tipo[c[0]][c[1]] not in ("pasto", "nieve", "piedra", "pantano"):
        continue
    if not libre(c, 1):
        continue
    hh = h[c]
    t = "arbol_pino_nevado" if hh >= 8 else "arbol_pino" if hh >= 5 else rnd.choice(["arbol_roble", "arbol_abedul", "arbol_roble", "arbol_pino"])
    poner(t, c, 3)
    arboles += 1
for nombre, cant in (("arbusto", 30), ("roca", 18)):
    k = 0
    for c in celdas:
        if k >= cant:
            break
        if tipo[c[0]][c[1]] in ("agua", "madera_puente", "camino", "suelo_fortaleza"):
            continue
        if c in ocupado:
            continue
        objetos.append({"tipo": nombre, "x": c[0], "z": c[1], "huella": 1})
        ocupado.add(c)
        k += 1

# ---------- validación de caminabilidad (misma regla que Godot) ----------
bloq = set()
for o in objetos:
    # árboles: solo el tronco (celda central) bloquea; la torre bloquea su huella 3x3
    r = 1 if o["tipo"] == "torre_captura" else 0
    for dx in range(-r, r + 1):
        for dz in range(-r, r + 1):
            bloq.add((o["x"] + dx, o["z"] + dz))


def pisable(c):
    return 0 <= c[0] < N and 0 <= c[1] < N and tipo[c[0]][c[1]] != "agua" and c not in bloq


def paso(a, b):
    d = h[b] - h[a]
    if d == 0:
        return True
    escalera = tipo[a[0]][a[1]] in ("camino", "madera_puente") or tipo[b[0]][b[1]] in ("camino", "madera_puente")
    return abs(d) == 1 and escalera


vis = {INICIO}
cola = [INICIO]
while cola:
    a = cola.pop()
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        b = (a[0] + d[0], a[1] + d[1])
        if b not in vis and pisable(b) and paso(a, b):
            vis.add(b)
            cola.append(b)
meseta = [c for c in vis if math.hypot(c[0] - TORRE[0], c[1] - TORRE[1]) < 4.6]
print("alcanzables", len(vis), "meseta torre alcanzable", len(meseta), "otro lado del rio", any(c[0] > 22 for c in vis))

datos = {
    "nombre": "Pantano Pulga",
    "ancho": N, "largo": N,
    "inicio": {"x": INICIO[0], "z": INICIO[1]},
    "alturas": [[int(h[x, z]) for z in range(N)] for x in range(N)],
    "tipos": tipo,
    "objetos": objetos,
}
os.makedirs(os.path.join(RAIZ, "juego", "datos"), exist_ok=True)
with open(os.path.join(RAIZ, "juego", "datos", "pantano_pulga.json"), "w", encoding="utf-8") as f:
    json.dump(datos, f, ensure_ascii=False, separators=(",", ":"))

# ---------- vista previa con el mismo cálculo que usa Godot ----------
HW, HH, L = 110.5, 63.8, 127.6          # medio ancho, media altura del rombo, alto de arista
ANCLA_BLOQUE = (115.5, 69.8)            # centro de la cara superior dentro de bloque_*.png
ESC = 0.25


def pantalla(x, z, y):
    return ((x - z) * HW, (x + z) * HH - y * L)


img = {}


def cargar(n, carpeta):
    if n not in img:
        im = Image.open(os.path.join(RAIZ, "arte", carpeta, n + ".png"))
        img[n] = im.resize((round(im.width * ESC), round(im.height * ESC)), Image.LANCZOS)
    return img[n]


minx = (0 - (N - 1)) * HW - 400
maxx = ((N - 1) - 0) * HW + 400
miny = -14 * L - 800
maxy = (2 * (N - 1)) * HH + 300
W, H = int((maxx - minx) * ESC), int((maxy - miny) * ESC)
lienzo = Image.new("RGBA", (W, H), (24, 30, 40, 255))
dibujos = []
for x in range(N):
    for z in range(N):
        for y in range(1, h[x, z] + 1):
            t = tipo[x][z] if y == h[x, z] else ("tierra" if tipo[x][z] not in ("nieve", "piedra") else "piedra")
            if tipo[x][z] == "madera_puente" and y < h[x, z]:
                t = "agua" if y == 1 else None
            if t is None:
                continue
            dibujos.append(((x + z) * 16 + y * 2, "terreno", "bloque_" + t, x, z, y, None))
for o in objetos:
    if o["tipo"] == "muneco_entrenamiento":
        continue
    x, z, n = o["x"], o["z"], o["huella"]
    dibujos.append(((x + z + n - 1) * 16 + h[x, z] * 2 + 1, "objetos", o["tipo"], x, z, h[x, z], n))
dibujos.sort(key=lambda d: d[0])
for _, carpeta, nombre, x, z, y, n in dibujos:
    im = cargar(nombre, carpeta)
    sx, sy = pantalla(x, z, y)
    if n is None:
        px, py = sx - ANCLA_BLOQUE[0], sy - ANCLA_BLOQUE[1]
    else:
        caja = Image.open(os.path.join(RAIZ, "arte", carpeta, nombre + ".png")).getbbox()
        px, py = sx - (caja[0] + caja[2]) / 2, sy + n * HH - caja[3]
    lienzo.alpha_composite(im, (int((px - minx) * ESC), int((py - miny) * ESC)))
lienzo = lienzo.crop(lienzo.getbbox())
lienzo.save(os.path.join(RAIZ, "referencias", "preview_pantano_pulga.png"))
print("ok", W, H, "objetos", len(objetos), "arboles", arboles, "camino", len(camino), "puente", len(puente))
