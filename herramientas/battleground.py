#!/usr/bin/env python3
"""Battleground (como en Ragnarok Online): arenas, modos, recompensa y tienda.

Uso:  python3 herramientas/battleground.py

Escribe:
- juego/datos/mundo/a_*.json  4 arenas (zonas del mundo con bando "arena", al sur de todo, fuera del mapa):
    a_bandera  Captura la bandera      a_puntos  Conquista de puntos
    a_muerte   Deathmatch por equipos  a_cristal Romper el cristal
  y las agrega a juego/datos/mundo/indice.json (sin tocar las demás zonas).
- juego/datos/battleground.json  reglas de cada modo (con las posiciones de las arenas), recompensa en monedas de
  batalla y la tienda: equipo de batalla (fuerte solo contra jugadores: "pvp" {danio %, reduccion %}) y consumibles.

Gatos contra perros, mínimo 3 por equipo (solo jugadores reales). Lo juega el servidor
(servidor/modulos/gatos_vs_perros.lua) y lo muestra el cliente (juego3d/battleground/).
"""
import json
import os

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MUNDO = os.path.join(RAIZ, "juego", "datos", "mundo")
SALIDA = os.path.join(RAIZ, "juego", "datos", "battleground.json")
EQUIPO = os.path.join(RAIZ, "juego", "datos", "equipo.json")

C = 3                       # lado de una celda (cubo grande) en bloques
SUELO_Y = 9                 # altura de la superficie de las arenas (cubos en y = 0, 3, 6)
OZ = 1050                   # todas las arenas van al sur del mundo (el mundo llega hasta z ~ 774)
MAR = 4                     # celdas de agua alrededor (solo se ven: el muro no deja salir)

PIEDRA = (150, 148, 158)
PIEDRA_2 = (138, 136, 147)
TIERRA = (112, 98, 86)
MURO = (92, 90, 104)
MURO_TOPE = (122, 120, 134)
AGUA = (66, 140, 210)
GATOS = (232, 150, 72)
PERROS = (82, 140, 226)
ORO = (226, 192, 92)

MIN_EQUIPO = 3
MAX_EQUIPO = 10
DURACION = 600              # segundos de partida (a los 10 min gana quien va arriba)
PREPARACION = 10            # segundos al empezar sin daño (en la base)
REAPARECE = 5               # segundos de KO
RECOMPENSA = {"gana": 10, "empate": 6, "pierde": 4}


class Arena:
    def __init__(self, id_, nombre, ox, ancho, largo):
        self.id, self.nombre, self.ox, self.oz = id_, nombre, ox, OZ
        self.w, self.l = ancho, largo                 # en celdas
        self.alto = {}                                # celda -> muro de n cubos sobre el suelo
        self.color = {}                               # celda -> color del suelo
        self.luces = []

    def bloque(self, cx, cz):
        """Centro de una celda en bloques del mundo."""
        return self.ox + cx * C + 1.5, self.oz + cz * C + 1.5

    def muro(self, x0, z0, x1, z1, n=2):
        for cx in range(x0, x1 + 1):
            for cz in range(z0, z1 + 1):
                self.alto[(cx, cz)] = n

    def piso(self, x0, z0, x1, z1, color):
        for cx in range(x0, x1 + 1):
            for cz in range(z0, z1 + 1):
                self.color[(cx, cz)] = color

    def circulo(self, cx, cz, r, color):
        for x in range(cx - r, cx + r + 1):
            for z in range(cz - r, cz + r + 1):
                if (x - cx) ** 2 + (z - cz) ** 2 <= r * r + r:
                    self.color[(x, z)] = color

    def antorcha(self, cx, cz, color=(255, 200, 120)):
        x, z = self.bloque(cx, cz)
        self.luces.append([x, SUELO_Y + 3.5, z, color[0], color[1], color[2], 5.0])

    def zona(self):
        cubos = []
        for cx in range(-MAR, self.w + MAR):
            for cz in range(-MAR, self.l + MAR):
                x, z = self.ox + cx * C, self.oz + cz * C
                if not (0 <= cx < self.w and 0 <= cz < self.l):
                    cubos += [x, 0, z, C, *AGUA, 1]
                    continue
                borde = cx in (0, self.w - 1) or cz in (0, self.l - 1)
                cubos += [x, 0, z, C, *TIERRA, 0]
                cubos += [x, 3, z, C, *TIERRA, 0]
                piso = self.color.get((cx, cz), PIEDRA if (cx + cz) % 2 == 0 else PIEDRA_2)
                cubos += [x, 6, z, C, *piso, 0]
                n = 3 if borde else self.alto.get((cx, cz), 0)
                for k in range(n):
                    tope = k == n - 1
                    r, g, b = MURO
                    flags = 0
                    if tope:                                     # cara de arriba más clara
                        tr, tg, tb = MURO_TOPE
                        flags = 4 * (tr << 16 | tg << 8 | tb)
                    cubos += [x, SUELO_Y + 3 * k, z, C, r, g, b, flags]
        return {"id": self.id, "nombre": self.nombre, "nivel": "Battleground", "bando": "arena",
                "origen": {"x": self.ox - MAR * C, "z": self.oz - MAR * C},
                "ancho": (self.w + 2 * MAR) * C, "largo": (self.l + 2 * MAR) * C, "escala": C,
                "cubos": cubos, "losas": [], "luces": self.luces, "objetos": [], "uniones": [], "aparicion": {}}

    def punto(self, cx, cz):
        x, z = self.bloque(cx, cz)
        return {"x": x, "y": SUELO_Y, "z": z}


