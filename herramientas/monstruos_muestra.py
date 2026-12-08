"""Muestra de diseño de monstruos (animales para farmear), mismo estilo vóxel que los personajes.

python3 herramientas/monstruos_muestra.py salida.png
"""
import math, os, sys
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
_argv = sys.argv; sys.argv = sys.argv[:1]
import personajes_v2 as pj          # trae su propio voxel_base con la misma escala de los personajes
sys.argv = _argv
vx = pj.vx

M = vx.Model


def osc(c, f=0.72):
    return tuple(max(0, min(255, int(v * f))) for v in c)


NEGRO, BLANCO = (24, 20, 24), (250, 250, 250)
ROSA = (238, 146, 156)


def ojo(m, x, y, z, iris=NEGRO, grande=False):
    """Ojo con brillo: blanco + pupila (2x2 si grande)."""
    if grande:
        m.box(x, y, z, 2, 2, 1, iris); m.put(x, y + 1, z, BLANCO)
    else:
        m.put(x, y, z, iris); m.put(x, y + 1, z, BLANCO)


# ----------------------------------------------------------------------------- Bosque: ratón ladrón
def raton():
    m = M(); b = m.box
    G, G2, CL = (150, 150, 158), (118, 118, 128), (214, 210, 206)
    ROJO, SACO = (200, 48, 48), (196, 160, 110)
    b(1, 0, 4, 4, 2, 6, ROSA); b(7, 0, 4, 4, 2, 6, ROSA)                  # patas
    b(1, 2, 4, 4, 3, 4, G2); b(7, 2, 4, 4, 3, 4, G2)
    b(0, 5, 2, 12, 8, 8, G); b(3, 5, 10, 6, 7, 1, CL)                     # cuerpo y guata
    b(-2, 7, 4, 2, 5, 3, G); b(12, 7, 4, 2, 5, 3, G)                      # brazos
    b(-2, 6, 4, 2, 1, 3, ROSA); b(12, 6, 4, 2, 1, 3, ROSA)
    b(1, 5, -4, 10, 10, 6, SACO); b(4, 15, -2, 4, 2, 2, osc(SACO, 0.7))   # saco robado
    for (x, y) in [(3, 8), (8, 11), (5, 6)]:
        m.put(x, y, -5, osc(SACO, 0.8))
    m.box(7, 14, -3, 2, 2, 2, (250, 214, 70))                             # queso asomando
    b(0, 13, 2, 12, 1, 8, ROJO); b(5, 11, 10, 3, 2, 1, ROJO)              # pañuelo
    b(0, 14, 1, 12, 8, 9, G)                                               # cabeza
    b(3, 14, 10, 6, 4, 3, CL)                                              # hocico
    b(5, 17, 12, 2, 1, 1, ROSA); b(5, 16, 13, 2, 1, 1, ROSA)              # nariz
    b(0, 18, 10, 12, 2, 1, NEGRO)                                          # antifaz de ladrón
    ojo(m, 2, 18, 11, (60, 40, 30)); ojo(m, 9, 18, 11, (60, 40, 30))
    for x in (2, 9):
        m.put(x, 18, 10, NEGRO)
    m.put(1, 15, 12, NEGRO); m.put(0, 16, 12, NEGRO); m.put(10, 15, 12, NEGRO); m.put(11, 16, 12, NEGRO)   # bigotes
    b(-3, 20, 4, 5, 5, 2, G); b(-2, 21, 6, 3, 3, 1, ROSA)                 # orejas redondas
    b(10, 20, 4, 5, 5, 2, G); b(11, 21, 6, 3, 3, 1, ROSA)
    for i in range(10):                                                    # cola larga
        a = i * 0.45
        m.put(6 + int(3 * math.sin(a)), 6 + i // 2, 1 - i, ROSA)
    return m


# ----------------------------------------------------------------------------- Bosque: erizo con manzana
def erizo():
    m = M()
    P1, P2, CARA = (122, 84, 52), (70, 46, 30), (234, 206, 160)
    cx, cy, cz = 6.5, 4.5, 6.5
    for x in range(-1, 15):
        for y in range(0, 12):
            for z in range(-1, 15):
                d = ((x + .5 - cx) / 7.2) ** 2 + ((y + .5 - cy) / 6.4) ** 2 + ((z + .5 - cz) / 7.2) ** 2
                if d <= 1 and y >= 1:
                    cara = z >= 9 and y <= 6
                    m.put(x, y, z, CARA if cara else P1)
    for (x, y, z), c in list(m.v.items()):                                 # púas hacia afuera
        if c != P1:
            continue
        nx, ny, nz = x + .5 - cx, y + .5 - cy, z + .5 - cz
        n = math.sqrt(nx * nx + ny * ny + nz * nz) or 1
        if ny < -1 or (x + y + z) % 2:
            continue
        p = (x + round(nx / n), y + round(ny / n), z + round(nz / n))
        if p not in m.v:
            m.put(*p, P2)
    m.box(5, 2, 13, 4, 3, 3, CARA); m.box(6, 3, 16, 2, 2, 1, NEGRO)        # hocico y nariz
    ojo(m, 3, 5, 13); ojo(m, 10, 5, 13)
    m.put(2, 4, 13, (240, 150, 150)); m.put(11, 4, 13, (240, 150, 150))   # mejillas
    for (x, z) in [(2, 3), (10, 3), (2, 10), (10, 10)]:
        m.box(x, 0, z, 2, 1, 2, P2)
    m.box(5, 11, 4, 4, 4, 4, (210, 40, 46)); m.box(6, 15, 5, 1, 1, 1, (90, 60, 30)); m.put(7, 15, 6, (80, 170, 60))   # manzana en las púas
    return m


# ----------------------------------------------------------------------------- Pantano: sapo
def sapo():
    m = M(); b = m.box
    V, V2, PAN = (92, 150, 64), (62, 108, 44), (226, 214, 140)
    b(0, 0, 2, 16, 6, 11, V); b(2, 6, 3, 12, 3, 9, V)                       # cuerpo achatado
    b(3, 0, 12, 10, 5, 2, PAN)                                                 # guata
    b(-2, 0, 6, 3, 3, 7, V); b(15, 0, 6, 3, 3, 7, V)                          # muslos
    b(-3, 0, 12, 3, 1, 3, V2); b(16, 0, 12, 3, 1, 3, V2)                      # patas
    b(4, 0, 13, 2, 1, 2, V2); b(10, 0, 13, 2, 1, 2, V2)
    b(1, 5, 12, 14, 1, 1, osc(V, 0.55))                                        # boca ancha
    b(7, 4, 13, 3, 1, 2, (230, 90, 100))                                       # lengua
    for (x, z) in [(1, 8), (11, 8)]:                                           # ojos saltones dorados
        b(x, 8, z, 4, 4, 4, V)
        b(x + 1, 9, z + 4, 2, 2, 1, (240, 196, 60)); m.put(x + 1, 9, z + 4, NEGRO); m.put(x + 2, 10, z + 4, BLANCO)
    for (x, y, z) in [(3, 6, 4), (9, 7, 6), (12, 6, 3), (6, 8, 9), (1, 4, 3), (14, 3, 5)]:   # verrugas
        m.put(x, y, z, V2)
    b(4, 9, 5, 8, 1, 4, (70, 160, 80)); m.put(7, 10, 6, (240, 120, 160))      # hoja de nenúfar con flor
    return m


# ----------------------------------------------------------------------------- Puerto: cangrejo
def cangrejo():
    m = M(); b = m.box
    R, R2, PAN = (220, 82, 52), (170, 52, 36), (244, 190, 150)
    b(0, 3, 2, 16, 4, 10, R); b(2, 7, 3, 12, 2, 8, R); b(1, 3, 12, 14, 3, 1, PAN)   # caparazón
    for i in range(3):                                                         # patas
        b(-3, 0, 3 + i * 3, 3, 4, 1, R2); b(16, 0, 3 + i * 3, 3, 4, 1, R2)
    for x in (4, 10):                                                          # ojos en antenitas
        b(x, 7, 10, 1, 4, 1, R2); b(x, 11, 10, 2, 2, 2, BLANCO); m.put(x, 11, 12, NEGRO); m.put(x + 1, 11, 12, NEGRO)
    b(6, 5, 13, 4, 1, 1, osc(R, 0.5))                                         # boca
    for (x, s) in [(-5, 1), (16, -1)]:                                         # tenazas levantadas
        b(x, 4, 11, 4, 3, 3, R)
        b(x - (1 if s > 0 else -1), 7, 12, 5, 4, 4, R)
        b(x - (1 if s > 0 else -1), 11, 12, 2, 3, 4, R); b(x + (2 if s > 0 else 0), 11, 12, 2, 2, 4, R2)
    return m


# ----------------------------------------------------------------------------- Montaña: cabra montés
def cabra():
    m = M(); b = m.box
    P, P2, CU, PE = (236, 230, 214), (176, 150, 116), (150, 146, 140), (60, 50, 44)
    for (x, z) in [(1, 2), (8, 2), (1, 14), (8, 14)]:                         # patas con pezuñas
        b(x, 0, z, 3, 2, 3, PE); b(x, 2, z, 3, 8, 3, P2)
    b(0, 10, 1, 11, 8, 18, P); b(0, 10, 1, 11, 2, 18, osc(P, 0.9))            # cuerpo
    b(2, 18, 2, 7, 1, 14, P2)                                                  # lomo
    b(3, 15, 18, 5, 8, 5, P)                                                   # cuello
    b(2, 21, 19, 7, 7, 8, P); b(3, 21, 27, 5, 4, 2, P2)                        # cabeza y hocico
    m.put(4, 23, 28, NEGRO); m.put(6, 23, 28, NEGRO)                           # nariz
    ojo(m, 2, 25, 24, (200, 150, 40)); ojo(m, 8, 25, 24, (200, 150, 40))
    b(4, 17, 25, 3, 4, 2, BLANCO)                                              # barba
    b(-2, 25, 21, 2, 1, 3, P); b(9, 25, 21, 2, 1, 3, P)                        # orejas
    for (x, s) in [(2, -1), (7, 1)]:                                           # cuernos enroscados
        pts = [(0, 28, 21), (0, 29, 20), (0, 30, 19), (s, 31, 18), (s, 31, 17), (s, 30, 16), (2 * s, 29, 16), (2 * s, 28, 17), (2 * s, 27, 18)]
        for (dx, y, z) in pts:
            b(x + dx, y, z, 2, 1, 2, CU)
    b(4, 16, -1, 3, 3, 2, P)                                                   # colita
    return m


# ----------------------------------------------------------------------------- Fortaleza: salamandra de lava
def salamandra():
    m = M(); b = m.box
    N, N2, L, L2 = (64, 36, 40), (44, 26, 30), (255, 140, 30), (255, 214, 80)
    b(0, 1, 4, 9, 4, 14, N)                                                    # cuerpo largo
    b(1, 1, 18, 7, 4, 6, N); b(2, 1, 24, 5, 2, 2, N2)                          # cabeza
    ojo(m, 1, 4, 21, L2); ojo(m, 7, 4, 21, L2)
    b(2, 2, 25, 5, 1, 1, L)                                                    # sonrisa brillante
    for (x, z) in [(-2, 6), (9, 6), (-2, 14), (9, 14)]:                         # patas
        b(x, 0, z, 2, 2, 3, N2)
    for i in range(12):                                                        # cola que se curva
        b(3 + int(4 * math.sin(i * 0.35)), 1 + (1 if i < 5 else 0), 3 - i, 3, 2 if i < 8 else 1, 1, N)
    for (x, y, z) in [(1, 5, 6), (6, 5, 8), (3, 5, 11), (7, 5, 14), (2, 5, 16), (4, 5, 3), (5, 3, 0), (4, 3, -4)]:   # manchas de lava
        m.put(x, y, z, L); m.put(x + 1, y, z, L2)
    for z in range(5, 18, 2):                                                  # cresta de fuego
        m.put(4, 5, z, L); m.put(4, 6, z, L2) if z % 4 == 1 else None
    return m


# ----------------------------------------------------------------------------- lámina
def main(salida):
    p = dict(pj.RAZAS[0][2])
    ref = pj.personaje("gato", p, 0)
    lista = [
        ("Maine Coon (tú)", "referencia de tamaño", ref),
        ("Ratón ladrón", "Bosque Bigotes · nv 1-3", raton()),
        ("Erizo", "Bosque Bigotes · nv 3-5", erizo()),
        ("Sapo", "Pantano Pulga · nv 10-13", sapo()),
        ("Cangrejo", "Puerto · nv 14-17", cangrejo()),
        ("Cabra montés", "Montaña Bigote · nv 20-24", cabra()),
        ("Salamandra de lava", "Fortaleza del Huargo · nv 26-30", salamandra()),
    ]
    ims = []
    for (n, z, mod) in lista:
        im = vx.render(mod, seed=3)
        ims.append((n, z, im))
    gap = 40
    SLOT = 300
    W = sum(max(im.width, SLOT) for _, _, im in ims) + gap * (len(ims) + 1)
    Hm = max(im.height for _, _, im in ims)
    H = Hm + 200
    hoja = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(hoja)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=(int(40 + 30 * t), int(56 + 40 * t), int(110 + 30 * t)))
    try:
        f1 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 26)
        f2 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 19)
        f0 = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 40)
    except OSError:
        f0 = f1 = f2 = ImageFont.load_default()
    d.text((gap, 18), "Monstruos para farmear · muestra de diseño", fill=(255, 230, 140), font=f0)
    base = 70 + Hm
    x = gap
    d.rectangle([0, base + 2, W, base + 6], fill=(30, 40, 80))
    for (n, z, im) in ims:
        w = max(im.width, SLOT)
        hoja.paste(im, (int(x + (w - im.width) / 2), base - im.height), im)
        tw = d.textlength(n, font=f1)
        d.text((x + w / 2 - tw / 2, base + 20), n, fill=(255, 255, 255), font=f1)
        tw = d.textlength(z, font=f2)
        d.text((x + w / 2 - tw / 2, base + 52), z, fill=(200, 214, 240), font=f2)
        x += w + gap
    hoja.save(salida)
    print(hoja.size)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "monstruos_muestra.png")
