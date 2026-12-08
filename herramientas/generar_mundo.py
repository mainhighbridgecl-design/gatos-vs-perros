"""Mundo del juego = los MISMOS vóxeles del mapa elegido (referencias/mapa_mundial.png), por zonas.

Uso:
    python3 herramientas/generar_mundo.py            # todas las zonas + índice + validación + vista
    python3 herramientas/generar_mundo.py pantano    # rehace solo esa zona (y valida el mundo completo)

No se reinterpreta nada: herramientas/mapa_mundo_concepto.py arma el diccionario V (x, y, z) -> color con
cada cubo del mapa (terreno, río, puentes, muelle, castillo, faro, casas, carpas, árboles, banderas) y EMIT
con sus luces. Aquí cada vóxel de V pasa a ser un cubo de ESCALA x ESCALA x ESCALA bloques del juego
(72 x 72 -> 216 x 216 bloques) con el mismo color (incluida la misma variación de ±3,5 % por cubo que usa el
render del concepto), y cada luz de EMIT pasa a una luz cálida. No se agrega ni se quita ningún cubo.
Excepción pedida por el dueño: los ÁRBOLES (lo que pone tree() del concepto) se dibujan más chicos, cada
vóxel = ESCALA_ARBOL bloque, con el mismo dibujo y el tronco al centro de su celda.
Los desniveles son de un bloque del mapa (ESCALA bloques del juego): el jugador los sube SALTANDO
(salto base = 1 bloque del mapa; algunas profesiones saltarán 2). La validación usa el salto base.
El marcador "Estás aquí" del concepto no es parte del mundo: ahí aparecen los gatos.

Salida (regla de arquitectura del mundo, TAREAS.md):
    juego/datos/mundo/indice.json   zonas con nombre, nivel, bando, origen global y tamaño (en bloques)
    juego/datos/mundo/<zona>.json   cubos, luces, uniones de caminos y apariciones de esa zona
    referencias/mundo_bloques_vista.png        vista isométrica del resultado (como mapa_mundial.png)
    referencias/mundo_bloques_comparacion.png  referencia y resultado lado a lado
Formato de una zona: "cubos" = lista plana de enteros, 8 por cubo: x, y, z, lado, r, g, b, clase
(coordenadas globales en bloques de la esquina menor; lado = 3 = un vóxel del concepto, 1 en los árboles;
clase 0 sólido, 1 agua, 2 lava). "luces": [x, y, z, r, g, b, alcance] en bloques.
Una función por región (zona_bosque, ...) elige qué parte del mapa y qué extras (apariciones) lleva.
"""
import json, math, os, random, sys
from collections import defaultdict, deque

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "juego", "datos", "mundo")
ESCALA = 3                    # un vóxel del concepto = 3x3x3 bloques del juego
SALTO = 1                     # salto base del jugador, en bloques del mapa (vóxeles del concepto)
N = 72                        # grilla del concepto

AGUAS = {(66, 140, 210), (110, 176, 232), (70, 100, 90)}      # mar/río, olas, pozas del pantano
LAVA = (255, 120, 40)
CAMINO = (196, 160, 104)


# ------------------------------------------------------------------ vóxeles del concepto (sin su render)
def cargar_concepto():
    ruta = os.path.join(RAIZ, "herramientas", "mapa_mundo_concepto.py")
    src = open(ruta, encoding="utf-8").read()
    src = src[:src.index("# player marker")]                                  # hasta antes del marcador
    # se anota qué cubos pone cada llamada a tree() (sin cambiar nada del concepto) para dibujar los
    # árboles más chicos: cada vóxel de árbol = 1 bloque en vez de ESCALA
    src = src.replace("def tree(", "def _tree_concepto(", 1)
    src = src.replace("def house(", """ARBOLES = []


def tree(x, z, kind="oak"):
    antes = dict(V)
    _tree_concepto(x, z, kind)
    nuevos = {k: v for k, v in V.items() if antes.get(k) != v}
    if nuevos:
        ARBOLES.append((x, ground(x, z), z, nuevos))


def house(""", 1)
    g = {"__name__": "concepto"}
    exec(compile(src, ruta, "exec"), g)
    marcador = None
    # posición del marcador "Estás aquí" (misma fórmula del concepto): aparición de los gatos
    bx_, bz_ = g["P"]["bosque"]
    marcador = (bx_ + 4, bz_ + 3)
    return g, marcador


