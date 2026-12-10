#!/usr/bin/env python3
"""Oro y mercado -> juego/datos/mercado.json

Uso:  python3 herramientas/mercado.py

- Oro: la moneda del juego. Los monstruos sueltan a veces muy poco (los normales); los minijefes y jefes, siempre
  un poco más; los de las instancias (mazmorras), el doble. El servidor lo da al validar cada derrota (junto con
  la experiencia): cantidad = base + nivel x por_nivel, al azar entre la mitad y eso.
- Mercado entre jugadores (uno solo para gatos y perros, desde el menú): se publica equipo del inventario, cartas,
  usables o materiales de la bolsa con un precio en oro; otro jugador lo compra y el oro le llega al vendedor
  aunque no esté conectado. El mercado se queda con una comisión.
"""
import json
import os

SALIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "juego", "datos", "mercado.json")

DATOS = {
    "oro": {
        "normal": {"prob": 0.25, "base": 1, "por_nivel": 0.1},       # nivel 1: 1 · nivel 75: hasta 8
        "minijefe": {"prob": 1.0, "base": 5, "por_nivel": 0.25},     # búho (10): hasta 7 · mapache espectral (78): 24
        "jefe": {"prob": 1.0, "base": 15, "por_nivel": 0.5},         # pulpo (25): hasta 27 · dragón anciano (80): 55
        "mult_mazmorra": 2.0,                                       # monstruos de instancias (cuando tengan interior)
    },
    "comision": 0.05,
    "max_publicaciones": 10,
    "precio_max": 9999999,
}


def main():
    with open(SALIDA, "w", encoding="utf-8") as f:
        json.dump(DATOS, f, ensure_ascii=False, indent=1)
    print("mercado.json listo")


if __name__ == "__main__":
    main()
