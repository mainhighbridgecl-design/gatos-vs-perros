"""Maine Coon premium (avance 9C): pelaje denso, paleta naranja y silueta del concepto.

    python3 herramientas/maine_coon_premium.py

Diferencias con maine_coon_hd.py:
  - PELAJE DENSO: los vóxeles de pelo lanzan picos de 1 a LARGO_PELO hacia arriba y a los lados.
    Esto es lo que da la silueta peluda del arte conceptual (antes eran mechones de 1 vóxel al 22 %).
  - PALETA: el pelo pasa a naranja dorado saturado, como el concepto.
  - COLA Y CUERPO: una segunda pasada, más suave, para que la cola quede como pluma.
  - El resto (resolución x2, redondeo, ojos, arma engrosada) se mantiene igual.

Sube bastante el número de triángulos, porque los picos rompen la fusión de caras.
Si pesa demasiado, baja DENSIDAD_PELO o LARGO_PELO y vuelve a correrlo.
"""
import importlib.util, os, sys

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

eqx = _cargar("exportar_equipo", "exportar_equipo.py")
ex = eqx.ex
eq = eqx.eq
pv2 = eqx.pv2

RAZA_ID = "maine_coon"
LADO = "gato"
NOMBRE = f"{LADO}_{RAZA_ID}"

# ------------------------------------------------------------------ ajustes
F = 2                      # resolución (2 = el doble de vóxeles por eje, mismo tamaño en bloques)
DENSIDAD_PELO = 0.50       # 0..1 · cuántas caras de pelo lanzan un pico (0.50 = la mitad)
LARGO_PELO = 4             # vóxeles máximos de cada pico hacia arriba (a los lados, la mitad)
DENSIDAD_CUERPO = 0.22     # pelaje más suave en cuerpo, patas y cola
LARGO_CUERPO = 2

# Paleta del concepto: naranja dorado saturado en vez de los marrones apagados.
PELAJE_CLARO = (252, 186, 92)
PELAJE_MEDIO = (231, 134, 46)
PELAJE_OSCURO = (166, 82, 28)

BLANCO = (252, 250, 246)
NEGRO = (26, 22, 26)

VECINOS = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
# dirección, peso de densidad, largo máximo relativo
DIRS_PELO = (
    ((0, 1, 0), 1.00, 1.00),
    ((1, 0, 0), 0.60, 0.50),
    ((-1, 0, 0), 0.60, 0.50),
    ((0, 0, 1), 0.60, 0.50),
    ((0, 0, -1), 0.60, 0.50),
)


def _datos_raza():
    for lado, rid, p in pv2.RAZAS:
        if lado == LADO and rid == RAZA_ID:
            return dict(p)
    raise SystemExit("No se encontró el Maine Coon en personajes_v2.RAZAS")


P = _datos_raza()
P["pelo"] = PELAJE_MEDIO           # la paleta nueva entra ANTES de generar el modelo:
P["pelo2"] = PELAJE_OSCURO         # así el cuerpo y las piezas de equipo quedan coherentes
P["claro"] = PELAJE_CLARO

W = 15 + P.get("ancho", 0)
ESCALA = ex.VOXEL / F
CENTRO = (W / 2.0 * F, 5.5 * F)
Y_CABEZA = 21 * F                  # de aquí hacia arriba: cabeza, melena y orejas

PELAJE = {PELAJE_CLARO, PELAJE_MEDIO, PELAJE_OSCURO}
OJO = tuple(P["ojo"])


def _hash(k):
    """Ruido determinista 0..1: el modelo sale siempre igual, sin random."""
    n = (k[0] * 73856093) ^ (k[1] * 19349663) ^ (k[2] * 83492791)
    n &= 0x7FFFFFFF
    n = (n * 1103515245 + 12345) & 0x7FFFFFFF
    return n / 2147483647.0


