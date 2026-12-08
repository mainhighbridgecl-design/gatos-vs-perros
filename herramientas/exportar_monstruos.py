"""Monstruos para farmear: modelos 3D + datos de juego.

python3 herramientas/exportar_monstruos.py

- Modelos: los diseños vóxel de herramientas/monstruos_diseno.py (y el Dragón Esmeralda de
  herramientas/dragon_esmeralda.py) exportados igual que los personajes a arte3d/monstruos/<id>/modelo.glb
  (frente hacia +Z, centrado en x/z, apoyado en y = 0, 1 vóxel = 1/24 de bloque).
- Datos: juego/datos/monstruos.json con nivel (1..15), vida, ataque, velocidad, experiencia, alto del modelo,
  si es agresivo y si es mini-jefe o jefe. Los puntos de aparición los pone generar_mundo_v2.py en indice.json.
"""
import importlib.util, json, os, runpy, sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
sys.argv = sys.argv[:1]


def _cargar(nombre, archivo):
    spec = importlib.util.spec_from_file_location(nombre, os.path.join(AQUI, archivo))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


ex = _cargar("exportar_3d", "exportar_3d.py")
md = _cargar("monstruos_diseno", "monstruos_diseno.py")

# id, nombre, función del diseño, zona, nivel (1..50), rango ("normal" | "minijefe" | "jefe"), agresivo, velocidad (bloques/s)
MONSTRUOS = [
    ("raton_ladron", "Ratón ladrón", md.raton_ladron, "bosque", 1, "normal", False, 2.6),
    ("ardilla_bellotera", "Ardilla bellotera", md.ardilla_bellotera, "bosque", 3, "normal", False, 2.8),
    ("erizo", "Erizo", md.erizo, "bosque", 6, "normal", True, 1.8),
    ("buho", "Búho", md.buho, "bosque", 10, "minijefe", True, 2.2),
    ("cuervo", "Cuervo", md.cuervo, "pueblo", 5, "normal", True, 2.8),
    ("rata_granero", "Rata de granero", md.rata_granero, "pueblo", 8, "normal", True, 2.6),
    ("mapache", "Mapache", md.mapache, "pueblo", 12, "normal", True, 2.4),
    ("gallo_bravo", "Gallo bravo", md.gallo_bravo, "pueblo", 15, "minijefe", True, 2.6),
    ("sapo", "Sapo", md.sapo, "pantano", 20, "normal", True, 2.0),
    ("pulga_gigante", "Pulga gigante", md.pulga_gigante, "pantano", 24, "normal", True, 3.0),
    ("caracol_barro", "Caracol de barro", md.caracol_barro, "pantano", 27, "normal", True, 1.2),
    ("cocodrilo", "Cocodrilo", md.cocodrilo, "pantano", 30, "jefe", True, 2.0),
    ("cangrejo", "Cangrejo", md.cangrejo, "puerto", 15, "normal", True, 2.2),
    ("gaviota", "Gaviota", md.gaviota, "puerto", 20, "normal", True, 3.0),
    ("pulpo", "Pulpo", md.pulpo, "puerto", 25, "jefe", True, 1.8),
    ("cabra_montes", "Cabra montés", md.cabra_montes, "montana", 30, "normal", True, 2.8),
    ("oso_nieves", "Oso de las nieves", md.oso_nieves, "montana", 35, "normal", True, 2.2),
    ("dragon_esmeralda", "Dragón Esmeralda", None, "montana", 40, "jefe", True, 2.0),
    ("escorpion", "Escorpión", md.escorpion, "fort", 40, "normal", True, 2.4),
    ("murcielago", "Murciélago", md.murcielago, "fort", 44, "normal", True, 3.2),
    ("salamandra_lava", "Salamandra de lava", md.salamandra_lava, "fort", 47, "normal", True, 2.6),
    ("dragon_fuego", "Dragón de Fuego", md.dragon_fuego, "fort", 50, "jefe", True, 2.0),
]

# cuánto pesa cada rango sobre la base del nivel
MULT = {"normal": (1.0, 1.0, 1.0), "minijefe": (4.0, 1.3, 5.0), "jefe": (14.0, 1.7, 20.0)}
REAPARECE = {"normal": 25, "minijefe": 120, "jefe": 600}     # segundos


def modelo(mid, fn):
    if fn is None:
        return runpy.run_path(os.path.join(AQUI, "dragon_esmeralda.py"))["m"]
    return fn()


def stats(nivel, rango):
    mv, ma, me = MULT[rango]
    return {
        "vida": int(round((120 + 70 * nivel) * mv)),
        "ataque": int(round((10 + 6 * nivel) * ma)),
        "exp": int(round((20 + 12 * nivel + 0.6 * nivel * nivel) * me)),
    }


def main():
    datos = []
    for (mid, nombre, fn, zona, nivel, rango, agresivo, vel) in MONSTRUOS:
        m = modelo(mid, fn)
        xs = [k[0] for k in m.v]; ys = [k[1] for k in m.v]; zs = [k[2] for k in m.v]
        y0 = min(ys)
        vox = {(x, y - y0, z): c for (x, y, z), c in m.v.items()} if y0 else m.v
        centro = ((min(xs) + max(xs) + 1) / 2.0, (min(zs) + max(zs) + 1) / 2.0)
        P, N, T, C, I = ex.malla(vox, centro)
        carpeta = os.path.join(RAIZ, "arte3d", "monstruos", mid)
        os.makedirs(carpeta, exist_ok=True)
        ex.escribir_glb(os.path.join(carpeta, "modelo.glb"), mid, P, N, T, C, I)
        alto = (max(ys) - y0 + 1) * ex.VOXEL
        radio = max(max(xs) - min(xs) + 1, max(zs) - min(zs) + 1) * ex.VOXEL / 2.0
        d = {"id": mid, "nombre": nombre, "zona": zona, "nivel": nivel, "rango": rango, "agresivo": agresivo,
             "velocidad": vel, "alto": round(alto, 3), "radio": round(radio, 3),
             "alcance": round(max(1.2, radio + 0.9), 2), "enfriamiento": 1.6 if rango == "normal" else 2.0,
             "reaparece": REAPARECE[rango]}
        d.update(stats(nivel, rango))
        datos.append(d)
        print("ok", mid, "caras", len(I) // 6, "alto", round(alto, 2), "radio", round(radio, 2))
    ruta = os.path.join(RAIZ, "juego", "datos", "monstruos.json")
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump({"monstruos": datos}, f, ensure_ascii=False, indent=1)
    print(len(datos), "monstruos ->", ruta)


if __name__ == "__main__":
    main()
