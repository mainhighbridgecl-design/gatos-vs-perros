"""Personajes estilo "guerrero" (v2): 14 razas, 4 direcciones x 3 cuadros.

Uso: python3 herramientas/personajes_v2.py   (usa herramientas/voxel_base.py)
Escribe arte/personajes/<lado>_<raza>/... (mismos nombres que antes) y
arte/hojas/3_gatos_todas_las_razas.png, 4_perros_todas_las_razas.png,
más referencias/razas_v2.png.
"""
import importlib.util, os, sys
from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location("vx", sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "voxel_base.py"))
vx = importlib.util.module_from_spec(spec); spec.loader.exec_module(vx)
vx.SS = 2; vx.S = 7 * vx.SS; vx.A = vx.S * 0.866; vx.B = vx.S * 0.5

PINK, BLACK, WHITE = (238, 146, 156), (22, 18, 22), (250, 250, 250)
GOLD = (236, 190, 72)
OJO_BRUJO = (110, 255, 140)       # verde que brilla (está en herramientas/equipo.py BRILLOS)
HUESO_B, HUESO_O = (238, 232, 212), (196, 188, 166)
MADERA_OSC = (66, 44, 52)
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
# equipo: armadura|tunica|ligera|gi ; arma: mandoble|baston|baculo|arco|dagas|punos|garrote|maza_escudo|totem|ballesta|hachas|lanza_escudo|piolet
# brujo: túnica morada y negra, capucha, ojos verdes que brillan (equipo.BRILLOS) y colgante de luna (colgante=True)
RAZAS = [
    ("gato", "maine_coon", dict(cola="esponjosa", cuerpo="rayas", pelo=(204, 120, 52), pelo2=(150, 78, 34), claro=(244, 222, 186), ojo=(255, 206, 60), patron="rayas", orejas="mechon",
                                equipo="armadura", ropa=(70, 76, 96), ribete=GOLD, capa=(178, 38, 46), arma="mandoble", melena=True)),
    ("gato", "esfinge", dict(antes=True, pelo=(226, 178, 166), pelo2=(198, 146, 140), claro=(240, 200, 190), ojo=(110, 210, 220), patron="liso", orejas="grandes",
                             equipo="tunica", ropa=(104, 58, 160), ribete=GOLD, capa=None, arma="baston", orbe=(255, 120, 40), capucha=False)),
    ("gato", "mau_egipcio", dict(cola="anillada", cuerpo="manchas", pelo=(200, 198, 186), pelo2=(84, 80, 76), claro=(232, 228, 214), ojo=(140, 210, 80), patron="manchas", orejas="normal",
                                 equipo="ligera", ropa=(70, 118, 62), ribete=(180, 150, 90), capa=(52, 92, 48), arma="arco")),
    ("gato", "angora", dict(cola="esponjosa", ojo2=(240, 180, 60), pelo=(246, 246, 240), pelo2=(222, 222, 216), claro=(255, 255, 252), ojo=(90, 160, 240), patron="liso", orejas="normal",
                            equipo="tunica", ropa=(240, 236, 224), ribete=GOLD, capa=(80, 130, 220), arma="baston", orbe=(255, 236, 120), melena=True)),
    ("gato", "gato_negro", dict(antes=True, pelo=(44, 40, 50), pelo2=(30, 28, 34), claro=(70, 64, 78), ojo=(250, 214, 60), patron="liso", orejas="normal",
                                equipo="ligera", ropa=(62, 54, 80), ribete=(150, 150, 170), capa=(170, 34, 44), arma="dagas", bufanda=(170, 34, 44))),
    ("gato", "siames", dict(antes=True, pelo=(238, 224, 198), pelo2=(92, 62, 48), claro=(246, 236, 216), ojo=(90, 150, 240), patron="puntos", orejas="grandes",
                            equipo="gi", ropa=(230, 132, 40), ribete=(110, 66, 36), capa=None, arma="punos")),
    ("gato", "gato_rubio", dict(cola="normal", cuerpo="rayas", pecho_blanco=True, pelo=(238, 176, 80), pelo2=(204, 130, 52), claro=(250, 226, 180), ojo=(130, 200, 90), patron="rayas", orejas="normal",
                                equipo="ligera", ropa=(62, 92, 150), ribete=(200, 200, 210), capa=None, arma="garrote", bufanda=(206, 50, 50))),
    ("perro", "mastin_tibetano", dict(cola="rizada", melena_grande=True, puntos_cejas=(186, 116, 56), pelo=(62, 42, 34), pelo2=(186, 116, 56), claro=(196, 130, 70), ojo=(200, 140, 60), patron="mascara", orejas="chicas",
                                      equipo="armadura", ropa=(110, 116, 128), ribete=(200, 160, 80), capa=(120, 40, 40), arma="maza_escudo", melena=True, ancho=2)),
    ("perro", "golden_retriever", dict(cola="plumosa", flecos=True, pelo=(222, 168, 88), pelo2=(196, 140, 66), claro=(240, 206, 148), ojo=(120, 80, 40), patron="liso", orejas="caidas",
                                       equipo="tunica", ropa=(92, 128, 70), ribete=(170, 120, 70), capa=None, arma="totem", orbe=(120, 240, 140))),
    ("perro", "labrador", dict(cola="nutria", pelo=(122, 76, 46), pelo2=(98, 60, 36), claro=(150, 100, 64), ojo=OJO_BRUJO, patron="liso", orejas="caidas",
                               equipo="tunica", ropa=(78, 40, 112), ribete=(30, 24, 38), capa=(26, 22, 34), arma="baculo", capucha=True,
                               colgante=True, paleta_equipo="brujo")),
    ("perro", "beagle", dict(antes=True, pelo=(178, 104, 50), pelo2=(44, 36, 34), claro=(248, 244, 236), ojo=(120, 70, 36), patron="tricolor", orejas="largas",
                             equipo="ligera", ropa=(74, 110, 60), ribete=(170, 130, 80), capa=(60, 90, 48), arma="ballesta")),
    ("perro", "rottweiler", dict(cola="corta", puntos_cejas=(168, 96, 44), pelo=(36, 32, 34), pelo2=(168, 96, 44), claro=(168, 96, 44), ojo=(150, 90, 40), patron="mascara", orejas="chicas",
                                 equipo="armadura", ropa=(120, 36, 36), ribete=(60, 56, 60), capa=None, arma="hachas", ancho=1, pinchos=True)),
    ("perro", "pastor_aleman", dict(cola="plumosa", hocico_oscuro=True, pelo=(188, 128, 66), pelo2=(46, 38, 34), claro=(214, 166, 104), ojo=(140, 90, 40), patron="silla", orejas="erguidas",
                                    equipo="armadura", ropa=(70, 100, 160), ribete=(220, 220, 230), capa=(44, 66, 120), arma="lanza_escudo")),
    ("perro", "husky_siberiano", dict(antes=True, pelo=(122, 128, 140), pelo2=(70, 74, 84), claro=(244, 246, 250), ojo=(110, 190, 250), patron="mascara", orejas="erguidas",
                                      equipo="ligera", ropa=(130, 86, 54), ribete=(244, 246, 250), capa=None, arma="piolet", mochila=True)),
]


