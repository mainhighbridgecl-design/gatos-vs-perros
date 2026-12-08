"""Exporta a 3D el arte aprobado (Fase 1b).

Uso:  python3 herramientas/exportar_3d.py

1) Personajes: arma los modelos de vóxeles de herramientas/personajes_v2.py (los mismos
   que dibujan los PNG aprobados) y los guarda como .glb, 3 por raza:
       arte3d/personajes/<lado>_<raza>/{quieto,camina1,camina2}.glb
   - 1 vóxel = 1/24 de bloque (Fase 1d: el Maine Coon mide 44 vóxeles = ~1,8 bloques).
     Origen en los pies, al centro del cuerpo; el frente mira a +Z.
   - Solo caras visibles (las caras tapadas por otro vóxel se descartan).
   - Color por vértice = color del vóxel con la misma variación de ±4 % que voxel_base.render.
   - UV 0..1 en cada cara de vóxel: el shader de Godot dibuja el borde oscuro (×0.88)
     igual que el contorno de cada cara en voxel_base.render.
   - El sombreado por cara (arriba 1.0, lado +Z 0.84, lado +X 0.66) lo hace el shader en Godot.

2) Terreno: recorta las 3 caras visibles (arriba, +X, +Z) de cada arte/terreno/bloque_*.png
   y las endereza a cuadrados (sin redibujar nada):
       arte3d/terreno/<tipo>_arriba.png, <tipo>_x.png, <tipo>_z.png

3) Muñeco de entrenamiento: herramientas/muneco_vox.py -> arte3d/objetos/muneco_entrenamiento/
   normal.glb (muneco(0)) y golpe.glb (muneco(1)). Mismo formato que los personajes.

4) Cubos de los objetos del mapa (herramientas/objetos_bloques.json): Godot arma los cubos;
   aquí solo se saca del arte el patrón de cada cara (cuadrícula 4×4 + sombreado) dividiendo
   arte/objetos/roca.png (un cubo) por su color:  arte3d/objetos/patron_{arriba,x,z}.png
   (gris: valor = factor / PATRON_MAX * 255). En el arte, cada cara = color × este patrón.
"""
import glob, importlib.util, json, os, random, struct, sys

import numpy as np
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
VOXEL = 1.0 / 24.0          # Fase 1d: personaje de ~1,8 bloques de alto (antes 1/16: ~2,7)

spec = importlib.util.spec_from_file_location("pv2", os.path.join(AQUI, "personajes_v2.py"))
pv2 = importlib.util.module_from_spec(spec)
sys.argv = sys.argv[:1]
spec.loader.exec_module(pv2)

# dirección -> (normal, 4 esquinas de la cara en orden antihorario visto desde fuera)
CARAS = {
    (0, 1, 0): [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],
    (0, -1, 0): [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)],
    (1, 0, 0): [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
    (-1, 0, 0): [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)],
    (0, 0, 1): [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)],
    (0, 0, -1): [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)],
}
UVS = [(0, 0), (1, 0), (1, 1), (0, 1)]


def malla(voxeles, centro, seed=3, escala=VOXEL):
    """Devuelve (posiciones, normales, uvs, colores, índices) con solo las caras visibles."""
    rnd = random.Random(seed)
    cx, cz = centro
    P, N, T, C, I = [], [], [], [], []
    for (x, y, z) in sorted(voxeles, key=lambda p: (p[0] + p[1] + p[2], p[1])):
        col = voxeles[(x, y, z)]
        n = 1 + rnd.uniform(-0.04, 0.04)
        rgb = [max(0.0, min(1.0, c * n / 255.0)) for c in col]
        for d, esquinas in CARAS.items():
            if (x + d[0], y + d[1], z + d[2]) in voxeles:
                continue
            base = len(P)
            for (ex, ey, ez), uv in zip(esquinas, UVS):
                P.append(((x + ex - cx) * escala, (y + ey) * escala, (z + ez - cz) * escala))
                N.append(d)
                T.append(uv)
                C.append(rgb + [1.0])
            I += [base, base + 1, base + 2, base, base + 2, base + 3]
    return (np.array(P, np.float32), np.array(N, np.float32), np.array(T, np.float32),
            np.array(C, np.float32), np.array(I, np.uint32))


