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
- Cartas: una por monstruo (todos con la misma probabilidad, PROB_CARTA). Se ponen en las ranuras de las piezas
  (según la rareza: RANURAS) que digan en "pieza" ("cualquiera" = en cualquier slot). Las de jefe valen una sola vez
  en todo el equipo; sacar una carta de una pieza la rompe. Efectos (claves de "efectos"):
    stats {stat: n}          puntos de stat
    vida, mana, velocidad, vel_ataque, poder, danio, recibido, critico_danio   % (recibido es negativo)
    salto                    bloques
    materiales, pociones, exp, cura_pociones   % de botín, de experiencia y de curación de pociones
    proc {estado, prob, dur, valor}   al golpear: estado al objetivo (valor: % o fracción del poder para daño)
    rayo {prob, saltos, factor}       al golpear: rayo a otros cercanos (factor del golpe)
    robo_vida, contra_control, noche, espinas, esquivar   fracciones
    invisible {prob, dur}    al recibir un golpe
    escudo {umbral, pct, espera}   al bajar del umbral de vida: escudo de pct de la vida máxima
    inmune [estados]         no le entran esos estados
    duracion {estado: mult}  los estados sobre ti duran mult
    regeneracion             multiplica la regeneración de vida
    quemado_doble            tus quemaduras duran el doble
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

PROB_CARTA = 0.0001                          # 0,01% por derrota, igual para todos (también minijefes y jefes)
RANURAS = {"normal": 1, "superior": 1, "epico": 2, "legendario": 3}

