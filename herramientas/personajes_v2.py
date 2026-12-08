"""Personajes estilo "guerrero" (v2): 14 razas, 4 direcciones x 3 cuadros.

Uso: python3 herramientas/personajes_v2.py /ruta/a/voxel.py
Escribe arte/personajes/<lado>_<raza>/... (mismos nombres que antes) y
arte/hojas/3_gatos_todas_las_razas.png, 4_perros_todas_las_razas.png,
más referencias/razas_v2.png.
"""
import importlib.util, os, sys
from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("vx", sys.argv[1] if len(sys.argv) > 1 else "/home/claude/voxel.py")
vx = importlib.util.module_from_spec(spec); spec.loader.exec_module(vx)
vx.SS = 2; vx.S = 7 * vx.SS; vx.A = vx.S * 0.866; vx.B = vx.S * 0.5

PINK, BLACK, WHITE = (238, 146, 156), (22, 18, 22), (250, 250, 250)
GOLD = (236, 190, 72)
LEATHER, LEATHER_D = (110, 72, 44), (80, 52, 32)
WOOD = (130, 86, 48)
BLADE, BLADE_E = (214, 226, 240), (150, 210, 255)


def osc(c, f=0.72):
    return tuple(max(0, min(255, int(v * f))) for v in c)


def cla(c, f=1.25):
    return tuple(max(0, min(255, int(v * f))) for v in c)


