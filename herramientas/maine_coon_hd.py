"""Maine Coon en alta calidad (avance 9B de gráficos, Infinall/Fable).

    python3 herramientas/maine_coon_hd.py

Toma el Maine Coon que define herramientas/personajes_v2.py y lo reconstruye al doble de
resolución (1 vóxel = 1/48 de bloque en vez de 1/24): mide EXACTAMENTE lo mismo en el juego
pero admite detalle fino: silueta redondeada, pelaje en cabeza y melena, mechones en las
orejas, brillo en los ojos y arma más grande (como el arte conceptual).

Regenera, con la misma escala y el mismo centro, para que el equipo siga calzando:
    arte3d/personajes/gato_maine_coon/{quieto,camina1,camina2,ataque1,ataque2}.glb
    arte3d/personajes/gato_maine_coon/cuerpo_<cuadro>.glb
    arte3d/equipo/gato_maine_coon/<slot>_<rareza>[_<cuadro>].glb

No modifica personajes_v2.py ni las otras 13 razas: para volver atrás basta con correr
exportar_3d.py y exportar_equipo.py.
"""
import importlib.util
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)


def _cargar(nombre, archivo):
    ruta = os.path.join(AQUI, archivo)
    spec = importlib.util.spec_from_file_location(nombre, ruta)
    mod = importlib.util.module_from_spec(spec)
    argv = sys.argv
    sys.argv = sys.argv[:1]          # los módulos leen sys.argv al importarse
    spec.loader.exec_module(mod)
    sys.argv = argv
    return mod


eqx = _cargar("exportar_equipo", "exportar_equipo.py")   # trae ex (exportar_3d), eq (equipo) y pv2
ex = eqx.ex
eq = eqx.eq
pv2 = eqx.pv2

RAZA_ID = "maine_coon"
LADO = "gato"
NOMBRE = f"{LADO}_{RAZA_ID}"

F = 2                                 # factor de resolución (2 = el doble de vóxeles por eje)
ESCALA = ex.VOXEL / F                 # mismo tamaño final en bloques
Y_PELAJE = 21 * F                     # de aquí hacia arriba: cabeza, melena y orejas
BLANCO = (252, 250, 246)
NEGRO = (28, 24, 28)

VECINOS = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))


def _datos_raza():
    for lado, rid, p in pv2.RAZAS:
        if lado == LADO and rid == RAZA_ID:
            return p
    raise SystemExit("No se encontró el Maine Coon en personajes_v2.RAZAS")


P = _datos_raza()
W = 15 + P.get("ancho", 0)
CENTRO = (W / 2.0 * F, 5.5 * F)       # el mismo centro de exportar_3d, en la grilla grande

PELAJE = {tuple(P["pelo"]), tuple(P["pelo2"]), tuple(P["claro"])}
OJO = tuple(P["ojo"])


def _hash(k):
    """Ruido determinista 0..1 a partir de una posición (siempre el mismo modelo)."""
    n = (k[0] * 73856093) ^ (k[1] * 19349663) ^ (k[2] * 83492791)
    n &= 0x7FFFFFFF
    n = (n * 1103515245 + 12345) & 0x7FFFFFFF
    return n / 2147483647.0


def escalar(v, f=F):
    """Cada vóxel pasa a ser un cubo de f×f×f del mismo color."""
    out = {}
    for (x, y, z), c in v.items():
        bx, by, bz = x * f, y * f, z * f
        for i in range(f):
            for j in range(f):
                for k in range(f):
                    out[(bx + i, by + j, bz + k)] = c
    return out


def _vacios(v, k):
    return sum(1 for d in VECINOS if (k[0] + d[0], k[1] + d[1], k[2] + d[2]) not in v)


def redondear(v, proteger=frozenset()):
    """Quita las puntas sueltas (5 o 6 caras al aire): la silueta deja de verse dentada."""
    fuera = [k for k in v if k not in proteger and _vacios(v, k) >= 5]
    for k in fuera:
        del v[k]
    return v


