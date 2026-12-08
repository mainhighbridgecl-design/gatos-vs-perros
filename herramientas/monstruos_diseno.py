"""Monstruos para farmear: SOLO DISEÑO para aprobar (todavía no hay modelos 3D).

Uso: python3 herramientas/monstruos_diseno.py
Escribe referencias/monstruos/<n>_<zona>.png: una lámina por zona, con los monstruos en el mismo estilo
vóxel de los personajes (herramientas/voxel_base.py, misma escala que herramientas/personajes_v2.py) y al
lado el Maine Coon como referencia de tamaño. Todos animales, tierno-amenazantes, aptos para todo público;
más chicos que los personajes salvo los jefes. El frente mira a +Z (igual que los personajes).
"""
import importlib.util, os, sys
from PIL import Image, ImageDraw, ImageFont

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
sys.argv = sys.argv[:1]
spec = importlib.util.spec_from_file_location("pv2", os.path.join(AQUI, "personajes_v2.py"))
pv2 = importlib.util.module_from_spec(spec); spec.loader.exec_module(pv2)
vx = pv2.vx

BLACK, WHITE, PINK = (22, 18, 22), (250, 250, 250), (238, 146, 156)
GOLD, LEATHER, WOOD = pv2.GOLD, pv2.LEATHER, pv2.WOOD
osc, cla = pv2.osc, pv2.cla
BURLAP, ROPE = (178, 140, 92), (150, 112, 70)
RED = (206, 58, 52)


# ----------------------------------------------------------------------------- piezas comunes
def ojos(m, x1, x2, y, z, ceja, iris=BLACK, ancho=2):
    """Dos ojos en la cara (z = frente) con brillo y ceja enojada inclinada hacia adentro."""
    for x, lado in ((x1, 1), (x2, -1)):
        m.box(x, y, z, ancho, 2, 1, iris)
        m.put(x if lado == 1 else x + ancho - 1, y + 1, z, WHITE)
        if ceja is not None:
            # ceja: alta por fuera y baja hacia el centro (cara de pocos amigos, pero tierna)
            xo, xi = (x, x + ancho - 1) if lado == 1 else (x + ancho - 1, x)
            m.put(xo, y + 3, z, ceja); m.put(xi, y + 2, z, ceja)


def colmillos(m, x, y, z, sep=2):
    m.put(x, y, z, WHITE); m.put(x + sep, y, z, WHITE)


# ----------------------------------------------------------------------------- Bosque de los Bigotes
def raton_ladron():
    G, GL = (150, 150, 160), (196, 196, 204)
    m = vx.Model(); b = m.box
    b(3, 0, 5, 2, 1, 3, PINK); b(9, 0, 5, 2, 1, 3, PINK)            # patas
    b(2, 1, 2, 10, 7, 8, G); b(4, 2, 10, 6, 5, 1, GL)               # cuerpo y panza
    b(3, 8, 3, 8, 6, 8, G)                                          # cabeza
    b(5, 8, 11, 4, 3, 2, GL); b(6, 10, 12, 2, 1, 1, PINK)          # hocico y nariz
    b(3, 11, 11, 8, 2, 1, BLACK)                                    # antifaz de ladrón
    m.put(4, 12, 11, WHITE); m.put(9, 12, 11, WHITE)
    colmillos(m, 6, 8, 12, 1)
    for x in (1, 9):                                                # orejas redondas
        b(x, 13, 6, 4, 4, 2, G); b(x + 1, 14, 7, 2, 2, 1, PINK)
    b(3, 3, -1, 8, 7, 3, BURLAP); b(6, 10, 0, 2, 1, 1, ROPE)        # saco del botín
    m.put(5, 6, -2, GOLD); m.put(8, 5, -2, GOLD)                    # monedas que asoman
    b(7, 2, -6, 1, 1, 5, PINK); b(7, 3, -7, 1, 2, 1, PINK)          # cola
    return m


def ardilla_bellotera():
    R, RL, RD = (196, 110, 52), (240, 206, 160), (150, 78, 36)
    m = vx.Model(); b = m.box
    b(3, 0, 4, 3, 2, 4, RD); b(8, 0, 4, 3, 2, 4, RD)
    b(2, 2, 2, 10, 8, 7, R); b(4, 3, 9, 6, 6, 1, RL)
    b(2, 10, 3, 10, 7, 7, R); b(4, 10, 10, 6, 3, 1, RL)             # cabeza, mejillas
    ojos(m, 3, 9, 13, 10, RD)
    b(6, 12, 10, 2, 1, 1, BLACK)                                    # nariz
    colmillos(m, 6, 10, 10, 1)
    for x in (2, 10):
        b(x, 17, 6, 2, 3, 2, R); m.put(x, 20, 6, RD)                 # orejas con penacho
    # cola enorme y esponjosa detrás
    b(3, 3, -4, 8, 6, 5, R); b(3, 9, -5, 8, 8, 5, R); b(3, 17, -3, 8, 4, 5, R); b(4, 20, -1, 6, 2, 3, RL)
    b(4, 10, -6, 6, 6, 1, RL)
    # bellota que sostiene como proyectil
    b(5, 6, 10, 4, 3, 3, (150, 96, 46)); b(5, 9, 10, 4, 1, 3, (110, 72, 40)); m.put(6, 10, 11, (110, 72, 40))
    return m


