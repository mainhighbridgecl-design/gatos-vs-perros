"""Íconos del Brujo (Labrador): habilidad_<icono>.png (redondo) y pasiva_<icono>.png (hexágono) para
maldicion, piedra, espiritu y alma, con el mismo marco y brillo que los existentes (se toma el marco de *_hueso.png).

python3 herramientas/iconos_brujo.py
"""
import math, os
from PIL import Image, ImageDraw

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HUD = os.path.join(RAIZ, "arte", "hud")
BASE_VIEJA = (140, 110, 80)        # color del fondo de *_hueso.png
CONTORNO = (40, 30, 40)
ORO_MARCO = (232, 184, 74)

ICONOS = {
    "maldicion": (92, 44, 120),
    "piedra": (104, 104, 112),
    "espiritu": (36, 92, 112),
    "alma": (58, 34, 82),
}


def _cerca(c, d, tol):
    return all(abs(a - b) <= tol for a, b in zip(c, d))


def _nuevo_fondo(plantilla, color):
    """Cambia el fondo café por `color` conservando el brillo (las zonas más claras) y borra el símbolo viejo.
    El interior se busca rellenando desde el centro hasta el borde dorado (sirve para el círculo y el hexágono)."""
    im = plantilla.copy()
    px = im.load()
    w, h = im.size
    pts = [(x, y) for y in range(h) for x in range(w) if _cerca(px[x, y][:3], BASE_VIEJA, 6) and px[x, y][3] > 0]
    cx = (min(p[0] for p in pts) + max(p[0] for p in pts)) / 2
    cy = (min(p[1] for p in pts) + max(p[1] for p in pts)) / 2
    r_int = (max(p[0] for p in pts) - min(p[0] for p in pts)) / 2
    dentro, pila = set(), [(int(cx), int(cy))]
    while pila:
        x, y = pila.pop()
        if (x, y) in dentro or not (0 <= x < w and 0 <= y < h):
            continue
        r, g, b, a = px[x, y]
        if a == 0 or _cerca((r, g, b), ORO_MARCO, 45):
            continue
        dentro.add((x, y))
        pila += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    for (x, y) in dentro:
        r, g, b, a = px[x, y]
        lum = (r + g + b) / max(1, sum(BASE_VIEJA))
        if _cerca((r, g, b), BASE_VIEJA, 40) or (r > g > b and 1.0 < lum < 1.5):
            f = min(1.45, max(0.6, lum))
            px[x, y] = tuple(min(255, int(c * f)) for c in color) + (a,)
        else:
            px[x, y] = color + (a,)         # el símbolo viejo
    return im, (cx, cy), r_int


def _poli(d, pts, relleno, grosor):
    d.polygon(pts, fill=relleno, outline=CONTORNO)
    d.line(pts + [pts[0]], fill=CONTORNO, width=grosor, joint="curve")


def simbolo(d, nombre, c, s):
    """Dibuja el símbolo centrado en c con tamaño s (radio aprox.)."""
    x, y = c
    g = max(2, int(s / 9))
    if nombre == "maldicion":                       # ojo maldito: almendra verde con pupila de gato
        pts = [(x - s, y), (x - s * 0.5, y - s * 0.55), (x + s * 0.5, y - s * 0.55), (x + s, y), (x + s * 0.5, y + s * 0.55), (x - s * 0.5, y + s * 0.55)]
        _poli(d, pts, (120, 255, 150), g)
        d.ellipse([x - s * 0.42, y - s * 0.42, x + s * 0.42, y + s * 0.42], fill=(150, 70, 200), outline=CONTORNO, width=g)
        d.rectangle([x - s * 0.09, y - s * 0.34, x + s * 0.09, y + s * 0.34], fill=CONTORNO)
    elif nombre == "piedra":                        # roca con grietas
        pts = [(x - s * 0.9, y + s * 0.6), (x - s * 0.75, y - s * 0.2), (x - s * 0.3, y - s * 0.75), (x + s * 0.4, y - s * 0.7),
               (x + s * 0.9, y - s * 0.1), (x + s * 0.8, y + s * 0.6)]
        _poli(d, pts, (196, 196, 202), g)
        d.polygon([(x - s * 0.3, y - s * 0.75), (x + s * 0.4, y - s * 0.7), (x + s * 0.1, y - s * 0.35), (x - s * 0.4, y - s * 0.4)], fill=(232, 232, 236))
        d.line([(x - s * 0.1, y - s * 0.6), (x + s * 0.05, y - s * 0.1), (x - s * 0.25, y + s * 0.25), (x - s * 0.05, y + s * 0.6)], fill=CONTORNO, width=g)
        d.line([(x + s * 0.05, y - s * 0.1), (x + s * 0.5, y + s * 0.1)], fill=CONTORNO, width=g)
    elif nombre == "espiritu":                      # fantasma celeste con ojos verdes
        pts = [(x - s * 0.65, y + s * 0.8), (x - s * 0.65, y - s * 0.2)]
        for k in range(1, 12):
            a = math.pi + math.pi * k / 12
            pts.append((x + math.cos(a) * s * 0.65, y - s * 0.2 + math.sin(a) * s * 0.65))
        pts += [(x + s * 0.65, y - s * 0.2), (x + s * 0.65, y + s * 0.8), (x + s * 0.32, y + s * 0.5), (x, y + s * 0.8), (x - s * 0.32, y + s * 0.5)]
        _poli(d, pts, (200, 240, 255), g)
        for ox in (-0.25, 0.25):
            d.ellipse([x + s * (ox - 0.13), y - s * 0.3, x + s * (ox + 0.13), y], fill=(80, 220, 110), outline=CONTORNO, width=max(1, g // 2))
    elif nombre == "alma":                          # llama de alma verde
        pts = [(x, y - s * 0.95), (x + s * 0.3, y - s * 0.45), (x + s * 0.55, y - s * 0.6), (x + s * 0.65, y + s * 0.1),
               (x + s * 0.45, y + s * 0.65), (x, y + s * 0.85), (x - s * 0.45, y + s * 0.65), (x - s * 0.65, y + s * 0.1),
               (x - s * 0.45, y - s * 0.35), (x - s * 0.2, y - s * 0.2)]
        _poli(d, pts, (110, 250, 140), g)
        d.ellipse([x - s * 0.3, y + s * 0.05, x + s * 0.3, y + s * 0.6], fill=(220, 255, 225))


def main():
    for tipo, escala in (("habilidad", 0.42), ("pasiva", 0.4)):
        plantilla = Image.open(os.path.join(HUD, f"{tipo}_hueso.png")).convert("RGBA")
        for nombre, color in ICONOS.items():
            im, c, r = _nuevo_fondo(plantilla, color)
            # se dibuja al doble y se reduce (bordes suaves como los existentes)
            capa = Image.new("RGBA", (im.width * 2, im.height * 2), (0, 0, 0, 0))
            simbolo(ImageDraw.Draw(capa), nombre, (c[0] * 2, c[1] * 2), r * 2 * escala * 1.6)
            capa = capa.resize(im.size, Image.LANCZOS)
            im.alpha_composite(capa)
            im.save(os.path.join(HUD, f"{tipo}_{nombre}.png"))
            print("ok", tipo, nombre)


if __name__ == "__main__":
    main()