def escribir_glb(ruta, nombre, P, N, T, C, I):
    partes, vistas, accesos = [], [], []
    desplaz = 0

    def agregar(arr, tipo, comp, objetivo, minmax=False, normalizado=False):
        nonlocal desplaz
        datos = arr.tobytes()
        relleno = (-len(datos)) % 4
        vistas.append({"buffer": 0, "byteOffset": desplaz, "byteLength": len(datos), "target": objetivo})
        acc = {"bufferView": len(vistas) - 1, "componentType": comp, "count": int(arr.shape[0]), "type": tipo}
        if normalizado:
            acc["normalized"] = True
        if minmax:
            acc["min"] = [float(v) for v in arr.min(axis=0)]
            acc["max"] = [float(v) for v in arr.max(axis=0)]
        accesos.append(acc)
        partes.append(datos + b"\0" * relleno)
        desplaz += len(datos) + relleno
        return len(accesos) - 1

    a_pos = agregar(P, "VEC3", 5126, 34962, True)
    a_nor = agregar(N, "VEC3", 5126, 34962)
    a_uv = agregar(T, "VEC2", 5126, 34962)
    a_col = agregar(np.round(C * 255).astype(np.uint8), "VEC4", 5121, 34962, normalizado=True)
    a_ind = agregar(I, "SCALAR", 5125, 34963)
    binario = b"".join(partes)
    gltf = {
        "asset": {"version": "2.0", "generator": "gatos-vs-perros exportar_3d.py"},
        "scene": 0, "scenes": [{"nodes": [0]}],
        "nodes": [{"name": nombre, "mesh": 0}],
        "meshes": [{"name": nombre, "primitives": [{
            "attributes": {"POSITION": a_pos, "NORMAL": a_nor, "TEXCOORD_0": a_uv, "COLOR_0": a_col},
            "indices": a_ind, "material": 0}]}],
        "materials": [{"name": "voxel", "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": 0, "roughnessFactor": 1}}],
        "buffers": [{"byteLength": len(binario)}],
        "bufferViews": vistas, "accessors": accesos,
    }
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((-len(js)) % 4)
    with open(ruta, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(binario)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(binario), 0x004E4942) + binario)