# ----------------------------------------------------------------------------- razas
# pelo: base, secundario (rayas/manchas), claro (hocico/pecho); patron: rayas|manchas|puntos|liso|silla|tricolor|mascara
# orejas: mechon|grandes|normal|caidas|largas|erguidas|chicas
# equipo: armadura|tunica|ligera|gi ; arma: mandoble|baston|arco|dagas|punos|garrote|maza_escudo|totem|hueso|ballesta|hachas|lanza_escudo|piolet
RAZAS = [
    ("gato", "maine_coon", dict(pelo=(204, 120, 52), pelo2=(150, 78, 34), claro=(244, 222, 186), ojo=(255, 206, 60), patron="rayas", orejas="mechon",
                                equipo="armadura", ropa=(70, 76, 96), ribete=GOLD, capa=(178, 38, 46), arma="mandoble", melena=True)),
    ("gato", "esfinge", dict(pelo=(226, 178, 166), pelo2=(198, 146, 140), claro=(240, 200, 190), ojo=(110, 210, 220), patron="liso", orejas="grandes",
                             equipo="tunica", ropa=(104, 58, 160), ribete=GOLD, capa=None, arma="baston", orbe=(255, 120, 40), capucha=False)),
    ("gato", "mau_egipcio", dict(pelo=(200, 198, 186), pelo2=(84, 80, 76), claro=(232, 228, 214), ojo=(140, 210, 80), patron="manchas", orejas="normal",
                                 equipo="ligera", ropa=(70, 118, 62), ribete=(180, 150, 90), capa=(52, 92, 48), arma="arco")),
    ("gato", "angora", dict(pelo=(246, 246, 240), pelo2=(222, 222, 216), claro=(255, 255, 252), ojo=(90, 160, 240), patron="liso", orejas="normal",
                            equipo="tunica", ropa=(240, 236, 224), ribete=GOLD, capa=(80, 130, 220), arma="baston", orbe=(255, 236, 120), melena=True)),
    ("gato", "gato_negro", dict(pelo=(44, 40, 50), pelo2=(30, 28, 34), claro=(70, 64, 78), ojo=(250, 214, 60), patron="liso", orejas="normal",
                                equipo="ligera", ropa=(62, 54, 80), ribete=(150, 150, 170), capa=(170, 34, 44), arma="dagas", bufanda=(170, 34, 44))),
    ("gato", "siames", dict(pelo=(238, 224, 198), pelo2=(92, 62, 48), claro=(246, 236, 216), ojo=(90, 150, 240), patron="puntos", orejas="grandes",
                            equipo="gi", ropa=(230, 132, 40), ribete=(110, 66, 36), capa=None, arma="punos")),
    ("gato", "gato_rubio", dict(pelo=(238, 176, 80), pelo2=(204, 130, 52), claro=(250, 226, 180), ojo=(130, 200, 90), patron="rayas", orejas="normal",
                                equipo="ligera", ropa=(62, 92, 150), ribete=(200, 200, 210), capa=None, arma="garrote", bufanda=(206, 50, 50))),
    ("perro", "mastin_tibetano", dict(pelo=(62, 42, 34), pelo2=(186, 116, 56), claro=(196, 130, 70), ojo=(200, 140, 60), patron="mascara", orejas="chicas",
                                      equipo="armadura", ropa=(110, 116, 128), ribete=(200, 160, 80), capa=(120, 40, 40), arma="maza_escudo", melena=True, ancho=2)),
    ("perro", "golden_retriever", dict(pelo=(222, 168, 88), pelo2=(196, 140, 66), claro=(240, 206, 148), ojo=(120, 80, 40), patron="liso", orejas="caidas",
                                       equipo="tunica", ropa=(92, 128, 70), ribete=(170, 120, 70), capa=None, arma="totem", orbe=(120, 240, 140))),
    ("perro", "labrador", dict(pelo=(122, 76, 46), pelo2=(98, 60, 36), claro=(150, 100, 64), ojo=(170, 120, 60), patron="liso", orejas="caidas",
                               equipo="ligera", ropa=(150, 110, 70), ribete=(230, 226, 210), capa=None, arma="hueso")),
    ("perro", "beagle", dict(pelo=(178, 104, 50), pelo2=(44, 36, 34), claro=(248, 244, 236), ojo=(120, 70, 36), patron="tricolor", orejas="largas",
                             equipo="ligera", ropa=(74, 110, 60), ribete=(170, 130, 80), capa=(60, 90, 48), arma="ballesta")),
    ("perro", "rottweiler", dict(pelo=(36, 32, 34), pelo2=(168, 96, 44), claro=(168, 96, 44), ojo=(150, 90, 40), patron="mascara", orejas="chicas",
                                 equipo="armadura", ropa=(120, 36, 36), ribete=(60, 56, 60), capa=None, arma="hachas", ancho=1, pinchos=True)),
    ("perro", "pastor_aleman", dict(pelo=(188, 128, 66), pelo2=(46, 38, 34), claro=(214, 166, 104), ojo=(140, 90, 40), patron="silla", orejas="erguidas",
                                    equipo="armadura", ropa=(70, 100, 160), ribete=(220, 220, 230), capa=(44, 66, 120), arma="lanza_escudo")),
    ("perro", "husky_siberiano", dict(pelo=(122, 128, 140), pelo2=(70, 74, 84), claro=(244, 246, 250), ojo=(110, 190, 250), patron="mascara", orejas="erguidas",
                                      equipo="ligera", ropa=(130, 86, 54), ribete=(244, 246, 250), capa=None, arma="piolet", mochila=True)),
]