def bases(a, zg, zp, cx_g, cx_p, ancho=3):
    """Base de cada bando: piso de su color y antorchas. Devuelve {gatos: punto, perros: punto}."""
    a.piso(cx_g - ancho, zg - ancho, cx_g + ancho, zg + ancho, GATOS)
    a.piso(cx_p - ancho, zp - ancho, cx_p + ancho, zp + ancho, PERROS)
    for dz in (-ancho - 1, ancho + 1):
        a.antorcha(cx_g, zg + dz, (255, 180, 100))
        a.antorcha(cx_p, zp + dz, (140, 190, 255))
    return {"gatos": a.punto(cx_g, zg), "perros": a.punto(cx_p, zp)}


def simetrico(a, lista):
    """Muros simétricos (izquierda-derecha) para que ningún bando tenga ventaja."""
    for (x0, z0, x1, z1, n) in lista:
        a.muro(x0, z0, x1, z1, n)
        a.muro(a.w - 1 - x1, z0, a.w - 1 - x0, z1, n)


def arena_bandera():
    a = Arena("a_bandera", "Valle de las Banderas", 60, 50, 26)
    b = bases(a, 13, 13, 4, 45)
    simetrico(a, [(10, 4, 10, 10, 2), (10, 16, 10, 21, 2), (16, 9, 18, 10, 1), (16, 16, 18, 17, 1), (22, 1, 22, 6, 2),
                  (22, 20, 22, 24, 2)])
    a.muro(24, 11, 25, 15, 1)                       # al centro
    banderas = {"gatos": a.punto(7, 13), "perros": a.punto(42, 13)}
    for bando, p in banderas.items():
        cx = 7 if bando == "gatos" else 42
        a.circulo(cx, 13, 1, ORO)
    return a, {"nombre": "Captura la bandera", "zona": a.id, "bases": b, "banderas": banderas, "radio": 2.5,
               "capturas": 3, "vuelve_sola": 30,
               "texto": "Roba la bandera del otro equipo y llévala a la tuya. Gana el primero en 3 capturas."}


def arena_puntos():
    a = Arena("a_puntos", "Llanura de los Tres Altares", 300, 44, 44)
    b = bases(a, 22, 22, 4, 39)
    pts = []
    for i, (cx, cz, n) in enumerate([(22, 8, "Altar del Norte"), (22, 22, "Altar del Centro"), (22, 36, "Altar del Sur")]):
        a.circulo(cx, cz, 2, ORO)
        a.antorcha(cx + 3, cz, (255, 230, 150))
        a.antorcha(cx - 3, cz, (255, 230, 150))
        p = a.punto(cx, cz)
        p.update(id=["norte", "centro", "sur"][i], nombre=n)
        pts.append(p)
    simetrico(a, [(12, 14, 13, 16, 2), (12, 28, 13, 30, 2), (16, 2, 16, 5, 2), (16, 39, 16, 42, 2), (9, 21, 9, 23, 1)])
    a.muro(21, 15, 23, 15, 1)
    a.muro(21, 29, 23, 29, 1)
    return a, {"nombre": "Conquista de puntos", "zona": a.id, "bases": b, "puntos": pts, "radio": 6.0,
               "captura": 5, "cada": 2, "meta": 150,
               "texto": "Párate en los altares para tomarlos (solo tu equipo). Cada altar tuyo suma puntos. "
                        "Gana el primero en 150."}


def arena_muerte():
    a = Arena("a_muerte", "Foso de la Pelea", 540, 36, 36)
    b = bases(a, 18, 18, 4, 31)
    simetrico(a, [(10, 10, 11, 11, 2), (10, 24, 11, 25, 2), (14, 17, 14, 19, 1), (8, 4, 8, 6, 2), (8, 29, 8, 31, 2)])
    a.muro(17, 8, 18, 9, 2)
    a.muro(17, 26, 18, 27, 2)
    a.circulo(18, 18, 2, ORO)
    return a, {"nombre": "Deathmatch por equipos", "zona": a.id, "bases": b, "meta": 30,
               "texto": "Derrota a los del otro bando. Gana el primer equipo en 30 derrotas."}


def arena_cristal():
    a = Arena("a_cristal", "Paso de los Cristales", 780, 52, 24)
    b = bases(a, 12, 12, 3, 48, ancho=2)
    simetrico(a, [(12, 7, 21, 7, 2), (12, 16, 21, 16, 2), (16, 10, 17, 13, 1), (7, 1, 7, 4, 2), (7, 19, 7, 22, 2)])
    a.muro(25, 3, 26, 9, 1)
    a.muro(25, 14, 26, 20, 1)
    cristales = {"gatos": a.punto(8, 12), "perros": a.punto(43, 12)}
    a.circulo(8, 12, 1, GATOS)
    a.circulo(43, 12, 1, PERROS)
    return a, {"nombre": "Romper el cristal", "zona": a.id, "bases": b, "cristales": cristales, "vida": 8000,
               "alcance": 3.5,
               "texto": "Defiende tu cristal y rompe el del otro equipo con tu ataque básico. Gana quien lo rompa primero."}