# ----------------------------------------------------------------------------- cuerpo
def personaje(lado, p, paso=0, con_arma=True, desnudo=False):
    """paso: 0 quieto, +1 / -1 cuadros de caminata (pierna izq. adelante / atrás),
    "ataque1" / "ataque2": preparación y golpe del ataque básico (POSES_ATAQUE).
    con_arma=False: sin el arma (el equipo la pone aparte, herramientas/equipo.py).
    desnudo=True: el animal tal cual, sin ropa ni arma (así parte el jugador; el equipo se pone encima)."""
    if desnudo:
        con_arma = False
    ataque = paso if isinstance(paso, str) else None
    if ataque and ataque.startswith("zarpazo"):
        # zarpazo (sin arma): garras afuera y la pata rasguña de arriba abajo; con dos armas, una mano y luego la otra
        doble = p["arma"] in DOS_MANOS
        cuadro = "ataque1" if ataque == "zarpazo1" else "ataque2"
        m = _personaje(lado, p, 1 if cuadro == "ataque2" else 0, False, brazos=0, desnudo=desnudo)
        W = 15 + p.get("ancho", 0)
        _garras(m, W, ("d", "i") if doble else ("d",))
        _pose_ataque(m, p, cuadro, W, POSES_ZARPAZO["doble" if doble else "simple"][cuadro])
        return m
    if ataque:
        # golpe: la pierna izquierda da un paso adelante; los brazos los mueve _pose_ataque
        m = _personaje(lado, p, 1 if ataque == "ataque2" else 0, con_arma, brazos=0, desnudo=desnudo)
        _pose_ataque(m, p, ataque, 15 + p.get("ancho", 0))
        return m
    return _personaje(lado, p, paso, con_arma, brazos=paso, desnudo=desnudo)