def escalar(v, f=F):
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
    """Quita puntas sueltas. OJO: va ANTES del pelaje, si no borraría los picos."""
    fuera = [k for k in v if k not in proteger and _vacios(v, k) >= 5]
    for k in fuera:
        del v[k]
    return v


def pelaje(v, y_min, densidad, largo):
    """Picos de pelo hacia afuera: esto es lo que da la silueta peluda del concepto."""
    if densidad <= 0.0 or largo < 1:
        return v
    nuevos = {}
    for k, c in list(v.items()):
        if k[1] < y_min or tuple(c[:3]) not in PELAJE:
            continue
        for d, peso, flargo in DIRS_PELO:
            n = (k[0] + d[0], k[1] + d[1], k[2] + d[2])
            if n in v or n in nuevos:
                continue
            if _hash((k[0] * 31 + d[0], k[1] * 17 + d[1], k[2] * 13 + d[2])) > densidad * peso:
                continue
            lmax = max(1, int(round(largo * flargo)))
            L = 1 + int(_hash(n) * lmax)
            col = c
            for i in range(1, L + 1):
                p = (k[0] + d[0] * i, k[1] + d[1] * i, k[2] + d[2] * i)
                if p in v:
                    break
                nuevos[p] = col
                col = pv2.osc(col, 0.94)       # la punta se oscurece: se lee mejor contra la niebla
    v.update(nuevos)
    return v


def ojos(v):
    """Pupila y chispa de luz: con el doble de resolución el ojo deja de ser un cuadrado plano."""
    for k, c in list(v.items()):
        if tuple(c[:3]) != OJO:
            continue
        if (k[0], k[1], k[2] + 1) in v:
            continue
        if k[0] % 2 == 0 and k[1] % 2 == 1:
            v[k] = BLANCO
        elif k[0] % 2 == 1 and k[1] % 2 == 0:
            v[k] = NEGRO
    return v


def engrosar(v, claves):
    """Arma más grande, como en el concepto."""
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


def acabar(v, proteger=frozenset(), con_pelo=True):
    v = redondear(v, proteger=proteger)
    if con_pelo:
        v = pelaje(v, 0, DENSIDAD_CUERPO, LARGO_CUERPO)        # cuerpo, patas y cola
        v = pelaje(v, Y_CABEZA, DENSIDAD_PELO, LARGO_PELO)     # cabeza, melena y orejas
    return ojos(v)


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

    total = 0
    for tag, paso in pv2.CUADROS_3D:
        m = pv2.personaje(LADO, P, paso)
        arma_k = {(k[0] * F + i, k[1] * F + j, k[2] * F + k2)
                  for k in getattr(m, "arma_k", set())
                  for i in range(F) for j in range(F) for k2 in range(F)}
        v = escalar(m.v)
        arma_k = engrosar(v, arma_k)
        total += exportar(acabar(v, proteger=arma_k), c_pers, f"{tag}.glb", f"{NOMBRE}_{tag}")

        cuerpo, pzs = eq.piezas(LADO, P, paso)
        vc = acabar(escalar(cuerpo))
        total += exportar(vc, c_pers, f"cuerpo_{tag}.glb", f"{NOMBRE}_cuerpo_{tag}")

        for slot, por_r in pzs.items():
            if slot == "casco" and tag != "quieto":
                continue
            for r, piezas_v in por_r.items():
                if not piezas_v:
                    continue
                vp = escalar(piezas_v)
                if slot == "arma":
                    engrosar(vp, list(vp.keys()))
                    vp = redondear(vp, proteger=set(vp.keys()))
                else:
                    vp = redondear(vp)          # la armadura NO lleva pelo
                archivo = f"{slot}_{r}.glb" if slot == "casco" else f"{slot}_{r}_{tag}.glb"
                total += exportar(vp, c_equi, archivo, f"{NOMBRE}_{archivo[:-4]}")
        print("ok", tag)

    print(f"Maine Coon premium · pelo {DENSIDAD_PELO} largo {LARGO_PELO} · {total} triángulos")


if __name__ == "__main__":
    main()