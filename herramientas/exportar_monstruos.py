"""Monstruos para farmear: modelos 3D + datos de juego.

python3 herramientas/exportar_monstruos.py               (modelos + datos)
python3 herramientas/exportar_monstruos.py --solo-datos  (solo juego/datos/monstruos.json; no reescribe los modelos)

- Modelos: los diseños vóxel de herramientas/monstruos_diseno.py (y el Dragón Esmeralda de
  herramientas/dragon_esmeralda.py) exportados igual que los personajes a arte3d/monstruos/<id>/modelo.glb
  (frente hacia +Z, centrado en x/z, apoyado en y = 0, 1 vóxel = 1/24 de bloque).
- Datos: juego/datos/monstruos.json con nivel (1..15), vida, ataque, velocidad, experiencia, alto del modelo,
  si es agresivo y si es mini-jefe o jefe. Los puntos de aparición los pone generar_mundo_v2.py en indice.json.
- "zonas": dónde vive cada uno (el servidor solo da la experiencia ahí). Los de la isla de los gatos viven también en
  la zona equivalente de la isla de los perros (mismo bioma y nivel).
- Continente central (Nv 50–80): por ahora versiones más fuertes de los existentes: "modelo" (el de otro monstruo),
  "escala" y "tinte" (tono de la luz sobre el modelo). Ver CENTRO.
"""
import importlib.util, json, os, runpy, sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
SOLO_DATOS = "--solo-datos" in sys.argv[1:]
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

# zona de la isla de los gatos -> la equivalente en la isla de los perros (mismo bioma y nivel)
EQUIVALENTE = {"bosque": "p_prado", "pueblo": "p_villa", "pantano": "p_cienaga", "puerto": "p_puerto",
               "montana": "p_picos", "fort": "p_fort"}