def exportar_personajes():
    total = 0
    for lado, raza, p in pv2.RAZAS:
        nombre = f"{lado}_{raza}"
        carpeta = os.path.join(RAIZ, "arte3d", "personajes", nombre)
        os.makedirs(carpeta, exist_ok=True)
        W = 15 + p.get("ancho", 0)
        centro = (W / 2.0, 5.5)          # centro del torso (x 0..W, z 2..9)
        for tag, paso in pv2.CUADROS_3D:      # quieto, camina1, camina2, ataque1, ataque2
            m = pv2.personaje(lado, p, paso)
            P, N, T, C, I = malla(m.v, centro)
            escribir_glb(os.path.join(carpeta, f"{tag}.glb"), f"{nombre}_{tag}", P, N, T, C, I)
            total += 1
        print("ok", nombre, "caras:", len(I) // 6)
    return total


# ---------------------------------------------------------------- terreno
ANCLA = (115.5, 69.8)        # centro de la cara superior dentro de bloque_*.png
HW, HH, L = 110.5, 63.8, 127.6
LADO = 128                   # px de cada textura cuadrada de salida


def _afin(o, du, dv):
    """Transformación (salida -> entrada) para PIL: entrada = o + u*du + v*dv, con u,v en 0..1."""
    return (du[0] / LADO, dv[0] / LADO, o[0], du[1] / LADO, dv[1] / LADO, o[1])


def exportar_terreno():
    salida = os.path.join(RAIZ, "arte3d", "terreno")
    os.makedirs(salida, exist_ok=True)
    ax, ay = ANCLA
    arriba = (ax, ay - HH)            # vértice de atrás (x=0, z=0)
    derecha = (ax + HW, ay)           # x=1, z=0
    abajo = (ax, ay + HH)             # x=1, z=1 (vértice delantero)
    izquierda = (ax - HW, ay)         # x=0, z=1
    n = 0
    for ruta in sorted(glob.glob(os.path.join(RAIZ, "arte", "terreno", "bloque_*.png"))):
        tipo = os.path.basename(ruta)[len("bloque_"):-4]
        im = Image.open(ruta).convert("RGBA")
        caras = {
            # cara de arriba: u a lo largo de +X, v a lo largo de +Z
            "arriba": _afin(arriba, (derecha[0] - arriba[0], derecha[1] - arriba[1]), (izquierda[0] - arriba[0], izquierda[1] - arriba[1])),
            # cara +X: u a lo largo de +Z, v hacia abajo
            "x": _afin(derecha, (abajo[0] - derecha[0], abajo[1] - derecha[1]), (0, L)),
            # cara +Z: u a lo largo de +X, v hacia abajo
            "z": _afin(izquierda, (abajo[0] - izquierda[0], abajo[1] - izquierda[1]), (0, L)),
        }
        for cara, datos in caras.items():
            t = im.transform((LADO, LADO), Image.AFFINE, datos, resample=Image.BICUBIC)
            t = t.convert("RGB")
            t.save(os.path.join(salida, f"{tipo}_{cara}.png"))
            n += 1
    print("terreno:", n, "texturas")


def _caras_bloque():
    ax, ay = ANCLA
    arriba = (ax, ay - HH); derecha = (ax + HW, ay); abajo = (ax, ay + HH); izquierda = (ax - HW, ay)
    return {
        "arriba": _afin(arriba, (derecha[0] - arriba[0], derecha[1] - arriba[1]), (izquierda[0] - arriba[0], izquierda[1] - arriba[1])),
        "x": _afin(derecha, (abajo[0] - derecha[0], abajo[1] - derecha[1]), (0, L)),
        "z": _afin(izquierda, (abajo[0] - izquierda[0], abajo[1] - izquierda[1]), (0, L)),
    }


# ---------------------------------------------------------------- muñeco y patrón de cubos
PATRON_MAX = 1.25
# muneco_entrenamiento.png se dibujó con vóxeles de 12 px y los personajes con 8 px (voxel_base):
# se mantiene esa proporción respecto de los personajes (12/8 de su vóxel).
VOXEL_MUNECO = VOXEL * 12.0 / 8.0


def exportar_muneco():
    spec_m = importlib.util.spec_from_file_location("muneco_vox", os.path.join(AQUI, "muneco_vox.py"))
    mv = importlib.util.module_from_spec(spec_m)
    spec_m.loader.exec_module(mv)
    carpeta = os.path.join(RAIZ, "arte3d", "objetos", "muneco_entrenamiento")
    os.makedirs(carpeta, exist_ok=True)
    for tag, inclinado in (("normal", 0), ("golpe", 1)):
        P, N, T, C, I = malla(mv.muneco(inclinado).v, (4.0, 4.0), escala=VOXEL_MUNECO)   # base 8x8 centrada en la celda
        escribir_glb(os.path.join(carpeta, f"{tag}.glb"), f"muneco_{tag}", P, N, T, C, I)
        print("ok muñeco", tag, "caras:", len(I) // 6)


def exportar_patron_cubo():
    with open(os.path.join(AQUI, "objetos_bloques.json"), encoding="utf-8") as f:
        roca = json.load(f)["roca"]["cubos"][0]
    lado, arriba = np.array(roca[3], float), np.array(roca[4], float)
    im = Image.open(os.path.join(RAIZ, "arte", "objetos", "roca.png")).convert("RGB")
    salida = os.path.join(RAIZ, "arte3d", "objetos")
    os.makedirs(salida, exist_ok=True)
    for cara, datos in _caras_bloque().items():
        t = np.array(im.transform((LADO, LADO), Image.AFFINE, datos, resample=Image.BICUBIC)).astype(float)
        base = arriba if cara == "arriba" else lado
        factor = (t / base).mean(axis=2)
        g = np.clip(np.round(factor / PATRON_MAX * 255), 0, 255).astype(np.uint8)
        Image.fromarray(g, "L").save(os.path.join(salida, f"patron_{cara}.png"))
        print("patrón", cara, "factor medio", round(float(factor.mean()), 3))


if __name__ == "__main__":
    print("personajes:", exportar_personajes(), "modelos")
    exportar_terreno()
    exportar_muneco()
    exportar_patron_cubo()