def erizo():
    S, F, FL = (96, 72, 54), (210, 170, 130), (236, 210, 176)
    m = vx.Model(); b = m.box
    b(3, 0, 5, 2, 1, 2, BLACK); b(9, 0, 5, 2, 1, 2, BLACK)
    b(1, 1, 0, 12, 7, 9, S)                                         # lomo de púas
    for x in range(1, 13, 2):                                       # púas que sobresalen
        for z in range(0, 9, 3):
            m.put(x, 8, z, cla(S, 1.35)); m.put(x, 9, z + 1, S)
        m.put(x, 5, -1, cla(S, 1.35))
    b(3, 1, 8, 8, 6, 3, F); b(4, 2, 11, 6, 3, 2, FL)                 # cara
    b(6, 3, 13, 2, 2, 1, BLACK)                                     # nariz de botón
    ojos(m, 3, 9, 5, 11, osc(S, 0.7), ancho=2)
    return m


def buho():
    """Mini-jefe del bosque: búho grande con cejas de plumas y túnica de hojas."""
    P, PL, PD = (122, 92, 64), (226, 204, 160), (86, 62, 42)
    HOJ = (70, 120, 56)
    m = vx.Model(); b = m.box
    for x in (5, 13):                                               # garras sobre una rama
        b(x, 3, 8, 4, 2, 4, (236, 190, 72)); m.put(x, 3, 12, BLACK); m.put(x + 3, 3, 12, BLACK)
    b(0, 0, 6, 24, 3, 4, WOOD)                                       # rama
    b(2, 5, 2, 20, 18, 14, P)                                        # cuerpo
    b(6, 6, 16, 12, 14, 1, PL)                                       # pecho
    for y in range(8, 20, 3):
        for x in range(7, 17, 3):
            m.put(x, y, 16, osc(PL, 0.85))                           # plumitas en V
    for x in (0, 22):                                               # alas plegadas
        b(x, 7, 4, 2, 14, 10, PD)
    b(3, 23, 3, 18, 13, 13, P)                                       # cabeza
    for x in (4, 13):                                               # discos faciales
        b(x, 25, 16, 7, 8, 1, PL)
    b(6, 27, 17, 3, 3, 1, (236, 170, 40)); b(15, 27, 17, 3, 3, 1, (236, 170, 40))   # ojos ámbar
    b(7, 28, 18, 1, 1, 1, BLACK); b(16, 28, 18, 1, 1, 1, BLACK)
    m.put(6, 29, 17, WHITE); m.put(15, 29, 17, WHITE)
    for i in range(4):                                              # cejas de pluma, en V
        m.put(4 + i, 33 - i // 2, 17, PD); m.put(19 - i, 33 - i // 2, 17, PD)
    b(11, 25, 17, 2, 3, 2, (236, 190, 72)); m.put(11, 24, 18, (200, 150, 50))   # pico
    for x in (3, 18):                                               # orejas de pluma
        b(x, 36, 7, 3, 4, 3, PD)
    b(3, 36, 6, 18, 1, 8, HOJ); b(9, 37, 9, 6, 2, 4, HOJ)            # corona de hojas
    return m


# ----------------------------------------------------------------------------- Pueblo Tejado
def cuervo():
    N, NL = (44, 42, 60), (84, 80, 110)
    m = vx.Model(); b = m.box
    b(4, 0, 6, 1, 2, 1, (90, 90, 96)); b(8, 0, 6, 1, 2, 1, (90, 90, 96))
    b(2, 2, 1, 9, 8, 9, N); b(0, 3, 2, 2, 7, 7, NL); b(11, 3, 2, 2, 7, 7, NL)   # cuerpo y alas
    b(4, 2, -3, 5, 2, 4, N)                                         # cola
    b(3, 10, 3, 7, 7, 7, N)                                         # cabeza
    b(5, 11, 10, 3, 2, 3, (90, 90, 100)); b(6, 11, 13, 1, 1, 1, (90, 90, 100))  # pico
    ojos(m, 3, 8, 13, 10, None, iris=(236, 190, 72))
    m.put(3, 15, 10, BLACK); m.put(4, 14, 10, BLACK); m.put(9, 15, 10, BLACK); m.put(8, 14, 10, BLACK)
    b(4, 17, 5, 2, 2, 1, N); b(7, 17, 6, 1, 3, 1, N)                 # plumas despeinadas
    m.put(10, 8, 10, (200, 200, 220)); m.put(10, 7, 10, GOLD)       # algo brillante robado
    return m


def mapache():
    G, GL, GD = (130, 126, 130), (210, 206, 200), (60, 56, 62)
    m = vx.Model(); b = m.box
    b(3, 0, 4, 3, 3, 4, GD); b(10, 0, 4, 3, 3, 4, GD)
    b(2, 3, 2, 12, 9, 8, G); b(5, 4, 10, 6, 7, 1, GL)
    b(2, 12, 2, 12, 8, 9, G)                                        # cabeza
    b(5, 12, 11, 6, 3, 3, GL); b(7, 14, 14, 2, 1, 1, BLACK)          # hocico
    b(2, 15, 11, 12, 3, 1, GD)                                      # antifaz
    ojos(m, 4, 10, 15, 11, None)
    for x in (2, 10):
        m.box(3 if x == 2 else 10, 18, 11, 3, 1, 1, GL)             # cejas blancas
    colmillos(m, 7, 12, 14, 1)
    for x in (2, 11):
        b(x, 20, 6, 3, 3, 2, G); m.put(x + 1, 21, 7, GD)
    for i, y in enumerate(range(3, 15, 2)):                         # cola anillada
        b(6, y, -3 - (i // 3), 4, 2, 4, GD if i % 2 else G)
    # tapa de basurero como escudo
    b(-2, 3, 4, 1, 9, 7, (160, 166, 176)); m.put(-3, 7, 7, (120, 126, 136))
    return m


def rata_granero():
    R, RL = (134, 100, 72), (196, 168, 136)
    m = vx.Model(); b = m.box
    b(3, 0, 6, 2, 1, 3, PINK); b(10, 0, 6, 2, 1, 3, PINK)
    b(2, 1, 0, 11, 6, 10, R); b(4, 2, 10, 7, 4, 1, RL)
    b(4, 7, 4, 7, 5, 7, R); b(5, 7, 11, 5, 3, 3, RL); b(7, 9, 14, 1, 1, 1, PINK)
    ojos(m, 4, 9, 10, 11, osc(R, 0.6), ancho=2)
    colmillos(m, 6, 7, 14, 2)
    for x in (3, 10):
        b(x, 12, 6, 3, 2, 1, R); m.put(x + 1, 12, 7, PINK)
    b(7, 3, -6, 1, 1, 6, PINK)                                      # cola
    b(6, 7, 1, 4, 2, 3, (220, 190, 90)); m.put(7, 9, 2, (200, 170, 70))   # espigas robadas en la espalda
    return m


def gallo_bravo():
    """Mini-jefe del pueblo: gallo de pelea con cresta grande y espolones."""
    W_, WL = (246, 240, 226), (255, 252, 244)
    C = (210, 50, 46)
    m = vx.Model(); b = m.box
    for x in (7, 15):                                               # patas
        b(x, 0, 9, 4, 1, 5, (236, 170, 40)); b(x + 1, 1, 10, 2, 8, 2, (236, 170, 40))
        m.put(x, 2, 8, WHITE)                                       # espolón
    b(3, 9, 3, 20, 14, 14, W_); b(7, 10, 17, 12, 11, 1, WL)          # cuerpo
    for x in (1, 23):
        b(x, 11, 5, 2, 11, 10, (226, 220, 206))                     # alas
    for i, (y, z) in enumerate([(15, 1), (19, -1), (23, -2), (27, -2), (30, 0)]):   # cola de plumas
        b(8, y, z, 10, 4, 3, (40, 90, 70) if i % 2 else (60, 50, 110))
    b(7, 23, 7, 12, 12, 11, W_)                                       # cabeza
    b(10, 26, 18, 6, 3, 3, (236, 190, 72)); b(11, 26, 21, 4, 2, 1, (210, 160, 50))   # pico
    b(11, 22, 17, 4, 4, 2, C)                                       # barbilla
    ojos(m, 8, 16, 29, 18, (160, 30, 30))
    for i, x in enumerate(range(8, 18, 2)):                         # cresta
        b(x, 35, 9 + i % 2, 2, 3 + (i % 3) * 2, 4, C)
    b(11, 20, 18, 4, 2, 1, (236, 190, 72))                          # medalla de campeón
    return m


# ----------------------------------------------------------------------------- Pantano Pulga
def sapo():
    V, VL, VD = (96, 140, 60), (190, 210, 130), (66, 100, 42)
    m = vx.Model(); b = m.box
    for x in (0, 11):
        b(x, 0, 6, 4, 2, 5, VD)                                     # patas traseras
    b(1, 1, 2, 14, 7, 10, V); b(3, 1, 12, 10, 5, 1, VL)              # cuerpo
    for (x, z) in [(3, 4), (8, 3), (11, 6), (5, 8)]:
        m.put(x, 8, z, VD)                                          # verrugas
    b(1, 8, 6, 4, 4, 4, V); b(11, 8, 6, 4, 4, 4, V)                 # ojos saltones
    for x in (2, 12):
        b(x, 9, 10, 2, 2, 1, (236, 190, 72)); m.put(x, 9, 10, BLACK); m.put(x + 1, 10, 10, BLACK)
        m.put(x, 12, 9, VD); m.put(x + 1, 12, 10, VD)
    b(3, 4, 13, 10, 1, 1, VD)                                        # bocota
    b(6, 3, 13, 4, 1, 2, PINK)                                       # lengua que asoma
    return m


def pulga_gigante():
    P, PL = (120, 80, 60), (170, 120, 90)
    m = vx.Model(); b = m.box
    for i, x in enumerate((1, 6, 11)):                              # 6 patas, las de atrás largas
        b(x - 1, 0, 2 + i * 2, 2, 6 + (2 - i) * 2, 2, osc(P, 0.8))
        b(x + 6, 0, 2 + i * 2, 2, 6 + (2 - i) * 2, 2, osc(P, 0.8))
    b(3, 5, 0, 12, 10, 10, P); b(4, 6, 0, 10, 8, 1, PL)              # caparazón
    for z in (2, 5, 8):
        b(3, 15, z, 12, 1, 1, PL)                                    # segmentos
    b(6, 7, 10, 6, 6, 5, P)                                          # cabeza
    ojos(m, 6, 10, 10, 15, osc(P, 0.5))
    b(8, 6, 15, 2, 1, 3, osc(P, 0.6))                               # trompita
    for x in (6, 11):
        b(x, 13, 13, 1, 5, 1, osc(P, 0.6))                          # antenas
    return m


def caracol_barro():
    C, CL = (150, 120, 96), (190, 160, 130)
    BARRO = (110, 88, 60)
    m = vx.Model(); b = m.box
    b(4, 0, 0, 6, 3, 18, C)                                          # pie
    b(4, 3, 12, 6, 10, 5, C); b(5, 4, 17, 4, 6, 1, CL)               # cuerpo erguido
    ojos(m, 4, 8, 9, 17, osc(C, 0.6))
    colmillos(m, 5, 6, 17, 3)
    for x in (4, 9):
        b(x, 13, 14, 1, 5, 1, C); b(x, 18, 14, 1, 1, 1, BLACK)     # antenas con ojito
    # concha de barro en espiral
    b(2, 3, 0, 10, 13, 12, BARRO)
    for (y, z, w) in [(13, 3, 6), (10, 5, 4), (7, 7, 2)]:
        b(1, y, z, 1, 1, w, (150, 124, 86)); b(12, y, z, 1, 1, w, (150, 124, 86))
    b(4, 16, 3, 5, 1, 6, (86, 70, 46))
    m.put(6, 17, 6, (120, 160, 80)); m.put(5, 17, 5, (120, 160, 80))    # brote en la concha
    return m


def cocodrilo():
    """Jefe del pantano: cocodrilo enorme con corona de juncos, mucho más grande que los personajes."""
    V, VL, VD = (84, 120, 66), (200, 204, 150), (60, 88, 46)
    m = vx.Model(); b = m.box
    for (x, z) in [(2, 30), (22, 30), (2, 10), (22, 10)]:
        b(x, 0, z, 6, 7, 7, VD); b(x, 0, z + 7, 6, 2, 1, WHITE) if False else None
    b(4, 5, 4, 20, 14, 36, V); b(6, 5, 40, 16, 2, 1, VL)             # cuerpo
    b(6, 4, 6, 16, 2, 32, VL)                                         # panza
    for z in range(6, 40, 4):                                       # escamas del lomo
        b(9, 19, z, 3, 2, 2, VD); b(16, 19, z, 3, 2, 2, VD)
    for i, z in enumerate(range(4, -24, -4)):                       # cola
        w = max(4, 16 - i * 2)
        b(14 - w // 2, 6 + i // 3, z - 4, w, max(4, 10 - i), 4, V); b(13, 14 - i // 2, z - 3, 2, 2, 2, VD)
    # cabeza con hocico largo, boca entreabierta con dientes
    b(6, 10, 40, 16, 12, 10, V)
    b(8, 10, 50, 12, 4, 16, V); b(8, 15, 50, 12, 3, 16, V)
    b(8, 14, 50, 12, 1, 15, (150, 50, 50))                          # boca
    for z in range(52, 66, 3):
        m.put(8, 13, z, WHITE); m.put(19, 13, z, WHITE); m.put(8, 15, z + 1, WHITE); m.put(19, 15, z + 1, WHITE)
    b(10, 18, 64, 2, 1, 2, BLACK); b(16, 18, 64, 2, 1, 2, BLACK)     # narinas
    for x in (6, 18):
        b(x, 22, 44, 4, 4, 4, V)
        b(x + 1, 23, 48, 2, 2, 1, (236, 190, 72)); m.put(x + 1, 23, 48, BLACK)
        m.put(x if x == 6 else x + 3, 27, 48, VD); m.put(x + 1 if x == 6 else x + 2, 26, 48, VD)
    for i, x in enumerate(range(8, 21, 3)):                         # corona de juncos
        b(x, 26, 42, 2, 4 + (i % 2) * 3, 2, (150, 130, 60)); b(x, 30 + (i % 2) * 3, 42, 2, 2, 2, (110, 70, 40))
    return m


# ----------------------------------------------------------------------------- Puerto Sardina
def cangrejo():
    R, RL = (210, 80, 56), (240, 150, 110)
    m = vx.Model(); b = m.box
    for i in range(3):                                              # patas
        b(-2, 0, 2 + i * 3, 4, 2, 1, osc(R)); b(14, 0, 2 + i * 3, 4, 2, 1, osc(R))
    b(1, 2, 1, 14, 6, 10, R); b(2, 8, 2, 12, 2, 8, RL)               # caparazón
    for x in (4, 10):
        b(x, 10, 7, 2, 3, 2, R); b(x, 13, 7, 2, 2, 2, WHITE); m.put(x + (1 if x == 4 else 0), 13, 8, BLACK)
        m.put(x if x == 4 else x + 1, 15, 8, osc(R, 0.6))
    b(6, 4, 11, 4, 1, 1, osc(R, 0.6))                               # boca
    for x, s in ((-6, 1), (16, -1)):                                # tenazas grandes
        b(x, 3, 8, 6, 6, 6, R); b(x + (0 if s == 1 else 3), 9, 10, 3, 3, 4, R)
        b(x, 6, 14, 6, 1, 1, RL)
    return m


def gaviota():
    W_, G, Y = (244, 244, 240), (160, 170, 186), (236, 190, 72)
    m = vx.Model(); b = m.box
    b(4, 0, 6, 1, 3, 1, Y); b(8, 0, 6, 1, 3, 1, Y)
    b(2, 3, 1, 9, 8, 10, W_)
    b(-5, 7, 2, 7, 2, 7, G); b(11, 7, 2, 7, 2, 7, G)                 # alas abiertas
    b(-5, 7, 2, 2, 2, 7, (60, 60, 70)); b(16, 7, 2, 2, 2, 7, (60, 60, 70))
    b(4, 3, -3, 5, 2, 4, G)
    b(3, 11, 4, 7, 7, 7, W_)
    b(5, 12, 11, 3, 2, 4, Y); m.put(5, 12, 14, (220, 80, 60))       # pico con mancha roja
    ojos(m, 3, 8, 15, 11, (90, 90, 100))
    b(4, 9, 12, 5, 2, 2, (150, 160, 170)); m.put(5, 10, 14, (150, 160, 170))   # sardina robada
    return m


def pulpo():
    """Jefe del puerto: pulpo gigante con sombrero de capitán."""
    P, PL, PD = (190, 90, 150), (236, 170, 200), (140, 60, 110)
    m = vx.Model(); b = m.box
    # 8 tentáculos alrededor, curvados hacia afuera
    for k, (dx, dz) in enumerate([(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)]):
        for i in range(10):
            x = 16 + dx * (6 + i * 1.3); z = 16 + dz * (6 + i * 1.3)
            y = max(0, 10 - i) if i < 8 else (i - 8) * 2
            b(int(x) - 2, y, int(z) - 2, 4, 3, 4, P if i % 3 else PD)
            if i % 2 == 0:
                m.put(int(x), y, int(z) + 2 if dz >= 0 else int(z) - 3, PL)   # ventosas
    b(6, 8, 6, 22, 8, 22, P)                                         # base
    b(5, 16, 5, 24, 22, 24, P)                                       # cabezota
    b(7, 38, 7, 20, 4, 20, P)
    for (x, y, z) in [(8, 30, 6), (24, 34, 10), (20, 24, 5)]:
        b(x, y, z, 2, 2, 1, PD)                                      # manchitas
    for x in (9, 21):
        b(x, 24, 29, 5, 6, 1, WHITE); b(x + (1 if x == 9 else 2), 24, 29, 2, 4, 1, BLACK)
        m.put(x + (1 if x == 9 else 2), 27, 29, WHITE)
        for i in range(5):
            m.put(x + i, 31 + (i if x == 9 else 4 - i) // 2, 29, PD)   # cejas fruncidas
    b(15, 19, 29, 4, 2, 1, PD)                                       # boca
    # sombrero de capitán
    b(3, 42, 9, 28, 2, 16, (40, 40, 60)); b(9, 44, 11, 16, 6, 12, (40, 40, 60))
    b(9, 44, 23, 16, 1, 1, GOLD); b(15, 46, 23, 4, 3, 1, WHITE); m.put(16, 47, 23, BLACK); m.put(17, 47, 23, BLACK)
    return m


# ----------------------------------------------------------------------------- Montañas del Hueso
def cabra_montes():
    C, CL, CD = (200, 186, 160), (236, 228, 210), (110, 96, 80)
    m = vx.Model(); b = m.box
    for (x, z) in [(3, 2), (11, 2), (3, 14), (11, 14)]:
        b(x, 0, z, 3, 2, 3, CD); b(x, 2, z, 3, 7, 3, C)
    b(2, 9, 1, 13, 9, 18, C); b(3, 18, 2, 11, 2, 16, CL)              # cuerpo lanudo
    b(7, 14, -1, 3, 4, 2, CL)                                         # colita
    b(4, 16, 16, 9, 9, 8, C); b(6, 16, 24, 5, 4, 2, CL)              # cabeza
    m.put(8, 19, 25, BLACK)
    ojos(m, 4, 11, 21, 24, CD)
    b(7, 12, 22, 3, 4, 2, CL)                                        # barba
    for x, s in ((3, -1), (12, 1)):                                 # cuernos curvos
        b(x, 25, 18, 2, 3, 2, CD); b(x + s, 27, 16, 2, 2, 3, CD); b(x + 2 * s, 26, 14, 2, 3, 2, CD); b(x + 2 * s, 24, 14, 2, 2, 2, CD)
    b(4, 9, 6, 9, 1, 8, (60, 110, 160))                              # manta de alpinista
    return m


def oso_nieves():
    """El más grande de los monstruos comunes: aún más bajo que un personaje."""
    B, BL, BD = (236, 240, 246), (255, 255, 255), (170, 186, 206)
    m = vx.Model(); b = m.box
    for x in (3, 15):
        b(x, 0, 6, 7, 3, 8, BD); b(x, 3, 6, 7, 7, 8, B)
    b(1, 10, 3, 22, 14, 14, B); b(6, 11, 17, 12, 11, 1, BL)            # cuerpo
    for x in (-3, 23):
        b(x, 8, 8, 4, 14, 6, B); b(x, 8, 14, 4, 3, 1, BD)            # brazos y garras
        for i in range(3):
            m.put(x + i + (0 if x < 0 else 1), 7, 13, (90, 100, 120))
    b(4, 24, 5, 16, 11, 12, B)                                       # cabeza
    b(8, 24, 17, 8, 5, 4, BL); b(10, 27, 21, 4, 2, 1, BLACK)         # hocico
    colmillos(m, 9, 24, 21, 5)
    ojos(m, 6, 16, 30, 17, BD)
    for x in (4, 17):
        b(x, 35, 9, 3, 3, 3, B); m.put(x + 1, 36, 12, BD)
    b(4, 22, 4, 16, 3, 14, (60, 110, 160)); b(17, 17, 17, 3, 6, 1, (60, 110, 160))   # bufanda
    return m


# ----------------------------------------------------------------------------- Fortaleza del Huargo
def escorpion():
    E, EL, ED = (60, 50, 66), (120, 100, 130), (36, 30, 42)
    m = vx.Model(); b = m.box
    for i in range(4):
        b(-2, 0, 3 + i * 3, 3, 2, 1, ED); b(13, 0, 3 + i * 3, 3, 2, 1, ED)
    b(1, 2, 2, 12, 5, 12, E)
    for z in range(3, 14, 3):
        b(1, 7, z, 12, 1, 1, EL)                                     # placas
    b(3, 3, 14, 8, 4, 4, E)
    ojos(m, 3, 9, 4, 18, (200, 60, 50), iris=(240, 90, 60))
    for x, s in ((-4, 1), (12, -1)):                                # pinzas
        b(x, 3, 14, 6, 4, 5, E); b(x + (0 if s == 1 else 2), 3, 19, 4, 4, 3, E); b(x + (0 if s == 1 else 2), 4, 22, 4, 1, 1, EL)
    for i, (y, z) in enumerate([(5, 0), (8, -2), (12, -3), (16, -2), (19, 0), (20, 3)]):   # cola curvada
        b(5, y, z, 4, 4, 3, E if i < 5 else ED)
    b(6, 19, 6, 2, 2, 2, (240, 140, 60))                             # aguijón ámbar
    return m


def murcielago():
    M, ML, MD = (90, 70, 110), (150, 120, 170), (60, 46, 76)
    m = vx.Model(); b = m.box
    b(4, 4, 2, 8, 8, 7, M); b(5, 5, 9, 6, 5, 1, ML)
    for x, s in ((-6, 1), (12, -1)):                                # alas abiertas con dedos
        b(x, 6, 4, 10 - 0, 6, 1, MD)
        for i in range(3):
            b(x + (i * 3 if s == 1 else 9 - i * 3), 3, 4, 1, 3, 1, MD)
        b(x if s == 1 else x + 9, 12, 4, 1, 2, 1, MD)
    b(4, 12, 3, 8, 6, 6, M)
    ojos(m, 4, 10, 14, 9, MD, iris=(236, 190, 72))
    colmillos(m, 6, 12, 9, 3)
    for x in (4, 10):
        b(x, 18, 5, 2, 4, 2, M); m.put(x, 19, 6, PINK)
    b(6, 1, 5, 1, 3, 1, MD); b(9, 1, 5, 1, 3, 1, MD)                 # patitas
    return m


def salamandra_lava():
    S, SL, SD = (230, 110, 40), (255, 200, 90), (150, 50, 30)
    m = vx.Model(); b = m.box
    for (x, z) in [(0, 3), (10, 3), (0, 11), (10, 11)]:
        b(x, 0, z, 3, 2, 3, SD)
    b(2, 1, 1, 9, 5, 15, S)
    for z in range(2, 16, 3):
        b(4, 6, z, 5, 1, 1, SL); m.put(6, 7, z, (255, 240, 160))     # cresta que brilla
    b(2, 1, 16, 9, 5, 6, S); b(3, 2, 22, 7, 2, 1, SL)                # cabeza
    ojos(m, 2, 9, 4, 22, SD, iris=BLACK)
    for i in range(6):                                              # cola
        b(5, 1 + (i > 3), -1 - i * 2, 3 - (i > 2), 3 - (i > 3), 2, S if i % 2 else SD)
    for (x, z) in [(3, 6), (8, 10), (4, 14)]:
        m.put(x, 6, z, (255, 240, 160))
    return m


def dragon_fuego():
    """Jefe final: dragón de fuego, el más grande de todos. Escamas rojas y vientre dorado."""
    R, RL, RD = (196, 50, 40), (240, 180, 80), (120, 30, 30)
    m = vx.Model(); b = m.box
    for (x, z) in [(4, 30), (26, 30), (4, 8), (26, 8)]:            # patas
        b(x, 0, z, 8, 3, 9, RD); b(x, 3, z, 8, 12, 8, R)
        for i in range(3):
            m.put(x + 1 + i * 3, 0, z + 9, WHITE)                    # garras
    b(4, 13, 4, 30, 18, 38, R); b(8, 13, 8, 22, 2, 34, RL)            # cuerpo y vientre
    b(9, 15, 42, 20, 14, 1, RL)
    for z in range(6, 42, 5):                                       # púas del lomo
        b(17, 31, z, 4, 4, 3, RL); b(18, 35, z + 1, 2, 2, 2, RL)
    for i, z in enumerate(range(4, -30, -5)):                       # cola con punta de llama
        w = max(4, 18 - i * 2)
        b(19 - w // 2, 14 + i, z - 5, w, max(4, 12 - i), 5, R)
    b(16, 21, -34, 6, 8, 4, (255, 140, 40)); b(17, 27, -35, 4, 5, 3, (255, 220, 90))
    for x, s in ((-24, 1), (34, -1)):                               # alas abiertas
        b(x, 34, 12, 28, 2, 22, RD)
        for i in range(4):
            b(x + (i * 7 if s == 1 else 27 - i * 7), 26, 12 + i * 5, 2, 10, 2, RD)
        b(x, 30, 12, 28, 4, 2, R)
    b(13, 31, 36, 12, 10, 10, R)                                     # cuello
    b(9, 36, 42, 20, 16, 16, R)                                      # cabeza
    b(11, 36, 58, 16, 8, 10, R); b(11, 36, 58, 16, 2, 10, RL)        # hocico
    for z in range(59, 68, 3):
        m.put(12, 38, z, WHITE); m.put(25, 38, z, WHITE)
    b(13, 42, 67, 3, 2, 1, BLACK); b(22, 42, 67, 3, 2, 1, BLACK)
    b(15, 43, 68, 1, 1, 1, (255, 200, 90)); b(23, 44, 68, 1, 1, 1, (255, 200, 90))   # humito
    for x in (11, 22):
        b(x, 45, 58, 5, 3, 1, (255, 220, 90)); b(x + (2 if x == 11 else 1), 45, 58, 2, 3, 1, BLACK)
        for i in range(5):
            m.put(x + i, 49 + (i if x == 11 else 4 - i) // 2, 58, RD)
    for x, s in ((9, -1), (27, 1)):                                 # cuernos
        b(x, 50, 46, 3, 4, 3, RL); b(x + s, 54, 44, 3, 4, 3, RL); b(x + 2 * s, 57, 41, 2, 3, 3, RL)
    return m


def maine_coon():
    """Referencia de tamaño: el Maine Coon (mismo modelo que el juego)."""
    for lado, raza, p in pv2.RAZAS:
        if raza == "maine_coon":
            return pv2.personaje(lado, p, 0)


# ----------------------------------------------------------------------------- láminas
ZONAS = [
    ("1_bosque_de_los_bigotes", "Bosque de los Bigotes", "Nv 1–10",
     [("Ratón ladrón", raton_ladron), ("Ardilla bellotera", ardilla_bellotera), ("Erizo", erizo), ("Búho  ·  mini-jefe", buho)]),
    ("2_pueblo_tejado", "Pueblo Tejado", "Nv 5–15",
     [("Cuervo", cuervo), ("Mapache", mapache), ("Rata de granero", rata_granero), ("Gallo bravo  ·  mini-jefe", gallo_bravo)]),
    ("3_puerto_sardina", "Puerto Sardina", "Nv 15–25",
     [("Cangrejo", cangrejo), ("Gaviota", gaviota), ("Pulpo  ·  jefe", pulpo)]),
    ("4_pantano_pulga", "Pantano Pulga", "Nv 20–30",
     [("Sapo", sapo), ("Pulga gigante", pulga_gigante), ("Caracol de barro", caracol_barro), ("Cocodrilo  ·  jefe", cocodrilo)]),
    ("5_montanas_del_hueso", "Montañas del Hueso", "Nv 30–40",
     [("Cabra montés", cabra_montes), ("Oso de las nieves", oso_nieves), ("Dragón Esmeralda  ·  jefe", None)]),
    ("6_fortaleza_del_huargo", "Fortaleza del Huargo", "Nv 40–50",
     [("Escorpión", escorpion), ("Murciélago", murcielago), ("Salamandra de lava", salamandra_lava), ("Dragón de Fuego  ·  jefe", dragon_fuego)]),
]

FONDO = (32, 38, 52, 255)
TITULO = (255, 214, 120)
TEXTO = (236, 232, 220)
GRIS = (150, 156, 170)


def lamina(archivo, zona, nivel, monstruos, carpeta):
    f_t = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 44)
    f_n = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 26)
    f_c = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 22)
    figuras = []
    for nombre, fn in monstruos:
        figuras.append((nombre, vx.render(fn(), seed=3) if fn else None))
    ref = vx.render(maine_coon(), seed=3)
    alto = max([ref.height] + [im.height for _, im in figuras if im])
    hueco_w, hueco_h = 520, max(alto, 600)
    alto = max(alto, hueco_h if any(im is None for _, im in figuras) else 0)
    sep = 60
    anchos = [max(im.width if im else hueco_w, int(f_n.getlength(n)) + 20) for n, im in figuras] + [ref.width]
    W = sum(anchos) + sep * (len(anchos) + 1) + 40
    H = alto + 260
    img = Image.new("RGBA", (max(W, 1400), H), FONDO)
    W = img.width
    d = ImageDraw.Draw(img)
    d.text((W // 2, 60), zona, font=f_t, fill=TITULO, anchor="mm")
    d.text((W // 2, 108), f"{nivel}  ·  monstruos para farmear  ·  diseño para aprobar", font=f_c, fill=GRIS, anchor="mm")
    suelo = 160 + alto
    x = (W - (sum(anchos) + sep * (len(anchos) - 1) + 40)) // 2
    for (nombre, im), w in zip(figuras, anchos):
        if im is None:
            caja = (x, suelo - hueco_h, x + hueco_w, suelo)
            for i in range(caja[0], caja[2], 24):
                d.line((i, caja[1], min(i + 12, caja[2]), caja[1]), fill=GRIS, width=3)
                d.line((i, caja[3], min(i + 12, caja[2]), caja[3]), fill=GRIS, width=3)
            for j in range(caja[1], caja[3], 24):
                d.line((caja[0], j, caja[0], min(j + 12, caja[3])), fill=GRIS, width=3)
                d.line((caja[2], j, caja[2], min(j + 12, caja[3])), fill=GRIS, width=3)
            d.text(((caja[0] + caja[2]) // 2, (caja[1] + caja[3]) // 2 - 20), "Hueco reservado", font=f_n, fill=GRIS, anchor="mm")
            d.text(((caja[0] + caja[2]) // 2, (caja[1] + caja[3]) // 2 + 20), "(no hay diseño en arte/dragón)", font=f_c, fill=GRIS, anchor="mm")
        else:
            img.alpha_composite(im, (x + (w - im.width) // 2, suelo - im.height))
        d.text((x + w // 2, suelo + 40), nombre, font=f_n, fill=TEXTO, anchor="mm")
        x += w + sep
    x += 40
    d.line((x - sep // 2 - 20, 150, x - sep // 2 - 20, suelo + 60), fill=(70, 78, 96), width=2)
    sombra = ref.copy()
    a = sombra.getchannel("A").point(lambda v: int(v * 0.55))
    sombra.putalpha(a)
    img.alpha_composite(sombra, (x, suelo - ref.height))
    d.text((x + ref.width // 2, suelo + 40), "Maine Coon", font=f_n, fill=GRIS, anchor="mm")
    d.text((x + ref.width // 2, suelo + 72), "(escala)", font=f_c, fill=GRIS, anchor="mm")
    img.convert("RGB").save(os.path.join(carpeta, archivo + ".png"))
    print("ok", archivo, img.size)


def main():
    carpeta = os.path.join(RAIZ, "referencias", "monstruos")
    os.makedirs(carpeta, exist_ok=True)
    for archivo, zona, nivel, monstruos in ZONAS:
        lamina(archivo, zona, nivel, monstruos, carpeta)


if __name__ == "__main__":
    main()