G, MARCADOR = cargar_concepto()
V, EMIT, REG, P_REG = G["V"], G["EMIT"], G["REG"], G["P"]
ESCALA_ARBOL = 1              # los árboles: cada vóxel = 1 bloque (un tercio del resto del mundo)
# cubos de árbol que siguen siendo de árbol al final (otra construcción no los tapó después)
ARBOLES = [(x, g, z, {k: c for k, c in nuevos.items() if V.get(k) == c}) for (x, g, z, nuevos) in G["ARBOLES"]]
VOX_ARBOL = {k for (_, _, _, nuevos) in ARBOLES for k in nuevos}
TRONCOS = {(x, z) for (x, _, z, _) in ARBOLES}

# misma variación por cubo que el render del concepto (random.Random(1) en el mismo orden)
_rnd = random.Random(1)
COLOR = {}
for p in sorted(V, key=lambda p: (p[0] + p[1] + p[2], p[1])):
    n = 1 + _rnd.uniform(-0.035, 0.035)
    COLOR[p] = tuple(max(0, min(255, int(v * n))) for v in V[p])


def clase(c):
    return 1 if c in AGUAS else 2 if c == LAVA else 0


# columnas del concepto: piso = arriba del primer tramo continuo desde y = 0
COL = defaultdict(list)
for (x, y, z) in V:
    if (x, y, z) not in VOX_ARBOL:
        COL[(x, z)].append(y)
for k in COL:
    COL[k].sort()


def piso(x, z):
    ys = COL.get((x, z))
    if not ys or ys[0] != 0:
        return None
    t = 0
    for y in ys[1:]:
        if y != t + 1:
            break
        t = y
    return t + 1


def tipo_piso(x, z):
    p = piso(x, z)
    if p is None:
        return None
    c = V[(x, p - 1, z)]
    return "agua" if c in AGUAS else "lava" if c == LAVA else "camino" if c in (CAMINO, (156, 106, 60)) else "suelo"


# ------------------------------------------------------------------ zonas (rectángulos en unidades del concepto)
ZONAS = {
    "montana": dict(rect=(0, 0, 36, 27)),
    "pueblo": dict(rect=(0, 27, 36, 20)),
    "bosque": dict(rect=(0, 47, 36, 25)),
    "fort": dict(rect=(36, 0, 36, 28)),
    "puerto": dict(rect=(36, 28, 36, 15)),
    "pantano": dict(rect=(36, 43, 36, 29)),
}
for k, ((cx, cz), nombre, nivel, own) in REG.items():
    ZONAS[k].update(nombre=nombre, nivel=nivel, bando={"cat": "gatos", "war": "disputa", "dog": "perros"}[own])


def zona_de(x, z):
    for zid, d in ZONAS.items():
        x0, z0, w, l = d["rect"]
        if x0 <= x < x0 + w and z0 <= z < z0 + l:
            return zid
    return None