def pelaje(v, y_min=Y_PELAJE):
    """Mechones de pelo sobre cabeza, melena y orejas: silueta mullida, no una caja."""
    nuevos = {}
    for k, c in v.items():
        if k[1] < y_min or tuple(c[:3]) not in PELAJE:
            continue
        arriba = (k[0], k[1] + 1, k[2])
        if arriba not in v and _hash(k) < 0.22:
            nuevos[arriba] = c
        for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
            lado = (k[0] + d[0], k[1] + d[1], k[2] + d[2])
            if lado in v:
                continue
            if _hash((lado[0] * 7, lado[1], lado[2] * 3)) < 0.10:
                nuevos[lado] = pv2.osc(tuple(c[:3]), 0.9)
    v.update(nuevos)
    return v


def ojos(v):
    """Pupila y brillo: con el doble de resolución el ojo ya no es un cuadrado plano."""
    for k, c in list(v.items()):
        if tuple(c[:3]) != OJO:
            continue
        if (k[0], k[1], k[2] + 1) in v:
            continue                    # solo la cara que mira al frente
        if k[0] % 2 == 0 and k[1] % 2 == 1:
            v[k] = BLANCO               # chispa de luz
        elif k[0] % 2 == 1 and k[1] % 2 == 0:
            v[k] = NEGRO                # pupila
    return v


def engrosar(v, claves):
    """Agranda el arma: la hoja y el mango crecen 1 vóxel hacia los lados (arte conceptual)."""
    nuevos = {}
    for k in claves:
        c = v.get(k)
        if c is None:
            continue
        for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0)):
            n = (k[0] + d[0], k[1] + d[1], k[2] + d[2])
            if n not in v:
                nuevos[n] = c
    v.update(nuevos)
    return set(claves) | set(nuevos)


def exportar(v, carpeta, archivo, nombre):
    os.makedirs(carpeta, exist_ok=True)
    Pp, N, T, C, I = eqx.malla_junta(v, CENTRO, escala=ESCALA)
    ex.escribir_glb(os.path.join(carpeta, archivo), nombre, Pp, N, T, C, I)
    return len(I) // 3


def main():
    c_pers = os.path.join(RAIZ, "arte3d", "personajes", NOMBRE)
    c_equi = os.path.join(RAIZ, "arte3d", "equipo", NOMBRE)
    os.makedirs(c_equi, exist_ok=True)
    for f_ in os.listdir(c_equi):
        os.remove(os.path.join(c_equi, f_))

    total_tri = 0
    for tag, paso in pv2.CUADROS_3D:          # quieto, camina1, camina2, ataque1, ataque2
        # ---- personaje completo (con su arma): lo que se ve sin equipo puesto
        m = pv2.personaje(LADO, P, paso)
        arma_k = {(k[0] * F + i, k[1] * F + j, k[2] * F + k2)
                  for k in getattr(m, "arma_k", set())
                  for i in range(F) for j in range(F) for k2 in range(F)}
        v = escalar(m.v)
        arma_k = engrosar(v, arma_k)
        v = redondear(v, proteger=arma_k)
        v = ojos(pelaje(v))
        total_tri += exportar(v, c_pers, f"{tag}.glb", f"{NOMBRE}_{tag}")

        # ---- cuerpo sin arma + piezas de equipo (mismo centro y escala: siguen calzando)
        cuerpo, pzs = eq.piezas(LADO, P, paso)
        vc = ojos(pelaje(redondear(escalar(cuerpo))))
        total_tri += exportar(vc, c_pers, f"cuerpo_{tag}.glb", f"{NOMBRE}_cuerpo_{tag}")

        for slot, por_r in pzs.items():
            if slot == "casco" and tag != "quieto":
                continue                        # la cabeza no se mueve al caminar
            for r, piezas_v in por_r.items():
                if not piezas_v:
                    continue
                vp = escalar(piezas_v)
                if slot == "arma":
                    vp = redondear(vp, proteger=set(vp.keys()))
                    engrosar(vp, list(vp.keys()))
                else:
                    vp = redondear(vp)
                archivo = f"{slot}_{r}.glb" if slot == "casco" else f"{slot}_{r}_{tag}.glb"
                total_tri += exportar(vp, c_equi, archivo, f"{NOMBRE}_{archivo[:-4]}")
        print("ok", tag)

    print(f"Maine Coon HD listo · resolución ×{F} · {total_tri} triángulos en total")


if __name__ == "__main__":
    main()
