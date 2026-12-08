"""Vista isométrica del mundo por zonas (juego/datos/mundo), como lo dibuja el juego.

Uso: python3 herramientas/vista_mundo.py general salida.png
     python3 herramientas/vista_mundo.py <zona> salida.png      (acercamiento con la cuadrícula 4x4 en cada cara)
"""
import json, os, random, sys
from PIL import Image, ImageDraw

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARP = os.path.join(RAIZ, "juego", "datos", "mundo")


def cargar(zonas=None):
    ind = json.load(open(os.path.join(CARP, "indice.json"), encoding="utf-8"))
    cubos = []
    for z in ind["zonas"]:
        if zonas and z["id"] not in zonas:
            continue
        c = json.load(open(os.path.join(CARP, z["archivo"]), encoding="utf-8"))["cubos"]
        for i in range(0, len(c), 8):
            cubos.append(tuple(c[i:i + 8]))
    return ind, cubos


def dibujar(cubos, U, rejilla, fondo=(52, 92, 160)):
    A, B = U * 0.866, U * 0.5
    occ = set()
    for x, y, z, s, *_ in cubos:
        if s == 3:
            occ.add((x // 3, y // 3, z // 3))
    def P(x, y, z):
        return ((x - z) * A, (x + z) * B - y * U)
    xs = [P(x, y, z) for x, y, z, *_ in cubos]
    minx = min(p[0] for p in xs) - 40; maxx = max(p[0] for p in xs) + 40
    miny = min(p[1] for p in xs) - 120; maxy = max(p[1] for p in xs) + 40
    im = Image.new("RGB", (int(maxx - minx), int(maxy - miny)), fondo)
    d = ImageDraw.Draw(im)
    Q = lambda x, y, z: (P(x, y, z)[0] - minx, P(x, y, z)[1] - miny)
    def sh(c, f):
        return tuple(max(0, min(255, int(v * f))) for v in c)
    def cara(p0, du, dv, col, f, clave):
        if rejilla:
            rr = random.Random(hash(clave) & 0xffffffff)
            for i in range(4):
                for j in range(4):
                    n = f * (1 + rr.uniform(-0.05, 0.05))
                    a = (p0[0] + du[0] * i / 4 + dv[0] * j / 4, p0[1] + du[1] * i / 4 + dv[1] * j / 4)
                    b = (a[0] + du[0] / 4, a[1] + du[1] / 4)
                    c = (b[0] + dv[0] / 4, b[1] + dv[1] / 4)
                    e = (a[0] + dv[0] / 4, a[1] + dv[1] / 4)
                    d.polygon([a, b, c, e], fill=sh(col, n))
        q = [p0, (p0[0] + du[0], p0[1] + du[1]), (p0[0] + du[0] + dv[0], p0[1] + du[1] + dv[1]), (p0[0] + dv[0], p0[1] + dv[1])]
        if rejilla:
            d.line(q + [p0], fill=sh(col, f * 0.6), width=1)
        else:
            d.polygon(q, fill=sh(col, f))
    def tapado(x, y, z, s, dx, dy, dz):
        if s != 3:
            return False
        return (x // 3 + dx, y // 3 + dy, z // 3 + dz) in occ
    for (x, y, z, s, r, g, b, cl) in sorted(cubos, key=lambda q: (q[0] + q[2] + q[1] + 1.5 * q[3], q[1])):
        col = (r, g, b)
        t = cl >> 2
        arriba = col if t == 0 else ((t >> 16) & 255, (t >> 8) & 255, t & 255)
        if not tapado(x, y, z, s, 0, 1, 0):
            p0 = Q(x, y + s, z); p1 = Q(x + s, y + s, z); p2 = Q(x, y + s, z + s)
            cara(p0, (p1[0] - p0[0], p1[1] - p0[1]), (p2[0] - p0[0], p2[1] - p0[1]), arriba, 1.0, (x, y, z, 0))
        if not tapado(x, y, z, s, 1, 0, 0):
            p0 = Q(x + s, y + s, z); p1 = Q(x + s, y + s, z + s)
            cara(p0, (p1[0] - p0[0], p1[1] - p0[1]), (0, s * U), col, 0.64, (x, y, z, 1))
        if not tapado(x, y, z, s, 0, 0, 1):
            p0 = Q(x, y + s, z + s); p1 = Q(x + s, y + s, z + s)
            cara(p0, (p1[0] - p0[0], p1[1] - p0[1]), (0, s * U), col, 0.83, (x, y, z, 2))
    return im


if __name__ == "__main__":
    que, salida = sys.argv[1], sys.argv[2]
    if que == "general":
        _, cubos = cargar()
        im = dibujar(cubos, 1.6, False)
    else:
        _, cubos = cargar([que])
        im = dibujar(cubos, 6, True)
    im.save(salida)
    print(im.size)