# ------------------------------------------------------------------ armado de una zona
def armar_zona(zid, extras=None):
    d = ZONAS[zid]
    x0, z0, w, l = d["rect"]
    cubos = []
    for (x, y, z), c in V.items():
        if (x, y, z) in VOX_ARBOL:
            continue
        if x0 <= x < x0 + w and z0 <= z < z0 + l:
            col = COLOR[(x, y, z)]
            cubos += [x * ESCALA, y * ESCALA, z * ESCALA, ESCALA, col[0], col[1], col[2], clase(V[(x, y, z)])]
    # árboles más chicos: mismo dibujo, cada vóxel = ESCALA_ARBOL bloques, con el tronco al centro de su celda
    for (tx, tg, tz, nuevos) in ARBOLES:
        if not (x0 <= tx < x0 + w and z0 <= tz < z0 + l):
            continue
        bx0 = tx * ESCALA + (ESCALA - ESCALA_ARBOL) // 2
        bz0 = tz * ESCALA + (ESCALA - ESCALA_ARBOL) // 2
        for (x, y, z), c in nuevos.items():
            col = COLOR[(x, y, z)]
            cubos += [bx0 + (x - tx) * ESCALA_ARBOL, tg * ESCALA + (y - tg) * ESCALA_ARBOL, bz0 + (z - tz) * ESCALA_ARBOL,
                      ESCALA_ARBOL, col[0], col[1], col[2], clase(c)]
    luces = []
    for (ex, ey, ez, col, r) in EMIT:
        if x0 <= ex < x0 + w and z0 <= ez < z0 + l:
            luces.append([round(float(ex) * ESCALA, 2), round(float(ey) * ESCALA, 2), round(float(ez) * ESCALA, 2),
                          int(col[0]), int(col[1]), int(col[2]), round(float(r) * 0.5, 2)])
    # uniones: celdas de camino a los dos lados del borde con la zona vecina
    uniones = []
    for x in range(x0, x0 + w):
        for z in range(z0, z0 + l):
            if tipo_piso(x, z) != "camino":
                continue
            for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                o = zona_de(x + dx, z + dz)
                if o and o != zid and tipo_piso(x + dx, z + dz) == "camino":
                    uniones.append({"x": x * ESCALA + 1, "z": z * ESCALA + 1, "hacia": o,
                                    "otra_x": (x + dx) * ESCALA + 1, "otra_z": (z + dz) * ESCALA + 1})
    datos = {
        "id": zid, "nombre": d["nombre"], "nivel": d["nivel"], "bando": d["bando"],
        "origen": {"x": x0 * ESCALA, "z": z0 * ESCALA}, "ancho": w * ESCALA, "largo": l * ESCALA,
        "escala": ESCALA, "cubos": cubos, "luces": luces, "uniones": uniones, "aparicion": {}, "objetos": [],
    }
    if extras:
        extras(datos)
    return datos


def centro_bloque(cx, cz):
    """Centro (en bloques) de la cara de arriba del piso de una celda del concepto."""
    return {"x": cx * ESCALA + 1, "z": cz * ESCALA + 1, "y": piso(cx, cz) * ESCALA}


def libre_cerca(c, radio, condicion):
    for r in range(radio + 1):
        for dx in range(-r, r + 1):
            for dz in range(-r, r + 1):
                if max(abs(dx), abs(dz)) == r and condicion(c[0] + dx, c[1] + dz):
                    return (c[0] + dx, c[1] + dz)
    return None


def suelo(x, z):
    """Altura del terreno del concepto (sin árboles ni construcciones encima)."""
    return int(G["ground"](x, z)) if 0 <= x < N and 0 <= z < N else 0


def camino_libre(x, z):
    """Celda de camino del concepto sin nada encima."""
    return tipo_piso(x, z) == "camino" and COL[(x, z)][-1] == piso(x, z) - 1 and (x, z) not in TRONCOS


def despejada(x, z):
    """Celda de terreno sin nada encima (ni tronco ni copa) y con vecinos iguales."""
    def libre(a, b):
        g = suelo(a, b)
        return g >= 2 and COL.get((a, b)) and COL[(a, b)][-1] == g - 1 and tipo_piso(a, b) == "suelo" and (a, b) not in TRONCOS
    return libre(x, z) and all(libre(x + dx, z + dz) and suelo(x + dx, z + dz) == suelo(x, z)
                               for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)))


# ------------------------------------------------------------------ una función por región
def zona_bosque():
    def extras(d):
        a = libre_cerca(MARCADOR, 12, camino_libre)                # camino más cercano al "Estás aquí" del concepto
        d["aparicion"]["gatos"] = centro_bloque(*a)
        m = libre_cerca((a[0] + 2, a[1] + 1), 10, lambda x, z: despejada(x, z) and (x, z) != a)
        b = centro_bloque(*m)
        d["objetos"].append({"tipo": "muneco_entrenamiento", "x": b["x"], "z": b["z"], "y": b["y"], "huella": 1})
    return armar_zona("bosque", extras)


def zona_pueblo():
    return armar_zona("pueblo")


def zona_puerto():
    return armar_zona("puerto")


def zona_pantano():
    return armar_zona("pantano")


def zona_montana():
    return armar_zona("montana")