# continente central: id, nombre, modelo (de otro monstruo), zona, nivel, rango, agresivo, velocidad, escala, tinte
CENTRO = [
    # pasos (istmos y puentes) Nv 50–55
    ("cangrejo_gigante", "Cangrejo gigante", "cangrejo", "c_paso_oeste", 50, "normal", True, 2.2, 1.4, (1.2, 0.85, 0.75)),
    ("gaviota_marina", "Gaviota marina", "gaviota", "c_paso_este", 52, "normal", True, 3.0, 1.3, (0.9, 0.95, 1.15)),
    # Ruinas del Primer Rey Nv 50–60
    ("rata_ruinas", "Rata de las ruinas", "rata_granero", "c_ruinas", 51, "normal", True, 2.6, 1.3, (0.95, 0.95, 0.8)),
    ("murcielago_cripta", "Murciélago de la cripta", "murcielago", "c_ruinas", 54, "normal", True, 3.2, 1.25, (0.9, 0.85, 1.0)),
    ("escorpion_antiguo", "Escorpión antiguo", "escorpion", "c_ruinas", 57, "normal", True, 2.4, 1.3, (1.1, 1.05, 0.8)),
    ("buho_del_rey", "Búho del Rey", "buho", "c_ruinas", 60, "minijefe", True, 2.2, 1.5, (1.2, 1.1, 0.7)),
    # Selva Esmeralda Nv 55–65
    ("sapo_venenoso", "Sapo venenoso", "sapo", "c_selva", 55, "normal", True, 2.0, 1.3, (0.8, 1.2, 0.8)),
    ("pulga_selva", "Pulga de la selva", "pulga_gigante", "c_selva", 58, "normal", True, 3.0, 1.3, (0.85, 1.15, 0.85)),
    ("caiman", "Caimán de la selva", "cocodrilo", "c_selva", 61, "normal", True, 2.0, 1.2, (0.9, 1.1, 0.85)),
    ("dragon_esmeralda_anciano", "Dragón Esmeralda Anciano", "dragon_esmeralda", "c_selva", 65, "jefe", True, 2.0, 1.35, (0.85, 1.2, 0.9)),
    # Desierto de los Arenales Nv 55–65
    ("rata_desierto", "Rata del desierto", "rata_granero", "c_desierto", 55, "normal", True, 2.8, 1.25, (1.2, 1.05, 0.75)),
    ("escorpion_desierto", "Escorpión del desierto", "escorpion", "c_desierto", 59, "normal", True, 2.4, 1.3, (1.25, 1.1, 0.7)),
    ("lagarto_arena", "Lagarto de arena", "salamandra_lava", "c_desierto", 63, "minijefe", True, 2.6, 1.4, (1.2, 1.1, 0.75)),
    # Glaciar Bigote Blanco Nv 60–70
    ("cabra_hielo", "Cabra de hielo", "cabra_montes", "c_glaciar", 60, "normal", True, 2.8, 1.25, (0.85, 1.0, 1.25)),
    ("oso_glacial", "Oso glacial", "oso_nieves", "c_glaciar", 64, "normal", True, 2.2, 1.3, (0.85, 1.0, 1.3)),
    ("buho_nival", "Búho nival", "buho", "c_glaciar", 70, "jefe", True, 2.2, 1.8, (0.9, 1.05, 1.3)),
    # Cumbres de la Tormenta Nv 60–70
    ("gaviota_tormenta", "Gaviota de la tormenta", "gaviota", "c_tormenta", 61, "normal", True, 3.2, 1.3, (0.8, 0.85, 1.1)),
    ("carnero_rayo", "Carnero del rayo", "cabra_montes", "c_tormenta", 65, "normal", True, 2.8, 1.35, (1.15, 1.1, 0.7)),
    ("murcielago_electrico", "Murciélago eléctrico", "murcielago", "c_tormenta", 69, "minijefe", True, 3.2, 1.6, (1.2, 1.15, 0.6)),
    # Volcán Carbón Nv 70–80
    ("salamandra_ignea", "Salamandra ígnea", "salamandra_lava", "c_volcan", 71, "normal", True, 2.6, 1.3, (1.3, 0.85, 0.6)),
    ("escorpion_magma", "Escorpión de magma", "escorpion", "c_volcan", 75, "normal", True, 2.4, 1.35, (1.3, 0.75, 0.55)),
    ("dragon_fuego_anciano", "Dragón de Fuego Anciano", "dragon_fuego", "c_volcan", 80, "jefe", True, 2.0, 1.35, (1.3, 0.8, 0.6)),
    # Valle de las Sombras Nv 70–80
    ("murcielago_sombrio", "Murciélago sombrío", "murcielago", "c_sombra", 71, "normal", True, 3.2, 1.3, (0.8, 0.6, 1.15)),
    ("cuervo_sombras", "Cuervo de las sombras", "cuervo", "c_sombra", 74, "normal", True, 2.8, 1.5, (0.8, 0.6, 1.2)),
    ("mapache_espectral", "Mapache espectral", "mapache", "c_sombra", 78, "minijefe", True, 2.4, 1.6, (0.75, 0.75, 1.25)),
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
    solo_datos = SOLO_DATOS
    datos = []
    medidas = {}
    for (mid, nombre, fn, zona, nivel, rango, agresivo, vel) in MONSTRUOS:
        m = modelo(mid, fn)
        xs = [k[0] for k in m.v]; ys = [k[1] for k in m.v]; zs = [k[2] for k in m.v]
        y0 = min(ys)
        alto = (max(ys) - y0 + 1) * ex.VOXEL
        radio = max(max(xs) - min(xs) + 1, max(zs) - min(zs) + 1) * ex.VOXEL / 2.0
        medidas[mid] = (alto, radio)
        if not solo_datos:
            vox = {(x, y - y0, z): c for (x, y, z), c in m.v.items()} if y0 else m.v
            centro = ((min(xs) + max(xs) + 1) / 2.0, (min(zs) + max(zs) + 1) / 2.0)
            P, N, T, C, I = ex.malla(vox, centro)
            carpeta = os.path.join(RAIZ, "arte3d", "monstruos", mid)
            os.makedirs(carpeta, exist_ok=True)
            ex.escribir_glb(os.path.join(carpeta, "modelo.glb"), mid, P, N, T, C, I)
            print("ok", mid, "caras", len(I) // 6, "alto", round(alto, 2), "radio", round(radio, 2))
        d = {"id": mid, "nombre": nombre, "zona": zona, "zonas": [zona, EQUIVALENTE[zona]], "nivel": nivel, "rango": rango,
             "agresivo": agresivo, "velocidad": vel, "alto": round(alto, 3), "radio": round(radio, 3),
             "alcance": round(max(1.2, radio + 0.9), 2), "enfriamiento": 1.6 if rango == "normal" else 2.0,
             "reaparece": REAPARECE[rango]}
        d.update(stats(nivel, rango))
        datos.append(d)
    for (mid, nombre, base, zona, nivel, rango, agresivo, vel, escala, tinte) in CENTRO:
        alto, radio = medidas[base][0] * escala, medidas[base][1] * escala
        d = {"id": mid, "nombre": nombre, "zona": zona, "zonas": [zona], "nivel": nivel, "rango": rango, "agresivo": agresivo,
             "velocidad": vel, "alto": round(alto, 3), "radio": round(radio, 3), "alcance": round(max(1.2, radio + 0.9), 2),
             "enfriamiento": 1.6 if rango == "normal" else 2.0, "reaparece": REAPARECE[rango],
             "modelo": base, "escala": escala, "tinte": list(tinte)}
        d.update(stats(nivel, rango))
        datos.append(d)
    ruta = os.path.join(RAIZ, "juego", "datos", "monstruos.json")
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump({"monstruos": datos}, f, ensure_ascii=False, indent=1)
    print(len(datos), "monstruos ->", ruta)


if __name__ == "__main__":
    main()
