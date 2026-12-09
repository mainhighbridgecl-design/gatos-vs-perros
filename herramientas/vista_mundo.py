"""Vista isométrica del mundo por zonas (juego/datos/mundo), como lo dibuja el juego.

Uso: python3 herramientas/vista_mundo.py general salida.png
     python3 herramientas/vista_mundo.py perros salida.png [escala]   (un continente: perros = zonas p_*, centro = c_*)
     python3 herramientas/vista_mundo.py <zona> salida.png      (acercamiento con la cuadrícula 4x4 en cada cara)
Otra carpeta de datos: MUNDO=/ruta python3 herramientas/vista_mundo.py ...
"""
import json, os, random, sys
from PIL import Image, ImageDraw

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARP = os.environ.get("MUNDO") or os.path.join(RAIZ, "juego", "datos", "mundo")
PREFIJO = {"perros": "p_", "centro": "c_"}


def cargar(zonas=None):
    ind = json.load(open(os.path.join(CARP, "indice.json"), encoding="utf-8"))
    cubos = []
    for z in ind["zonas"]:
        if zonas and z["id"] not in zonas:
            continue
        dz_ = json.load(open(os.path.join(CARP, z["archivo"]), encoding="utf-8"))
        c = dz_["cubos"]
        for i in range(0, len(c), 8):
            cubos.append(tuple(c[i:i + 8]) + (c[i + 3],))
        l = dz_.get("losas", [])
        for i in range(0, len(l), 9):            # losas: x, y, z, ancho, alto, r, g, b, clase
            x, y, zz, a, h, r, g, b, cl = l[i:i + 9]
            cubos.append((x, y, zz, a, r, g, b, cl, h))
    return ind, cubos


def dibujar(cubos, U, rejilla, fondo=(52, 92, 160)):
    A, B = U * 0.866, U * 0.5
    occ = set()
    for x, y, z, s, *_r in cubos:
        if s == 3 and _r[-1] == 3 and y % 3 == 0:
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
    def cara(p0, du, dv, col, f, clave, nu=4, nv=4):
        if rejilla:
            rr = random.Random(hash(clave) & 0xffffffff)
            for i in range(nu):
                for j in range(nv):
                    n = f * (1 + rr.uniform(-0.05, 0.05))
                    a = (p0[0] + du[0] * i / nu + dv[0] * j / nv, p0[1] + du[1] * i / nu + dv[1] * j / nv)
                    b = (a[0] + du[0] / nu, a[1] + du[1] / nu)
                    c = (b[0] + dv[0] / nv, b[1] + dv[1] / nv)
                    e = (a[0] + dv[0] / nv, a[1] + dv[1] / nv)
                    d.polygon([a, b, c, e], fill=sh(col, n))
                    d.line([a, b, c, e, a], fill=sh(col, f * 0.8), width=1)
        q = [p0, (p0[0] + du[0], p0[1] + du[1]), (p0[0] + du[0] + dv[0], p0[1] + du[1] + dv[1]), (p0[0] + dv[0], p0[1] + dv[1])]
        if rejilla:
            d.line(q + [p0], fill=sh(col, f * 0.6), width=1)
        else:
            d.polygon(q, fill=sh(col, f))
    def tapado(x, y, z, s, h, dx, dy, dz):
        if s != 3 or h != 3 or y % 3:
            return False
        return (x // 3 + dx, y // 3 + dy, z // 3 + dz) in occ
    for (x, y, z, s, r, g, b, cl, h) in sorted(cubos, key=lambda q: (q[0] + q[2] + q[1] + q[8] * 0.5 + 1.5 * q[3], q[1])):
        col = (r, g, b)
        t = int(cl) >> 2
        arriba = col if t == 0 else ((t >> 16) & 255, (t >> 8) & 255, t & 255)
        ni = max(1, round(s)); nh = max(1, round(h))
        if not tapado(x, y, z, s, h, 0, 1, 0):
            p0 = Q(x, y + h, z); p1 = Q(x + s, y + h, z); p2 = Q(x, y + h, z + s)
            cara(p0, (p1[0] - p0[0], p1[1] - p0[1]), (p2[0] - p0[0], p2[1] - p0[1]), arriba, 1.0, (x, y, z, 0), ni, ni)
        if not tapado(x, y, z, s, h, 1, 0, 0):
            p0 = Q(x + s, y + h, z); p1 = Q(x + s, y + h, z + s)
            cara(p0, (p1[0] - p0[0], p1[1] - p0[1]), (0, h * U), col, 0.64, (x, y, z, 1), ni, nh)
        if not tapado(x, y, z, s, h, 0, 0, 1):
            p0 = Q(x, y + h, z + s); p1 = Q(x + s, y + h, z + s)
            cara(p0, (p1[0] - p0[0], p1[1] - p0[1]), (0, h * U), col, 0.83, (x, y, z, 2), ni, nh)
    return im


if __name__ == "__main__":
    que, salida = sys.argv[1], sys.argv[2]
    if que == "general":
        _, cubos = cargar()
        im = dibujar(cubos, 1.6, False)
    elif que in PREFIJO:
        ind = json.load(open(os.path.join(CARP, "indice.json"), encoding="utf-8"))
        _, cubos = cargar([z["id"] for z in ind["zonas"] if z["id"].startswith(PREFIJO[que])])
        im = dibujar(cubos, float(sys.argv[3]) if len(sys.argv) > 3 else 1.6, False)
    else:
        _, cubos = cargar([que])
        im = dibujar(cubos, 6, True)
    im.save(salida)
    print(im.size)