def zona_fort():
    def extras(d):
        fx, fz = P_REG["fort"]
        a = libre_cerca((fx, fz + 8), 12, camino_libre) or libre_cerca((fx, fz + 8), 10, despejada)   # frente al castillo
        d["aparicion"]["perros"] = centro_bloque(*a)
    return armar_zona("fort", extras)


GENERADORES = {"montana": zona_montana, "pueblo": zona_pueblo, "bosque": zona_bosque,
               "fort": zona_fort, "puerto": zona_puerto, "pantano": zona_pantano}


# ------------------------------------------------------------------ índice, validación y vista
def escribir(d):
    os.makedirs(SALIDA, exist_ok=True)
    with open(os.path.join(SALIDA, d["id"] + ".json"), "w", encoding="utf-8") as f:
        json.dump(d, f, ensure_ascii=False, separators=(",", ":"), default=int)


def leer(zid):
    with open(os.path.join(SALIDA, zid + ".json"), encoding="utf-8") as f:
        return json.load(f)


def escribir_indice(zonas):
    inicio = next(d["aparicion"]["gatos"] for d in zonas.values() if "gatos" in d["aparicion"])
    indice = {"nombre": "Mundo", "inicio": inicio,
              "zonas": [{"id": z, "archivo": z + ".json", "nombre": d["nombre"], "nivel": d["nivel"], "bando": d["bando"],
                         "origen": d["origen"], "ancho": d["ancho"], "largo": d["largo"]} for z, d in zonas.items()]}
    with open(os.path.join(SALIDA, "indice.json"), "w", encoding="utf-8") as f:
        json.dump(indice, f, ensure_ascii=False, indent=1, default=int)
    return indice


def todos_los_cubos(zonas):
    for d in zonas.values():
        c = d["cubos"]
        for i in range(0, len(c), 8):
            yield c[i:i + 8]


