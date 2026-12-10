#!/usr/bin/env python3
"""Forja: materiales, usables, equipo por tramo y recetas -> juego/datos/forja.json

Uso:  python3 herramientas/forja.py

Los monstruos ya no sueltan equipo listo: sueltan materiales de su tramo (y a veces usables). Con los materiales,
cualquier personaje forja desde el menú las piezas de su raza para cada tramo de 10 niveles (8 tramos, hasta el 80).

- Tramo t (1..8): niveles 10(t-1)..10t; las piezas piden nivel max(1, 10(t-1)). Monstruo de nivel n -> tramo
  1 + (n-1)//10 (n=1..10 -> 1, 11..20 -> 2, ...).
- Por tramo, 4 materiales:
    comun_a, comun_b  monstruos normales del tramo
    esencia           minijefes y jefes del tramo (y rara vez los normales, para tramos sin jefes)
    nucleo            jefes del tramo (y rara vez minijefes y normales)
- La rareza depende de la receta: normal y superior solo con comunes; épico pide esencias; legendario esencias y un
  núcleo.
- Las piezas salen de juego/datos/equipo.json (de otro dueño: este script solo lo lee): mismo slot, estilo, razas y
  modelo 3D según la rareza; los bonos se escalan por tramo y rareza.
- Usables: poción de vida por tramo (cura un % de la vida máxima, más por tramo) y pergamino de regreso (a la base).
"""
import json
import math
import os
import re

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
EQUIPO = os.path.join(RAIZ, "juego", "datos", "equipo.json")
SALIDA = os.path.join(RAIZ, "juego", "datos", "forja.json")

TRAMOS = 8
RAREZAS = ["normal", "superior", "epico", "legendario"]

# por tramo: (metal para el nombre de las piezas, común A, común B)
TRAMO = [
    ("de cobre",     "Pepita de cobre",       "Cuero suave"),
    ("de hierro",    "Mineral de hierro",     "Cuero curtido"),
    ("de acero",     "Lingote de acero",      "Piel escamosa"),
    ("de plata",     "Mineral de plata",      "Seda plateada"),
    ("de oro",       "Pepita de oro",         "Lana dorada"),
    ("de mitril",    "Mineral de mitril",     "Fibra de mitril"),
    ("de obsidiana", "Esquirla de obsidiana", "Tela de ceniza"),
    ("estelar",      "Fragmento estelar",     "Hilo de estrellas"),
]
METAL_CORTO = ["cobre", "hierro", "acero", "plata", "oro", "mitril", "obsidiana", "estrellas"]

# cuánto pesa cada slot en la receta (la armadura y el arma piden más)
PESO_SLOT = {"casco": 1.0, "armadura": 1.5, "pantalones": 1.2, "zapatos": 1.0, "arma": 1.5}
# receta base (slot de peso 1): comunes A, comunes B, esencias, núcleos
RECETA_RAREZA = {
    "normal":     (4, 2, 0, 0),
    "superior":   (9, 5, 0, 0),
    "epico":      (12, 7, 2, 0),
    "legendario": (16, 9, 3, 1),
}
MULT_RAREZA = {"normal": 1.0, "superior": 1.4, "epico": 1.8, "legendario": 2.4}
COLOR_TRAMO = ["#c27a48", "#9aa3ad", "#c9d3dc", "#e6e9ee", "#f2c94c", "#7fe3d6", "#6b4f8c", "#ffd9fb"]

# botín (probabilidades por derrota)
BOTIN = {
    "normal":   {"comun": 0.6, "comun_extra": 0.15, "esencia": 0.02, "nucleo": 0.003},
    "minijefe": {"comun": 1.0, "comun_extra": 1.0, "esencia": 1.0, "nucleo": 0.25},
    "jefe":     {"comun": 1.0, "comun_extra": 1.0, "esencia": 1.0, "nucleo": 1.0},
}
# usables: poción del tramo del monstruo; pergamino de cualquier monstruo
BOTIN_USABLES = {
    "normal":   {"pocion": 0.08, "pergamino": 0.02},
    "minijefe": {"pocion": 0.6, "pergamino": 0.25},
    "jefe":     {"pocion": 1.0, "pergamino": 0.5},
}
POCION_CURA = [0.25, 0.30, 0.35, 0.40, 0.45, 0.50, 0.55, 0.60]     # fracción de la vida máxima
POCION_ESPERA = 10.0                                                 # segundos entre pociones
PILA_MAX = 999


def romano(n):
    return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"][n - 1]