def _desnudo(m, lado, p, paso, brazos, W):
    """Cuerpo del animal sin ropa: mismas medidas que el vestido (así calzan las poses y el equipo)."""
    b = m.box
    PEL, PEL2, CLA = p["pelo"], p["pelo2"], p["claro"]
    pata = PEL2 if p["patron"] in ("puntos",) else (CLA if lado == "gato" else PEL)
    panza = (250, 248, 240) if (p.get("pecho_blanco") or p["patron"] == "tricolor") else CLA
    # ---- piernas
    for i, lx in enumerate((1, W - 6)):
        dz = paso if i == 0 else -paso
        dy = 1 if dz > 0 else 0
        b(lx, dy, 3 + dz, 5, 2, 6, pata); b(lx, 2 + dy, 3 + dz, 5, 10, 5, PEL)
    # ---- cadera y torso, con la panza clara
    b(0, 11, 2, W, 3, 7, PEL)
    b(0, 14, 2, W, 9, 7, PEL)
    b(W // 2 - 3, 12, 9, 7, 10, 1, panza)
    # ---- melena / cuello
    if p.get("melena"):
        b(-1, 22, 1, W + 2, 3, 10, CLA)
        for x in range(-1, W + 1, 2): m.put(x, 21, 10, osc(CLA, 0.88)); m.put(x, 21, 2, osc(CLA, 0.88))
    else:
        b(1, 22, 2, W - 2, 2, 8, PEL)
    # ---- hombros y brazos
    for i, ax in enumerate((-5, W)):
        dz = -brazos if i == 0 else brazos
        b(ax, 19, 3, 5, 4, 5, PEL)
        b(ax, 10, 3 + dz, 5, 9, 5, PEL)
        b(ax, 8, 3 + dz, 5, 2, 5, pata)
    cabeza(m, lado, dict(p, capucha=False), W)
    cola(m, lado, p, W)
    m.arma_k = set()
    pelaje_cuerpo(m, p)
    return m


def _personaje(lado, p, paso, con_arma, brazos, desnudo=False):
    m = vx.Model(); b = m.box; put = m.put
    PEL, PEL2, CLA = p["pelo"], p["pelo2"], p["claro"]
    ROPA, RIB = p["ropa"], p["ribete"]
    W = 15 + p.get("ancho", 0)
    if desnudo:
        return _desnudo(m, lado, p, paso, brazos, W)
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
        if p.get("pecho_blanco") or (p["patron"] == "tricolor" and not p.get("antes")):
            b(W // 2 - 2, 15, 10, 5, 7, 1, (250, 248, 240))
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
    if p.get("colgante"):                                  # brujo: collar plateado con colgante de luna
        b(1, 22, 10, W - 2, 1, 1, (150, 150, 165))
        cx = W // 2
        for (x, y) in [(cx, 21), (cx - 1, 20), (cx - 1, 19), (cx - 1, 18), (cx, 17), (cx + 1, 21), (cx + 1, 17)]:
            put(x, y, 11, (246, 238, 170))
        put(cx, 21, 10, (150, 150, 165))
    # ---- hombros y brazos (se balancean al caminar)
    for i, ax in enumerate((-5, W)):
        dz = -brazos if i == 0 else brazos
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
    # ---- arma (la mano que la empuña se adelanta para tomarla sin cruzar brazo ni hombro)
    antes = dict(m.v)
    if con_arma:
        arma(m, p, W, brazos, pata)
    # lo que puso el arma (para moverlo aparte en el ataque)
    m.arma_k = {k for k, c in m.v.items() if antes.get(k) != c}
    pelaje_cuerpo(m, p)
    return m


# ----------------------------------------------------------------------------- ataque básico
# Por arma: {lado: (giro del brazo, giro del arma)} en grados, para "ataque1" (preparación) y "ataque2" (golpe).
# Giro del brazo: 0 colgando, +90 estirado al frente, -90 atrás, -150 arriba por sobre la cabeza.
# Giro del arma: hacia dónde apunta lo que en reposo apunta hacia arriba: 0 arriba, -90 al frente,
# +90 atrás. Si es igual al del brazo, el arma va fija en la mano. "d" = mano derecha, "i" = izquierda.
POSES_ATAQUE = {
    "mandoble":     {"ataque1": {"d": (-150, 45)}, "ataque2": {"d": (65, -115)}},           # tajo de arriba abajo
    "garrote":      {"ataque1": {"d": (-145, 40)}, "ataque2": {"d": (60, -110)}},           # garrotazo
    "piolet":       {"ataque1": {"d": (-150, 40)}, "ataque2": {"d": (55, -125)}},           # piolet clavado
    "maza_escudo":  {"ataque1": {"d": (-140, 40), "i": (35, 35)}, "ataque2": {"d": (55, -105), "i": (25, 25)}},
    # dos armas: ataque1 = golpe derecho (la izquierda se prepara), ataque2 = golpe izquierdo (la derecha vuelve)
    "hachas":       {"ataque1": {"d": (60, -110), "i": (-150, 45)}, "ataque2": {"d": (-150, 45), "i": (60, -110)}},
    "baston":       {"ataque1": {"d": (-120, 20)}, "ataque2": {"d": (75, -95)}},             # golpe de bastón
    "totem":        {"ataque1": {"d": (-120, 20)}, "ataque2": {"d": (75, -95)}},
    "baculo":       {"ataque1": {"d": (-120, 20)}, "ataque2": {"d": (75, -95)}},             # golpe de báculo (brujo)
    "dagas":        {"ataque1": {"d": (90, -90), "i": (-35, -35)}, "ataque2": {"d": (-35, -35), "i": (90, -90)}},   # estocada derecha, izquierda
    "punos":        {"ataque1": {"d": (92, 92), "i": (-25, -25)}, "ataque2": {"d": (-25, -25), "i": (92, 92)}},   # puñetazo derecho, izquierdo
    "lanza_escudo": {"ataque1": {"d": (5, -90), "i": (40, 40)}, "ataque2": {"d": (85, -90), "i": (25, 25)}},       # estocada
    "arco":         {"ataque1": {"i": (80, 0), "d": (60, 60)}, "ataque2": {"i": (80, 0), "d": (-45, -45)}},       # tensar y soltar
    "ballesta":     {"ataque1": {"d": (80, 0)}, "ataque2": {"d": (72, 14)}},                 # apuntar y disparar
}
HOMBRO = (21.5, 5.5)       # (y, z) del eje del hombro
MANO = (9.0, 11.0)         # (y, z) donde se toma el arma


def _rot(y, z, g):
    """Gira (y, z) g grados: con g = 90, lo que apunta abajo pasa a apuntar al frente (+z)."""
    import math
    r = math.radians(g); c, s_ = math.cos(r), math.sin(r)
    return y * c + z * s_, -y * s_ + z * c


# Zarpazo (ataque sin arma). Simple: la derecha sube atrás y baja rasguñando al frente.
# Doble (los de dos armas: Gato negro, Siamés, Rottweiler): rasguña la derecha y luego la izquierda.
DOS_MANOS = ("dagas", "punos", "hachas")
POSES_ZARPAZO = {
    "simple": {"ataque1": {"d": (-150, -150), "i": (20, 20)}, "ataque2": {"d": (75, 75), "i": (-20, -20)}},
    "doble": {"ataque1": {"d": (75, 75), "i": (-150, -150)}, "ataque2": {"d": (-150, -150), "i": (75, 75)}},
}
GARRA = (246, 244, 236)


def _garras(m, W, manos):
    """Tres garras blancas que salen de la punta de la pata (antes de girar el brazo, así giran con él)."""
    for mano in manos:
        ax = W if mano == "d" else -5
        for dx in (0, 2, 4):
            m.put(ax + dx, 7, 7, GARRA); m.put(ax + dx, 6, 7, GARRA); m.put(ax + dx, 6, 8, GARRA)


def _pose_ataque(m, p, cuadro, W, pose=None):
    if pose is None:
        pose = POSES_ATAQUE.get(p["arma"], {}).get(cuadro, {})
    for lado_mano, (g_brazo, g_arma) in pose.items():
        derecha = lado_mano == "d"
        en_lado = (lambda x: x >= W) if derecha else (lambda x: x < 0)
        mitad = (lambda x: x >= W / 2) if derecha else (lambda x: x < W / 2)
        # brazo: bajo la hombrera, del lado de afuera, sin la capa / carcaj de la espalda
        brazo = {k: c for k, c in m.v.items() if k not in m.arma_k and en_lado(k[0]) and k[1] <= 19 and k[2] >= 2}
        arma_v = {k: c for k, c in m.v.items() if k in m.arma_k and mitad(k[0])}
        for k in list(brazo) + list(arma_v):
            del m.v[k]
        g_rel = g_arma - g_brazo
        hy, hz = HOMBRO; my, mz = MANO

        def ida_brazo(y, z):
            ry, rz = _rot(y - hy, z - hz, g_brazo)
            return ry + hy, rz + hz

        def vuelta_brazo(y, z):
            ry, rz = _rot(y - hy, z - hz, -g_brazo)
            return ry + hy, rz + hz

        def ida_arma(y, z):
            ry, rz = _rot(y - my, z - mz, g_rel)
            return ida_brazo(ry + my, rz + mz)

        def vuelta_arma(y, z):
            y, z = vuelta_brazo(y, z)
            ry, rz = _rot(y - my, z - mz, -g_rel)
            return ry + my, rz + mz

        for fuente, ida, vuelta in ((brazo, ida_brazo, vuelta_brazo), (arma_v, ida_arma, vuelta_arma)):
            _girar(m, fuente, ida, vuelta)


def _girar(m, fuente, ida, vuelta):
    """Pone `fuente` girada (en el plano y-z) sin huecos: recorre las celdas de destino y busca su origen."""
    if not fuente:
        return
    pts = [ida(y + 0.5, z + 0.5) for (_x, y, z) in fuente]
    y0 = int(min(q[0] for q in pts)) - 2; y1 = int(max(q[0] for q in pts)) + 2
    z0 = int(min(q[1] for q in pts)) - 2; z1 = int(max(q[1] for q in pts)) + 2
    xs = {k[0] for k in fuente}
    for y in range(y0, y1 + 1):
        for z in range(z0, z1 + 1):
            oy, oz = vuelta(y + 0.5, z + 0.5)
            oy, oz = int(oy // 1), int(oz // 1)
            for x in xs:
                c = fuente.get((x, oy, oz))
                if c is not None and y >= 0:
                    m.v[(x, y, z)] = c


def pelaje_cuerpo(m, p):
    """Rayas o manchas en el pelo visible del cuerpo (brazos, muslos, cola)."""
    PEL, PEL2 = p["pelo"], p["pelo2"]
    tipo = p.get("cuerpo")
    if not tipo:
        return
    for k, c in list(m.v.items()):
        x, y, z = k
        if c != PEL or y >= 25:
            continue
        if tipo == "rayas" and y % 3 == 0:
            m.v[k] = PEL2
        elif tipo == "manchas" and (x * 7 + y * 13 + z * 5) % 9 == 0:
            m.v[k] = PEL2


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
    if p.get("ojo2"):                                      # heterocromía: ojo derecho de otro color
        if lado == "gato":
            b(x0 + 10, 30, 11, 3, 2, 1, p["ojo2"]); b(x0 + 11, 30, 11, 1, 2, 1, BLACK)
        else:
            b(x0 + 11, 31, 11, 2, 2, 1, p["ojo2"]); put(x0 + 11, 31, 11, BLACK)
    if p.get("arrugas"):                                   # esfinge: arrugas en la frente y mejillas
        for y in (33, 34):
            m.paint(x0 + 3, y, 10, 9, 1, 1, osc(PEL, 0.8))
        m.paint(x0 + 5, 35, 10, 5, 1, 1, osc(PEL, 0.8))
        b(x0 + 2, 27, 11, 1, 2, 1, osc(PEL, 0.85)); b(x0 + 12, 27, 11, 1, 2, 1, osc(PEL, 0.85))
    if p.get("puntos_cejas"):                              # rottweiler / mastín: puntos fuego sobre los ojos
        b(x0 + 2, 33, 11, 2, 1, 1, p["puntos_cejas"]); b(x0 + 11, 33, 11, 2, 1, 1, p["puntos_cejas"])
        b(x0 + 3, 25, 11, 1, 3, 3, p["puntos_cejas"]); b(x0 + 11, 25, 11, 1, 3, 3, p["puntos_cejas"])
    if p.get("mascara_husky"):                             # cara blanca, gorro oscuro y raya central
        m.paint(x0, 25, 10, 15, 8, 1, CLA)
        m.paint(x0, 33, 1, 15, 3, 10, PEL2)
        b(x0 + 7, 32, 11, 1, 4, 1, PEL2)
        b(x0 + 1, 32, 11, 4, 1, 1, CLA); b(x0 + 10, 32, 11, 4, 1, 1, CLA)
    if p.get("hocico_oscuro"):                             # pastor alemán: hocico y máscara negra
        m.paint(x0 + 4, 25, 11, 7, 5, 3, PEL2)
        b(x0 + 6, 29, 13, 3, 2, 1, BLACK)
    if p.get("melena_grande"):                             # mastín: melena de león que enmarca la cara
        MN = cla(PEL, 1.45)
        b(x0 - 2, 23, 2, 2, 12, 8, MN); b(x0 + 15, 23, 2, 2, 12, 8, MN)
        b(x0 - 1, 35, 2, 17, 2, 8, MN)
        b(x0 - 1, 22, 2, 17, 2, 9, MN)
        for i, y in enumerate(range(23, 36, 2)):
            put(x0 - 3, y, 5 + i % 3, MN); put(x0 + 17, y, 5 + i % 3, MN)
        for x in range(x0, x0 + 15, 2):
            put(x, 37, 4 + (x % 3), MN)
    if p.get("flecos"):                                    # golden: flecos de pelo en orejas
        for ex in (-3, 17):
            b(x0 + ex, 24, 4, 1, 3, 4, p["claro"])
    o = p["orejas"]
    OI = PINK if lado == "gato" else osc(PEL, 0.8)
    EP = PEL2 if p["patron"] in ("puntos", "silla") else PEL
    if o == "grandes" and not p.get("antes"):
        for ex in (-1, 9):
            b(x0 + ex, 36, 2, 7, 2, 5, EP); b(x0 + ex + 1, 38, 3, 5, 3, 4, EP); b(x0 + ex + 2, 41, 3, 3, 2, 3, EP); b(x0 + ex + 3, 43, 4, 1, 2, 1, EP)
            b(x0 + ex + 2, 36, 7, 3, 5, 1, OI)
    elif o in ("mechon", "normal", "grandes"):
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
            b(x0 + ex, 35 - largo, 3, 2, largo, 6, osc(PEL2 if (p.get("antes") and p["patron"] == "tricolor") else PEL, 0.85))
    # capucha opcional (el brujo: con borde negro adelante y caída por la nuca; las orejas asoman a los lados)
    if p.get("capucha"):
        b(x0 - 1, 33, 0, 17, 4, 11, p["ropa"])
        if p.get("colgante"):
            b(x0 - 1, 33, 10, 17, 1, 1, p["ribete"])
            b(x0 + 1, 37, 2, 13, 1, 7, osc(p["ropa"], 0.85))
            b(x0, 24, 0, 15, 9, 1, osc(p["ropa"], 0.8))


def cola(m, lado, p, W):
    PEL, PEL2, CLA = p["pelo"], p["pelo2"], p["claro"]
    cx = W // 2 - 1
    t = p.get("cola", "normal")
    if lado == "perro" and t == "normal":                  # cola de perro original
        for i, (ty, tz) in enumerate([(12, -1), (13, -2), (15, -3), (17, -3), (19, -2)]):
            m.box(cx, ty, tz, 3, 2, 3, PEL if i < 4 else CLA)
        return
    raya = p["patron"] in ("rayas",) or p.get("cuerpo") == "rayas"
    if t in ("normal", "esponjosa", "fina", "fina_larga", "anillada"):
        seg = [(9, -1), (10, -2), (11, -3), (12, -4), (13, -5), (15, -6), (17, -6), (19, -6), (21, -5)]
        if t == "fina_larga":
            seg += [(23, -4), (24, -3)]
        ancho = {"esponjosa": 5, "fina": 1, "fina_larga": 2}.get(t, 3)
        for i, (ty, tz) in enumerate(seg):
            col = PEL
            if p["patron"] == "puntos":
                col = PEL2
            elif raya and i % 2 == 0:
                col = PEL2
            elif t == "anillada":
                col = PEL2 if i % 2 == 0 or i == len(seg) - 1 else PEL
            if t == "esponjosa" and p["patron"] == "liso" and i == len(seg) - 1:
                col = CLA
            g = ancho if t != "esponjosa" else (3 if i < 2 else 5)
            m.box(cx + 1 - g // 2, ty, tz - (1 if g >= 5 else 0), g, 2, 2 + (1 if g >= 5 else 0), col)
    elif t == "rizada":                                    # husky / mastín: cola enrollada sobre la espalda
        for (ty, tz) in [(12, -1), (13, -2), (15, -3), (17, -3), (19, -2), (20, 0), (20, 2), (19, 3)]:
            m.box(cx, ty, tz, 4, 2, 2, PEL)
        m.box(cx, 18, 3, 4, 2, 2, CLA)
    elif t == "plumosa":                                   # golden / pastor: cola tupida colgando
        for i, (ty, tz) in enumerate([(13, -1), (12, -2), (11, -3), (9, -4), (7, -4)]):
            m.box(cx - 1, ty, tz, 5, 2, 2, PEL if i < 2 else (CLA if p.get("flecos") else PEL2))
    elif t == "nutria":                                    # labrador: cola gruesa que se afina
        for i, (ty, tz, g) in enumerate([(12, -1, 4), (12, -2, 4), (13, -3, 3), (14, -4, 3), (15, -5, 2), (16, -6, 1)]):
            m.box(cx + 2 - (g + 1) // 2, ty, tz, g, 2, 2, PEL)
    elif t == "bandera":                                   # beagle: cola en alto con punta blanca
        for i, (ty, tz) in enumerate([(12, -1), (13, -2), (15, -2), (17, -2), (19, -2), (21, -2)]):
            m.box(cx, ty, tz, 3, 2, 2, CLA if i >= 4 else PEL)
    elif t == "corta":                                     # rottweiler: cola corta
        m.box(cx, 12, -1, 3, 2, 2, PEL)


def arma(m, p, W, paso, pata):
    """El arma va en el puño y se balancea con él (brazo der. dz=+paso, izq. dz=-paso).
    Las armas largas se toman por delante del brazo: el mango queda en z 11-12 (+dz), delante de
    hombreras y mangas (z <= 9 aun con el brazo atrás), y el puño se adelanta (z 8-13) para envolverlo."""
    a = p["arma"]
    xr = W + 2              # mano derecha
    xl = -4                 # mano izquierda
    dr, dl = paso, -paso    # balanceo de cada brazo

    def br(x, y, z, *r):    # caja en la mano derecha: z del mango original 8 -> 11 (+ balanceo)
        m.box(x, y, z + 3 + dr, *r)

    def bl(x, y, z, *r):
        m.box(x, y, z + 3 + dl, *r)

    def puno(x, d):         # puño adelantado que envuelve el mango
        m.box(x, 7, 8 + d, 5, 3, 6, pata)

    b = m.box
    if a == "mandoble":
        br(xr, 5, 8, 2, 2, 2, GOLD); br(xr, 7, 8, 2, 4, 2, LEATHER); br(xr - 1, 11, 7, 4, 1, 4, GOLD)
        br(xr, 12, 8, 2, 24, 1, BLADE); br(xr, 12, 9, 2, 24, 1, BLADE_E)
        puno(W, dr)
    elif a == "baston":
        br(xr, 2, 8, 2, 30, 2, WOOD); br(xr - 1, 31, 7, 4, 1, 4, GOLD); br(xr - 1, 32, 7, 4, 4, 4, p.get("orbe", (255, 200, 80)))
        puno(W, dr)
    elif a == "baculo":                                    # brujo: báculo oscuro con calavera de hueso
        br(xr, 2, 8, 2, 28, 2, MADERA_OSC); br(xr - 1, 28, 7, 4, 1, 4, (112, 58, 160))
        br(xr - 1, 29, 7, 4, 4, 4, HUESO_B); br(xr, 28, 8, 2, 1, 2, HUESO_O)           # cráneo y mandíbula
        br(xr - 1, 31, 10, 1, 1, 1, OJO_BRUJO); br(xr + 2, 31, 10, 1, 1, 1, OJO_BRUJO)  # cuencas que brillan
        br(xr, 30, 10, 2, 1, 1, HUESO_O); br(xr - 1, 33, 8, 4, 1, 2, HUESO_O)
        puno(W, dr)
    elif a == "totem":
        br(xr, 2, 8, 2, 28, 2, WOOD); br(xr - 1, 28, 7, 4, 5, 4, (150, 100, 60)); br(xr, 33, 8, 2, 2, 2, p.get("orbe", (120, 240, 140)))
        for (dx, dy) in [(-2, 30), (4, 31)]:
            br(xr + dx, dy, 8, 1, 3, 1, (220, 70, 60))      # plumas
        puno(W, dr)
    elif a == "arco":
        for i in range(-10, 11):
            dz = 3 - abs(i) // 3
            m.put(xl, 14 + i, 10 + dz, WOOD)
        b(xl, 4, 10, 1, 21, 1, (240, 240, 230))              # cuerda
        b(W - 1, 14, -1, 3, 10, 3, LEATHER); b(W - 1, 24, 0, 3, 2, 1, (220, 80, 60))   # carcaj
    elif a == "dagas":
        for x in (xl, xr):                                  # sin cambios: no cruzaban el cuerpo
            b(x, 9, 8, 2, 1, 2, GOLD); b(x, 6, 9, 2, 3, 1, LEATHER); b(x, 10, 9, 2, 6, 1, BLADE)
    elif a == "punos":
        for x in (xl - 1, xr - 1):
            b(x, 7, 2, 6, 4, 7, (236, 230, 214))         # puños vendados grandes
    elif a == "garrote":
        br(xr, 7, 8, 2, 6, 2, WOOD); br(xr - 1, 13, 7, 4, 10, 4, (150, 100, 56)); br(xr - 1, 20, 7, 4, 1, 4, (200, 200, 210))
        puno(W, dr)
    elif a == "maza_escudo":
        br(xr, 7, 8, 2, 10, 2, WOOD); br(xr - 1, 16, 7, 4, 4, 4, (170, 176, 190))
        puno(W, dr)
        # escudo en el brazo izquierdo, por fuera de la hombrera (x -6)
        b(xl - 3, 3, 2 + dl, 1, 22, 10, p["ropa"]); b(xl - 4, 8, 5 + dl, 1, 10, 4, p["ribete"]); b(xl - 5, 12, 6 + dl, 1, 2, 2, GOLD)
    elif a == "ballesta":
        b(xr - 2, 12, 6, 6, 2, 8, WOOD); b(xr - 4, 13, 12, 10, 1, 1, (90, 90, 96)); b(xr, 12, 13, 2, 1, 2, BLADE)
    elif a == "hachas":
        br(xr, 7, 8, 2, 12, 2, WOOD); br(xr, 15, 10, 2, 5, 3, (190, 196, 210)); br(xr, 15, 13, 2, 5, 1, BLADE_E)
        bl(xl, 7, 8, 2, 12, 2, WOOD); bl(xl, 15, 10, 2, 5, 3, (190, 196, 210)); bl(xl, 15, 13, 2, 5, 1, BLADE_E)
        puno(W, dr); puno(-5, dl)
    elif a == "lanza_escudo":
        br(xr, 2, 8, 2, 32, 2, WOOD); br(xr - 1, 34, 7, 4, 1, 4, GOLD); br(xr, 35, 8, 2, 5, 2, BLADE)
        puno(W, dr)
        b(xl - 3, 7, 3 + dl, 1, 14, 9, p["ropa"]); b(xl - 4, 10, 5 + dl, 1, 8, 5, p["ribete"]); b(xl - 5, 13, 7 + dl, 1, 2, 1, GOLD)
    elif a == "piolet":
        br(xr, 7, 8, 2, 16, 2, WOOD); br(xr, 22, 7, 2, 2, 6, (190, 196, 210)); br(xr, 21, 12, 2, 1, 1, BLADE_E)
        puno(W, dr)


# ----------------------------------------------------------------------------- render y hojas
DIRS = ["frente_izq", "frente_der", "espalda_der", "espalda_izq"]
# Razas aprobadas por el dueño en su versión anterior (commit bff6c82): no se vuelven a generar.
CONGELADAS = {"gato_esfinge", "gato_gato_negro", "gato_siames", "perro_beagle", "perro_husky_siberiano"}
CUADROS = [("quieto", 0), ("camina1", 1), ("camina2", -1)]
# Solo en 3D (exportar_3d.py, exportar_equipo.py): preparación y golpe del ataque básico.
CUADROS_ATAQUE = [("ataque1", "ataque1"), ("ataque2", "ataque2")]
CUADROS_ZARPAZO = [("zarpazo1", "zarpazo1"), ("zarpazo2", "zarpazo2")]   # ataque sin arma (exportar_equipo.py)
CUADROS_3D = CUADROS + CUADROS_ATAQUE


def rot(v, n):
    for _ in range(n):
        v = {(z, y, -x): c for (x, y, z), c in v.items()}
    return v


def main():
    previews = {}
    for lado, raza, p in RAZAS:
        nombre = f"{lado}_{raza}"
        carpeta = os.path.join(RAIZ, "arte", "personajes", nombre)
        if nombre in CONGELADAS and os.environ.get("USAR_CONGELADAS"):
            previews[nombre] = Image.open(os.path.join(carpeta, f"{nombre}_frente_izq_quieto.png")).convert("RGBA")
            print("congelada", nombre)
            continue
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
