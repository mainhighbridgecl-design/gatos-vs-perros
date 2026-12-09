"""Plano del mundo visto desde arriba, para el minimapa y el mapa completo del HUD (tecla M).

Lee juego/datos/mundo/indice.json y las zonas (cubos y losas, el mismo formato que carga juego3d/mundo/mundo_zonas.gd)
y pinta 1 píxel por celda con el color de lo más alto de esa celda (el color "de arriba" si lo tiene), con sombra
según el desnivel (luz desde el noroeste) para que se lean los cerros, y el agua y la lava con su color.

    python3 herramientas/plano_mundo.py      ->  arte/hud/plano_mundo.png   (ancho x largo del mundo, en celdas)

Volver a correrlo cuando cambie el mundo.
"""
import json
import os

from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATOS = os.path.join(RAIZ, "juego", "datos", "mundo")
SALIDA = os.path.join(RAIZ, "arte", "hud", "plano_mundo.png")

AGUA = (60, 130, 200)
LAVA = (230, 90, 30)
FONDO = (24, 22, 30)


def color_de(r, g, b, flags):
    arriba = int(flags) >> 2
    if arriba:
        return ((arriba >> 16) & 255, (arriba >> 8) & 255, arriba & 255)
    return (int(r), int(g), int(b))


def main():
    indice = json.load(open(os.path.join(DATOS, "indice.json"), encoding="utf-8"))
    ancho = max(z["origen"]["x"] + z["ancho"] for z in indice["zonas"])
    largo = max(z["origen"]["z"] + z["largo"] for z in indice["zonas"])
    alto = [[-1.0] * ancho for _ in range(largo)]
    col = [[FONDO] * ancho for _ in range(largo)]

    def poner(x0, z0, lado, top, c):
        for z in range(max(0, z0), min(largo, z0 + lado)):
            fila_a = alto[z]
            for x in range(max(0, x0), min(ancho, x0 + lado)):
                if top >= fila_a[x]:
                    fila_a[x] = top
                    col[z][x] = c

    for zona in indice["zonas"]:
        d = json.load(open(os.path.join(DATOS, zona["archivo"]), encoding="utf-8"))
        cubos = d["cubos"]
        for i in range(0, len(cubos), 8):
            x, y, z, s, r, g, b, fl = cubos[i:i + 8]
            cl = int(fl) & 3
            if cl == 3:
                continue                       # adornos chicos (flores, piedritas): no se ven desde arriba
            c = AGUA if cl == 1 else LAVA if cl == 2 else color_de(r, g, b, fl)
            poner(int(x), int(z), max(1, int(s)), float(y) + float(s), c)
        losas = d.get("losas", [])
        for i in range(0, len(losas), 9):
            x, y, z, a, h, r, g, b, fl = losas[i:i + 9]
            cl = int(fl) & 3
            c = AGUA if cl == 1 else LAVA if cl == 2 else color_de(r, g, b, fl)
            poner(int(x), int(z), max(1, int(a)), float(y) + float(h), c)

    img = Image.new("RGB", (ancho, largo), FONDO)
    px = img.load()
    for z in range(largo):
        for x in range(ancho):
            if alto[z][x] < 0:
                continue
            r, g, b = col[z][x]
            # sombra por desnivel: luz desde el noroeste (más claro si sube hacia el sureste)
            vecino = alto[z - 1][x - 1] if z > 0 and x > 0 and alto[z - 1][x - 1] >= 0 else alto[z][x]
            luz = 1.0 + max(-0.35, min(0.35, (alto[z][x] - vecino) * 0.12))
            # un poco más claro lo alto
            luz *= 0.88 + min(0.24, alto[z][x] * 0.008)
            px[x, z] = (min(255, int(r * luz)), min(255, int(g * luz)), min(255, int(b * luz)))
    img.save(SALIDA)
    print("plano:", SALIDA, img.size)


if __name__ == "__main__":
    main()