# ----------------------------------------------------------------------------- cuerpo
def personaje(lado, p, paso=0):
    """paso: 0 quieto, +1 / -1 cuadros de caminata (pierna izq. adelante / atrás)."""
    m = vx.Model(); b = m.box; put = m.put
    PEL, PEL2, CLA = p["pelo"], p["pelo2"], p["claro"]
    ROPA, RIB = p["ropa"], p["ribete"]
    W = 15 + p.get("ancho", 0)
    eq = p["equipo"]
    # ---- piernas (se mueven al caminar)
    for i, lx in enumerate((1, W - 6)):
        dz = paso if i == 0 else -paso
        dy = 1 if dz > 0 else 0
        if eq == "armadura":
            b(lx, dy, 3 + dz, 5, 5, 6, osc(ROPA)); b(lx, 4 + dy, 3 + dz, 5, 1, 6, RIB); b(lx, 5 + dy, 3 + dz, 5, 7, 5, PEL)
            b(lx, 7 + dy, 8 + dz, 5, 3, 1, ROPA)
        elif eq == "gi":
            b(lx, dy, 3 + dz, 5, 2, 6, CLA if p["patron"] != "puntos" else PEL2); b(lx, 2 + dy, 3 + dz, 5, 10, 5, cla(ROPA, 1.05))
            b(lx, 2 + dy, 3 + dz, 5, 1, 5, (230, 220, 200))
        else:
            b(lx, dy, 3 + dz, 5, 4, 6, LEATHER_D); b(lx, 3 + dy, 3 + dz, 5, 1, 6, RIB); b(lx, 4 + dy, 3 + dz, 5, 8, 5, PEL)
    # ---- cadera
    b(0, 11, 2, W, 3, 7, LEATHER if eq != "gi" else osc(RIB))
    b(W // 2 - 1, 11, 9, 3, 3, 1, GOLD if eq != "gi" else osc(RIB, 0.8))
    # ---- torso
    if eq == "armadura":
        b(0, 14, 2, W, 9, 7, ROPA); b(0, 14, 9, W, 9, 1, cla(ROPA))
        b(0, 14, 9, W, 1, 1, RIB); b(0, 22, 9, W, 1, 1, RIB)
        for (x, y) in [(W // 2 - 1, 17), (W // 2, 17), (W // 2 + 1, 17), (W // 2 - 2, 19), (W // 2, 20), (W // 2 + 2, 19)]:
            put(x, y, 10, RIB)
        if p.get("pinchos"):
            for x in range(1, W, 3): put(x, 23, 9, (200, 200, 210))
    elif eq == "tunica":
        b(-1, 3, 2, W + 2, 11, 8, ROPA)                       # falda larga
        b(-1, 3, 10, W + 2, 1, 1, RIB)
        b(0, 14, 2, W, 9, 7, ROPA); b(W // 2 - 1, 14, 9, 3, 9, 1, RIB)
        b(0, 14, 9, W, 1, 1, osc(ROPA, 0.85))
    elif eq == "gi":
        b(0, 14, 2, W, 9, 7, ROPA)
        b(W // 2 - 1, 15, 9, 3, 8, 1, CLA)                    # pecho abierto
        b(0, 13, 2, W, 1, 7, osc(RIB))                        # faja
    else:  # ligera
        b(0, 14, 2, W, 9, 7, PEL); b(0, 14, 9, W, 9, 1, CLA)
        b(1, 14, 2, W - 2, 9, 7, ROPA); b(1, 14, 9, W - 2, 9, 1, ROPA)
        b(W // 2 - 2, 15, 10, 5, 7, 1, CLA)                   # pecho que asoma por el chaleco abierto
        for y in (16, 19): b(W // 2 - 3, y, 10, 1, 1, 1, RIB); b(W // 2 + 3, y, 10, 1, 1, 1, RIB)
        b(0, 20, 9, 2, 1, 2, RIB); b(W - 2, 20, 9, 2, 1, 2, RIB)   # correa en diagonal
    # ---- capa
    if p.get("capa"):
        C = p["capa"]
        b(0, 7, 1, W, 17, 1, C)
        for x in range(0, W, 2): put(x, 7, 1, osc(C)); put(x, 6, 1, C)
    if p.get("mochila"):
        b(2, 12, -2, W - 4, 10, 4, LEATHER); b(2, 21, -2, W - 4, 2, 4, (244, 246, 250)); b(4, 15, -3, W - 8, 3, 1, RIB)
    # ---- melena / cuello
    if p.get("melena"):
        b(-1, 22, 1, W + 2, 3, 10, CLA)
        for x in range(-1, W + 1, 2): put(x, 21, 10, osc(CLA, 0.88)); put(x, 21, 2, osc(CLA, 0.88))
    elif p.get("bufanda"):
        b(0, 22, 2, W, 2, 8, p["bufanda"]); b(W - 3, 18, 10, 2, 4, 1, p["bufanda"])
    else:
        b(1, 22, 2, W - 2, 2, 8, osc(ROPA, 0.85) if eq != "ligera" else ROPA)
    # ---- hombros y brazos (se balancean al caminar)
    for i, ax in enumerate((-5, W)):
        dz = -paso if i == 0 else paso
        if eq == "armadura":
            b(ax - (1 if i == 0 else 0), 21, 2, 6, 3, 8, ROPA); b(ax - (1 if i == 0 else 0), 24, 3, 6, 1, 6, cla(ROPA)); b(ax - (1 if i == 0 else 0), 20, 2, 6, 1, 8, RIB)
            if p.get("pinchos"):
                b(ax + (0 if i == 0 else 4), 25, 5, 1, 2, 1, (200, 200, 210))
            b(ax, 15, 3 + dz, 5, 5, 5, PEL); b(ax, 10, 3 + dz, 5, 5, 5, ROPA); b(ax, 14, 3 + dz, 5, 1, 5, RIB)
        elif eq == "tunica":
            b(ax, 13, 2 + dz, 5, 9, 7, ROPA); b(ax, 13, 2 + dz, 5, 1, 7, RIB)   # manga ancha
            b(ax, 20, 2, 5, 3, 7, osc(ROPA, 0.9))
        elif eq == "gi":
            b(ax, 17, 3 + dz, 5, 5, 5, ROPA); b(ax, 10, 3 + dz, 5, 7, 5, PEL2 if p["patron"] == "puntos" else PEL)
            b(ax, 11, 3 + dz, 5, 3, 5, (236, 230, 214))       # vendas
        else:
            b(ax, 19, 2, 5, 4, 7, ROPA)                       # hombrera de cuero
            b(ax, 15, 3 + dz, 5, 4, 5, PEL); b(ax, 10, 3 + dz, 5, 5, 5, LEATHER); b(ax, 14, 3 + dz, 5, 1, 5, RIB)
        pata = PEL2 if p["patron"] in ("puntos",) else (CLA if lado == "gato" else PEL)
        b(ax, 8, 3 + dz, 5, 2, 5, pata)
    # ---- cabeza
    cabeza(m, lado, p, W)
    # ---- cola
    cola(m, lado, p, W)
    # ---- arma
    arma(m, p, W, paso)
    return m


def cabeza(m, lado, p, W):
    b, put = m.box, m.put
    PEL, PEL2, CLA, OJO = p["pelo"], p["pelo2"], p["claro"], p["ojo"]
    x0 = (W - 15) // 2
    b(x0, 25, 1, 15, 11, 10, PEL)
    pat = p["patron"]
    if pat == "rayas":
        for y in (29, 32, 35): m.paint(x0, y, 1, 15, 1, 10, PEL2)
        m.paint(x0 + 6, 33, 1, 3, 3, 10, PEL2)
    elif pat == "manchas":
        for (x, y, z) in [(1, 33, 10), (4, 34, 10), (12, 33, 10), (9, 35, 10), (0, 30, 6), (14, 31, 4), (2, 35, 3), (11, 29, 2)]:
            m.paint(x0 + x, y, z, 2, 1, 1, PEL2)
        for y in (34, 35): m.paint(x0 + 6, y, 1, 3, 1, 10, PEL2)
    elif pat == "puntos":
        b(x0 + 3, 25, 10, 9, 7, 1, PEL2)                     # máscara oscura
    elif pat == "mascara":
        b(x0, 25, 10, 15, 5, 1, CLA)                          # parte baja clara
        b(x0 + 2, 31, 11, 3, 1, 1, CLA); b(x0 + 10, 31, 11, 3, 1, 1, CLA)   # cejas claras
    elif pat == "silla":
        m.paint(x0, 31, 1, 15, 5, 10, PEL2); b(x0 + 3, 25, 10, 9, 5, 1, PEL2)
    elif pat == "tricolor":
        m.paint(x0, 25, 1, 15, 11, 10, PEL); b(x0 + 6, 25, 10, 3, 11, 1, CLA)  # franja blanca
    # mejillas
    b(x0 - 1, 25, 3, 1, 5, 7, CLA if pat not in ("puntos",) else PEL); b(x0 + 15, 25, 3, 1, 5, 7, CLA if pat != "puntos" else PEL)
    if lado == "gato":
        b(x0 + 4, 25, 11, 7, 4, 1, CLA if pat != "puntos" else PEL2); b(x0 + 5, 26, 12, 5, 2, 1, CLA if pat != "puntos" else PEL2)
        b(x0 + 7, 28, 12, 1, 1, 1, PINK if pat != "puntos" else (60, 40, 40)); put(x0 + 7, 26, 12, BLACK)
        for ex in (2, 10):
            b(x0 + ex, 30, 11, 3, 2, 1, OJO); b(x0 + ex + 1, 30, 11, 1, 2, 1, BLACK)
    else:
        hoc = CLA if pat in ("mascara", "tricolor", "liso") else PEL
        b(x0 + 4, 25, 11, 7, 5, 3, hoc)                       # hocico largo de perro
        b(x0 + 6, 29, 13, 3, 2, 1, BLACK)                     # nariz
        b(x0 + 5, 25, 14, 5, 1, 1, osc(hoc, 0.6))             # boca
        for ex in (2, 10):
            b(x0 + ex, 31, 11, 3, 2, 1, WHITE); b(x0 + ex + 1, 31, 11, 2, 2, 1, OJO); put(x0 + ex + 1, 31, 11, BLACK)
    b(x0 + 1, 32, 11, 4, 1, 1, osc(PEL, 0.6)); b(x0 + 10, 32, 11, 4, 1, 1, osc(PEL, 0.6))   # cejas
    o = p["orejas"]
    OI = PINK if lado == "gato" else osc(PEL, 0.8)
    EP = PEL2 if p["patron"] in ("puntos", "silla") else PEL
    if o in ("mechon", "normal", "grandes"):
        alto = {"mechon": 6, "normal": 4, "grandes": 7}[o]
        for ex in (0, 10):
            b(x0 + ex, 36, 3, 5, 2, 4, EP); b(x0 + ex + 1, 38, 3, 3, max(1, alto - 4), 3, EP); b(x0 + ex + 2, 38 + max(1, alto - 4), 4, 1, 2, 1, EP)
            b(x0 + ex + 1, 36, 7, 3, 2, 1, OI)
            if o == "mechon":
                b(x0 + ex + 2, 38 + max(1, alto - 4) + 2, 4, 1, 2, 1, BLACK)
    elif o == "erguidas":
        for ex in (1, 10):
            b(x0 + ex, 36, 4, 4, 3, 3, EP); b(x0 + ex + 1, 39, 4, 2, 2, 2, EP); b(x0 + ex + 1, 36, 7, 2, 3, 1, OI)
    elif o == "chicas":
        for ex in (0, 12):
            b(x0 + ex, 33, 3, 3, 3, 4, osc(PEL, 0.9))
    elif o in ("caidas", "largas"):
        largo = 9 if o == "caidas" else 12
        for ex in (-2, 15):
            b(x0 + ex, 35 - largo, 3, 2, largo, 6, osc(PEL2 if p["patron"] == "tricolor" else PEL, 0.85))
    # capucha opcional
    if p.get("capucha"):
        b(x0 - 1, 33, 0, 17, 4, 11, p["ropa"])


def cola(m, lado, p, W):
    PEL, PEL2 = p["pelo"], p["pelo2"]
    cx = W // 2 - 1
    if lado == "gato":
        seg = [(9, -1), (10, -2), (11, -3), (12, -4), (13, -5), (15, -6), (17, -6), (19, -6), (21, -5)]
        for i, (ty, tz) in enumerate(seg):
            col = PEL2 if (p["patron"] in ("rayas", "puntos") and i % 2 == 0) or (p["patron"] == "puntos") else PEL
            m.box(cx, ty, tz, 3, 2, 2, col)
    else:
        seg = [(12, -1), (13, -2), (15, -3), (17, -3), (19, -2)]
        for i, (ty, tz) in enumerate(seg):
            m.box(cx, ty, tz, 3, 2, 3, PEL if i < 4 else p["claro"])


def arma(m, p, W, paso):
    b = m.box
    a = p["arma"]
    xr = W + 2              # mano derecha
    xl = -4                 # mano izquierda
    if a == "mandoble":
        b(xr, 7, 7, 2, 4, 2, LEATHER); b(xr - 1, 11, 6, 4, 1, 4, GOLD); b(xr, 12, 7, 2, 24, 1, BLADE); b(xr, 12, 8, 2, 24, 1, BLADE_E); b(xr, 5, 7, 2, 2, 2, GOLD)
    elif a == "baston":
        b(xr, 2, 8, 2, 30, 2, WOOD); b(xr - 1, 31, 7, 4, 1, 4, GOLD); b(xr - 1, 32, 7, 4, 4, 4, p.get("orbe", (255, 200, 80)))
    elif a == "totem":
        b(xr, 2, 8, 2, 28, 2, WOOD); b(xr - 1, 28, 7, 4, 5, 4, (150, 100, 60)); b(xr, 33, 8, 2, 2, 2, p.get("orbe", (120, 240, 140)))
        for (dx, dy) in [(-2, 30), (4, 31)]:
            b(xr + dx, dy, 8, 1, 3, 1, (220, 70, 60))       # plumas
    elif a == "arco":
        for i in range(-10, 11):
            dz = 3 - abs(i) // 3
            m.put(xl, 14 + i, 10 + dz, WOOD)
        b(xl, 4, 10, 1, 21, 1, (240, 240, 230))              # cuerda
        b(W - 1, 14, -1, 3, 10, 3, LEATHER); b(W - 1, 24, 0, 3, 2, 1, (220, 80, 60))   # carcaj
    elif a == "dagas":
        for x in (xl, xr):
            b(x, 9, 8, 2, 1, 2, GOLD); b(x, 6, 9, 2, 3, 1, LEATHER); b(x, 10, 9, 2, 6, 1, BLADE)
    elif a == "punos":
        for x in (xl - 1, xr - 1):
            b(x, 7, 2, 6, 4, 7, (236, 230, 214))             # puños vendados grandes
    elif a == "garrote":
        b(xr, 7, 8, 2, 6, 2, WOOD); b(xr - 1, 13, 7, 4, 10, 4, (150, 100, 56)); b(xr - 1, 20, 7, 4, 1, 4, (200, 200, 210))
    elif a == "maza_escudo":
        b(xr, 7, 8, 2, 10, 2, WOOD); b(xr - 1, 17, 7, 4, 4, 4, (170, 176, 190))
        b(xl - 2, 3, 2, 1, 22, 10, p["ropa"]); b(xl - 3, 8, 5, 1, 10, 4, p["ribete"]); b(xl - 4, 12, 6, 1, 2, 2, GOLD)
    elif a == "hueso":
        b(xr, 9, 7, 2, 12, 2, (240, 236, 220)); b(xr - 1, 20, 6, 4, 2, 4, (240, 236, 220)); b(xr - 1, 7, 6, 4, 2, 4, (240, 236, 220))
        for y in (15, 18, 21):
            b(1, y, 9, 3, 1, 1, (240, 236, 220))             # huesos en la bandolera
    elif a == "ballesta":
        b(xr - 2, 12, 6, 6, 2, 8, WOOD); b(xr - 4, 13, 12, 10, 1, 1, (90, 90, 96)); b(xr, 12, 13, 2, 1, 2, BLADE)
    elif a == "hachas":
        for x in (xl, xr):
            b(x, 7, 8, 2, 12, 2, WOOD); b(x, 15, 10, 2, 5, 3, (190, 196, 210)); b(x, 15, 13, 2, 5, 1, BLADE_E)
    elif a == "lanza_escudo":
        b(xr, 2, 8, 2, 32, 2, WOOD); b(xr - 1, 34, 7, 4, 1, 4, GOLD); b(xr, 35, 8, 2, 5, 2, BLADE)
        b(xl - 2, 7, 3, 1, 14, 9, p["ropa"]); b(xl - 3, 10, 5, 1, 8, 5, p["ribete"]); b(xl - 4, 13, 7, 1, 2, 1, GOLD)
    elif a == "piolet":
        b(xr, 7, 8, 2, 16, 2, WOOD); b(xr, 22, 6, 2, 2, 7, (190, 196, 210)); b(xr, 21, 12, 2, 1, 1, BLADE_E)


# ----------------------------------------------------------------------------- render y hojas
DIRS = ["frente_izq", "frente_der", "espalda_der", "espalda_izq"]
CUADROS = [("quieto", 0), ("camina1", 1), ("camina2", -1)]


def rot(v, n):
    for _ in range(n):
        v = {(z, y, -x): c for (x, y, z), c in v.items()}
    return v


def main():
    previews = {}
    for lado, raza, p in RAZAS:
        nombre = f"{lado}_{raza}"
        carpeta = os.path.join(RAIZ, "arte", "personajes", nombre)
        os.makedirs(carpeta, exist_ok=True)
        cuadros = {}
        for di, d in enumerate(DIRS):
            for tag, paso in CUADROS:
                mm = vx.Model(); mm.v = rot(personaje(lado, p, paso).v, di)
                im = vx.render(mm, seed=3)
                cuadros[(d, tag)] = im
                im.save(os.path.join(carpeta, f"{nombre}_{d}_{tag}.png"))
        cw = max(i.width for i in cuadros.values()); ch = max(i.height for i in cuadros.values())
        hoja = Image.new("RGBA", (cw * 3, ch * 4), (0, 0, 0, 0))
        for di, d in enumerate(DIRS):
            for fi, (tag, _) in enumerate(CUADROS):
                im = cuadros[(d, tag)]
                hoja.paste(im, (fi * cw + (cw - im.width) // 2, di * ch + (ch - im.height)), im)
        hoja.save(os.path.join(carpeta, f"{nombre}_hoja_sprites.png"))
        previews[nombre] = cuadros[("frente_izq", "quieto")]
        print("ok", nombre, cw, ch)
    # hojas combinadas: 7 filas (razas) x 12 columnas (4 direcciones x 3 cuadros)
    for lado, salida in (("gato", "3_gatos_todas_las_razas.png"), ("perro", "4_perros_todas_las_razas.png")):
        lst = [f"{l}_{r}" for l, r, _ in RAZAS if l == lado]
        ims = [Image.open(os.path.join(RAIZ, "arte", "personajes", n, f"{n}_{d}_{t}.png")) for n in lst for d in DIRS for t, _ in CUADROS]
        pad = 4
        cw = max(i.width for i in ims) + pad * 2; ch = max(i.height for i in ims) + pad * 2
        hoja = Image.new("RGBA", (cw * 12, ch * 7), (0, 0, 0, 0))
        for k, im in enumerate(ims):
            r, c = divmod(k, 12)
            hoja.paste(im, (c * cw + (cw - im.width) // 2, r * ch + ch - pad - im.height), im)
        hoja.save(os.path.join(RAIZ, "arte", "hojas", salida))
        print(salida, hoja.size, cw, ch)
    # vista previa del elenco
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    nombres = [f"{l}_{r}" for l, r, _ in RAZAS]
    cw = max(previews[n].width for n in nombres) + 30; ch = max(previews[n].height for n in nombres) + 60
    lien = Image.new("RGBA", (cw * 7, ch * 2 + 20), (30, 36, 48, 255)); d = ImageDraw.Draw(lien)
    for k, n in enumerate(nombres):
        r, c = divmod(k, 7)
        im = previews[n]
        lien.alpha_composite(im, (c * cw + (cw - im.width) // 2, r * (ch + 20) + ch - im.height - 10))
        etiqueta = n.split("_", 1)[1].replace("_", " ").replace("gato ", "gato ").title()
        d.text((c * cw + cw // 2, r * (ch + 20) + 20), etiqueta, font=f, fill=(255, 214, 120) if r == 0 else (170, 210, 255), anchor="mm")
    lien.convert("RGB").save(os.path.join(RAIZ, "referencias", "razas_v2.png"))


if __name__ == "__main__":
    main()
