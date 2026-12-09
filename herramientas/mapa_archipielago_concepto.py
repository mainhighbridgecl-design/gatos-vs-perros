"""Concepto del mundo completo (cuenta-a): isla de los gatos (la actual) + continente central + isla de los perros.

python3 herramientas/mapa_archipielago_concepto.py salida.png

Vista desde arriba. 1 celda = 9 bloques (como herramientas/mapa_mundo_concepto.py: 72 celdas = 648 bloques).
  - Isla de los gatos (oeste): la forma actual. Montañas y Fortaleza pasan a ser de gatos con otro tema.
  - Isla de los perros (este): mismo tamaño y mismos tipos de bioma, otra forma y otro reparto.
  - Continente central: más grande que las dos, todos los biomas, niveles 50–80, mazmorras. Nadie aparece ahí.
  - Unión: un istmo natural de tierra y un puente de piedra a cada lado.
Lo usa también herramientas/generar_mundo_v2.py (MUNDO) para armar las zonas 3D.
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

AQUI = os.path.dirname(os.path.abspath(__file__))


def suave(seed, cel, w, h):
    r = np.random.RandomState(seed).rand(h // cel + 3, w // cel + 3)
    im = Image.fromarray((r * 255).astype(np.uint8)).resize(((w // cel + 3) * cel, (h // cel + 3) * cel), Image.BICUBIC)
    return np.array(im, dtype=float)[:h, :w] / 255.0


# ------------------------------------------------------------------ biomas (tipo -> colores, para elementos después)
BIOMA = {
    "bosque":  {"suelo": (78, 160, 70), "lado": (128, 90, 58), "elem": "naturaleza"},
    "pradera": {"suelo": (118, 190, 88), "lado": (128, 90, 58), "elem": "viento"},
    "pantano": {"suelo": (86, 108, 74), "lado": (96, 78, 58), "elem": "agua"},
    "costa":   {"suelo": (140, 190, 90), "lado": (128, 90, 58), "elem": "agua"},
    "montana": {"suelo": (140, 136, 132), "lado": (120, 116, 116), "elem": "tierra"},
    "nieve":   {"suelo": (236, 242, 250), "lado": (150, 160, 176), "elem": "hielo"},
    "volcan":  {"suelo": (92, 70, 68), "lado": (70, 54, 52), "elem": "fuego"},
    "desierto": {"suelo": (226, 196, 130), "lado": (196, 160, 100), "elem": "tierra"},
    "selva":   {"suelo": (46, 140, 84), "lado": (90, 70, 50), "elem": "naturaleza"},
    "ruinas":  {"suelo": (150, 150, 120), "lado": (110, 108, 96), "elem": "luz"},
    "sombra":  {"suelo": (70, 60, 92), "lado": (50, 42, 64), "elem": "oscuridad"},
    "tormenta": {"suelo": (110, 130, 150), "lado": (80, 90, 104), "elem": "electricidad"},
}

# ------------------------------------------------------------------ continentes
# zonas: id -> (centro x, z en celdas locales, nombre, nivel, bando, bioma)
GATOS = {
    "bosque":  ((22, 56), "Bosque de los Bigotes", "Nv 1–10", "gatos", "bosque"),
    "pueblo":  ((24, 36), "Pueblo Tejado", "Nv 5–15", "gatos", "pradera"),
    "pantano": ((42, 46), "Pantano Pulga", "Nv 20–30", "gatos", "pantano"),
    "puerto":  ((58, 36), "Puerto Sardina", "Nv 15–25", "gatos", "costa"),
    "montana": ((22, 16), "Montañas Ronroneo", "Nv 30–40", "gatos", "montana"),
    "fort":    ((50, 16), "Ciudadela del León", "Nv 40–50", "gatos", "volcan"),
}
PERROS = {   # mismos biomas, otro reparto: el inicio queda al sureste, rodeado de zonas de nivel bajo;
             # lo de nivel alto mira al oeste, hacia el continente central (como en la isla de los gatos)
    "p_prado":   ((58, 52), "Prados del Hueso", "Nv 1–10", "perros", "bosque"),
    "p_villa":   ((54, 28), "Villa Cola Feliz", "Nv 5–15", "perros", "pradera"),
    "p_puerto":  ((36, 62), "Puerto Hocico", "Nv 15–25", "perros", "costa"),
    "p_cienaga": ((36, 40), "Ciénaga Garrapata", "Nv 20–30", "perros", "pantano"),
    "p_picos":   ((30, 14), "Picos del Aullido", "Nv 30–40", "perros", "nieve"),
    "p_fort":    ((12, 34), "Fortaleza del Huargo", "Nv 40–50", "perros", "volcan"),
}
CENTRO = {
    "c_ruinas":   ((48, 46), "Ruinas del Primer Rey", "Nv 50–60", "neutral", "ruinas"),
    "c_selva":    ((22, 66), "Selva Esmeralda", "Nv 55–65", "neutral", "selva"),
    "c_desierto": ((72, 70), "Desierto de los Arenales", "Nv 55–65", "neutral", "desierto"),
    "c_glaciar":  ((26, 22), "Glaciar Bigote Blanco", "Nv 60–70", "neutral", "nieve"),
    "c_tormenta": ((72, 22), "Cumbres de la Tormenta", "Nv 60–70", "neutral", "tormenta"),
    "c_volcan":   ((50, 82), "Volcán Carbón", "Nv 70–80", "neutral", "volcan"),
    "c_sombra":   ((50, 12), "Valle de las Sombras", "Nv 70–80", "neutral", "sombra"),
}
# mazmorras (x, z locales al centro, nombre, nivel)
MAZMORRAS = [
    ((48, 44), "Cripta del Primer Rey", "Nv 55"), ((18, 70), "Nido del Dragón Esmeralda", "Nv 65"),
    ((76, 74), "Pirámide del Faraón Gato", "Nv 62"), ((24, 18), "Cueva de Hielo Eterno", "Nv 68"),
    ((76, 18), "Torre del Rayo", "Nv 70"), ((50, 86), "Corazón del Volcán", "Nv 80"),
    ((50, 8), "Abismo de las Sombras", "Nv 80"),
]

# posiciones globales (celdas). Isla 72 x 72, centro 100 x 100, estrechos de 10 celdas.
CONT = [
    ("gatos", 0, 14, 72, GATOS),
    ("centro", 82, 0, 100, CENTRO),
    ("perros", 192, 14, 72, PERROS),
]
ANCHO, LARGO = 264, 100


def forma_gatos():
    src = open(os.path.join(AQUI, "mapa_mundo_concepto.py"), encoding="utf-8").read()
    src = src[: src.index("# heights")]
    ns = {}
    exec(compile(src, "concepto", "exec"), ns)
    return ns["land"].copy()


def forma(n, semilla, bahias=()):
    zz, xx = np.mgrid[0:n, 0:n]
    c = n / 2.0
    isl = 1 - np.sqrt(((xx - c) / (n * 0.47)) ** 2 + ((zz - c) / (n * 0.45)) ** 2)
    land = (isl + (suave(semilla, 9, n, n) - 0.5) * 0.45 + (suave(semilla + 1, 4, n, n) - 0.5) * 0.12) > 0.08
    for (bx, bz, rx, rz) in bahias:
        land &= ~((((xx - bx) / rx) ** 2 + ((zz - bz) / rz) ** 2) < 1)
    lab, k = ndimage.label(land)
    if k > 1:
        tam = ndimage.sum(land, lab, range(1, k + 1))
        land = lab == (1 + int(np.argmax(tam)))
    return land


def armar():
    tierra = np.zeros((LARGO, ANCHO), bool)
    zona = np.full((LARGO, ANCHO), "", dtype=object)
    for nombre, ox, oz, n, regs in CONT:
        if nombre == "gatos":
            land = forma_gatos()
        elif nombre == "perros":
            land = forma(n, 41, [(34, 70, 6, 5)])                       # bahía del puerto al sur
        else:
            land = forma(n, 77, [(52, 30, 6, 4), (40, 62, 5, 4)])        # lagos interiores
        zz, xx = np.mgrid[0:n, 0:n]
        jit = (suave(len(nombre) * 7, 12, n, n) - 0.5) * 10
        claves = list(regs)
        d = np.stack([np.hypot(xx - regs[k][0][0] + jit, zz - regs[k][0][1] - jit) for k in claves], 0)
        reg = np.array(claves, dtype=object)[np.argmin(d, 0)]
        tierra[oz:oz + n, ox:ox + n] |= land
        zona[oz:oz + n, ox:ox + n] = np.where(land, reg, zona[oz:oz + n, ox:ox + n])
    # uniones: istmo natural y puente de piedra a cada lado, de costa a costa
    puentes = []
    for (izq, der, z_istmo, z_puente) in [((0, 72), (82, 182), 42, 70), ((82, 182), (192, 264), 36, 64)]:
        def borde(z, rango, lado):
            xs = [x for x in range(*rango) if tierra[z, x]]
            return (max(xs) if lado == "der" else min(xs)) if xs else None
        xa, xb = borde(z_istmo, izq, "der"), borde(z_istmo, der, "izq")
        for x in range(xa - 2, xb + 3):
            t = (x - xa) / max(1, xb - xa)
            ancho = 4 + int(2 * abs(math.sin(t * math.pi * 1.5)))
            zc = z_istmo + int(round(3 * math.sin(t * math.pi)))
            for z in range(zc - ancho // 2, zc + ancho // 2 + 1):
                if not tierra[z, x]:
                    tierra[z, x] = True
                    zona[z, x] = "istmo"
        pa, pb = borde(z_puente, izq, "der"), borde(z_puente, der, "izq")
        puentes.append((pa, pb + 1, z_puente))
    return tierra, zona, puentes


TODAS = {**GATOS, **PERROS, **CENTRO}


def global_de(cont, x, z):
    for nombre, ox, oz, n, regs in CONT:
        if nombre == cont:
            return ox + x, oz + z


def dibujar(salida):
    tierra, zona, puentes = armar()
    P = 6
    W, H = ANCHO * P, LARGO * P
    img = Image.new("RGB", (W, H + 120), (40, 92, 150))
    px = img.load()
    ruido = suave(5, 3, ANCHO, LARGO)
    costa = tierra & ~ndimage.binary_erosion(tierra, iterations=1)
    for z in range(LARGO):
        for x in range(ANCHO):
            if not tierra[z, x]:
                c = (52, 118, 186) if ndimage is None else ((58, 126, 196) if (x * 3 + z * 7) % 11 else (80, 150, 214))
            else:
                k = zona[z, x]
                if k == "istmo":
                    c = (196, 178, 120)
                else:
                    c = BIOMA[TODAS[k][4]]["suelo"]
                f = 0.88 + 0.24 * ruido[z, x]
                c = tuple(max(0, min(255, int(v * f))) for v in c)
                if costa[z, x] and k not in ("montana", "p_picos", "c_glaciar"):
                    c = (226, 206, 150)
            for i in range(P):
                for j in range(P):
                    px[x * P + i, z * P + j] = c
    d = ImageDraw.Draw(img)
    # bordes de zona
    for z in range(1, LARGO):
        for x in range(1, ANCHO):
            if tierra[z, x] and zona[z, x] != zona[z, x - 1] and tierra[z, x - 1]:
                d.line([(x * P, z * P), (x * P, z * P + P)], fill=(30, 30, 30), width=1)
            if tierra[z, x] and zona[z, x] != zona[z - 1, x] and tierra[z - 1, x]:
                d.line([(x * P, z * P), (x * P + P, z * P)], fill=(30, 30, 30), width=1)
    # puentes de piedra
    for (xa, xb, zp) in puentes:
        d.rectangle([xa * P, zp * P - 5, xb * P, zp * P + 5], fill=(150, 146, 140), outline=(70, 66, 62))
        for x in range(xa, xb, 3):
            d.line([(x * P, zp * P - 5), (x * P, zp * P + 5)], fill=(110, 106, 100))
    f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 13)
    f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 11)
    f3 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    col_b = {"gatos": (255, 200, 90), "perros": (120, 190, 255), "neutral": (255, 255, 255)}
    for nombre, ox, oz, n, regs in CONT:
        for k, ((cx, cz), nom, nv, bando, bio) in regs.items():
            X, Z = (ox + cx) * P, (oz + cz) * P
            d.text((X, Z - 7), nom, font=f1, fill=(255, 255, 255), anchor="mm", stroke_width=3, stroke_fill=(20, 20, 30))
            d.text((X, Z + 8), f"{nv} · {bio}", font=f2, fill=col_b[bando], anchor="mm", stroke_width=2, stroke_fill=(20, 20, 30))
    # inicios
    for (cont, (x, z), txt, c) in [("gatos", (20, 60), "INICIO GATOS", (255, 200, 90)), ("perros", (62, 58), "INICIO PERROS", (120, 190, 255))]:
        X, Z = global_de(cont, x, z)
        d.ellipse([X * P - 9, Z * P - 9, X * P + 9, Z * P + 9], fill=c, outline=(20, 20, 30), width=3)
        d.text((X * P, Z * P + 18), txt, font=f1, fill=c, anchor="mm", stroke_width=3, stroke_fill=(20, 20, 30))
    # mazmorras
    for (x, z), nom, nv in MAZMORRAS:
        X, Z = global_de("centro", x, z)
        X, Z = X * P, Z * P + 22
        d.polygon([(X, Z - 8), (X + 8, Z), (X, Z + 8), (X - 8, Z)], fill=(200, 60, 220), outline=(255, 255, 255))
        d.text((X, Z + 16), f"{nom} ({nv})", font=f2, fill=(255, 200, 255), anchor="mm", stroke_width=2, stroke_fill=(20, 20, 30))
    # títulos
    for (cont, txt, c) in [("gatos", "ISLA DE LOS GATOS", (255, 200, 90)), ("centro", "CONTINENTE CENTRAL · nadie aparece aquí", (255, 255, 255)),
                           ("perros", "ISLA DE LOS PERROS", (120, 190, 255))]:
        for nombre, ox, oz, n, _ in CONT:
            if nombre == cont:
                d.text(((ox + n / 2) * P, H + 30), txt, font=f3, fill=c, anchor="mm")
    d.text((W / 2, H + 75), "Istmo de tierra arriba y puente de piedra abajo en cada lado · rombos morados: mazmorras",
           font=f2, fill=(230, 230, 240), anchor="mm")
    d.text((W / 2, H + 95), f"Tamaño: {ANCHO * 9} x {LARGO * 9} bloques (islas 648 x 648, centro 900 x 900)", font=f2, fill=(200, 200, 210), anchor="mm")
    img.save(salida)
    print(img.size)


if __name__ == "__main__":
    dibujar(sys.argv[1] if len(sys.argv) > 1 else "/tmp/archipielago.png")


# ------------------------------------------------------------------ vista isométrica con cubos (estilo del juego)
ALTO = {"bosque": 2, "pradera": 2, "pantano": 1, "costa": 1, "montana": 6, "nieve": 7, "volcan": 4, "desierto": 2,
        "selva": 2, "ruinas": 3, "sombra": 3, "tormenta": 5}


def sh(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)


def dibujar_iso(salida, U=9):
    tierra, zona, puentes = armar()
    rn = suave(9, 5, ANCHO, LARGO)
    rn2 = suave(13, 2, ANCHO, LARGO)
    costa = tierra & ~ndimage.binary_erosion(tierra, iterations=1)
    cols = {}                                       # (x, z) -> lista de (y, color_arriba, color_lado)
    for z in range(LARGO):
        for x in range(ANCHO):
            if not tierra[z, x]:
                cols[(x, z)] = [(0, (66, 140, 210) if (x + z) % 7 else (110, 176, 232), (50, 110, 170))]
                continue
            k = zona[z, x]
            if k == "istmo":
                b = "costa"
            else:
                b = TODAS[k][4]
            h = 1 + (0 if costa[z, x] else int(ALTO[b] * (0.5 + 0.9 * rn[z, x])))
            top = BIOMA[b]["suelo"]
            top = sh(top, 0.92 + 0.16 * rn2[z, x])
            if costa[z, x] and b not in ("montana", "nieve"):
                top = (226, 206, 150)
            if b == "montana" and h >= 6:
                top = (246, 248, 252)
            pila = [(y, top if y == h else BIOMA[b]["lado"], BIOMA[b]["lado"]) for y in range(1, h + 1)]
            # decoración: árboles, rocas, cristales, lava
            r = (x * 73 + z * 151) % 97
            if not costa[z, x] and k != "istmo":
                if b in ("bosque", "selva") and r < (30 if b == "selva" else 22):
                    pila += [(h + 1, (120, 80, 46), (100, 66, 40)), (h + 2, (54, 132, 62) if b == "bosque" else (30, 110, 60), (40, 100, 50))]
                elif b == "pradera" and r < 5:
                    pila += [(h + 1, (200, 90, 70), (150, 70, 60))]             # techitos
                elif b == "nieve" and r < 10:
                    pila += [(h + 1, (56, 116, 80), (46, 100, 70)), (h + 2, (240, 244, 250), (200, 210, 220))]
                elif b == "volcan" and r < 8:
                    pila[-1] = (h, (255, 120, 40), (200, 70, 30))              # lava
                elif b == "pantano" and r < 14:
                    pila[-1] = (h, (90, 130, 110), (70, 100, 80))              # charcos
                elif b == "desierto" and r < 3:
                    pila += [(h + 1, (90, 160, 80), (70, 130, 60)), (h + 2, (90, 160, 80), (70, 130, 60))]   # cactus
                elif b == "sombra" and r < 6:
                    pila += [(h + 1, (170, 110, 230), (120, 70, 180))]          # cristales
                elif b == "tormenta" and r < 5:
                    pila += [(h + 1, (250, 240, 140), (200, 190, 90))]
                elif b == "ruinas" and r < 7:
                    pila += [(h + 1, (190, 186, 170), (150, 146, 130)), (h + 2, (190, 186, 170), (150, 146, 130))]
            cols[(x, z)] = pila
    for (xa, xb, zp) in puentes:
        for x in range(xa, xb):
            cols[(x, zp)] = cols.get((x, zp), []) + [(2, (160, 156, 150), (120, 116, 110))]
    for (x, z), nom, nv in MAZMORRAS:
        X, Z = global_de("centro", x, z)
        base = max(y for y, *_ in cols[(X, Z)])
        for dx in (0, 1):
            for dz in (0, 1):
                cols[(X + dx, Z + dz)] = cols[(X + dx, Z + dz)] + [(base + i, (120, 60, 160), (90, 40, 120)) for i in range(1, 4)] + [(base + 4, (220, 120, 255), (170, 80, 210))]
    A, B = U * 0.866, U * 0.5
    H_U = U * 0.9
    def P(x, y, z):
        return ((x - z) * A, (x + z) * B - y * H_U)
    xs = [P(x, 0, z)[0] for x in (0, ANCHO) for z in (0, LARGO)]
    ox = -min(xs) + 20
    oy = 120
    W = int(max(xs) - min(xs) + 40)
    Hh = int((ANCHO + LARGO) * B + oy + 60)
    img = Image.new("RGB", (W, Hh), (40, 80, 140))
    d = ImageDraw.Draw(img)
    for s in range(ANCHO + LARGO):
        for x in range(max(0, s - LARGO + 1), min(ANCHO, s + 1)):
            z = s - x
            for (y, top, lado) in cols[(x, z)]:
                px, py = P(x, y, z)
                px += ox; py += oy
                t = [(px, py - B), (px + A, py), (px, py + B), (px - A, py)]
                l = [(px - A, py), (px, py + B), (px, py + B + H_U), (px - A, py + H_U)]
                r = [(px + A, py), (px, py + B), (px, py + B + H_U), (px + A, py + H_U)]
                d.polygon(l, fill=sh(lado, 0.78), outline=sh(lado, 0.6))
                d.polygon(r, fill=sh(lado, 0.62), outline=sh(lado, 0.5))
                d.polygon(t, fill=top, outline=sh(top, 0.8))
    f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15)
    f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 12)
    col_b = {"gatos": (255, 200, 90), "perros": (120, 190, 255), "neutral": (255, 255, 255)}
    for nombre, ox_, oz_, n, regs in CONT:
        for k, ((cx, cz), nom, nv, bando, bio) in regs.items():
            X, Y = P(ox_ + cx, 9, oz_ + cz)
            d.text((X + ox, Y + oy - 8), nom, font=f1, fill=(255, 255, 255), anchor="mm", stroke_width=3, stroke_fill=(20, 20, 30))
            d.text((X + ox, Y + oy + 8), nv, font=f2, fill=col_b[bando], anchor="mm", stroke_width=3, stroke_fill=(20, 20, 30))
    for (cont, (x, z), txt, c) in [("gatos", (20, 60), "INICIO GATOS", (255, 200, 90)), ("perros", (62, 58), "INICIO PERROS", (120, 190, 255))]:
        X, Z = global_de(cont, x, z)
        px, py = P(X, 5, Z)
        d.text((px + ox, py + oy), txt, font=f1, fill=c, anchor="mm", stroke_width=3, stroke_fill=(20, 20, 30))
    img.save(salida)
    print(img.size)
