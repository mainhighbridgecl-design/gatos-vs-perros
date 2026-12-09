"""Equipo visible en el personaje: casco, armadura, pantalones, zapatos y arma, en 4 rarezas.

Cada pieza es una capa de vóxeles que se pone ENCIMA del cuerpo de la raza (no lo reemplaza), así se puede
combinar en el juego: el cuerpo sin arma + las piezas equipadas. El casco deja pasar las orejas; la armadura
cubre torso, hombros y brazos; los pantalones piernas y cadera; los zapatos los pies. El arma es la de la clase
(herramientas/personajes_v2.py) con los colores y adornos de la rareza.

Rarezas: normal (hierro y cuero), superior (acero y azul), epico (morado y oro), legendario (oro, gemas y alas).
El estilo cambia con la clase: pesado (armadura), mago (túnica), ligero (cuero) y monje (gi). El brujo (Labrador)
usa el estilo mago con su propia paleta morada y negra (p["paleta_equipo"] = "brujo").

python3 herramientas/equipo.py lamina.png     -> lámina de muestra (todas las rarezas en varias razas)
Lo usa herramientas/exportar_equipo.py para los modelos 3D.
"""
import importlib.util, os, sys

AQUI = os.path.dirname(os.path.abspath(__file__))
_argv = sys.argv
sys.argv = sys.argv[:1]
spec = importlib.util.spec_from_file_location("pv2", os.path.join(AQUI, "personajes_v2.py"))
pv2 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pv2)
sys.argv = _argv
vx = pv2.vx

SLOTS = ["casco", "armadura", "pantalones", "zapatos", "arma"]
RAREZAS = ["normal", "superior", "epico", "legendario"]
NOMBRE_RAREZA = {"normal": "Normal", "superior": "Superior", "epico": "Épico", "legendario": "Legendario"}
ESTILO = {"armadura": "pesado", "tunica": "mago", "ligera": "ligero", "gi": "monje"}
# colores que BRILLAN (en el juego: pulsan y dan luz; en la lámina: resplandor). Solo épico y legendario.
G_EPI, G_EPI2 = (214, 130, 255), (255, 196, 255)
G_LEG, G_CIAN, G_RUBI = (255, 236, 150), (130, 250, 255), (255, 84, 100)
G_VERDE = pv2.OJO_BRUJO                # ojos y calavera del brujo
BRILLOS = {G_EPI, G_EPI2, G_LEG, G_CIAN, G_RUBI, G_VERDE}
ORO, ORO_L, ORO_D = (246, 198, 72), (255, 228, 140), (196, 140, 36)
PLUMA, PLUMA2 = (252, 252, 255), (236, 240, 252)

# colores por rareza: principal, borde, detalle (remaches, gemas), oscuro
PALETA = {
    "pesado": {
        "normal": ((118, 120, 128), (92, 66, 44), (150, 150, 156), (80, 82, 90)),
        "superior": ((186, 194, 208), (56, 104, 196), (236, 240, 248), (120, 128, 146)),
        "epico": ((104, 56, 158), (236, 190, 72), G_EPI, (68, 34, 108)),
        "legendario": ((250, 246, 232), ORO, G_RUBI, ORO_D),
    },
    "mago": {
        "normal": ((150, 116, 82), (110, 82, 56), (196, 170, 120), (110, 84, 60)),
        "superior": ((58, 92, 176), (214, 222, 236), (120, 190, 255), (40, 62, 124)),
        "epico": ((116, 44, 168), (236, 190, 72), G_EPI2, (74, 26, 110)),
        "legendario": ((250, 248, 240), ORO, G_CIAN, (220, 208, 180)),
    },
    "ligero": {
        "normal": ((126, 86, 54), (88, 58, 36), (170, 140, 100), (90, 60, 38)),
        "superior": ((70, 56, 48), (196, 204, 218), (90, 160, 240), (48, 38, 32)),
        "epico": ((46, 92, 80), (236, 190, 72), G_EPI, (30, 62, 54)),
        "legendario": ((168, 34, 48), ORO, G_LEG, (110, 18, 30)),
    },
    "monje": {
        "normal": ((226, 214, 186), (150, 110, 70), (190, 170, 130), (180, 166, 140)),
        "superior": ((70, 110, 190), (240, 240, 246), (150, 200, 255), (48, 76, 136)),
        "epico": ((40, 34, 52), (236, 190, 72), G_EPI, (26, 22, 34)),
        "legendario": ((250, 248, 240), ORO, G_RUBI, (220, 210, 190)),
    },
}
# brujo: el estilo mago en morado y negro, con detalles verdes que brillan desde épico
PALETA["brujo"] = {
    "normal": ((72, 40, 100), (30, 24, 38), (150, 120, 190), (44, 26, 62)),
    "superior": ((88, 46, 134), (22, 20, 28), (190, 160, 236), (52, 28, 82)),
    "epico": ((98, 38, 144), (24, 20, 30), G_VERDE, (60, 22, 92)),
    "legendario": ((38, 30, 50), ORO, G_VERDE, (112, 60, 164)),
}