def sustantivo(nombre):
    """'Yelmo de hierro' -> 'Yelmo'; 'Capucha de lino' -> 'Capucha'; 'Maza y escudo de hierro' -> 'Maza y escudo'."""
    return re.sub(r"\s+de\s+\S+$", "", nombre)


def main():
    eq = json.load(open(EQUIPO, encoding="utf-8"))
    bases = {}
    for o in eq["objetos"]:
        if o["rareza"] == "normal":
            bases[o["id"].rsplit("_", 1)[0]] = o

    materiales = []
    for t in range(1, TRAMOS + 1):
        metal, a, b = TRAMO[t - 1]
        mc = METAL_CORTO[t - 1]
        materiales += [
            {"id": f"mat_{t}_a", "nombre": a, "tramo": t, "clase": "comun",
             "texto": f"Material común del tramo {t} (niveles {10 * (t - 1)}–{10 * t})."},
            {"id": f"mat_{t}_b", "nombre": b, "tramo": t, "clase": "comun",
             "texto": f"Material común del tramo {t} (niveles {10 * (t - 1)}–{10 * t})."},
            {"id": f"mat_{t}_esencia", "nombre": f"Esencia de {mc}", "tramo": t, "clase": "esencia",
             "texto": "La sueltan minijefes y jefes. Para piezas épicas y legendarias."},
            {"id": f"mat_{t}_nucleo", "nombre": f"Núcleo de {mc}", "tramo": t, "clase": "nucleo",
             "texto": "Lo sueltan los jefes. Para piezas legendarias."},
        ]
    for m in materiales:
        m["tipo"] = "material"
        m["color"] = COLOR_TRAMO[m["tramo"] - 1]

    usables = [{"id": f"pocion_{t}", "tipo": "usable", "efecto": "curar", "valor": POCION_CURA[t - 1],
                "espera": POCION_ESPERA, "tramo": t, "nombre": f"Poción de vida {romano(t)}",
                "texto": f"Cura el {int(round(POCION_CURA[t - 1] * 100))}% de tu vida.",
                "color": "#e0455a"} for t in range(1, TRAMOS + 1)]
    usables.append({"id": "pergamino_regreso", "tipo": "usable", "efecto": "regreso", "valor": 0, "espera": 3.0,
                    "tramo": 0, "nombre": "Pergamino de regreso", "texto": "Te lleva a la base de tu bando.",
                    "color": "#d9c48a"})

    piezas = []
    for t in range(1, TRAMOS + 1):
        metal = TRAMO[t - 1][0]
        nivel = max(1, 10 * (t - 1))
        for base_id, o in bases.items():
            peso = PESO_SLOT[o["slot"]]
            for r in RAREZAS:
                f = (0.5 + 0.5 * t) * MULT_RAREZA[r]
                bonos = {k: max(1, int(round(v * f))) for k, v in o["bonos"].items()}
                ca, cb, es, nu = RECETA_RAREZA[r]
                receta = {f"mat_{t}_a": max(1, int(math.ceil(ca * peso))),
                          f"mat_{t}_b": max(1, int(math.ceil(cb * peso)))}
                if es:
                    receta[f"mat_{t}_esencia"] = int(math.ceil(es * peso))
                if nu:
                    receta[f"mat_{t}_nucleo"] = nu
                piezas.append({"id": f"f{t}_{base_id}_{r}", "nombre": f"{sustantivo(o['nombre'])} {metal}",
                               "slot": o["slot"], "rareza": r, "estilo": o.get("estilo", ""), "razas": o["razas"],
                               "nivel": nivel, "tramo": t, "bonos": bonos, "receta": receta})

    datos = {
        "tramos": [{"tramo": t, "desde": 10 * (t - 1), "hasta": 10 * t, "nivel": max(1, 10 * (t - 1)),
                    "nombre": TRAMO[t - 1][0].replace("de ", "").capitalize(), "color": COLOR_TRAMO[t - 1]}
                   for t in range(1, TRAMOS + 1)],
        "materiales": materiales,
        "usables": usables,
        "piezas": piezas,
        "botin": BOTIN,
        "botin_usables": BOTIN_USABLES,
        "pila_max": PILA_MAX,
    }
    with open(SALIDA, "w", encoding="utf-8") as f:
        json.dump(datos, f, ensure_ascii=False, indent=1)
    print(f"forja.json: {len(materiales)} materiales, {len(usables)} usables, {len(piezas)} piezas "
          f"({len(bases)} bases x {TRAMOS} tramos x {len(RAREZAS)} rarezas)")


if __name__ == "__main__":
    main()