def validar(zonas, indice):
    """Superficie pisable por columna de bloques (arriba del primer tramo sólido); BFS saltando el salto base."""
    solido = defaultdict(set)              # (bx, bz) -> alturas ocupadas
    clase_arriba = {}
    for x, y, z, s, r, g, b, cl in todos_los_cubos(zonas):
        for i in range(s):
            for k in range(s):
                for j in range(s):
                    solido[(x + i, z + k)].add(y + j)
                cl_prev = clase_arriba.get((x + i, z + k))
                if cl_prev is None or y + s > cl_prev[0]:
                    clase_arriba[(x + i, z + k)] = (y + s, cl)
    sup = {}
    for c, ys in solido.items():
        if 0 not in ys:
            continue
        t = 0
        while t + 1 in ys:
            t += 1
        sup[c] = t + 1
    # clase de la superficie: la del cubo cuya cara de arriba es el piso
    cl_sup = {}
    for x, y, z, s, r, g, b, cl in todos_los_cubos(zonas):
        for i in range(s):
            for k in range(s):
                c = (x + i, z + k)
                if sup.get(c) == y + s:
                    cl_sup[c] = cl
    bloq = set()
    for d in zonas.values():
        for o in d["objetos"]:
            bloq.add((o["x"], o["z"]))

    def pisable(c):
        return c in sup and cl_sup.get(c, 0) == 0 and c not in bloq
    ini = (indice["inicio"]["x"], indice["inicio"]["z"])
    vis = {ini}
    cola = deque([ini])
    while cola:
        a = cola.popleft()
        for dd in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            b = (a[0] + dd[0], a[1] + dd[1])
            if b not in vis and pisable(b) and abs(sup[b] - sup[a]) <= SALTO * ESCALA:
                vis.add(b)
                cola.append(b)
    errores = []
    print(f"  zona       alcanzable desde la aparición de los gatos (subiendo y bajando hasta {SALTO * ESCALA} bloques)")
    for zid, d in zonas.items():
        x0, z0 = d["origen"]["x"], d["origen"]["z"]
        pis = [c for c in sup if x0 <= c[0] < x0 + d["ancho"] and z0 <= c[1] < z0 + d["largo"] and pisable(c)]
        alc = sum(1 for c in pis if c in vis)
        cam = [c for c in pis if V.get((c[0] // ESCALA, sup[c] // ESCALA - 1, c[1] // ESCALA)) == CAMINO]
        cam_alc = sum(1 for c in cam if c in vis)
        print(f"  {zid:9s}  suelo {alc:6d}/{len(pis):<6d}  caminos {cam_alc:5d}/{len(cam):<5d}  uniones {len(d['uniones'])}  luces {len(d['luces'])}")
        for lado, p in d["aparicion"].items():
            if (p["x"], p["z"]) not in vis:
                errores.append(f"aparición de {lado} sin conexión")
    if any(cl_sup.get(c, 0) != 0 for c in vis):
        errores.append("se puede pisar agua o lava")
    return errores


def vista(zonas, ruta):
    """Vista isométrica del resultado con el mismo encuadre y efectos que mapa_mundo_concepto.py."""
    SS = 2
    S = 13 * SS / ESCALA                      # un bloque = 1/3 del vóxel del concepto
    A, B = S * 0.866, S * 0.5
    cubos = list(todos_los_cubos(zonas))
    ocup = set()
    for x, y, z, s, *_ in cubos:
        if s == ESCALA:
            ocup.add((x // ESCALA, y // ESCALA, z // ESCALA))
    pts = [((x - z) * A, (x + z) * B - y * S) for x, y, z, s, *_ in cubos]
    minx, maxx = min(p[0] for p in pts) - 8 * A, max(p[0] for p in pts) + 8 * A
    miny, maxy = min(p[1] for p in pts) - 8 * S, max(p[1] for p in pts) + 8 * S
    Wc, Hc = int(maxx - minx), int(maxy - miny)
    ox, oy = -minx, -miny
    img = Image.new("RGBA", (Wc, Hc), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    Pp = lambda x, y, z: (ox + (x - z) * A, oy + (x + z) * B - y * S)

    def sh(c, f):
        return tuple(max(0, min(255, int(v * f))) for v in c)
    orden = sorted(cubos, key=lambda c: (c[0] + c[1] + c[2] + 1.5 * c[3], c[1]))
    for x, y, z, s, r, g, b, cl in orden:
        col = (r, g, b)
        if s == ESCALA:
            vx_, vy_, vz_ = x // ESCALA, y // ESCALA, z // ESCALA
            tapas = ((vx_, vy_ + 1, vz_) not in ocup, (vx_ + 1, vy_, vz_) not in ocup, (vx_, vy_, vz_ + 1) not in ocup)
        else:
            tapas = (True, True, True)
        caras = []
        if tapas[0]:
            caras.append((1.0, [(x, y + s, z), (x + s, y + s, z), (x + s, y + s, z + s), (x, y + s, z + s)], "y"))
        if tapas[1]:
            caras.append((0.66, [(x + s, y, z), (x + s, y, z + s), (x + s, y + s, z + s), (x + s, y + s, z)], "x"))
        if tapas[2]:
            caras.append((0.84, [(x, y, z + s), (x + s, y, z + s), (x + s, y + s, z + s), (x, y + s, z + s)], "z"))
        for f, q, eje in caras:
            c = sh(col, f)
            dr.polygon([Pp(*p) for p in q], fill=c, outline=sh(c, 0.9))
            if s > 1:                                  # cuadrícula de bloques en la cara
                lc = sh(c, 0.93)
                for t in range(1, s):
                    if eje == "y":
                        dr.line([Pp(x + t, y + s, z), Pp(x + t, y + s, z + s)], fill=lc)
                        dr.line([Pp(x, y + s, z + t), Pp(x + s, y + s, z + t)], fill=lc)
                    elif eje == "x":
                        dr.line([Pp(x + s, y + t, z), Pp(x + s, y + t, z + s)], fill=lc)
                        dr.line([Pp(x + s, y, z + t), Pp(x + s, y + s, z + t)], fill=lc)
                    else:
                        dr.line([Pp(x, y + t, z + s), Pp(x + s, y + t, z + s)], fill=lc)
                        dr.line([Pp(x + t, y, z + s), Pp(x + t, y + s, z + s)], fill=lc)
    W, H = 1920, 1080
    sc = min(W * 0.98 / (Wc / SS), H * 0.95 / (Hc / SS)) / SS
    mapa = img.resize((int(Wc * sc), int(Hc * sc)), Image.LANCZOS)
    offx, offy = (W - mapa.width) // 2, (H - mapa.height) // 2 + 30
    proj = lambda x, y, z: (offx + (ox + (x - z) * A) * sc, offy + (oy + (x + z) * B - y * S) * sc)
    rnd = random.Random(8)
    bg = Image.new("RGB", (W, H))
    bd = ImageDraw.Draw(bg)
    for y in range(H):
        bd.line([(0, y), (W, y)], fill=(int(46 + y * 0.03), int(104 + y * 0.04), int(176 + y * 0.03)))
    for _ in range(220):
        x, y = rnd.randrange(W), rnd.randrange(H)
        bd.line([(x, y), (x + 14, y - 3), (x + 28, y)], fill=(110, 170, 225), width=2)
    bg = bg.convert("RGBA")
    shd = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    a = np.array(mapa)[:, :, 3]
    shl = Image.new("RGBA", mapa.size, (10, 30, 60, 0))
    shl.putalpha(Image.fromarray((a > 0).astype(np.uint8) * 90, "L"))
    shd.paste(shl, (offx + 18, offy + 26), shl)
    bg.alpha_composite(shd.filter(ImageFilter.GaussianBlur(18)))
    bg.alpha_composite(mapa, (offx, offy))
    gl = Image.new("RGB", (W, H))
    gd = ImageDraw.Draw(gl)
    for d in zonas.values():
        for (x, y, z, r, g, b, alc) in d["luces"]:
            px_, py_ = proj(x, y, z)
            rad = alc * 2 * 2.2
            gd.ellipse((px_ - rad, py_ - rad, px_ + rad, py_ + rad), fill=(r, g, b))
    gl = gl.filter(ImageFilter.GaussianBlur(14))
    out = np.clip(np.asarray(bg.convert("RGB")).astype(np.int16) + (np.asarray(gl).astype(np.int16) * 0.55).astype(np.int16), 0, 255).astype(np.uint8)
    yy2, xx2 = np.mgrid[0:H, 0:W]
    rr = np.sqrt(((xx2 - W / 2) / (W / 2)) ** 2 + ((yy2 - H / 2) / (H / 2)) ** 2)
    out = Image.fromarray((out.astype(np.float32) * (1 - 0.3 * np.clip(rr - 0.6, 0, 1) ** 1.4)[:, :, None]).astype(np.uint8))
    out.save(ruta)
    return out


def main():
    pedidas = sys.argv[1:] or list(ZONAS)
    for zid in pedidas:
        if zid not in GENERADORES:
            sys.exit(f"zona desconocida: {zid} (hay: {', '.join(GENERADORES)})")
        escribir(GENERADORES[zid]())
        print("ok zona", zid)
    zonas = {z: leer(z) for z in ZONAS if os.path.exists(os.path.join(SALIDA, z + ".json"))}
    indice = escribir_indice(zonas)
    errores = validar(zonas, indice)
    v = vista(zonas, os.path.join(RAIZ, "referencias", "mundo_bloques_vista.png"))
    ref = Image.open(os.path.join(RAIZ, "referencias", "mapa_mundial.png")).convert("RGB")
    comp = Image.new("RGB", (1920, 1080 // 2 + 40), (20, 20, 28))
    comp.paste(ref.resize((960, 540), Image.LANCZOS), (0, 40))
    comp.paste(v.resize((960, 540), Image.LANCZOS), (960, 40))
    ImageDraw.Draw(comp).text((20, 10), "Referencia (mapa_mundial.png)", fill=(255, 230, 150))
    ImageDraw.Draw(comp).text((980, 10), "Mundo del juego (cada vóxel = 3x3x3 bloques)", fill=(255, 230, 150))
    comp.save(os.path.join(RAIZ, "referencias", "mundo_bloques_comparacion.png"))
    if errores:
        print("ERROR:", *errores, sep="\n  ")
        sys.exit(1)
    print("mundo ok:", len(zonas), "zonas; aparición de gatos", indice["inicio"])


if __name__ == "__main__":
    main()
