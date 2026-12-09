"""Monstruos y animales en alta calidad (avance 10 de gráficos, Infinall/Fable).

python3 herramientas/monstruos_hd.py

Regenera los 22 modelos de arte3d/monstruos/<id>/modelo.glb SIN cambiar su forma ni su tamaño:
reconstruye cada uno al doble de resolución (1 vóxel = 1/48 de bloque en vez de 1/24), lo que
permite redondear los escalones duros de la silueta y añadir detalle fino. Como la escala final
es la misma, NO hay que regenerar juego/datos/monstruos.json (alto, radio y alcance no cambian).

- Resolución ×2 + redondeo de esquinas: la silueta deja de ser escalonada, pero conserva su forma.
- malla_junta (de exportar_equipo): junta caras del mismo color, así el ×2 no dispara los triángulos.
- Pelaje sutil (1 vóxel, baja probabilidad) SOLO en los animales peludos: no cambia la silueta.
- Ojos, gemas, lava y fuego emisivos: el shader los hace brillar (alfa < 1).
- Además genera una versión ligera en arte3d/monstruos_bajo/<id>/modelo.glb para CalidadAuto nivel 3.

Para volver atrás: git checkout -- arte3d/monstruos (y borrar arte3d/monstruos_bajo)
"""
import importlib.util, os, sys
import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)


def _cargar(nombre, archivo):
    spec = importlib.util.spec_from_file_location(nombre, os.path.join(AQUI, archivo))
    mod = importlib.util.module_from_spec(spec)
    sys.argv = sys.argv[:1]
    spec.loader.exec_module(mod)
    return mod


eqx = _cargar("exportar_equipo", "exportar_equipo.py")     # malla_junta (caras juntas) + ex + eq
em = _cargar("exportar_monstruos", "exportar_monstruos.py")  # MONSTRUOS, modelo(), stats
ex = eqx.ex

F = 2   # resolución (2 = el doble de vóxeles por eje, mismo tamaño en bloques)

VECINOS = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))

# Colores que deben brillar (alfa < 1 -> el shader les pone emisión). RGB tal como salen del diseño.
GLOW = {
    (255, 236, 80),                                                      # ojo ámbar del dragón
    (236, 190, 72),                                                      # ojos/picos dorados
    (255, 226, 140), (255, 252, 214), (255, 226, 90), (255, 160, 44),    # fuego
    (52, 160, 84), (66, 178, 96), (120, 210, 120),                       # esmeralda del dragón verde
}

# Animales peludos: pelaje sutil. El resto (aves, insectos, reptiles, moluscos) NO lleva pelo.
PELUDOS = {"raton_ladron", "ardilla_bellotera", "mapache", "rata_granero",
           "oso_nieves", "cabra_montes", "murcielago"}
DENSIDAD_PELO = 0.14   # muy baja: textura, no silueta nueva


def _hash(k):
    n = (k[0] * 73856093) ^ (k[1] * 19349663) ^ (k[2] * 83492791)
    n &= 0x7FFFFFFF
    n = (n * 1103515245 + 12345) & 0x7FFFFFFF
    return n / 2147483647.0


def normalizar(vox):
    """Apoya el modelo en y=0 y lo centra en x/z, igual que exportar_monstruos."""
    xs = [k[0] for k in vox]; ys = [k[1] for k in vox]; zs = [k[2] for k in vox]
    y0 = min(ys)
    v = {(x, y - y0, z): c for (x, y, z), c in vox.items()}
    centro = ((min(xs) + max(xs) + 1) / 2.0, (min(zs) + max(zs) + 1) / 2.0)
    return v, centro


def escalar(vox, f=F):
    out = {}
    for (x, y, z), c in vox.items():
        bx, by, bz = x * f, y * f, z * f
        for i in range(f):
            for j in range(f):
                for k in range(f):
                    out[(bx + i, by + j, bz + k)] = c
    return out


def _vacios(v, k):
    return sum(1 for d in VECINOS if (k[0] + d[0], k[1] + d[1], k[2] + d[2]) not in v)


def redondear(v):
    """Quita solo las puntas sueltas (5 o 6 caras al aire): suaviza el escalón sin perder la forma."""
    for k in [k for k in v if _vacios(v, k) >= 5]:
        del v[k]
    return v


def pelaje(v):
    """Pelo sutil hacia arriba en animales peludos: textura, no una silueta nueva."""
    nuevos = {}
    for k, c in list(v.items()):
        arriba = (k[0], k[1] + 1, k[2])
        if arriba in v or k[1] < 6 * F:
            continue
        if _hash(k) < DENSIDAD_PELO:
            nuevos[arriba] = c
    v.update(nuevos)
    return v


def marcar_glow(C):
    """Pone alfa 0.5 a los vértices cuyo color está en GLOW: el shader los hace brillar."""
    if not len(C):
        return C
    rgb255 = np.round(C[:, :3] * 255).astype(int)
    for g in GLOW:
        m = (rgb255[:, 0] == g[0]) & (rgb255[:, 1] == g[1]) & (rgb255[:, 2] == g[2])
        C[m, 3] = 0.5
    return C


def construir(vox_orig, mid, f):
    v, centro = normalizar(vox_orig)
    v = escalar(v, f) if f > 1 else dict(v)
    v = redondear(v)
    if f > 1 and mid in PELUDOS:
        v = pelaje(v)
    centro_f = (centro[0] * f, centro[1] * f)
    P, N, T, C, I = eqx.malla_junta(v, centro_f, escala=ex.VOXEL / f)
    C = marcar_glow(C)
    return P, N, T, C, I


def main():
    total_hd = 0
    for (mid, nombre, fn, zona, nivel, rango, agresivo, vel) in em.MONSTRUOS:
        m = em.modelo(mid, fn)   # el mismo diseño vóxel que ya existe
        P, N, T, C, I = construir(m.v, mid, F)
        carpeta = os.path.join(RAIZ, "arte3d", "monstruos", mid)
        os.makedirs(carpeta, exist_ok=True)
        ex.escribir_glb(os.path.join(carpeta, "modelo.glb"), mid, P, N, T, C, I)
        tri_hd = len(I) // 3
        P2, N2, T2, C2, I2 = construir(m.v, mid, 1)   # versión ligera para celulares viejos
        carpeta_b = os.path.join(RAIZ, "arte3d", "monstruos_bajo", mid)
        os.makedirs(carpeta_b, exist_ok=True)
        ex.escribir_glb(os.path.join(carpeta_b, "modelo.glb"), mid, P2, N2, T2, C2, I2)
        total_hd += tri_hd
        print("ok", mid, "· tri HD", tri_hd, "· tri bajo", len(I2) // 3)
    print(f"{len(em.MONSTRUOS)} monstruos HD · {total_hd} triángulos en total")


if __name__ == "__main__":
    main()