# armas: metal, filo, adorno, mango, gema
PALETA_ARMA = {
    "normal": ((150, 150, 158), (190, 192, 198), (140, 104, 60), (120, 80, 46), (200, 180, 120)),
    "superior": ((214, 226, 240), (130, 200, 255), (214, 220, 232), (78, 54, 38), (80, 160, 255)),
    "epico": ((150, 96, 214), G_EPI2, (236, 190, 72), (62, 40, 76), G_EPI),
    "legendario": ((255, 250, 236), G_LEG, ORO, (150, 36, 40), G_CIAN),
}

ALAS = (250, 250, 255)


def _pos_libres_junto(base, region, filtro):
    """Celdas vacías pegadas (6 vecinos) a vóxeles del cuerpo dentro de `region`, que pasan `filtro`."""
    out = set()
    for (x, y, z) in base:
        if not region(x, y, z):
            continue
        for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
            c = (x + d[0], y + d[1], z + d[2])
            if c not in base and c[1] >= 0 and filtro(*c):
                out.add(c)
    return out


def _caja(v, base, x, y, z, w, h, d, col):
    for i in range(w):
        for j in range(h):
            for k in range(d):
                c = (x + i, y + j, z + k)
                if c not in base:
                    v[c] = col


def piezas(lado, p, paso=0):
    """Devuelve (cuerpo_desnudo, {slot: {rareza: {pos: color}}}).
    El cuerpo es el animal sin ropa ni arma (así parte el jugador); las piezas se ajustan a ese cuerpo."""
    vestido = pv2.personaje(lado, p, paso, con_arma=False).v
    lleno = pv2.personaje(lado, p, paso, con_arma=True).v
    cuerpo = pv2.personaje(lado, p, paso, desnudo=True).v
    W = 15 + p.get("ancho", 0)
    x0 = (W - 15) // 2
    estilo = ESTILO[p["equipo"]]
    atras = False                                       # el cuerpo va desnudo: la armadura cubre también la espalda
    out = {s: {} for s in SLOTS}

    # ---- arma: lo que agrega el arma de la clase, con los colores de la rareza
    arma_v = {k: c for k, c in lleno.items() if k not in vestido}
    for r in RAREZAS:
        out["arma"][r] = _arma(arma_v, r, p)

    cabeza = lambda x, y, z: x0 <= x < x0 + 15 and 25 <= y <= 35 and 1 <= z <= 10
    torso = lambda x, y, z: 14 <= y <= 24 and 2 <= z <= 9
    piernas = lambda x, y, z: 0 <= y <= 13 and 0 <= x < W and 2 <= z <= 11
    casco_c = _pos_libres_junto(cuerpo, cabeza, lambda x, y, z: y >= 32 and (z <= 10 or y >= 33) and x0 - 1 <= x <= x0 + 15)
    arm_c = _pos_libres_junto(cuerpo, torso, lambda x, y, z: 14 <= y <= 24 and (z >= 2 or not atras) and z <= 11)
    pan_c = _pos_libres_junto(cuerpo, lambda x, y, z: 4 <= y <= 13 and piernas(x, y, z), lambda x, y, z: 4 <= y <= 13 and z >= 1)
    zap_c = _pos_libres_junto(cuerpo, lambda x, y, z: 0 <= y <= 3 and piernas(x, y, z), lambda x, y, z: 0 <= y <= 3)

    for r in RAREZAS:
        P, B, D, O = PALETA[p.get("paleta_equipo", estilo)][r]
        # ---- casco
        v = {}
        for (x, y, z) in casco_c:
            col = P
            if y in (32, 33) and z >= 10:                       # visera / banda de la frente
                col = B
            elif estilo == "pesado" and (x + z) % 4 == 0 and y == 34:
                col = D
            elif estilo == "mago" and y >= 36:
                col = B if (x + z) % 3 == 0 else P
            v[(x, y, z)] = col
        top = max(y for (_x, y, _z) in casco_c)
        if r == "superior":                                      # cresta
            for z in range(2, 10):
                _caja(v, cuerpo, x0 + 7, top + 1, z, 1, 1, 1, B)
        if r in ("epico", "legendario"):                         # banda dorada con filigrana
            for (x, y, z) in casco_c:
                if y == 34 and (x + z) % 2 == 0:
                    v[(x, y, z)] = ORO_L if r == "legendario" else B
        if r == "epico":
            for z in range(2, 10):                               # cresta de cristal que brilla
                _caja(v, cuerpo, x0 + 7, top + 1, z, 1, 1 + (z % 3 == 0), 1, G_EPI if z % 2 else B)
            for s_, dx in ((-1, 0), (1, 14)):                    # cuernos curvos dorados con punta que brilla
                for i, (ox, oy, oz) in enumerate([(0, 0, 0), (s_, 1, 0), (s_, 2, -1), (2 * s_, 3, -1), (2 * s_, 4, -2)]):
                    _caja(v, cuerpo, x0 + dx + ox, top - 1 + oy, 6 + oz, 1, 1, 1, G_EPI2 if i == 4 else B)
            for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1)):     # gema en la frente
                v[(x0 + 7 + dx - 1, 33 + dy, 11)] = G_EPI
        if r == "legendario":
            for dx in range(1, 14, 3):                           # corona de puntas doradas
                alto = 3 if dx == 7 else 2
                _caja(v, cuerpo, x0 + dx, top + 1, 9, 1, alto, 1, ORO)
                v[(x0 + dx, top + 1 + alto, 9)] = G_LEG
            for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1)):     # gema turquesa en la frente
                v[(x0 + 6 + dx, 33 + dy, 11)] = G_CIAN
            cx_, cz_ = x0 + 7, 5.5                               # aureola que flota sobre la cabeza
            for x in range(x0 - 2, x0 + 17):
                for z in range(-2, 14):
                    if 4.6 <= ((x - cx_) ** 2 + (z - cz_) ** 2) ** 0.5 <= 5.6:
                        v[(x, top + 6, z)] = G_LEG
            for s_, xx in ((-1, x0 - 2), (1, x0 + 16)):           # alas de plumas a los lados
                for i in range(7):
                    largo = 7 - abs(i - 2)
                    for k in range(largo):
                        c = (xx + s_ * (i // 2), 30 + i, 2 + k)
                        if c not in cuerpo:
                            v[c] = G_LEG if k == largo - 1 and i >= 4 else (PLUMA if (i + k) % 2 else PLUMA2)
        out["casco"][r] = v

        # ---- armadura
        v = {}
        for (x, y, z) in arm_c:
            col = P
            if y in (14, 24) or (estilo == "pesado" and y == 19 and z >= 10):
                col = B
            elif estilo == "pesado" and (x * 3 + y + z) % 7 == 0:
                col = ORO_L if r == "legendario" else D
            elif estilo == "ligero" and (x - y) % 9 == 0:        # correa cruzada
                col = O
            elif estilo == "mago" and z >= 10 and abs(x - W // 2) <= 1:
                col = B
            elif estilo == "monje" and y in (15, 16):
                col = O
            v[(x, y, z)] = col
        if r == "superior":                                       # hombreras
            for xx in (-7, W + 1):
                _caja(v, cuerpo, xx, 25, 2, 6, 1, 8, P)
        if r == "epico":
            for xx in (-7, W + 1):                                # hombreras con cristales que brillan
                _caja(v, cuerpo, xx, 25, 2, 6, 2, 8, P)
                _caja(v, cuerpo, xx, 25, 2, 6, 1, 1, B); _caja(v, cuerpo, xx, 25, 9, 6, 1, 1, B)
                for (ox, oz, h) in ((1, 3, 3), (3, 5, 4), (4, 3, 2)):
                    _caja(v, cuerpo, xx + ox, 27, 2 + oz, 1, h, 1, G_EPI)
                    v[(xx + ox, 27 + h, 2 + oz)] = G_EPI2
            for y in range(15, 24):                               # runas que brillan en el pecho
                for dx in (-3, 3):
                    x = W // 2 + dx + (1 if (y // 2) % 2 else 0) * (1 if dx > 0 else -1)
                    if (x, y, 10) not in cuerpo:
                        v[(x, y, 11 if (x, y, 11) not in cuerpo else 12)] = G_EPI if y % 3 else G_EPI2
            for (dx, dy) in ((0, 0), (1, 0), (0, 1), (1, 1)):
                v[(W // 2 - 1 + dx, 18 + dy, 11)] = G_EPI2
        if r == "legendario":
            for (x, y, z) in arm_c:                               # filigrana de oro sobre esmalte blanco
                if (y in (17, 21) or (x + y) % 6 == 0) and v.get((x, y, z)) == P:
                    v[(x, y, z)] = ORO_L
            for xx in (-7, W + 1):                                # hombreras doradas con pluma y gema
                _caja(v, cuerpo, xx, 25, 2, 6, 2, 8, ORO)
                _caja(v, cuerpo, xx, 27, 3, 6, 1, 6, ORO_L)
                v[(xx + 2, 27, 5)] = G_RUBI; v[(xx + 3, 27, 5)] = G_RUBI
            cx_ = W // 2                                          # sol en el pecho
            for (dx, dy) in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1)):
                v[(cx_ + dx, 19 + dy, 11)] = G_RUBI if (dx, dy) == (0, 0) else ORO
            for (dx, dy) in ((-2, 0), (2, 0), (0, -2), (0, 2), (-2, -2), (2, 2), (-2, 2), (2, -2)):
                v[(cx_ + dx, 19 + dy, 11)] = G_LEG
            for s_ in (-1, 1):                                    # alas grandes de plumas, abiertas hacia los lados
                bx = W // 2 + s_ * 3
                for i in range(18):                               # i = hacia afuera
                    alto = 6 + i if i < 10 else 16 - (i - 10) * 2
                    base_y = 12 + int(i * 0.8)
                    z = -1 + i // 5                               # las puntas se adelantan: se ven de frente
                    for j in range(alto):
                        c = (bx + s_ * i, base_y + j, z)
                        if c in cuerpo:
                            continue
                        borde = j >= alto - 2 or i >= 16
                        v[c] = G_LEG if borde else (PLUMA if (i + j) % 3 else PLUMA2)
                        if j % 4 == 1 and not borde:
                            v[(bx + s_ * i, base_y + j, z - 1)] = ORO_L
        out["armadura"][r] = v

        # ---- pantalones
        v = {}
        for (x, y, z) in pan_c:
            col = P
            if y == 13 or y == 4:
                col = B
            elif estilo == "pesado" and y in (8, 9) and z >= 9:  # rodilleras
                col = D if r not in ("epico", "legendario") else B
            elif r == "legendario" and (x + y) % 5 == 0:
                col = ORO_L
            elif r == "epico" and y == 6 and z >= 9:
                col = G_EPI
            v[(x, y, z)] = col
        if r == "legendario":                                     # hebilla con gema
            for dx in (0, 1):
                v[(W // 2 - 1 + dx, 12, 10)] = G_CIAN
        out["pantalones"][r] = v

        # ---- zapatos
        v = {}
        for (x, y, z) in zap_c:
            v[(x, y, z)] = B if y == 3 else (O if y == 0 else P)
        if r == "legendario":                                     # alas en los tobillos y suela que brilla
            for (x, y, z) in list(zap_c):
                if y == 0:
                    v[(x, y, z)] = G_LEG
                if y == 3:
                    v[(x, y, z)] = ORO
            for s_, xx in ((-1, -1), (1, W)):
                for i in range(4):
                    for k in range(4 - i):
                        c = (xx + s_ * i, 2 + i, 2 + k)
                        if c not in cuerpo:
                            v[c] = G_LEG if k == 3 - i else PLUMA
        elif r == "epico":
            for (x, y, z) in list(zap_c):
                if y == 0:
                    v[(x, y, z)] = G_EPI
                elif y == 2 and z >= 9:
                    v[(x, y, z)] = B
        out["zapatos"][r] = v
    return cuerpo, out


def _arma(arma_v, rareza, p):
    metal, filo, adorno, mango, gema = PALETA_ARMA[rareza]
    pata_cols = {p["pelo"], p["pelo2"], p["claro"]}
    v = {}
    for k, c in arma_v.items():
        r_, g_, b_ = c
        if c in pata_cols:                                       # el puño que toma el arma: igual
            v[k] = c
        elif c == pv2.BLADE_E or c == (150, 210, 255):
            v[k] = filo
        elif c in (pv2.BLADE, (190, 196, 210), (170, 176, 190), (200, 200, 210), (90, 90, 96)):
            v[k] = metal
        elif c == pv2.GOLD:
            v[k] = adorno
        elif c in (pv2.WOOD, pv2.LEATHER, (150, 100, 56), (150, 100, 60), pv2.MADERA_OSC):
            v[k] = mango
        elif c in (p.get("orbe"), (255, 200, 80), (120, 240, 140)):
            v[k] = gema
        elif c == p["ropa"]:                                     # escudos
            v[k] = PALETA_ARMA[rareza][0] if rareza != "normal" else (120, 90, 60)
        elif c == p["ribete"]:
            v[k] = adorno
        else:
            v[k] = c
    if rareza in ("epico", "legendario") and arma_v:            # punta que brilla
        x, y, z = max(arma_v, key=lambda k: k[1])
        g = G_LEG if rareza == "legendario" else G_EPI2
        for dy in (1, 2) if rareza == "legendario" else (1,):
            v[(x, y + dy, z)] = g
    return v


def armado(lado, p, paso=0, equipo=None):
    """Modelo completo con lo equipado: {slot: rareza}. Sin nada equipado es el animal desnudo y sin arma."""
    cuerpo, pzs = piezas(lado, p, paso)
    m = vx.Model()
    m.v = dict(cuerpo)
    equipo = dict(equipo or {})
    for s in SLOTS:
        r = equipo.get(s)
        if r:
            m.v.update(pzs[s][r])
    return m


def lamina(salida):
    from PIL import Image, ImageDraw, ImageFont
    razas = ["maine_coon", "esfinge", "mau_egipcio", "siames", "mastin_tibetano", "labrador", "pastor_aleman"]
    filas = [("Sin equipo", None)] + [(NOMBRE_RAREZA[r], r) for r in RAREZAS]
    ims = {}
    for fi, (_t, r) in enumerate(filas):
        for ci, rid in enumerate(razas):
            lado, _rz, p = next(x for x in pv2.RAZAS if x[1] == rid)
            eq = {s: r for s in SLOTS} if r else {}
            m = armado(lado, p, 0, eq) if r else pv2.personaje(lado, p, 0)
            im = vx.render(m, seed=3)
            ims[(fi, ci)] = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    cw = max(i.width for i in ims.values()) + 20
    ch = max(i.height for i in ims.values()) + 20
    izq = 190
    W = izq + cw * len(razas)
    H = 90 + ch * len(filas)
    hoja = Image.new("RGBA", (W, H), (30, 36, 52, 255))
    d = ImageDraw.Draw(hoja)
    f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 30)
    f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 24)
    f3 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
    d.text((20, 22), "Equipo visible: casco, armadura, pantalones, zapatos y arma", font=f1, fill=(255, 214, 120))
    colores = {None: (170, 176, 190), "normal": (200, 200, 200), "superior": (110, 170, 255), "epico": (200, 120, 255), "legendario": (255, 200, 80)}
    for ci, rid in enumerate(razas):
        nombre = rid.replace("_", " ").title().replace("Mastin", "Mastín").replace("Siames", "Siamés")
        d.text((izq + ci * cw + cw // 2, 78), nombre, font=f3, fill=(220, 226, 240), anchor="mm")
    for fi, (t, r) in enumerate(filas):
        y0 = 90 + fi * ch
        if fi % 2:
            d.rectangle([0, y0, W, y0 + ch], fill=(36, 44, 62, 255))
        d.text((20, y0 + ch // 2), t, font=f2, fill=colores[r], anchor="lm")
        for ci in range(len(razas)):
            im = ims[(fi, ci)]
            hoja.alpha_composite(im, (izq + ci * cw + (cw - im.width) // 2, y0 + ch - 10 - im.height))
    hoja.convert("RGB").save(salida)
    print(hoja.size)


if __name__ == "__main__":
    lamina(sys.argv[1] if len(sys.argv) > 1 else "equipo_muestra.png")


def _con_brillo(m, fondo=None, rareza="legendario", semilla=1):
    """Render del modelo con resplandor en los vóxeles que brillan, partículas y luz detrás (solo lámina)."""
    import random
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    base = vx.render(m, seed=3)
    mascara = vx.Model()
    mascara.v = {k: (c if c in BRILLOS else (0, 0, 0)) for k, c in m.v.items()}
    luz = vx.render(mascara, seed=3).convert("RGB")
    W_, H_ = base.size
    pad = 70
    lienzo = Image.new("RGB", (W_ + pad * 2, H_ + pad * 2), fondo or (24, 28, 44))
    # luz cálida o violeta detrás del personaje
    halo = Image.new("RGB", lienzo.size, (0, 0, 0))
    hd = ImageDraw.Draw(halo)
    col_h = (150, 110, 30) if rareza == "legendario" else (90, 40, 130)
    cx, cy = lienzo.width // 2, pad + H_ // 2
    for r in range(200, 0, -8):
        f = (1 - r / 200) ** 1.6
        hd.ellipse([cx - r, cy - r * 1.1, cx + r, cy + r * 1.1], fill=tuple(int(c * f) for c in col_h))
    lienzo = ImageChops.add(lienzo, halo.filter(ImageFilter.GaussianBlur(20)))
    lienzo.paste(base, (pad, pad), base)
    # resplandor de las partes que brillan
    g = Image.new("RGB", lienzo.size, (0, 0, 0))
    g.paste(luz, (pad, pad))
    from PIL import ImageEnhance
    lienzo = ImageChops.add(lienzo, ImageEnhance.Brightness(g.filter(ImageFilter.GaussianBlur(18))).enhance(0.8))
    lienzo = ImageChops.add(lienzo, ImageEnhance.Brightness(g.filter(ImageFilter.GaussianBlur(5))).enhance(0.45))
    # partículas cuadradas que suben (chispas doradas y plumitas / motas violetas)
    rnd = random.Random(semilla)
    capa = Image.new("RGB", lienzo.size, (0, 0, 0))
    cd = ImageDraw.Draw(capa)
    cols = [G_LEG, ORO_L, (255, 255, 255), G_CIAN] if rareza == "legendario" else [G_EPI, G_EPI2, (170, 90, 255)]
    n = 70 if rareza == "legendario" else 45
    for _ in range(n):
        x = rnd.gauss(cx, W_ * 0.38)
        y = rnd.uniform(pad - 60, pad + H_ * 0.95)
        s_ = rnd.choice([4, 5, 6, 8, 10])
        c = rnd.choice(cols)
        cd.rectangle([x, y, x + s_, y + s_], fill=c)
        if rareza == "legendario" and rnd.random() < 0.15:    # plumita
            cd.polygon([(x, y), (x + 8, y + 14), (x, y + 24), (x - 8, y + 14)], fill=(250, 250, 255))
    lienzo = ImageChops.add(lienzo, capa.filter(ImageFilter.GaussianBlur(5)))
    lienzo = ImageChops.add(lienzo, capa)
    return lienzo


def lamina_brillo(salida):
    from PIL import Image, ImageDraw, ImageFont
    razas = ["maine_coon", "esfinge", "mastin_tibetano", "pastor_aleman"]
    filas = ["epico", "legendario"]
    ims = {}
    for fi, r in enumerate(filas):
        for ci, rid in enumerate(razas):
            lado, _rz, p = next(x for x in pv2.RAZAS if x[1] == rid)
            ims[(fi, ci)] = _con_brillo(armado(lado, p, 0, {s: r for s in SLOTS}), rareza=r, semilla=ci + 7 * fi)
    cw = max(i.width for i in ims.values())
    ch = max(i.height for i in ims.values())
    hoja = Image.new("RGB", (cw * len(razas), 70 + (ch + 50) * len(filas)), (24, 28, 44))
    d = ImageDraw.Draw(hoja)
    f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 40)
    d.text((30, 16), "Épico y Legendario: brillo, luces y partículas", font=f1, fill=(255, 214, 120))
    for fi, r in enumerate(filas):
        y0 = 70 + fi * (ch + 50)
        d.text((30, y0 + 8), NOMBRE_RAREZA[r], font=f1, fill=(210, 140, 255) if r == "epico" else (255, 206, 90))
        for ci in range(len(razas)):
            hoja.paste(ims[(fi, ci)], (ci * cw, y0 + 50))
    hoja.save(salida)
    print(hoja.size)