# ------------------------------------------------------------------ tienda

NIVELES_PVP = [(1, 10, "de cadete"), (2, 30, "de veterano"), (3, 50, "de campeón"), (4, 70, "de leyenda")]
PRECIO = {"casco": 20, "armadura": 30, "pantalones": 25, "zapatos": 20, "arma": 35}


def tienda():
    eq = json.load(open(EQUIPO, encoding="utf-8"))
    bases_eq = {}
    for o in eq["objetos"]:
        if o["rareza"] == "normal":
            bases_eq[o["id"].rsplit("_", 1)[0]] = o
    piezas = []
    for k, nivel, apodo in NIVELES_PVP:
        for base_id, o in bases_eq.items():
            nombre = o["nombre"].rsplit(" de ", 1)[0]
            f = 1.0 + 0.9 * k                                # bonos normales como una pieza superior de su nivel
            bonos = {s: max(1, int(round(v * f))) for s, v in o["bonos"].items()}
            pvp = {"danio": 4 * k} if o["slot"] == "arma" else {"reduccion": 2 * k}
            texto = ("+%d%% de daño contra jugadores" % pvp["danio"]) if "danio" in pvp else \
                    ("−%d%% de daño recibido de jugadores" % pvp["reduccion"])
            piezas.append({"id": f"bg{k}_{base_id}", "nombre": f"{nombre} {apodo}", "slot": o["slot"],
                           "rareza": "epico", "estilo": o.get("estilo", ""), "razas": o["razas"], "nivel": nivel,
                           "bonos": bonos, "pvp": pvp, "texto_pvp": texto, "precio": PRECIO[o["slot"]] * k,
                           "batalla": k})
    usables = [
        {"id": "pocion_bg_1", "tipo": "usable", "efecto": "curar", "valor": 0.30, "espera": 10.0, "tramo": 0,
         "nombre": "Poción de batalla", "texto": "Cura el 30% de tu vida (también en el PvP).", "color": "#ff7a5a",
         "precio": 2},
        {"id": "pocion_bg_2", "tipo": "usable", "efecto": "curar", "valor": 0.45, "espera": 10.0, "tramo": 0,
         "nombre": "Poción de batalla grande", "texto": "Cura el 45% de tu vida (también en el PvP).",
         "color": "#ff5a4a", "precio": 4},
        {"id": "pocion_bg_3", "tipo": "usable", "efecto": "curar", "valor": 0.60, "espera": 10.0, "tramo": 0,
         "nombre": "Elixir de batalla", "texto": "Cura el 60% de tu vida (también en el PvP).", "color": "#ff3a6a",
         "precio": 7},
    ]
    vende = [{"id": "pergamino_regreso", "precio": 3}]
    return piezas, usables, vende


def main():
    modos = {}
    zonas = []
    for fn, clave in [(arena_bandera, "bandera"), (arena_puntos, "puntos"), (arena_muerte, "muerte"),
                      (arena_cristal, "cristal")]:
        a, reglas = fn()
        modos[clave] = reglas
        z = a.zona()
        with open(os.path.join(MUNDO, a.id + ".json"), "w", encoding="utf-8") as f:
            json.dump(z, f, ensure_ascii=False, separators=(",", ":"))
        zonas.append(z)
    ruta = os.path.join(MUNDO, "indice.json")
    indice = json.load(open(ruta, encoding="utf-8"))
    indice["zonas"] = [z for z in indice["zonas"] if not str(z["id"]).startswith("a_")]
    for z in zonas:
        indice["zonas"].append({"id": z["id"], "archivo": z["id"] + ".json", "nombre": z["nombre"], "nivel": z["nivel"],
                                "bando": "arena", "origen": z["origen"], "ancho": z["ancho"], "largo": z["largo"]})
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump(indice, f, ensure_ascii=False, indent=1)
    piezas, usables, vende = tienda()
    datos = {"min_equipo": MIN_EQUIPO, "max_equipo": MAX_EQUIPO, "duracion": DURACION, "preparacion": PREPARACION,
             "reaparece": REAPARECE, "recompensa": RECOMPENSA, "modos": modos,
             "orden": ["bandera", "puntos", "muerte", "cristal"],
             "piezas": piezas, "usables": usables, "vende": vende}
    with open(SALIDA, "w", encoding="utf-8") as f:
        json.dump(datos, f, ensure_ascii=False, indent=1)
    print(f"battleground: {len(modos)} modos, {len(piezas)} piezas de batalla, {len(usables)} consumibles; arenas: "
          + ", ".join(f"{z['id']} ({z['ancho']}x{z['largo']})" for z in zonas))


if __name__ == "__main__":
    main()