# monstruo -> (pieza, efectos, texto)
CARTAS = {
    "raton_ladron": ("cualquiera", {"materiales": 5}, "+5% de materiales al derrotar monstruos"),
    "ardilla_bellotera": ("cualquiera", {"exp": 5}, "+5% de experiencia de monstruos"),
    "cuervo": ("casco", {"stats": {"critico": 2}}, "+2 Crítico"),
    "erizo": ("armadura", {"espinas": 0.05}, "Devuelve el 5% del daño cuerpo a cuerpo recibido"),
    "rata_granero": ("zapatos", {"velocidad": 3}, "+3% de velocidad de movimiento"),
    "buho": ("casco", {"stats": {"habilidad": 4}, "mana": 5}, "+4 Habilidad y +5% de maná máximo"),
    "mapache": ("cualquiera", {"pociones": 10}, "+10% de probabilidad de que caigan pociones"),
    "gallo_bravo": ("arma", {"vel_ataque": 6}, "+6% de velocidad de ataque"),
    "cangrejo": ("armadura", {"stats": {"defensa": 4}}, "+4 Defensa"),
    "sapo": ("arma", {"proc": {"estado": "veneno", "prob": 0.05, "dur": 4.0, "valor": 0.3}}, "5% de envenenar al golpear"),
    "gaviota": ("zapatos", {"stats": {"agilidad": 4}}, "+4 Agilidad"),
    "pulga_gigante": ("arma", {"proc": {"estado": "pulgas", "prob": 0.06, "dur": 3.0, "valor": 20}},
                      "6% de llenar de pulgas: el enemigo ataca un 20% más lento durante 3 s"),
    "pulpo": ("arma", {"proc": {"estado": "cegado", "prob": 0.08, "dur": 3.0, "valor": 30}},
              "8% de cegar: el enemigo falla el 30% de sus golpes durante 3 s"),
    "caracol_barro": ("pantalones", {"duracion": {"frenado": 0.8, "enredado": 0.8}},
                      "−20% de duración de frenado y enredado sobre ti"),
    "cocodrilo": ("arma", {"proc": {"estado": "derribado", "prob": 0.06, "dur": 1.0, "valor": 0}}, "6% de derribar durante 1 s"),
    "cabra_montes": ("zapatos", {"salto": 0.5}, "+0,5 bloques de salto"),
    "oso_nieves": ("armadura", {"vida": 6}, "+6% de vida máxima"),
    "escorpion": ("arma", {"proc": {"estado": "veneno", "prob": 0.06, "dur": 4.0, "valor": 0.45}},
                  "6% de envenenar (más fuerte que el del Sapo)"),
    "dragon_esmeralda": ("armadura", {"escudo": {"umbral": 0.3, "pct": 0.15, "espera": 60.0}},
                         "Al bajar del 30% de vida, un escudo que absorbe el 15% de tu vida (cada 60 s)"),
    "murcielago": ("arma", {"robo_vida": 0.03}, "Robas el 3% del daño que haces como vida"),
    "salamandra_lava": ("arma", {"proc": {"estado": "quemado", "prob": 0.06, "dur": 3.0, "valor": 0.4}}, "6% de quemar"),
    "dragon_fuego": ("arma", {"poder": 8}, "+8% de daño de habilidades"),
    "cangrejo_gigante": ("armadura", {"recibido": -5}, "−5% de daño recibido"),
    "rata_ruinas": ("cualquiera", {"cura_pociones": 10}, "Las pociones curan un 10% más"),
    "gaviota_marina": ("arma", {"vel_ataque": 8}, "+8% de velocidad de ataque"),
    "murcielago_cripta": ("casco", {"noche": 0.08}, "+8% de daño de noche"),
    "sapo_venenoso": ("arma", {"proc": {"estado": "veneno", "prob": 0.08, "dur": 4.0, "valor": 0.6}}, "8% de envenenar fuerte"),
    "rata_desierto": ("pantalones", {"stats": {"agilidad": 6}}, "+6 Agilidad"),
    "escorpion_antiguo": ("armadura", {"inmune": ["veneno"]}, "Inmune al veneno"),
    "pulga_selva": ("arma", {"proc": {"estado": "pulgas", "prob": 0.08, "dur": 3.0, "valor": 30}},
                    "8% de pulgas: el enemigo ataca un 30% más lento"),
    "escorpion_desierto": ("arma", {"stats": {"critico": 6}, "critico_danio": 10},
                           "+6 Crítico y los críticos hacen un 10% más de daño"),
    "buho_del_rey": ("casco", {"poder": 10}, "+10% de poder de habilidades (daño y curación)"),
    "cabra_hielo": ("arma", {"proc": {"estado": "frenado", "prob": 0.06, "dur": 2.0, "valor": 30}},
                    "6% de frenar al enemigo un 30% durante 2 s"),
    "caiman": ("arma", {"contra_control": 0.12}, "+12% de daño a enemigos frenados, enredados o derribados"),
    "gaviota_tormenta": ("zapatos", {"velocidad": 8}, "+8% de velocidad de movimiento"),
    "lagarto_arena": ("armadura", {"esquivar": 0.08}, "8% de esquivar golpes"),
    "oso_glacial": ("armadura", {"vida": 10}, "+10% de vida máxima"),
    "dragon_esmeralda_anciano": ("armadura", {"regeneracion": 2.0}, "Regeneras vida al doble de rápido"),
    "carnero_rayo": ("arma", {"proc": {"estado": "aturdido", "prob": 0.05, "dur": 1.0, "valor": 0}}, "5% de aturdir durante 1 s"),
    "murcielago_electrico": ("arma", {"rayo": {"prob": 0.1, "saltos": 2, "factor": 0.5}},
                             "10% de lanzar un rayo que salta a 2 enemigos cercanos"),
    "buho_nival": ("arma", {"proc": {"estado": "congelado", "prob": 0.08, "dur": 1.5, "valor": 0}}, "8% de congelar durante 1,5 s"),
    "salamandra_ignea": ("armadura", {"inmune": ["quemado"]}, "Inmune a quemado"),
    "murcielago_sombrio": ("arma", {"robo_vida": 0.06}, "Robas el 6% del daño que haces como vida"),
    "cuervo_sombras": ("casco", {"inmune": ["cegado", "eclipsado"]}, "Inmune a cegado y eclipsado"),
    "escorpion_magma": ("arma", {"proc": {"estado": "quemado", "prob": 0.08, "dur": 3.0, "valor": 0.7}}, "8% de quemar fuerte"),
    "mapache_espectral": ("zapatos", {"invisible": {"prob": 0.05, "dur": 2.0}},
                          "Al recibir un golpe, 5% de volverte invisible durante 2 s"),
    "dragon_fuego_anciano": ("arma", {"danio": 15, "quemado_doble": True}, "+15% de todo tu daño y tus quemaduras duran el doble"),
}
MONSTRUOS = os.path.join(RAIZ, "juego", "datos", "monstruos.json")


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

    mons = {m["id"]: m for m in json.load(open(MONSTRUOS, encoding="utf-8"))["monstruos"]}
    faltan = sorted(set(mons) - set(CARTAS))
    assert not faltan, f"monstruos sin carta: {faltan}"
    cartas = []
    for mid, m in sorted(mons.items(), key=lambda kv: (kv[1]["nivel"], kv[0])):
        pieza, efectos, texto = CARTAS[mid]
        cartas.append({"id": "carta_" + mid, "tipo": "carta", "monstruo": mid, "nombre": "Carta de " + m["nombre"],
                       "tramo": 1 + (int(m["nivel"]) - 1) // 10, "nivel": m["nivel"], "rango": m.get("rango", "normal"),
                       "jefe": m.get("rango") == "jefe", "pieza": pieza, "efectos": efectos, "texto": texto,
                       "color": "#f0b8ff" if m.get("rango") == "jefe" else "#9fd8ff" if m.get("rango") == "minijefe" else "#e8e0c8"})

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
        "cartas": cartas,
        "prob_carta": PROB_CARTA,
        "ranuras": RANURAS,
    }
    with open(SALIDA, "w", encoding="utf-8") as f:
        json.dump(datos, f, ensure_ascii=False, indent=1)
    print(f"forja.json: {len(materiales)} materiales, {len(usables)} usables, {len(cartas)} cartas, {len(piezas)} piezas "
          f"({len(bases)} bases x {TRAMOS} tramos x {len(RAREZAS)} rarezas)")


if __name__ == "__main__":
    main()
