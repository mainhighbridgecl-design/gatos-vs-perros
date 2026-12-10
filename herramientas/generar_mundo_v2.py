"""Mundo v2 (cuenta-a): toda la isla con el estilo del acercamiento del Pantano Pulga que eligió el dueño.

Uso:  python3 herramientas/generar_mundo_v2.py [--vista]

Mismo formato de zonas que lee juego3d/mundo/mundo_zonas.gd (ver TAREAS.md, regla de arquitectura):
    juego/datos/mundo/indice.json  +  juego/datos/mundo/<zona>.json
    "cubos": lista plana de 8 enteros por cubo: x, y, z, lado, r, g, b, clase
             (bloques del juego, esquina menor; clase 0 sólido, 1 agua, 2 lava, 3 decoración sin colisión)
Cada celda del mapa es un CUBO GRANDE de 3x3x3 bloques (el "bloque" que ve el jugador, con su cuadrícula).
Desniveles de 1 cubo grande: el jugador los sube saltando (salto base). Columnas completas desde y = 0.

Forma de la isla, regiones y río salen del concepto (herramientas/mapa_mundo_concepto.py), con 3 celdas por
cada celda del concepto (216 x 216 celdas = 648 x 648 bloques). El relieve, terrazas, caminos, árboles,
flores, piedritas, torres, casas, faro, muelle, castillo y lava siguen el estilo del acercamiento aprobado.
"""
import heapq, json, math, os, random, sys
import numpy as np
from PIL import Image
from scipy import ndimage

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "juego", "datos", "mundo")
E = 3                     # bloques por cubo grande
F = 3                     # celdas finas por celda del concepto
SALTO_MIN = 2               # bloques: la raza que menos salta pasa 2 (caminando se sube 1, saltando 2 o más)
INICIO_PERROS = 30          # celdas alrededor de la base perruna con monstruos de nivel bajo


def generar(S):
    """Genera un continente desde su especificación S (ver ESPECS). Devuelve sus funciones de salida."""
    SEM = S["semilla"]                              # 0 en la isla de los gatos: así sale igual que siempre
    rnd = random.Random(11 + SEM)
    OX, OZ = S["origen"]                            # esquina del continente en bloques del mundo (origen global)
    BIO = S["bioma"]                                # zona -> bioma (bosque, pradera, pantano, costa, montana, nieve, volcan...)
    ROL = S["roles"]                                # papel -> zona: bosque (la base), pueblo, pantano, puerto, montana, fort

    # ------------------------------------------------------------------ concepto (sin su render)
    land0, REG = S["concepto"]()
    N0 = land0.shape[0]
    N = N0 * F


    def suave(seed, cel):
        r = np.random.RandomState(seed + SEM).rand(N // cel + 3, N // cel + 3)
        im = Image.fromarray((r * 255).astype(np.uint8)).resize(((N // cel + 3) * cel,) * 2, Image.BICUBIC)
        return np.array(im, dtype=float)[:N, :N] / 255.0          # [z, x]


    def ampliar(a):
        im = Image.fromarray(a.astype(np.float32), mode="F").resize((N, N), Image.BICUBIC)
        return np.array(im)


    # isla fina: borde suavizado + ruido fino de costa
    isla = (ampliar(ndimage.gaussian_filter(land0.astype(float), 0.8)) + (suave(21, 6) - 0.5) * 0.25) > 0.45
    isla = ndimage.binary_opening(isla, iterations=2)
    lab, n = ndimage.label(isla)
    if n > 1:
        tam = ndimage.sum(isla, lab, range(1, n + 1))
        isla = lab == (1 + int(np.argmax(tam)))
    # celdas que son de otro continente (el centro se genera con las islas vecinas para que el istmo calce con su
    # costa): no son tierra de este y no se escriben, salvo el tablero de los puentes
    AJ = S["ajenas"](N) if S.get("ajenas") else np.zeros((N, N), bool)
    isla &= ~AJ
    zz, xx = np.mgrid[0:N, 0:N]
    CENT = {k: (cx * F + 1, cz * F + 1) for k, ((cx, cz), *_r) in REG.items()}
    jit = (suave(23, 30) - 0.5) * 24
    dist = {k: np.hypot(xx - cx + jit, zz - cz - jit) for k, (cx, cz) in CENT.items()}
    claves = list(REG)
    region = np.array(claves)[np.argmin(np.stack([dist[k] for k in claves]), 0)]     # [z, x] -> clave
    bioma = np.array([BIO[k] for k in claves])[np.argmin(np.stack([dist[k] for k in claves]), 0)]

    nA, nB, nC, nD = suave(31, 30), suave(32, 12), suave(33, 6), suave(34, 4)


    # ---- relieve al estilo del Pantano Pulga: base en escalones (la misma fórmula) + cerros puestos a mano en cada zona
    N1, N2 = suave(41, 10), suave(42, 4)
    alt = 3 + 5 * (N1 - 0.35) + 1.2 * (N2 - 0.5)
    CERROS = S["cerros"]        # (x, z, radio, alto) en celdas del mundo, puestos sobre la tierra de cada región
    if S.get("colinas"):            # lomas repartidas por todo el terreno (isla de los perros y continente central)
        _rc = random.Random(300 + SEM)
        _tierra = np.argwhere(isla & (ndimage.distance_transform_edt(isla) > 6))
        _alto_bioma = {"montana": 1.6, "nieve": 1.6, "volcan": 1.4, "tormenta": 1.5, "ruinas": 0.9, "selva": 1.1,
                       "bosque": 0.65, "pradera": 0.6, "costa": 0.55, "pantano": 0.4, "desierto": 0.6, "sombra": 1.0}
        CERROS = list(CERROS)
        for _i in range(S["colinas"]):
            _z, _x = _tierra[_rc.randrange(len(_tierra))]
            _b = bioma[_z, _x]
            if _b == "costa" and S["id"] == "centro":
                continue                                    # los pasos (istmos) quedan bajos
            CERROS.append((int(_x), int(_z), _rc.uniform(7, 15), _rc.uniform(3.0, 6.0) * _alto_bioma.get(_b, 1.0)))
    for (_cx, _cz, _r, _h) in CERROS:
        alt = alt + _h * np.clip(1 - np.hypot(xx - _cx, zz - _cz) / _r, 0, 1)
    alt = alt + 1.2 * (bioma == "volcan")                     # roca volcánica, más alta
    dmar = ndimage.distance_transform_edt(isla)
    alt = np.minimum(alt, 1.5 + dmar * 1.1)                   # costa con acantilados cortos, como la referencia
    H = np.where(isla, np.clip(np.round(alt), 1, 16), 0).astype(int)

    # ------------------------------------------------------------------ río con valle
    rio = np.zeros((N, N), bool)
    pts = [(x * F + 1, z * F + 1) for (x, z) in S["rio"]]      # en celdas del concepto, de la naciente a la desembocadura
    seg = []
    for a, b in zip(pts, pts[1:]):
        for t in np.linspace(0, 1, 60):
            seg.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    seg = np.array(seg)
    drio = np.full((N, N), 999.0)
    for (sx, sz) in seg[::2]:
        drio = np.minimum(drio, np.hypot(xx - sx, zz - sz))
    # se ensancha hacia la desembocadura (en la isla de los gatos corre de oeste a este)
    if pts:
        _largo = math.hypot(pts[-1][0] - pts[0][0], pts[-1][1] - pts[0][1])
        _avance = ((xx - pts[0][0]) * (pts[-1][0] - pts[0][0]) + (zz - pts[0][1]) * (pts[-1][1] - pts[0][1])) / _largo ** 2 \
            if S.get("rio_ancho_por_avance") else (xx - pts[0][0]) / (pts[-1][0] - pts[0][0])
    else:
        _avance = np.zeros((N, N))
    ancho = 1.6 + (np.clip(_avance, 0, 1)) * 1.2
    rio = (drio <= ancho) & (zz > 0)
    valle = np.clip(1 + np.ceil(drio - ancho), 2, 99).astype(int)    # como la referencia: 2, 3, 4... desde la orilla
    H = np.where(isla & ~rio, np.minimum(H, np.maximum(valle, 2)), H)

    # pozas del pantano
    if S.get("cienaga_baja"):                       # ciénaga: terreno bajo y con más pozas (sin el Pantano Pulga estampado)
        _cb = isla & (bioma == "pantano") & ~rio
        H[_cb] = np.minimum(H[_cb], np.where(nC[_cb] > 0.5, 3, 2))
        pozas = isla & (bioma == "pantano") & (nD > 0.62) & (H <= 2) & ~rio
    else:
        pozas = isla & (bioma == "pantano") & (nD > 0.74) & (H <= 2) & ~rio
    H[pozas] = 1

    # ------------------------------------------------------------------ Pantano Pulga: el mapa de referencia, tal cual
    # Se estampa el mismo mapa de la imagen aprobada (herramientas/mapa_pantano_pulga.py): mismas alturas, río, puentes,
    # caminos, torre, casas, carpas, árboles y adornos. Cada cubo de la referencia es un cubo grande del juego (3 bloques).
    PP = {}
    REFM = np.zeros((N, N), bool)                       # celdas de tierra de la referencia
    REF_AGUA = np.zeros((N, N), bool)                   # su río (sin los puentes)
    REFZ = np.zeros((N, N), bool)
    W = None
    if S.get("pantano_pulga"):                          # solo la isla de los gatos
        exec(compile(open(os.path.join(RAIZ, "herramientas", "mapa_pantano_pulga.py"), encoding="utf-8").read(), "pantano_pulga", "exec"), PP)
        RX, RZ = S["pantano_pulga"]                         # esquina de la referencia en celdas del mundo
        # la imagen aprobada mira la referencia con x y z intercambiados (torre al centro, casas a la derecha, carpas a la
        # izquierda, montaña arriba): se estampa traspuesta para que en el juego se vea igual que en la imagen
        def W(x, z):
            return RX + z, RZ + x


        for _x in range(PP["GX"]):
            for _z in range(PP["GZ"]):
                if not PP["isl"][_x, _z]:
                    continue
                wx, wz = W(_x, _z)
                REFM[wz, wx] = True
                _p = PP["pathset"].get((_x, _z))
                if _p == "bridge":
                    H[wz, wx] = 2
                else:
                    H[wz, wx] = int(PP["hm"][_x, _z])
                    REF_AGUA[wz, wx] = (_x, _z) in PP["river"]
        isla |= REFM
        rio &= ~REFM
        pozas &= ~REFM
        # borde: el terreno vecino baja o sube de a poco hasta las alturas de la referencia
        _d, _idx = ndimage.distance_transform_edt(~REFM, return_indices=True)
        _t = np.clip(_d / 9.0, 0, 1)
        _borde = isla & ~REFM & (_d < 9)
        H[_borde] = np.clip(np.round(H[_idx[0], _idx[1]] * (1 - _t) + H * _t), 1, 16).astype(int)[_borde]
        # el río de la referencia sigue hacia el norte hasta juntarse con el río del mundo
        _ini = W(*PP["RP"][0])
        _cand = np.argwhere(rio & (zz < _ini[1]))
        _fin = tuple(_cand[np.argmin(np.hypot(_cand[:, 1] - _ini[0], _cand[:, 0] - _ini[1]))][::-1])
        _canal = np.zeros((N, N), bool)
        for _t in np.linspace(0, 1, 200):
            _cx = _ini[0] + (_fin[0] - _ini[0]) * _t + 2.5 * math.sin(_t * math.pi * 2)
            _cz = _ini[1] + (_fin[1] - _ini[1]) * _t
            _canal |= np.hypot(xx - _cx, zz - _cz) <= 1.6
        _canal &= ~REFM
        _dc = ndimage.distance_transform_edt(~_canal)
        _v = isla & ~REFM & ~_canal & (_dc < 4)
        H[_v] = np.minimum(H[_v], (1 + np.ceil(_dc[_v])).astype(int))
        rio |= _canal
        isla |= _canal
        H[_canal] = 1
        REFZ = ndimage.binary_dilation(REFM, iterations=3)  # sin árboles ni casas del mundo pegados a la referencia

    # lagunas (la del Bosque Bigotes en la isla de los gatos)
    for LAGO in S["lagos"]:
        _dl = np.hypot(xx - LAGO[0], zz - LAGO[1])
        _lago = isla & (_dl < 4.8)
        H = np.where(isla & ~_lago & (_dl < 8), np.minimum(H, (1 + np.ceil(_dl - 4.8)).astype(int)).clip(2), H)
        rio |= _lago
        H[_lago] = 1

    # ------------------------------------------------------------------ hitos (centros en celdas finas)
    TORRE_P = W(PP["TOWER"][0] + 1, PP["TOWER"][1] + 1) if W else None  # la Torre del Puente de la referencia
    # hitos de isla (el continente central no tiene pueblo, puerto ni castillo: sus papeles no están en ROL)
    CAST = (CENT[ROL["fort"]][0], CENT[ROL["fort"]][1] - 2) if "fort" in ROL else None
    PUEBLO = CENT[ROL["pueblo"]] if "pueblo" in ROL else None
    FARO = None
    MAR = S.get("lado_mar", "este")                                   # hacia dónde mira el puerto (faro y muelle)
    _cp = CENT[ROL["puerto"]] if "puerto" in ROL else None
    for r in (range(4, 60) if _cp else ()):                                            # costa del puerto (hacia el mar) más cercana al centro
        if MAR == "este":
            cands = [(x, z) for x in range(N) for z in range(_cp[1] - 6, _cp[1] + 7)
                     if isla[z, x] and not rio[z, x] and dmar[z, x] <= 2 and x > _cp[0]]
        else:                                                         # "sur"
            cands = [(x, z) for z in range(N) for x in range(_cp[0] - 6, _cp[0] + 7)
                     if isla[z, x] and not rio[z, x] and dmar[z, x] <= 2 and z > _cp[1]]
        if cands:
            FARO = min(cands, key=lambda c: abs(c[0] - _cp[0]) + abs(c[1] - _cp[1]))
            break
    TORRE_PU = (_cp[0] - 8, _cp[1]) if _cp else None


    def _f(c):                      # celda del concepto (de esta grilla) -> celda fina
        return (int(c[0]) * F + 1, int(c[1]) * F + 1)


    def meseta(c, r1, h1, r2=None, h2=None):
        d = np.hypot(xx - c[0], zz - c[1])
        m = isla & ~rio & (d < r1)
        H[m] = h1
        if r2:
            m2 = isla & ~rio & (d >= r1) & (d < r2)
            H[m2] = np.minimum(np.maximum(H[m2], h2), h2)


    if CAST:
        meseta(CAST, 13, 5, 16, 4)
    if PUEBLO:
        meseta(PUEBLO, 10, 4)
    CUMBRE = S.get("cumbre")                                       # nido del dragón (gatos) o cumbre nevada
    if CUMBRE:
        meseta(CUMBRE, 6, int(H[CUMBRE[1], CUMBRE[0]]))
    VOLCAN = S.get("volcan")
    CRATER = np.zeros((N, N), bool)
    _hv = 0
    if VOLCAN:
        _dv = np.hypot(xx - VOLCAN[0], zz - VOLCAN[1])
        _hv = int(H[VOLCAN[1], VOLCAN[0]])
        H[(_dv < 4.5) & isla] = _hv                                 # borde del cráter
        CRATER = isla & (_dv < 2.6)
        H[CRATER] = _hv - 1
    MOLINO = S.get("molino")
    if MOLINO:
        meseta(MOLINO, 3.5, int(H[MOLINO[1], MOLINO[0]]))
    if TORRE_PU:
        meseta(TORRE_PU, 3.5, 3)
    MAZMORRAS = [(_f(c), t, nom, nv) for (c, t, nom, nv) in S.get("mazmorras", [])] if S.get("mazmorras") else []
    for i_, (_c, _t, _n, _v) in enumerate(MAZMORRAS):            # en tierra firme, lejos de la costa y del río
        if not (isla[_c[1], _c[0]] and dmar[_c[1], _c[0]] >= 7 and drio[_c[1], _c[0]] > 6):
            _b = bioma[_c[1], _c[0]]
            _ok = np.argwhere(isla & (dmar >= 7) & (drio > 6) & (bioma == _b))
            if len(_ok):
                _j = np.argmin(np.hypot(_ok[:, 1] - _c[0], _ok[:, 0] - _c[1]))
                MAZMORRAS[i_] = ((int(_ok[_j][1]), int(_ok[_j][0])), _t, _n, _v)
    for (_c, _t, _n, _v) in MAZMORRAS:                              # explanada de cada entrada de mazmorra
        meseta(_c, 5.5, max(2, int(H[_c[1], _c[0]])))

    # lava de la fortaleza: vetas y charcos, fuera del castillo
    lava = isla & (bioma == "volcan") & ~rio & ((np.abs(nC - 0.5) < 0.035) | (nD > 0.86))
    if CAST:
        lava &= np.hypot(xx - CAST[0], zz - CAST[1]) > 17
    lava |= CRATER

    # ------------------------------------------------------------------ caminos (A*, escalones de 1 cubo)
    # APAR_G: la base del bando de este continente (gatos: campamento del bosque; perros: Prados del Hueso)
    if S.get("base"):
        _bx, _bz = S["base"]
        APAR_G = (CENT[ROL["bosque"]][0] + _bx, CENT[ROL["bosque"]][1] + _bz)
        meseta(APAR_G, 6, int(H[APAR_G[1], APAR_G[0]]))             # claro del campamento
    else:                           # continente sin base: se valida desde el centro de su primera zona
        APAR_G = CENT[list(S["zonas"])[0]]
    APAR_P = (CAST[0], CAST[1] + 19) if CAST else None               # puerta del castillo (en la isla de los gatos, la base perruna vieja)
    if W:
        _cam_ref = [c for c, v in PP["pathset"].items() if v == "path"]
        _c = min(_cam_ref, key=lambda c: abs(c[0] - 31) + abs(c[1] - 40))   # camino que sube a la torre
        _nodo_pantano = W(*_c)
    elif "pantano" in ROL:
        _nodo_pantano = CENT[ROL["pantano"]]
    if ROL:
        NODOS = {ROL["bosque"]: APAR_G, ROL["pueblo"]: (PUEBLO[0], PUEBLO[1] + 3), ROL["pantano"]: _nodo_pantano,
                 ROL["puerto"]: (TORRE_PU[0], TORRE_PU[1] + 5), ROL["fort"]: APAR_P, ROL["montana"]: CENT[ROL["montana"]]}
        ARISTAS = [(ROL[a], ROL[b]) for (a, b) in S["aristas"]]
    else:                           # continente central: un nodo por zona (y los extremos de los pasos), aristas por zona
        NODOS = {}
        for k in S["nodos_zonas"]:                 # el punto de cada zona, tierra adentro y fuera de la lava
            _c = CENT[k]
            _ok = np.argwhere(isla & (dmar >= 10) & ~lava & (bioma == BIO[k]) & ~rio)
            if len(_ok) and not (isla[_c[1], _c[0]] and dmar[_c[1], _c[0]] >= 10 and not lava[_c[1], _c[0]]):
                _j = np.argmin(np.hypot(_ok[:, 1] - _c[0], _ok[:, 0] - _c[1]))
                _c = (int(_ok[_j][1]), int(_ok[_j][0]))
            NODOS[k] = _c
        NODOS.update({k: _f(c) for k, c in S.get("nodos", {}).items()})
        ARISTAS = list(S["aristas"])
    # puentes de piedra: de la costa de la isla vecina (afuera, en celdas ajenas) hasta la costa de este continente
    PUENTES = []                    # (fila, [celdas x del tablero], x de la tierra de este lado, altura afuera en bloques)
    for p_ in S.get("puentes", []):
        for i_, zr in enumerate((p_["fila"], p_["fila"] + 1)):
            x_, d_ = p_["x"][i_], p_["dir"]
            xs_ = []
            while 0 <= x_ < N and not isla[zr, x_]:
                xs_.append(x_)
                x_ += d_
            PUENTES.append((zr, xs_, x_, p_["h"][i_], d_, i_))
        NODOS[p_["nodo"]] = (x_ + d_ * 2, p_["fila"])
    camino = np.zeros((N, N), bool)
    puente = np.zeros((N, N), bool)
    prohibido = np.hypot(xx - CAST[0], zz - CAST[1]) < 15 if CAST else np.zeros((N, N), bool)


    def libre_nodo(c):
        x, z = c
        for r in range(0, 20):
            for dx in range(-r, r + 1):
                for dz in range(-r, r + 1):
                    a, b = x + dx, z + dz
                    if 0 <= a < N and 0 <= b < N and isla[b, a] and not rio[b, a] and not lava[b, a] and not pozas[b, a]:
                        return (a, b)
        return c


    NODOS = {k: libre_nodo(v) for k, v in NODOS.items()}


    def astar(a, b):
        ab = {a: 0}
        prev = {}
        pq = [(0, a)]
        while pq:
            f, c = heapq.heappop(pq)
            if c == b:
                break
            g = ab[c]
            for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n_ = (c[0] + dx, c[1] + dz)
                x, z = n_
                if not (0 <= x < N and 0 <= z < N) or not isla[z, x] or lava[z, x] or REF_AGUA[z, x]:
                    continue
                if (REFM[z, x] or REFM[c[1], c[0]]) and abs(int(H[z, x]) - int(H[c[1], c[0]])) > 1:
                    continue                            # dentro de la referencia se camina por su propio terreno
                if prohibido[z, x] and CAST and np.hypot(x - CAST[0], z - CAST[1]) > 3 and not (abs(x - CAST[0]) <= 1 and z > CAST[1]):
                    continue
                costo = 1 + 2.5 * abs(int(H[z, x]) - int(H[c[1], c[0]])) + (3 if rio[z, x] else 0) + (2 if pozas[z, x] else 0)
                ng = g + costo
                if ng < ab.get(n_, 1e18):
                    ab[n_] = ng
                    prev[n_] = c
                    heapq.heappush(pq, (ng + abs(x - b[0]) + abs(z - b[1]), n_))
        ruta = [b]
        while ruta[-1] != a:
            ruta.append(prev[ruta[-1]])
        return ruta[::-1]


    for (u, v) in ARISTAS:
        ruta = astar(NODOS[u], NODOS[v])
        hs = [int(H[z, x]) if not rio[z, x] else 2 for (x, z) in ruta]
        fijo = [bool(REFM[z, x]) for (x, z) in ruta]    # la referencia no se toca
        for _ in range(4):
            for i in range(1, len(hs)):                 # escalones de máximo 1 cubo
                if not fijo[i]:
                    hs[i] = max(min(hs[i], hs[i - 1] + 1), hs[i - 1] - 1)
            for i in range(len(hs) - 2, -1, -1):
                if not fijo[i]:
                    hs[i] = max(min(hs[i], hs[i + 1] + 1), hs[i + 1] - 1)
        for (x, z), h in zip(ruta, hs):
            if REFM[z, x]:
                continue
            if rio[z, x]:
                puente[z, x] = True
                continue
            for dx, dz in ((0, 0), (1, 0), (0, 1)):
                a, b = x + dx, z + dz
                if 0 <= a < N and 0 <= b < N and isla[b, a] and not REFM[b, a] and not rio[b, a] and not lava[b, a] and (dx == 0 and dz == 0 or not camino[b, a]):
                    H[b, a] = max(h, 1)
                    camino[b, a] = True
                    pozas[b, a] = False
    puente &= rio

    # ------------------------------------------------------------------ colores
    VAR = random.Random(5 + SEM)
    PASTO = {"bosque": [(78, 160, 70), (92, 176, 80)], "pradera": [(112, 188, 86), (126, 200, 96)], "pantano": [(100, 172, 80), (112, 182, 88)],
             "costa": [(134, 192, 90), (146, 200, 100)], "montana": [(104, 160, 80), (118, 170, 88)], "volcan": [(92, 70, 68), (106, 80, 74)],
             "nieve": [(214, 228, 236), (228, 238, 244)],
             # biomas del continente central
             "desierto": [(226, 196, 130), (234, 206, 142)], "selva": [(46, 140, 84), (56, 152, 92)],
             "ruinas": [(150, 150, 120), (162, 160, 128)], "sombra": [(70, 60, 92), (82, 68, 106)],
             "tormenta": [(110, 130, 150), (122, 142, 162)]}
    LADO_BIOMA = {"desierto": (196, 160, 100), "ruinas": (110, 108, 96), "sombra": (50, 42, 64), "tormenta": (80, 90, 104)}
    MONTE = ("montana", "nieve")                    # biomas de montaña (lados de piedra, pinos, cumbre blanca)
    TIERRA, PIEDRA, PIEDRA_C, NIEVE = (128, 90, 58), (120, 116, 116), (150, 148, 146), (246, 248, 252)
    ARENA, CAMINO_C, AGUA, AGUA_C, POZA = (226, 206, 150), (198, 162, 108), (66, 140, 210), (110, 176, 232), (70, 100, 90)
    MADERA, MADERA_C, LAVA_C = (150, 104, 62), (176, 124, 72), (255, 120, 40)


    def var(c, k=0.035):
        f = 1 + VAR.uniform(-k, k)
        return tuple(max(0, min(255, int(v * f))) for v in c)


    # ------------------------------------------------------------------ armado de columnas (cubos grandes)
    col = {}                    # (cx, cy, cz) -> (color, clase, color_arriba o None)   en celdas
    deco = []                   # (bx, by, bz, color[, lado])  adornos sin colisión (clase 3), lado 1 si no se dice
    luces = []                  # (bx, by, bz, r, g, b, alcance)


    def poner(cx, cy, cz, c, cl=0, top=None):
        col[(cx, cy, cz)] = (c, cl, top)


    for z in range(N):
        for x in range(N):
            if REFM[z, x]:
                continue                # la referencia se estampa al final
            if not isla[z, x]:
                poner(x, 0, z, AGUA_C if (x * 3 + z * 7) % 11 == 0 else AGUA, 1)
                continue
            k = region[z, x]
            b_ = BIO[k]
            if rio[z, x] and not puente[z, x]:
                poner(x, 0, z, AGUA_C if (x + z) % 9 == 0 else AGUA, 1)
                continue
            if puente[z, x]:
                poner(x, 0, z, AGUA, 1)
                poner(x, 1, z, MADERA_C)
                continue
            h = int(H[z, x])
            if pozas[z, x]:
                poner(x, 0, z, POZA, 1)
                continue
            if camino[z, x]:
                top = CAMINO_C
            elif lava[z, x]:
                top = LAVA_C
            elif (b_ == "montana" and h >= 11) or (b_ == "nieve" and h >= 6):
                top = NIEVE
            elif (b_ == "montana" and h >= 8) or (b_ == "nieve" and h >= 5 and (x * 5 + z * 3) % 7 == 0):
                top = PIEDRA_C
            elif dmar[z, x] < 2.5 and h <= 2 and b_ not in ("volcan", "sombra"):
                top = ARENA
            elif (drio[z, x] < ancho[z, x] + 1.2) and h <= 2:
                top = ARENA
            else:
                top = PASTO[b_][(x * 7 + z * 3) % 5 == 0]
            lado = PIEDRA if b_ in MONTE + ("volcan",) else LADO_BIOMA.get(b_, TIERRA)
            for y in range(h):
                costado = PIEDRA if (h - y) > 3 else lado
                if y == h - 1:          # como en la referencia: pasto (o camino, arena...) arriba y tierra o piedra a los lados
                    if lava[z, x]:
                        poner(x, y, z, var(top), 2)
                    else:
                        poner(x, y, z, var(costado), 0, var(top))
                else:
                    poner(x, y, z, var(costado))
            if lava[z, x] and rnd.random() < 0.08:
                luces.append((x * E + 1.5, h * E + 1, z * E + 1.5, 255, 150, 60, 3.0))

    ocupado_obj = REFZ.copy()


    def suelo(x, z):
        return int(H[z, x])


    def libre(x, z, r=1, plano=True):
        for dx in range(-r, r + 1):
            for dz in range(-r, r + 1):
                a, b = x + dx, z + dz
                if not (0 <= a < N and 0 <= b < N) or not isla[b, a] or rio[b, a] or camino[b, a] or lava[b, a] or pozas[b, a] or ocupado_obj[b, a]:
                    return False
                if plano and H[b, a] != H[z, x]:
                    return False
        return True


    FIJO = np.zeros((N, N), bool)          # celdas con edificios y objetos: su terreno no se suaviza
    ARBOLES = []                           # (cx, cz, tipo): se construyen al final con bloques chicos sobre el terreno fino
    DECO_SUELO = []                        # índices de `deco` apoyados en el suelo: su altura se recalcula al final


    def marcar(x, z, r, fijo=True):
        ocupado_obj[max(0, z - r):z + r + 1, max(0, x - r):x + r + 1] = True
        if fijo:
            FIJO[max(0, z - r):z + r + 1, max(0, x - r):x + r + 1] = True


    # ---- torre de captura (estilo del acercamiento)
    def torre(cx, cz):
        g = suelo(cx, cz)
        for dx in range(3):
            for dz in range(3):
                for y in range(g, g + 7):
                    poner(cx - 1 + dx, y, cz - 1 + dz, var((132, 132, 138)) if y < g + 6 else (160, 160, 166))
        for (dx, dz) in [(0, 0), (2, 0), (0, 2), (2, 2)]:
            poner(cx - 1 + dx, g + 7, cz - 1 + dz, (176, 176, 182))
        poner(cx, g, cz + 1, (40, 26, 26)); poner(cx, g + 1, cz + 1, (40, 26, 26))
        deco.append(((cx) * E + 1, (g + 8) * E, (cz) * E + 1, (110, 80, 50)))
        deco.append(((cx) * E + 1, (g + 8) * E + 1, (cz) * E + 1, (110, 80, 50)))
        deco.append(((cx) * E + 2, (g + 8) * E + 1, (cz) * E + 1, (220, 50, 46)))
        luces.append((cx * E + 1.5, (g + 2) * E, (cz + 2) * E + 0.5, 255, 200, 120, 4.0))
        marcar(cx, cz, 3)


    # ---- casa gatuna (paredes crema, techo de color, puerta y ventanas con luz)
    def casa(cx, cz, techo):
        g = suelo(cx, cz)
        for dx in range(3):
            for dz in range(3):
                for y in range(g, g + 2):
                    poner(cx - 1 + dx, y, cz - 1 + dz, var((236, 220, 186)))
                poner(cx - 1 + dx, g + 2, cz - 1 + dz, var(techo))
        for dx in range(3):
            poner(cx - 1 + dx, g + 3, cz, var(techo))
        poner(cx - 1, g + 4, cz, techo); poner(cx + 1, g + 4, cz, techo)          # orejas de gato en el techo
        poner(cx, g, cz + 1, (130, 84, 46))
        deco.append(((cx + 1) * E + 1, (g + 1) * E + 1, (cz + 1) * E + 3, (255, 220, 130)))
        luces.append(((cx) * E + 1.5, (g + 1) * E + 1, (cz + 2) * E + 0.5, 255, 210, 120, 3.0))
        marcar(cx, cz, 2)


    # ---- árboles del acercamiento
    def arbol(cx, cz, tipo):
        """Se anota; se arma al final con bloques de 1 (unas 3 veces el alto del personaje), ver arbol_chico()."""
        ARBOLES.append((cx, cz, tipo))
        marcar(cx, cz, 0, fijo=False)


    # ---- castillo de la Fortaleza del Huargo
    def castillo(cx, cz):
        g = 5
        MURO, MURO_C, ROJO = (84, 70, 74), (106, 90, 92), (200, 40, 44)
        x0, x1, z0, z1 = cx - 9, cx + 9, cz - 7, cz + 7
        for x in range(x0, x1 + 1):
            for z in range(z0, z1 + 1):
                borde = x in (x0, x1) or z in (z0, z1)
                puerta = z == z1 and abs(x - cx) <= 1
                if borde and not puerta:
                    for y in range(g, g + 4):
                        poner(x, y, z, var(MURO))
                    if (x + z) % 2 == 0:
                        poner(x, g + 4, z, var(MURO_C))
        for (tx, tz) in [(x0, z0), (x1, z0), (x0, z1), (x1, z1)]:              # torres de esquina con techo rojo
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    for y in range(g, g + 7):
                        poner(tx + dx, y, tz + dz, var(MURO))
                    poner(tx + dx, g + 7, tz + dz, var(ROJO))
            poner(tx, g + 8, tz, ROJO)
        for dx in range(-3, 4):                                                    # torre del homenaje
            for dz in range(-3, 3):
                for y in range(g, g + 9):
                    poner(cx + dx, y, cz - 1 + dz, var(MURO))
                poner(cx + dx, g + 9, cz - 1 + dz, var(ROJO))
        for dx in (-1, 0, 1):
            poner(cx + dx, g, cz + 2, (40, 24, 24)); poner(cx + dx, g + 1, cz + 2, (40, 24, 24))
            poner(cx + dx, g + 2, cz + 2, (40, 24, 24))
        luces.append((cx * E + 1.5, (g + 2) * E, (cz + 3) * E, 255, 140, 60, 6.0))
        for x in (cx - 2, cx + 2):
            luces.append((x * E + 1.5, (g + 3) * E, (z1 + 1) * E, 255, 170, 80, 4.0))
        ocupado_obj[z0 - 1:z1 + 2, x0 - 1:x1 + 2] = True


    # ---- faro y muelle del puerto
    def faro(cx, cz):
        g = suelo(cx, cz)
        for y in range(g, g + 9):
            c = (236, 60, 56) if ((y - g) // 2) % 2 == 0 else (246, 244, 240)
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    if abs(dx) + abs(dz) < 2 or y < g + 2:
                        poner(cx + dx, y, cz + dz, var(c, 0.02))
        poner(cx, g + 9, cz, (255, 236, 140))
        poner(cx, g + 10, cz, (200, 40, 44))
        luces.append((cx * E + 1.5, (g + 9) * E + 1.5, cz * E + 1.5, 255, 236, 150, 10.0))
        marcar(cx, cz, 2)


    def muelle(cx, cz, largo=9):
        if MAR == "sur":                            # hacia el sur: se recorre z
            for i in range(largo):
                z = cz + i
                if 0 <= z < N and not isla[z, cx]:
                    for x in (cx, cx + 1):
                        poner(x, 0, z, (110, 80, 54))
                        poner(x, 1, z, var(MADERA_C))
            luces.append((cx * E + 1.5, 2 * E + 1, (cz + largo - 1) * E + 1.5, 255, 210, 120, 4.0))
            return
        for i in range(largo):
            x = cx + i
            if 0 <= x < N and not isla[cz, x]:
                for z in (cz, cz + 1):
                    poner(x, 0, z, (110, 80, 54))
                    poner(x, 1, z, var(MADERA_C))
        luces.append(((cx + largo - 1) * E + 1.5, 2 * E + 1, cz * E + 1.5, 255, 210, 120, 4.0))


    # ---- campamento perruno: carpas y empalizada de hueso
    def carpa(cx, cz):
        g = suelo(cx, cz)
        for dx in range(3):
            poner(cx - 1 + dx, g, cz, var(MADERA)); poner(cx - 1 + dx, g, cz + 1, var(MADERA))
            poner(cx - 1 + dx, g + 1, cz, var((130, 90, 54)))
        poner(cx, g + 2, cz, (200, 50, 46))
        marcar(cx, cz, 2)


    # ------------------------------------------------------------------ colocar hitos
    # (la torre del pantano viene en la referencia)
    if TORRE_PU:
        torre(*TORRE_PU)
    if CAST:
        castillo(*CAST)
    if FARO:
        faro(*FARO)
        if MAR == "sur":
            # muelle desde la costa más cercana al este del faro, hacia el sur
            for dx in range(3, 12):
                x = FARO[0] + dx
                zs = [z for z in range(FARO[1] - 6, N - 1) if isla[z, x] and not isla[z + 1, x]]
                if zs:
                    muelle(x, zs[0] + 1)
                    break
        else:
            # muelle desde la costa más cercana al sur del faro
            for dz in range(3, 12):
                z = FARO[1] + dz
                xs = [x for x in range(FARO[0] - 6, N - 1) if isla[z, x] and not isla[z, x + 1]]
                if xs:
                    muelle(xs[0] + 1, z)
                    break
    COLORES_TECHO = [(206, 82, 72), (70, 136, 192), (226, 160, 70), (150, 90, 170), (90, 170, 120)]
    puestas = 0
    for ang in (np.linspace(0, 2 * math.pi, 11)[:-1] if PUEBLO else ()):
        for rr in (7, 8, 9, 10):
            x = int(PUEBLO[0] + rr * math.cos(ang)); z = int(PUEBLO[1] + rr * math.sin(ang))
            if 0 < x < N - 1 and 0 < z < N - 1 and libre(x, z, 1):
                casa(x, z, COLORES_TECHO[puestas % len(COLORES_TECHO)]); puestas += 1
                break
    def cerca_libre(c, r=1, maxr=8):
        for rr in range(0, maxr):
            for dx in range(-rr, rr + 1):
                for dz in range(-rr, rr + 1):
                    if max(abs(dx), abs(dz)) == rr and 0 < c[0] + dx < N - 1 and 0 < c[1] + dz < N - 1 and libre(c[0] + dx, c[1] + dz, r):
                        return (c[0] + dx, c[1] + dz)
        return None


    for (dx, dz) in ([(-10, 2), (-4, -8), (8, -6), (14, 2)] if FARO else ()):     # casas del puerto (techo azul)
        c = cerca_libre((FARO[0] + dx, FARO[1] + dz))
        if c:
            casa(c[0], c[1], (70, 136, 192))
    _cb = APAR_P if S.get("campamento") == "castillo" else APAR_G
    camp = (_cb[0] + 3, _cb[1] + 3)                                                 # campamento perruno junto a la base
    for (dx, dz) in ([(0, 0), (5, 1), (2, 5), (7, 6)] if S.get("campamento") else ()):
        c = cerca_libre((camp[0] + dx, camp[1] + dz), 1, 4)
        if c:
            carpa(*c)
    for t in (np.linspace(0, math.pi * 1.3, 30) if S.get("campamento") else ()):   # empalizada de hueso
        x, z = int(camp[0] + 4 + 9 * math.cos(t + 2.3)), int(camp[1] + 3 + 8 * math.sin(t + 2.3))
        if 0 <= x < N and 0 <= z < N and isla[z, x] and not camino[z, x] and not lava[z, x] and not ocupado_obj[z, x]:
            g = suelo(x, z)
            poner(x, g, z, var(MADERA)); poner(x, g + 1, z, (240, 232, 210))

    # ---- hitos hechos a mano por zona -------------------------------------------------
    def retop(x, z, c):
        """Cambia el color de arriba de la columna (huertos, plaza)."""
        g = suelo(x, z)
        if (x, g - 1, z) in col:
            cc, cl, _t = col[(x, g - 1, z)]
            col[(x, g - 1, z)] = (cc, cl, var(c, 0.03))


    FAROLES = []


    def farol(x, z):
        """Se arma al final sobre el terreno fino: poste de 1 bloque de ancho y 3 de alto con farol encendido."""
        FAROLES.append((x, z))
        marcar(x, z, 0, fijo=False)


    # Pueblo Michi: fuente en la plaza, huertos y el molino de la loma
    def fuente(cx, cz):
        g = suelo(cx, cz)
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                retop(cx + dx, cz + dz, (186, 178, 168))                         # plaza empedrada
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                if dx or dz:
                    poner(cx + dx, g, cz + dz, (150, 150, 156), 0, (176, 176, 182))
        poner(cx, g - 1, cz, (150, 150, 156), 1, AGUA_C)                           # agua al centro
        deco.append((cx * E + 1, g * E, cz * E + 1, (110, 176, 232), 1))
        deco.append((cx * E + 1.25, g * E + 1, cz * E + 1.25, (190, 226, 250), 0.5))
        luces.append((cx * E + 1.5, (g + 1) * E, cz * E + 1.5, 150, 200, 255, 3.0))
        marcar(cx, cz, 2)


    def huerto(x0, z0, w, l):
        for x in range(x0, x0 + w):
            for z in range(z0, z0 + l):
                if not libre(x, z, 0, False):
                    continue
                retop(x, z, (120, 84, 54))
                g = suelo(x, z)
                for i in range(3):                                                  # surcos: zanahorias y lechugas
                    c = (240, 130, 40) if (x + z) % 2 else (120, 200, 80)
                    deco.append((x * E + i + 0.3, g * E, z * E + 0.6, (90, 170, 70), 0.4))
                    deco.append((x * E + i + 0.3, g * E, z * E + 1.9, c, 0.4))
                marcar(x, z, 0)


    def molino(cx, cz):
        g = suelo(cx, cz)
        for y in range(g, g + 6):
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    if abs(dx) + abs(dz) < 2 or y < g + 2:
                        poner(cx + dx, y, cz + dz, var((236, 220, 186)))
        for dx in (-1, 0, 1):
            poner(cx + dx, g + 6, cz, (206, 82, 72)); poner(cx, g + 6, cz + dx, (206, 82, 72))
        poner(cx, g + 7, cz, (206, 82, 72))
        poner(cx, g, cz + 1, (130, 84, 46))
        yc = (g + 4) * E + 1.5
        for i in range(-5, 6):                                                      # aspas en cruz
            if i:
                deco.append(((cx + 1) * E + 1.2, yc + i - 0.5, cz * E + 1, (240, 236, 226), 1))
                deco.append(((cx + 1) * E + 1.2, yc - 0.5, cz * E + 1 + i, (240, 236, 226), 1))
        deco.append(((cx + 1) * E + 1.2, yc - 0.5, cz * E + 1, (110, 80, 50), 1))
        marcar(cx, cz, 3)


    # Montaña Bigote: el nido del dragón en la cumbre
    def nido(cx, cz):
        g = suelo(cx, cz)
        for a in np.linspace(0, 2 * math.pi, 28)[:-1]:
            x, z = int(round(cx + 4.5 * math.cos(a))), int(round(cz + 4.5 * math.sin(a)))
            if abs(a - math.pi / 2) > 0.35:                                         # entrada por el sur
                poner(x, g, z, var((92, 86, 90)), 0, (112, 106, 110))
                if rnd.random() < 0.4:
                    poner(x, g + 1, z, var((92, 86, 90)))
        for (dx, dz, c) in [(0, 0, (90, 200, 110)), (1, 0, (220, 70, 60)), (0, 1, (240, 200, 90))]:   # huevos de dragón
            deco.append(((cx + dx) * E + 0.6, g * E, (cz + dz) * E + 0.6, c, 1.6))
        for _ in range(14):                                                         # huesos
            deco.append((cx * E + rnd.uniform(-9, 10), g * E, cz * E + rnd.uniform(-9, 10), (240, 232, 210), rnd.choice([0.5, 0.7])))
        luces.append((cx * E + 1.5, (g + 1) * E, cz * E + 1.5, 140, 255, 160, 6.0))
        marcar(cx, cz, 5)


    # Fortaleza del Huargo: árboles secos, huesos y el cráter del volcán
    def arbol_seco(cx, cz):
        ARBOLES.append((cx, cz, "seco"))
        marcar(cx, cz, 1, fijo=False)


    # Puerto: botes, cajas y barriles en el muelle
    def bote(x, z):
        for i in range(3):
            poner(x + i, 1, z, (120, 80, 48), 0, (150, 104, 62))
        deco.append(((x + 1) * E + 1.2, 2 * E, z * E + 1.2, (110, 80, 50), 0.6))
        for j in range(4):
            deco.append(((x + 1) * E + 1.2, 2 * E + 0.6 + j, z * E + 1.2, (110, 80, 50), 0.6))
        deco.append(((x + 1) * E + 1.8, 2 * E + 1.6, z * E + 0.9, (246, 244, 240), 1.2))


    if PUEBLO:
        fuente(*PUEBLO)
        huerto(PUEBLO[0] - 22, PUEBLO[1] - 4, 6, 4)
        huerto(PUEBLO[0] + 14, PUEBLO[1] + 12, 5, 4)
        huerto(PUEBLO[0] - 6, PUEBLO[1] + 16, 6, 3)
    if MOLINO:
        molino(*MOLINO)
    if CUMBRE and S.get("nido", True):
        nido(*CUMBRE)
    for _a in (np.linspace(0, 2 * math.pi, 7)[:-1] if S.get("base") else ()):         # faroles del campamento gatuno
        _x, _z = int(APAR_G[0] + 5 * math.cos(_a)), int(APAR_G[1] + 5 * math.sin(_a))
        if libre(_x, _z, 0, False):
            farol(_x, _z)
    for _a in (np.linspace(0, 2 * math.pi, 9)[:-1] if PUEBLO else ()):               # faroles de la plaza
        _x, _z = int(PUEBLO[0] + 4 * math.cos(_a)), int(PUEBLO[1] + 4 * math.sin(_a))
        if libre(_x, _z, 0, False):
            farol(_x, _z)
    if VOLCAN:
        luces.append((VOLCAN[0] * E + 1.5, (_hv + 1) * E, VOLCAN[1] * E + 1.5, 255, 120, 40, 12.0))
    if FARO:
        for _i in range(3):                                                         # botes amarrados frente al puerto
            for _r in range(4, 14):
                _x, _z = (FARO[0] + _r, FARO[1] + 4 + _i * 4) if MAR == "este" else (FARO[0] - 7 + _i * 5, FARO[1] + _r)
                if 0 < _x < N - 4 and 0 < _z < N - 1 and not isla[_z, _x] and not any(isla[_z, _x + k] for k in range(4)) and (_x, 1, _z) not in col:
                    bote(_x, _z)
                    break
        for _ in range(10):                                                         # cajas y barriles
            _x, _z = FARO[0] + rnd.randint(-7, 2), FARO[1] + rnd.randint(-5, 8)
            if 0 < _x < N and 0 < _z < N and libre(_x, _z, 0, False):
                g = suelo(_x, _z)
                if rnd.random() < 0.5:
                    deco.append((_x * E + 0.5, g * E, _z * E + 0.5, (160, 112, 64), 1.5))
                else:
                    deco.append((_x * E + 0.7, g * E, _z * E + 0.7, (120, 76, 46), 1.2))
                    deco.append((_x * E + 0.6, g * E + 0.5, _z * E + 0.6, (90, 60, 40), 1.4))

    # ---- continente central: entradas de mazmorra (una por bioma) y columnas de las ruinas
    PORTAL = [(170, 90, 255), (214, 150, 255), (120, 60, 200)]       # brillo morado de las entradas

    def portal(x, g, z):
        """Puerta brillante morada de 1 cubo grande (decoración sin colisión) con luz."""
        for i in range(3):
            for j in range(3):
                deco.append((x * E + i, g * E + j, z * E + 1.4, PORTAL[(i + j) % 3], 1))
        luces.append((x * E + 1.5, g * E + 1.5, z * E + 2, 190, 110, 255, 6.0))

    def mazmorra(cx, cz, tipo):
        g = suelo(cx, cz)
        PI_, PO = (176, 170, 150), (130, 126, 112)
        if tipo == "cripta":                                       # mausoleo de piedra con techo escalonado
            for dx in range(-2, 3):
                for dz in range(-2, 3):
                    for y in range(g, g + 3):
                        if abs(dx) == 2 or abs(dz) == 2:
                            poner(cx + dx, y, cz + dz, var(PI_))
                    poner(cx + dx, g + 3, cz + dz, var(PO))
            for dx in range(-1, 2):
                for dz in range(-1, 2):
                    poner(cx + dx, g + 4, cz + dz, var(PI_))
            poner(cx, g + 5, cz, (220, 210, 170))
            for (dx, dz) in ((-3, 2), (3, 2)):                        # columnas en la entrada
                for y in range(g, g + 3):
                    poner(cx + dx, y, cz + dz, var(PI_))
        elif tipo == "nido":                                       # anillo de rocas musgosas con huevos gigantes
            for a in np.linspace(0, 2 * math.pi, 22)[:-1]:
                if abs(a - math.pi / 2) > 0.4:
                    x, z = int(round(cx + 4 * math.cos(a))), int(round(cz + 4 * math.sin(a)))
                    poner(x, g, z, var((70, 110, 70)), 0, (90, 150, 80))
                    if rnd.random() < 0.5:
                        poner(x, g + 1, z, var((70, 110, 70)))
            for (dx, dz, c) in ((-1, -1, (90, 220, 120)), (1, -1, (120, 240, 150)), (0, -2, (70, 200, 110))):
                deco.append(((cx + dx) * E + 0.4, g * E, (cz + dz) * E + 0.4, c, 2.2))
            luces.append((cx * E + 1.5, (g + 1) * E, cz * E + 1.5, 120, 255, 150, 6.0))
        elif tipo == "piramide":                                   # pirámide escalonada de arenisca
            for k in range(5):
                r = 4 - k
                for dx in range(-r, r + 1):
                    for dz in range(-r, r + 1):
                        poner(cx + dx, g + k, cz + dz, var((214, 184, 120) if k % 2 == 0 else (196, 166, 104)))
            poner(cx, g + 5, cz, (255, 214, 90))
            for y in (g, g + 1):
                poner(cx, y, cz + 4, (40, 30, 26))
            portal(cx, g, cz + 5)
        elif tipo == "cueva":                                      # cúpula de hielo con la boca oscura
            for dx in range(-3, 4):
                for dz in range(-3, 4):
                    alto = 3 - int(math.hypot(dx, dz) * 0.8)
                    for y in range(g, g + max(0, alto)):
                        poner(cx + dx, y, cz + dz, var((170, 220, 245) if (dx + dz + y) % 3 else (140, 200, 235)))
            for y in (g, g + 1):
                poner(cx, y, cz + 3, (30, 50, 70))
            luces.append((cx * E + 1.5, (g + 1) * E, (cz + 4) * E, 150, 220, 255, 6.0))
        elif tipo == "torre_rayo":                                 # torre alta de pizarra con cristal amarillo
            for y in range(g, g + 11):
                for dx in (-1, 0, 1):
                    for dz in (-1, 0, 1):
                        if y < g + 2 or abs(dx) + abs(dz) < 2 or y % 3 == 0:
                            poner(cx + dx, y, cz + dz, var((84, 92, 110)))
            poner(cx, g + 11, cz, (255, 236, 90))
            poner(cx, g + 12, cz, (255, 250, 180))
            luces.append((cx * E + 1.5, (g + 12) * E, cz * E + 1.5, 255, 240, 120, 10.0))
            for y in (g, g + 1):
                poner(cx, y, cz + 1, (30, 30, 40))
        elif tipo == "volcan":                                     # boca de lava entre rocas negras
            for a in np.linspace(0, 2 * math.pi, 18)[:-1]:
                x, z = int(round(cx + 3 * math.cos(a))), int(round(cz + 3 * math.sin(a)))
                poner(x, g, z, var((52, 40, 40)), 0, (70, 54, 52))
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    poner(cx + dx, g - 1, cz + dz, var(LAVA_C), 2)
            luces.append((cx * E + 1.5, g * E + 1, cz * E + 1.5, 255, 120, 40, 8.0))
        elif tipo == "abismo":                                     # pozo negro con anillo morado
            for dx in range(-2, 3):
                for dz in range(-2, 3):
                    if abs(dx) <= 1 and abs(dz) <= 1:
                        poner(cx + dx, g - 1, cz + dz, (16, 10, 22))
                    else:
                        poner(cx + dx, g - 1, cz + dz, var((60, 40, 80)), 0, (120, 70, 170))
            luces.append((cx * E + 1.5, g * E, cz * E + 1.5, 170, 90, 255, 8.0))
        if tipo not in ("piramide",):
            portal(cx, g, cz + 3 if tipo in ("cripta", "cueva") else cz)
        marcar(cx, cz, 5)

    for (_c, _t, _n, _v) in MAZMORRAS:
        mazmorra(_c[0], _c[1], _t)
    if any(BIO[k] == "ruinas" for k in BIO):                       # columnas y muros rotos de las Ruinas del Primer Rey
        for (x, z) in [(x, z) for z in range(2, N - 2) for x in range(2, N - 2) if isla[z, x] and BIO[region[z, x]] == "ruinas"]:
            if rnd.random() < 0.025 and libre(x, z, 1):
                g = suelo(x, z)
                alto = rnd.choice([1, 2, 2, 3, 4])
                for y in range(g, g + alto):
                    poner(x, y, z, var((180, 174, 152)))
                if alto >= 3:
                    poner(x, g + alto, z, (206, 200, 176))
                else:
                    deco.append((x * E + 3.2, g * E, z * E + 0.6, (170, 164, 142), 1.6))   # pedazo caído
                marcar(x, z, 1)

    # ---- árboles: tan tupidos como en la referencia (separados por 3 celdas, sobre suelo parejo)
    PROB = {"bosque": 0.5, "pradera": 0.12, "pantano": 0.22, "costa": 0.1, "montana": 0.25, "volcan": 0.07, "nieve": 0.2,
            "selva": 0.6, "desierto": 0.05, "ruinas": 0.1, "sombra": 0.18, "tormenta": 0.12}
    ARBOL_BIOMA = {"selva": "selva", "desierto": "cactus", "sombra": "sombra", "tormenta": "cristal"}
    celdas = [(x, z) for z in range(2, N - 2) for x in range(2, N - 2) if isla[z, x]]
    rnd.shuffle(celdas)
    for (x, z) in celdas:
        k = BIO[region[z, x]]
        if rnd.random() > PROB[k]:
            continue
        if not libre(x, z, 1, plano=False):
            continue
        if any(np.hypot(x - a, z - b) < 6 for (a, b) in [c_ for c_ in (APAR_G, APAR_P, NODOS.get(ROL.get("pantano")), PUEBLO) if c_]):
            continue
        h = suelo(x, z)
        if k in ARBOL_BIOMA:
            arbol(x, z, ARBOL_BIOMA[k])
            continue
        if k == "volcan":
            arbol_seco(x, z)
            continue
        if (k == "montana" and h >= 12) or (k == "nieve" and h >= 9):
            continue
        if k in MONTE or h >= 7:
            t = "pino"
        elif k == "pantano":
            t = "pantano" if rnd.random() < 0.25 else rnd.choice(["roble", "roble", "abedul"])
        else:
            t = rnd.choice(["roble", "roble", "abedul"])
        arbol(x, z, t)

    # ---- adornos: arbustos, piedras, flores y pasto, con las mismas medidas y mezcla de la referencia
    FLORES = [(255, 236, 110), (255, 160, 190), (250, 250, 255), (190, 160, 255)]
    _d0 = len(deco)
    for (x, z) in celdas:
        k = BIO[region[z, x]]
        if camino[z, x] or lava[z, x] or ocupado_obj[z, x] or rio[z, x] or pozas[z, x]:
            continue
        h = suelo(x, z)
        if (k == "montana" and h >= 11) or (k == "nieve" and h >= 6) or rnd.random() > 0.42:
            continue
        ox, oz = rnd.uniform(0, 1.7), rnd.uniform(0, 1.7)
        bx, by, bz = x * E + ox, h * E, z * E + oz
        r = rnd.random()
        if k == "volcan":
            if r < 0.3:
                deco.append((bx, by, bz, (70, 60, 60), 1))                         # piedra volcánica
            elif r < 0.45:
                deco.append((bx, by, bz, (240, 232, 210), 0.6))                    # hueso
            continue
        if k == "desierto":
            if r < 0.2:
                deco.append((bx, by, bz, rnd.choice([(196, 160, 100), (176, 140, 90)]), 1))          # piedra de arenisca
            elif r < 0.3:
                deco.append((bx, by, bz, (240, 232, 210), 0.6))                                   # hueso
            elif r < 0.4:
                deco.append((bx, by, bz, (90, 150, 70), 0.7))                                     # matita
            continue
        if k == "sombra":
            if r < 0.25:
                deco.append((bx, by, bz, rnd.choice([(190, 110, 255), (150, 80, 220)]), 0.6))      # hongos que brillan
            elif r < 0.45:
                deco.append((bx, by, bz, (44, 36, 56), 1))
            continue
        if k == "tormenta":
            if r < 0.2:
                deco.append((bx, by, bz, rnd.choice([(255, 236, 90), (255, 250, 170)]), 0.6))      # cristalitos de rayo
            elif r < 0.45:
                deco.append((bx, by, bz, (96, 104, 120), 1))
            continue
        if k == "ruinas" and r < 0.2:
            deco.append((bx, by, bz, (176, 170, 150), rnd.choice([0.7, 1])))                       # escombros
            continue
        if k == "nieve" and r < 0.35:
            deco.append((bx, by, bz, rnd.choice([(236, 242, 250), (200, 214, 226)]), rnd.choice([1, 4 / 3])))   # montoncitos de nieve
            continue
        if k == "costa" and dmar[z, x] < 3 and r < 0.3:
            deco.append((bx, by, bz, rnd.choice([(255, 220, 200), (250, 190, 170)]), 0.47))   # conchitas
            continue
        if r < 0.18:
            deco.append((bx, by, bz, (64, 140, 64), 4 / 3))
        elif r < 0.28:
            deco.append((bx, by, bz, (150, 150, 156), 1))
        elif r < 0.65:
            deco.append((bx, by, bz, rnd.choice(FLORES), 1.4 / 3))
        else:
            deco.append((bx, by, bz, (80, 158, 66), 1.6 / 3))

    DECO_SUELO.extend(range(_d0, len(deco)))

    # ------------------------------------------------------------------ estampar el Pantano Pulga
    if W:
        for k_ in [k_ for k_ in col if REFM[k_[2], k_[0]]]:
            del col[k_]
        deco[:] = [d_ for d_ in deco if not REFM[int(d_[2]) // E, int(d_[0]) // E]]
        AGUA_REF = PP["WATER"]
        for (x, y, z), (lados, arriba) in PP["BLK"].items():
            if (x, y, z) in PP["TREE_KEYS"]:
                continue
            cl = 1 if (y == 0 and arriba == AGUA_REF) else 0
            wx, wz = W(x, z)
            poner(wx, y, wz, lados, cl, arriba if arriba != lados else None)
        for _x in range(PP["GX"]):                          # la referencia no dibujaba los cubos ocultos: se rellenan
            for _z in range(PP["GZ"]):
                if not PP["isl"][_x, _z] or (_x, _z) in PP["river"]:
                    continue
                h = int(PP["hm"][_x, _z])
                wx, wz = W(_x, _z)
                for y in range(h):
                    if (wx, y, wz) not in col:
                        poner(wx, y, wz, PP["STONE"] if (h >= 8 or (h - y) > 3) else PP["DIRT"])
        for i_, (dx_, dy_, dz_, tam, c_) in enumerate(PP["DECOR"]):   # adornos: 9 unidades por cubo grande = 3 por bloque
            if i_ in PP["TREE_DECOR"]:
                continue                                    # frutos de los árboles grandes
            if dy_ == PP["hm"][min(PP["GX"] - 1, int(dx_ // 9)), min(PP["GZ"] - 1, int(dz_ // 9))] * 9:
                DECO_SUELO.append(len(deco))
            deco.append((RX * E + dz_ / 3.0, dy_ / 3.0, RZ * E + dx_ / 3.0, c_, tam / 3.0))
        for (tx_, tz_, kind_) in PP["TREES"]:
            wx, wz = W(tx_, tz_)
            ARBOLES.append((wx, wz, {"oak": "roble", "pine": "pino", "birch": "abedul"}[kind_]))
        for (x, y, z) in PP["BLK"]:                         # casas, carpas, torre y puentes de la referencia fijan su terreno
            if (x, y, z) not in PP["TREE_KEYS"] and PP["isl"][x, z] and y >= PP["hm"][x, z]:
                wx, wz = W(x, z)
                FIJO[wz, wx] = True
        luces.append(((TORRE_P[0] + 2) * E + 0.5, 8 * E, TORRE_P[1] * E + 1.5, 255, 200, 120, 4.0))   # farol en la puerta de la torre

    # ------------------------------------------------------------------ apariciones y muñeco
    def centro(c):
        y = int(HB[c[1], c[0]]) if HB is not None else suelo(*c) * E
        return {"x": c[0] * E + 1 + OX, "z": c[1] * E + 1 + OZ, "y": y}


    MUNECO = libre_nodo((APAR_G[0] + 3, APAR_G[1] + 2))
    for r in range(1, 12):
        hall = None
        for dx in range(-r, r + 1):
            for dz in range(-r, r + 1):
                a, b = APAR_G[0] + 3 + dx, APAR_G[1] + 2 + dz
                if isla[b, a] and not camino[b, a] and not rio[b, a] and not pozas[b, a] and not ocupado_obj[b, a] and H[b, a] == H[APAR_G[1], APAR_G[0]]:
                    hall = (a, b)
                    break
            if hall:
                break
        if hall:
            MUNECO = hall
            break
    ocupado_obj[MUNECO[1], MUNECO[0]] = True

    # ------------------------------------------------------------------ zonas
    ZONAS = S["zonas"]              # zona -> rectángulo (x0, z0, ancho, largo) en celdas del concepto
    if "datos" in S:
        DATOS = {k: dict(v) for k, v in S["datos"].items()}
    else:                           # isla de los gatos: como salió siempre (los nombres nuevos van solo en indice.json)
        DATOS = {k: dict(nombre=n, nivel=nv, bando={"cat": "gatos", "war": "disputa", "dog": "perros"}[o]) for k, ((_c), n, nv, o) in REG.items()}
        # niveles de las zonas (nivel máximo actual: 50); van con los monstruos de juego/datos/monstruos.json
        NIVELES = {"bosque": "Nv 1–10", "pueblo": "Nv 5–15", "puerto": "Nv 15–25", "pantano": "Nv 20–30", "montana": "Nv 30–40", "fort": "Nv 40–50"}
        for _k, _nv in NIVELES.items():
            DATOS[_k]["nivel"] = _nv


    def zona_de_celda(x, z):
        for k, (x0, z0, w, l) in ZONAS.items():
            if x0 * F <= x < (x0 + w) * F and z0 * F <= z < (z0 + l) * F:
                return k
        return None


    # ------------------------------------------------------------------ terreno fino: desniveles de 1 bloque
    HB = None                    # altura del terreno en BLOQUES por celda (la calcula terreno_fino)
    LOSAS = []                   # (bx, by, bz, alto, color, clase, color_arriba): el resto de la columna (1 o 2 bloques)
    CHICOS = {}                  # (bx, by, bz) -> (color, clase): cubos de 1 bloque (árboles chicos)
    TRONCOS = set()              # celdas con tronco (no se pisan)


    def terreno_fino():
        """Las alturas de la tierra pasan de cubos de 3 bloques a bloques de 1: se suaviza la altura (en bloques) para
        que los desniveles sean de 1 bloque (a veces 2 o 3). No se tocan: agua, lava, puentes ni las celdas con
        edificios y objetos (FIJO), que quedan a su altura de siempre. Cada columna se arma con cubos de 3 y, arriba,
        una losa de 1 o 2 bloques con el color de arriba (pasto, arena, nieve...)."""
        nonlocal HB
        agua = rio | pozas | REF_AGUA | puente
        fijo = FIJO | agua | lava | ~isla
        base = np.where(isla, H * float(E), 0.0)
        masa = isla.astype(float)
        sig = 1.15
        hs = ndimage.gaussian_filter(base * masa, sig) / np.maximum(ndimage.gaussian_filter(masa, sig), 1e-6)
        HB = np.where(fijo, base, np.round(hs)).astype(int)
        HB = np.where(isla & ~fijo, np.maximum(HB, 2), HB)
        cambio = 0
        for z in range(N):
            for x in range(N):
                if fijo[z, x]:
                    continue
                h = int(H[z, x])
                pila = [col.get((x, y, z)) for y in range(h)]
                if not pila or pila[-1] is None:
                    continue
                arriba_c, _cl, arriba_top = pila[-1]
                for y in range(h):
                    col.pop((x, y, z), None)
                hb = int(HB[z, x])
                llenos, resto = divmod(hb, E)
                for y in range(llenos):
                    desde_arriba = llenos - 1 - y + (1 if resto else 0)
                    c_ = pila[max(0, h - 1 - desde_arriba)] or pila[0]
                    es_tope = (y == llenos - 1 and resto == 0)
                    col[(x, y, z)] = (c_[0], 0, arriba_top if es_tope else None)
                if resto:
                    LOSAS.append((x * E, llenos * E, z * E, resto, arriba_c, 0, arriba_top))
                cambio += 1
        # adornos del suelo sobre la altura nueva
        for i in DECO_SUELO:
            d_ = deco[i]
            cx_, cz_ = int(d_[0]) // E, int(d_[2]) // E
            if 0 <= cx_ < N and 0 <= cz_ < N:
                deco[i] = (d_[0], float(HB[cz_, cx_]), d_[2]) + tuple(d_[3:])
        for (cx_, cz_, tipo) in ARBOLES:
            arbol_chico(cx_, cz_, tipo)
        for (fx, fz) in FAROLES:
            g = int(HB[fz, fx]); bx, bz = fx * E + 1, fz * E + 1
            TRONCOS.add((fx, fz))
            for y in range(g, g + 3):
                _chico(bx, y, bz, (70, 56, 46))
            _chico(bx, g + 3, bz, (255, 226, 140))
            luces.append((bx + 0.5, g + 3.5, bz + 0.5, 255, 210, 120, 4.0))
        print(f"terreno fino: {cambio} columnas suavizadas, {len(LOSAS)} losas, {len(ARBOLES)} árboles chicos ({len(CHICOS)} bloques)")


    PUENTE_CH = {}               # bloques de los puentes de piedra (se escriben aunque estén sobre celdas ajenas)

    def construir_puentes():
        """Tablero de 2 celdas (6 bloques) de ancho, con baranda, en arco suave entre la altura de la costa de afuera y la
        de este continente; pilares cada 8 celdas que salen del agua."""
        PIEDRA_P, PIEDRA_O, BARANDA = (150, 146, 140), (118, 114, 108), (176, 172, 164)
        for (zr, xs_, x_tierra, h_afuera, d_, fila_) in PUENTES:
            if not xs_:
                continue
            h_adentro = int(HB[zr, x_tierra])
            n_ = len(xs_)
            for i, x in enumerate(xs_):
                for sub in range(E):                                   # 3 bloques por celda a lo largo
                    t = (i * E + sub) / max(1.0, n_ * E - 1.0)
                    hd = int(round(h_afuera * (1 - t) + h_adentro * t + 4 * math.sin(math.pi * t)))
                    hd = max(hd, 5)
                    bx = x * E + (sub if d_ > 0 else E - 1 - sub)
                    for bz in range(zr * E, zr * E + E):
                        PUENTE_CH[(bx, hd - 1, bz)] = PIEDRA_P if (bx + bz) % 5 else PIEDRA_O
                        PUENTE_CH[(bx, hd - 2, bz)] = PIEDRA_O
                    # baranda en el borde de afuera de cada fila (la fila de arriba la pone al norte, la otra al sur)
                    borde = zr * E if fila_ == 0 else zr * E + E - 1
                    if bx % 4 != 2:
                        PUENTE_CH[(bx, hd, borde)] = BARANDA
                    if i % 8 == 4 and sub == 1:                       # pilar que sale del agua
                        for y in range(E, hd - 2):
                            for bz in range(zr * E, zr * E + E):
                                PUENTE_CH[(bx, y, bz)] = PIEDRA_O
                                PUENTE_CH[(bx + 1, y, bz)] = PIEDRA_O

    def _chico(bx, by, bz, c):
        CHICOS[(bx, by, bz)] = c


    def arbol_chico(cx, cz, tipo):
        """Árbol de bloques de 1 (unas 3 veces el alto del personaje): tronco en el centro de la celda y copa de 5x5."""
        g = int(HB[cz, cx])
        x, z = cx * E + 1, cz * E + 1
        TRONCOS.add((cx, cz))
        def copa(y, r, col_, esquinas=False):
            for dx in range(-r, r + 1):
                for dz in range(-r, r + 1):
                    if r >= 2 and abs(dx) == r and abs(dz) == r and not esquinas:
                        continue
                    _chico(x + dx, y, z + dz, var(col_))
        if tipo == "roble":
            for y in range(g, g + 3):
                _chico(x, y, z, var((124, 84, 50)))
            copa(g + 3, 2, (52, 128, 60)); copa(g + 4, 2, (60, 138, 64)); copa(g + 5, 1, (70, 150, 72))
            for _ in range(rnd.randint(0, 3)):                                     # manzanitas
                dx, dz = rnd.choice([(2, 0), (-2, 1), (1, 2), (0, -2), (2, -1)])
                deco.append((x + dx + 0.3 + (0.7 if dx > 0 else -0.4 if dx < 0 else 0), g + 3.3, z + dz + 0.3 + (0.7 if dz > 0 else -0.4 if dz < 0 else 0), (220, 56, 52), 0.4))
        elif tipo == "abedul":
            for y in range(g, g + 4):
                _chico(x, y, z, (60, 58, 56) if y in (g + 1, g + 3) and (x + y) % 2 else var((230, 226, 214)))
            copa(g + 3, 1, (120, 180, 70)); copa(g + 4, 2, (128, 188, 76)); copa(g + 5, 1, (150, 204, 90))
        elif tipo == "pino":
            for y in range(g, g + 2):
                _chico(x, y, z, var((100, 66, 42)))
            nieve = g >= 8 * E
            copa(g + 2, 2, (40, 96, 66)); copa(g + 3, 1, (46, 104, 70)); copa(g + 4, 1, (52, 112, 76))
            _chico(x, g + 5, z, NIEVE if nieve else var((60, 120, 80)))
            if nieve:
                for (dx, dz) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    _chico(x + dx, g + 4, z + dz, NIEVE)
        elif tipo == "pantano":
            for y in range(g, g + 3):
                _chico(x, y, z, var((84, 70, 54)))
            copa(g + 3, 2, (84, 104, 64)); copa(g + 4, 1, (96, 116, 70))
            for (dx, dz) in ((2, 1), (-2, -1), (1, -2), (-1, 2)):                  # lianas colgando
                for k_ in range(2):
                    deco.append((x + dx + 0.3, g + 2.0 - k_ * 0.5, z + dz + 0.3, (110, 140, 80), 0.4))
        elif tipo == "selva":                                       # árbol de selva: alto, copa ancha y lianas
            for y in range(g, g + 5):
                _chico(x, y, z, var((96, 70, 44)))
            copa(g + 5, 2, (30, 110, 60), True); copa(g + 6, 2, (40, 124, 66)); copa(g + 7, 1, (52, 140, 72))
            for (dx, dz) in ((2, 0), (-2, 1), (0, -2), (1, 2)):
                for k_ in range(3):
                    deco.append((x + dx + 0.3, g + 4.0 - k_ * 0.6, z + dz + 0.3, (70, 150, 70), 0.4))
        elif tipo == "cactus":
            for y in range(g, g + 3):
                _chico(x, y, z, var((80, 150, 70)))
            _chico(x + 1, g + 1, z, var((80, 150, 70))); _chico(x + 1, g + 2, z, var((90, 160, 76)))
            _chico(x - 1, g + 2, z, var((80, 150, 70)))
        elif tipo == "sombra":                                      # árbol torcido oscuro con hojas moradas
            for y in range(g, g + 3):
                _chico(x, y, z, var((44, 34, 50)))
            for (dx, dy, dz) in ((1, 3, 0), (-1, 3, 1), (0, 4, 0)):
                _chico(x + dx, g + dy, z + dz, var((44, 34, 50)))
            copa(g + 4, 1, (96, 50, 140))
            _chico(x, g + 5, z, (150, 80, 200))
        elif tipo == "cristal":                                     # cristal de rayo amarillo
            for y in range(g, g + 2):
                _chico(x, y, z, (255, 236, 90))
            _chico(x, g + 2, z, (255, 250, 180))
            _chico(x + 1, g, z, (240, 210, 70))
        elif tipo == "seco":
            for y in range(g, g + 3):
                _chico(x, y, z, var((70, 56, 46)))
            for (dx, dy, dz) in ((1, 2, 0), (2, 3, 0), (-1, 2, 0), (-1, 3, -1), (0, 3, 1), (0, 4, 1)):
                _chico(x + dx, g + dy, z + dz, var((70, 56, 46)))


    def armar():
        terreno_fino()
        construir_puentes()
        salida = {k: {"cubos": [], "luces": [], "losas": []} for k in ZONAS}
        def zona_propia(x, z):          # zona de la celda, si es de este continente
            return None if (0 <= x < N and 0 <= z < N and AJ[z, x]) else zona_de_celda(x, z)
        for (x, y, z), (c, cl, top) in col.items():
            k = zona_propia(x, z)
            if k:
                cod = cl
                if top is not None and tuple(top) != tuple(c):
                    cod += 4 * (int(top[0]) << 16 | int(top[1]) << 8 | int(top[2]))
                salida[k]["cubos"] += [x * E + OX, y * E, z * E + OZ, E, int(c[0]), int(c[1]), int(c[2]), cod]
        def cod_de(c, cl, top):
            cod = cl
            if top is not None and tuple(top) != tuple(c):
                cod += 4 * (int(top[0]) << 16 | int(top[1]) << 8 | int(top[2]))
            return cod
        for (bx, by, bz, alto, c, cl, top) in LOSAS:
            k = zona_propia(bx // E, bz // E)
            if k:
                salida[k]["losas"] += [bx + OX, by, bz + OZ, E, alto, int(c[0]), int(c[1]), int(c[2]), cod_de(c, cl, top)]
        for (bx, by, bz), c in CHICOS.items():
            k = zona_propia(bx // E, bz // E)
            if k:
                salida[k]["cubos"] += [bx + OX, by, bz + OZ, 1, int(c[0]), int(c[1]), int(c[2]), 0]
        for (bx, by, bz), c in PUENTE_CH.items():
            k = zona_de_celda(bx // E, bz // E)
            if k:
                salida[k]["cubos"] += [bx + OX, by, bz + OZ, 1, int(c[0]), int(c[1]), int(c[2]), 0]
        for d_ in deco:
            bx, by, bz, c = d_[:4]
            lado = d_[4] if len(d_) > 4 else 1
            k = zona_propia(int(bx) // E, int(bz) // E)
            if k:
                n_ = (lambda v: int(v) if float(v).is_integer() else round(float(v), 3))
                salida[k]["cubos"] += [n_(bx + OX), n_(by), n_(bz + OZ), n_(lado), int(c[0]), int(c[1]), int(c[2]), 3]
        for l in luces:
            k = zona_propia(int(l[0]) // E, int(l[2]) // E)
            if k:
                salida[k]["luces"].append([round(float(l[0]) + OX, 2), round(float(l[1]), 2), round(float(l[2]) + OZ, 2)]
                                          + [int(v) for v in l[3:6]] + [round(float(l[6]), 2)])
        zonas = {}
        for k, (x0, z0, w, l) in ZONAS.items():
            d = dict(id=k, **DATOS[k], origen={"x": x0 * F * E + OX, "z": z0 * F * E + OZ}, ancho=w * F * E, largo=l * F * E, escala=E,
                     cubos=salida[k]["cubos"], losas=salida[k]["losas"], luces=salida[k]["luces"], uniones=[], aparicion={}, objetos=[])
            zonas[k] = d
        if S.get("base"):
            zonas[zona_de_celda(*APAR_G)]["aparicion"][S["bando"]] = centro(APAR_G)
        if S.get("aparicion_castillo"):       # la base perruna vieja en la Fortaleza (isla de los gatos)
            zonas[zona_de_celda(*APAR_P)]["aparicion"][S["aparicion_castillo"]] = centro(APAR_P)
        m = centro(MUNECO)
        for (_c, _t, _n, _v) in MAZMORRAS:   # entradas de mazmorra (por ahora solo se ven; el interior viene después)
            m_ = centro(_c)
            zonas[zona_de_celda(*_c)]["objetos"].append({"tipo": "mazmorra", "nombre": _n, "nivel": _v, "estilo": _t,
                                                          "x": m_["x"], "z": m_["z"], "y": m_["y"]})
        if S.get("base"):
            zonas[zona_de_celda(*MUNECO)]["objetos"].append({"tipo": "muneco_entrenamiento", "x": m["x"], "z": m["z"], "y": m["y"], "huella": 1})
        # uniones: celdas de camino a ambos lados de cada borde entre zonas
        for z in range(N):
            for x in range(N):
                if not camino[z, x]:
                    continue
                a = zona_de_celda(x, z)
                for dx, dz in ((1, 0), (0, 1)):
                    b_ = zona_de_celda(x + dx, z + dz) if x + dx < N and z + dz < N else None
                    if b_ and b_ != a and camino[z + dz, x + dx]:
                        zonas[a]["uniones"].append({"x": x * E + 1 + OX, "z": z * E + 1 + OZ, "hacia": b_,
                                                    "otra_x": (x + dx) * E + 1 + OX, "otra_z": (z + dz) * E + 1 + OZ})
        return zonas


    def validar():
        """Celdas pisables con el terreno fino: no agua, lava ni edificio/tronco; se pasa a una vecina si el desnivel
        es de 3 bloques o menos (el salto de 1 bloque del mapa). Los puentes se pisan a la altura de su tabla."""
        altura = {}
        for z in range(N):
            for x in range(N):
                if not isla[z, x]:
                    continue
                if puente[z, x]:
                    tope = max((y for (cx, y, cz) in [(x, yy, z) for yy in range(0, 6)] if (cx, y, cz) in col), default=0)
                    altura[(x, z)] = (tope + 1) * E
                    continue
                if (rio[z, x] or pozas[z, x] or REF_AGUA[z, x] or lava[z, x]) or (x, z) in TRONCOS:
                    continue
                hb = int(HB[z, x])
                # algo construido encima del suelo (casa, muro, torre...): no se pisa
                if any((x, y, z) in col for y in range(hb // E + (1 if hb % E else 0), hb // E + 3)) and not camino[z, x]:
                    continue
                altura[(x, z)] = hb
        ini = APAR_G
        vis = {ini}
        cola = [ini]
        while cola:
            c = cola.pop()
            for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n_ = (c[0] + dx, c[1] + dz)
                if n_ not in vis and n_ in altura and abs(altura[n_] - altura[c]) <= SALTO_MIN:
                    vis.add(n_)
                    cola.append(n_)
        faltan = [k for k, c in NODOS.items() if c not in vis]
        VISIBLES.clear()
        VISIBLES.update(vis)
        return len(vis), faltan, (APAR_P is None or APAR_P in vis)


    VISIBLES = set()            # celdas a las que se llega caminando desde la base gatuna (las llena validar)


    def monstruos():
        """Puntos de aparición: campamentos de 3 monstruos comunes por zona y los jefes en sus lugares."""
        with open(os.path.join(RAIZ, "juego", "datos", "monstruos.json"), encoding="utf-8") as f:
            lista = json.load(f)["monstruos"]
        r = random.Random(77 + SEM)
        lejos_de = [c_ for c_ in (APAR_G, APAR_P, MUNECO, PUEBLO) if c_]
        salida = []

        def punto(c, tipo):
            return {"tipo": tipo, "x": round(c[0] * E + r.uniform(0.6, 2.4) + OX, 2), "z": round(c[1] * E + r.uniform(0.6, 2.4) + OZ, 2)}

        for k in ZONAS:
            comunes = [m for m in lista if k in m.get("zonas", [m["zona"]]) and m["rango"] == "normal"]
            if not comunes:
                continue
            cand = [c for c in VISIBLES if zona_de_celda(*c) == k and not camino[c[1], c[0]] and not puente[c[1], c[0]]
                    and min(abs(c[0] - a) + abs(c[1] - b) for (a, b) in lejos_de) > 12
                    and (max(m["nivel"] for m in comunes) <= 10 or not APAR_P or np.hypot(c[0] - APAR_P[0], c[1] - APAR_P[1]) > INICIO_PERROS + 10)]
            cand.sort()
            r.shuffle(cand)
            campos = []
            for c in cand:
                if len(campos) >= max(6, len(cand) // 160):
                    break
                if all(abs(c[0] - a) + abs(c[1] - b) >= 14 for (a, b) in campos):
                    campos.append(c)
            for i, c in enumerate(campos):
                m = comunes[i % len(comunes)]
                vecinas = [v for v in ((c[0] + dx, c[1] + dz) for dx in range(-2, 3) for dz in range(-2, 3)) if v in VISIBLES]
                for v in r.sample(vecinas, min(3, len(vecinas))):
                    salida.append(punto(v, m["id"]))
        if not W:
            # isla de los perros y continente central: mini-jefes y jefes junto a la entrada de la mazmorra de su zona
            # o, si no tiene, en lo más lejos de la base (o del centro de la zona); el resto es propio de la isla de los gatos
            for m in lista:
                if m["rango"] == "normal":
                    continue
                for k in [z_ for z_ in m.get("zonas", [m["zona"]]) if z_ in ZONAS]:
                    celdas = [c for c in VISIBLES if zona_de_celda(*c) == k and not camino[c[1], c[0]] and not lava[c[1], c[0]]]
                    if not celdas:
                        continue
                    mz = [c_ for (c_, _t, _n, _v) in MAZMORRAS if zona_de_celda(*c_) == k]
                    if mz:
                        obj = (mz[0][0], mz[0][1] + 8)
                        celdas = [c for c in celdas if abs(c[0] - mz[0][0]) + abs(c[1] - mz[0][1]) >= 6]
                    else:
                        ref = APAR_G if S.get("base") else CENT.get(k, APAR_G)
                        obj = max(celdas, key=lambda c: abs(c[0] - ref[0]) + abs(c[1] - ref[1]))
                    cerca = min(celdas, key=lambda c: abs(c[0] - obj[0]) + abs(c[1] - obj[1]))
                    d = punto(cerca, m["id"])
                    d["x"], d["z"] = cerca[0] * E + 1.5 + OX, cerca[1] * E + 1.5 + OZ
                    salida.append(d)
            return salida
        # zona de inicio de los perros (su base está en la Fortaleza, nivel 40-50): monstruos de nivel 1 a 10 alrededor
        inicio = [c for c in VISIBLES if 7 < np.hypot(c[0] - APAR_P[0], c[1] - APAR_P[1]) < INICIO_PERROS - 4
                  and not camino[c[1], c[0]] and not puente[c[1], c[0]] and not lava[c[1], c[0]]]
        inicio.sort()
        r.shuffle(inicio)
        bajos = [m for m in lista if m["rango"] == "normal" and m["nivel"] <= 8]
        bajos.sort(key=lambda m: m["nivel"])
        campos = []
        for c in inicio:
            if len(campos) >= 9:
                break
            if all(abs(c[0] - a) + abs(c[1] - b) >= 8 for (a, b) in campos):
                campos.append(c)
        campos.sort(key=lambda c: np.hypot(c[0] - APAR_P[0], c[1] - APAR_P[1]))   # los más débiles, más cerca de la base
        for i, c in enumerate(campos):
            m = bajos[min(len(bajos) - 1, i * len(bajos) // max(1, len(campos)))]
            vecinas = [v for v in ((c[0] + dx, c[1] + dz) for dx in range(-2, 3) for dz in range(-2, 3)) if v in VISIBLES]
            for v in r.sample(vecinas, min(3, len(vecinas))):
                salida.append(punto(v, m["id"]))
        lejos_buho = max(inicio, key=lambda c: np.hypot(c[0] - APAR_P[0], c[1] - APAR_P[1])) if inicio else None
        if lejos_buho:
            salida.append(punto(lejos_buho, "buho"))                            # mini-jefe de la zona de inicio perruna
        lugares = {"buho": (44, 160), "gallo_bravo": (PUEBLO[0] - 19, PUEBLO[1] - 2), "cocodrilo": W(22, 38),
                   "pulpo": (FARO[0] - 3, FARO[1] + 2) if FARO else None, "dragon_esmeralda": (CUMBRE[0], CUMBRE[1] + 2),
                   "dragon_fuego": (VOLCAN[0] + 7, VOLCAN[1] + 7)}
        for m in lista:
            if m["rango"] == "normal" or not lugares.get(m["id"]):
                continue
            obj = lugares[m["id"]]
            cerca = min((c for c in VISIBLES if zona_de_celda(*c) == m["zona"]), key=lambda c: abs(c[0] - obj[0]) + abs(c[1] - obj[1]))
            d = punto(cerca, m["id"])
            d["x"], d["z"] = cerca[0] * E + 1.5 + OX, cerca[1] * E + 1.5 + OZ
            salida.append(d)
        return salida

    def estadisticas():
        return f"cubos grandes {len(col)}  decoración {len(deco)}  luces {len(luces)}"

    return armar, validar, monstruos, estadisticas



# ================================================================== especificaciones de los continentes
# Cada continente: forma y centros de zona (del concepto), biomas, cerros, río, hitos, base, caminos, zonas (rectángulos
# en celdas del concepto: 1 celda = 3 celdas finas = 9 bloques) y ORIGEN global en bloques. El reparto del mundo completo
# está en herramientas/mapa_archipielago_concepto.py (CONT): la isla de los gatos queda en el origen (0, 0).

def _concepto_gatos():
    src = open(os.path.join(RAIZ, "herramientas", "mapa_mundo_concepto.py"), encoding="utf-8").read()
    src = src[: src.index("from scipy import ndimage")]
    ns = {}
    exec(compile(src, "concepto", "exec"), ns)
    return ns["land"], ns["REG"]


def _archipielago():
    import importlib.util
    spec = importlib.util.spec_from_file_location("archipielago", os.path.join(RAIZ, "herramientas", "mapa_archipielago_concepto.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _origen(cont):
    """Esquina del continente en bloques, con la isla de los gatos en (0, 0) (su posición en CONT se resta)."""
    A = _archipielago()
    pos = {nombre: (ox, oz) for (nombre, ox, oz, _n, _r) in A.CONT}
    gx, gz = pos["gatos"]
    ox, oz = pos[cont]
    return ((ox - gx) * 9, (oz - gz) * 9)


# Isla de los gatos: tal como se generó siempre (NO se vuelve a escribir: regla del dueño; solo se puede comprobar).
GATOS = dict(
    id="gatos", bando="gatos", semilla=0, origen=(0, 0), concepto=_concepto_gatos,
    bioma={"bosque": "bosque", "pueblo": "pradera", "pantano": "pantano", "puerto": "costa", "montana": "montana", "fort": "volcan"},
    roles={"bosque": "bosque", "pueblo": "pueblo", "pantano": "pantano", "puerto": "puerto", "montana": "montana", "fort": "fort"},
    cerros=[
        # Montaña Bigote: el macizo nevado (cumbre = nido del dragón) y sus hombros
        (58, 52, 34, 11.0), (36, 44, 12, 4.0), (92, 52, 12, 4.0), (44, 76, 10, 2.5),
        # Pueblo Michi: lomas alrededor del valle (la del oeste lleva el molino)
        (34, 96, 12, 4.0), (30, 128, 10, 3.0), (60, 136, 9, 2.0),
        # Bosque Bigotes: colinas boscosas
        (44, 160, 12, 5.0), (88, 190, 12, 4.0), (70, 204, 8, 3.0), (54, 176, 9, 3.0),
        # Fortaleza del Huargo: el volcán y sus laderas
        (124, 42, 13, 8.0), (130, 78, 9, 3.0),
        # Puerto: la loma del este
        (196, 84, 10, 2.5),
    ],
    rio=[(26, 22), (28, 28), (30, 33), (36, 37), (44, 38), (52, 39), (60, 40), (66, 40), (72, 40)],
    pantano_pulga=(116, 134), lagos=[(64, 188)], cumbre=(58, 52), volcan=(124, 42), molino=(34, 96),
    base=(0, -4), campamento="castillo", aparicion_castillo="perros", lado_mar="este",
    aristas=[("bosque", "pueblo"), ("bosque", "pantano"), ("pueblo", "montana"), ("pueblo", "pantano"),
             ("pantano", "puerto"), ("puerto", "fort"), ("montana", "fort")],
    zonas={"montana": (0, 0, 36, 27), "pueblo": (0, 27, 36, 20), "bosque": (0, 47, 36, 25),
           "fort": (36, 0, 36, 28), "puerto": (36, 28, 36, 15), "pantano": (36, 43, 36, 29)},
)


def _concepto_perros():
    A = _archipielago()
    land = A.forma(72, 41, [(34, 70, 6, 5)])                # la misma forma del boceto (bahía del puerto al sur)
    land[:, -4:] = False                                    # que la costa no toque el borde del cuadrado (quedaba recta)
    land[:, :2] = False
    land[:2, :] = False
    land[-3:, :] = False
    tierra, zona, _p = A.armar()                            # el istmo del boceto que llega a esta isla
    for (gz, gx) in np.argwhere(zona == "istmo"):
        if gx >= 192:
            land[gz - 14, gx - 192] = True
    centros = {k: c for k, (c, *_r) in A.PERROS.items()}
    centros["p_puerto"] = (38, 57)                          # el centro del boceto cae en el agua de la bahía
    return land, {k: (centros[k], v[1], v[2], "dog") for k, v in A.PERROS.items()}


# Isla de los perros: mismos biomas que la de los gatos, otra forma y otro reparto. El inicio (Prados del Hueso) queda
# en la esquina sureste, lejos del continente central; lo de nivel alto (Fortaleza, Picos) mira al oeste, hacia el centro.
PERROS = dict(
    id="perros", bando="perros", semilla=100, origen=None, concepto=_concepto_perros,
    bioma={"p_prado": "bosque", "p_villa": "pradera", "p_cienaga": "pantano", "p_puerto": "costa", "p_picos": "nieve", "p_fort": "volcan"},
    roles={"bosque": "p_prado", "pueblo": "p_villa", "pantano": "p_cienaga", "puerto": "p_puerto", "montana": "p_picos", "fort": "p_fort"},
    datos={"p_prado": dict(nombre="Prados del Hueso", nivel="Nv 1–10", bando="perros"),
           "p_villa": dict(nombre="Villa Cola Feliz", nivel="Nv 5–15", bando="perros"),
           "p_puerto": dict(nombre="Puerto Hocico", nivel="Nv 15–25", bando="perros"),
           "p_cienaga": dict(nombre="Ciénaga Garrapata", nivel="Nv 20–30", bando="perros"),
           "p_picos": dict(nombre="Picos del Aullido", nivel="Nv 30–40", bando="perros"),
           "p_fort": dict(nombre="Fortaleza del Huargo", nivel="Nv 40–50", bando="perros")},
    cerros=[
        # Picos del Aullido: el macizo nevado y sus hombros
        (91, 43, 30, 11.0), (70, 36, 12, 4.0), (114, 30, 12, 4.0), (98, 66, 10, 3.0),
        # Villa Cola Feliz: lomas (la del este lleva el molino)
        (148, 68, 10, 3.5), (182, 70, 9, 2.5), (186, 100, 9, 2.5),
        # Prados del Hueso: colinas suaves alrededor del claro de la base
        (150, 150, 12, 4.0), (198, 140, 10, 3.0), (160, 178, 9, 3.0),
        # Fortaleza del Huargo: el volcán al norte del castillo y una ladera al sur
        (40, 72, 13, 8.0), (40, 132, 9, 3.0),
        # Puerto Hocico: la loma del oeste
        (88, 168, 9, 2.5),
    ],
    rio=[(34, 18), (36, 26), (38, 34), (40, 42), (37, 50), (32, 56), (27, 62), (24, 67)],
    rio_ancho_por_avance=True, colinas=90,
    pantano_pulga=None, lagos=[(157, 145)], cumbre=(91, 43), volcan=(40, 72), molino=(148, 68), nido=False, cienaga_baja=True,
    base=(8, -2), campamento="base", aparicion_castillo=None, lado_mar="sur",
    aristas=[("bosque", "pueblo"), ("bosque", "pantano"), ("bosque", "puerto"), ("pueblo", "montana"),
             ("pueblo", "pantano"), ("pantano", "puerto"), ("pantano", "fort"), ("montana", "fort")],
    zonas={"p_fort": (0, 0, 22, 72), "p_picos": (22, 0, 24, 26), "p_cienaga": (22, 26, 24, 24),
           "p_puerto": (22, 50, 24, 22), "p_villa": (46, 0, 26, 38), "p_prado": (46, 38, 26, 34)},
)

# ------------------------------------------------------------------ continente central
# Se genera en una grilla más grande que el continente (x 49..211, z -29..133 del boceto) que también cubre los dos
# estrechos y un poco de cada isla: así el istmo calza con la costa de cada isla y los puentes de piedra salen de ella.
# Las celdas de las islas son "ajenas": no se escriben (solo el tablero de los puentes, que va sobre su agua).
CX0, CZ0, CN = 49, -29, 162          # esquina y tamaño de la grilla del centro, en celdas del boceto (globales)
DX_C, DZ_C = 82 - CX0, 0 - CZ0       # dónde empieza el continente central dentro de su grilla
MAZMORRA_TIPO = ["cripta", "nido", "piramide", "cueva", "torre_rayo", "volcan", "abismo"]


def _columnas(carpeta, ids):
    """Altura (en bloques) de la tierra de cada columna fina global de unas zonas ya generadas: {(cx, cz): alto}."""
    alto = {}
    archivos = []
    for id_ in ids:
        if os.path.exists(os.path.join(carpeta, id_ + ".json")):
            archivos.append(id_ + ".json")
        else:
            archivos += sorted(f for f in os.listdir(carpeta) if f.startswith(id_ + "__"))
    for archivo in archivos:
        d = json.load(open(os.path.join(carpeta, archivo), encoding="utf-8"))
        c = d["cubos"]
        for i in range(0, len(c), 8):
            if c[i + 3] == 3 and (int(c[i + 7]) & 3) == 0:
                k = (int(c[i]) // 3, int(c[i + 2]) // 3)
                alto[k] = max(alto.get(k, 0), int(c[i + 1]) + 3)
        l = d.get("losas", [])
        for i in range(0, len(l), 9):
            k = (int(l[i]) // 3, int(l[i + 2]) // 3)
            alto[k] = max(alto.get(k, 0), int(l[i + 1]) + int(l[i + 4]))
    return alto


def _costa(alto, fila, lado):
    """Columna de tierra más al este (lado="este") o más al oeste de una fila fina global, y su altura."""
    xs = [x for (x, z), h in alto.items() if z == fila and h > 3]
    x = max(xs) if lado == "este" else min(xs)
    return x, alto[(x, fila)]


def _concepto_centro():
    A = _archipielago()
    tierra, zona, _p = A.armar()
    land = np.zeros((CN, CN), bool)
    for (gz, gx) in np.argwhere(tierra):
        x, z = gx - CX0, gz - CZ0
        if 0 <= x < CN and 0 <= z < CN:
            land[z, x] = True
    reg = {k: ((c[0] + DX_C, c[1] + DZ_C), n, nv, "war") for k, (c, n, nv, b, bio) in A.CENTRO.items()}
    reg["c_paso_oeste"] = ((77 - CX0, 42 - CZ0), "Paso del Oeste", "Nv 50–55", "war")
    reg["c_paso_este"] = ((187 - CX0, 36 - CZ0), "Paso del Este", "Nv 50–55", "war")
    return land, reg


def _centro(carpeta):
    """Especificación del continente central. Lee de `carpeta` las costas de las dos islas donde llegan los puentes."""
    A = _archipielago()
    gatos = _columnas(carpeta, ["pantano", "puerto", "fort"])
    perros = _columnas(carpeta, ["p_puerto", "p_cienaga", "p_fort"])
    puentes, (_x0, _x1, zg), (_y0, _y1, zp) = [], A.armar()[2][0], A.armar()[2][1]
    # oeste: sale de la costa este de la isla de los gatos (sin tocarla) hacia el este
    filas = [(zg - CZ0) * F, (zg - CZ0) * F + 1]
    xs, hs = zip(*[_costa(gatos, (zg - 14) * F + i, "este") for i in range(2)])
    puentes.append(dict(fila=filas[0], x=[x + 1 - CX0 * F for x in xs], h=list(hs), dir=1, nodo="puente_oeste"))
    # este: sale de la costa oeste de la isla de los perros hacia el oeste
    xs, hs = zip(*[_costa(perros, (zp - 14) * F + i, "oeste") for i in range(2)])
    puentes.append(dict(fila=(zp - CZ0) * F, x=[x - 1 - CX0 * F for x in xs], h=list(hs), dir=-1, nodo="puente_este"))
    c = {k: (v[0][0] + DX_C, v[0][1] + DZ_C) for k, v in A.CENTRO.items()}
    fino = lambda k: (c[k][0] * F + 1, c[k][1] * F + 1)
    cerros = [fino("c_glaciar") + (28, 12.0), (fino("c_glaciar")[0] - 24, fino("c_glaciar")[1] + 14, 12, 5.0),
              fino("c_tormenta") + (24, 9.0), (fino("c_tormenta")[0] + 20, fino("c_tormenta")[1] + 24, 12, 5.0),
              (fino("c_volcan")[0] - 18, fino("c_volcan")[1] + 4, 16, 9.0), fino("c_selva") + (14, 4.0), (fino("c_selva")[0] - 24, fino("c_selva")[1] - 30, 10, 3.0),
              fino("c_ruinas") + (16, 3.0), fino("c_sombra") + (10, 2.0),
              (fino("c_desierto")[0], fino("c_desierto")[1], 9, 2.0), (fino("c_desierto")[0] + 24, fino("c_desierto")[1] + 20, 8, 2.0),
              (fino("c_desierto")[0] - 26, fino("c_desierto")[1] + 18, 8, 2.0)]
    datos = {k: dict(nombre=n, nivel=nv, bando="neutral") for k, (cc, n, nv, b, bio) in A.CENTRO.items()}
    datos["c_paso_oeste"] = dict(nombre="Paso del Oeste", nivel="Nv 50–55", bando="neutral")
    datos["c_paso_este"] = dict(nombre="Paso del Este", nivel="Nv 50–55", bando="neutral")
    bioma = {k: v[4] for k, v in A.CENTRO.items()}
    bioma.update({"c_paso_oeste": "costa", "c_paso_este": "costa"})
    return dict(
        id="centro", bando="neutral", semilla=200, colinas=230, origen=((CX0 - 0) * 9, (CZ0 - 14) * 9), concepto=_concepto_centro, n=CN,
        bioma=bioma, roles={}, datos=datos, cerros=cerros, rio=[], lagos=[], base=None,
        volcan=(fino("c_volcan")[0] - 18, fino("c_volcan")[1] + 4),
        ajenas=lambda N: (np.mgrid[0:N, 0:N][1] < (72 - CX0) * F) | (np.mgrid[0:N, 0:N][1] >= (192 - CX0) * F),
        mazmorras=[((mx + DX_C, mz + DZ_C), MAZMORRA_TIPO[i], nom, nv) for i, ((mx, mz), nom, nv) in enumerate(A.MAZMORRAS)],
        nodos_zonas=["c_ruinas", "c_selva", "c_desierto", "c_glaciar", "c_tormenta", "c_volcan", "c_sombra"],
        nodos={"istmo_oeste": (72 - CX0, 42 - CZ0), "istmo_este": (191 - CX0, 36 - CZ0)},
        puentes=puentes,
        aristas=[("c_ruinas", "c_glaciar"), ("c_ruinas", "c_sombra"), ("c_ruinas", "c_tormenta"), ("c_ruinas", "c_selva"),
                 ("c_ruinas", "c_volcan"), ("c_ruinas", "c_desierto"), ("c_glaciar", "c_sombra"), ("c_sombra", "c_tormenta"),
                 ("c_selva", "c_volcan"), ("c_volcan", "c_desierto"), ("c_glaciar", "c_selva"), ("c_tormenta", "c_desierto"),
                 ("istmo_oeste", "c_selva"), ("puente_oeste", "c_selva"), ("istmo_este", "c_tormenta"), ("puente_este", "c_desierto")],
        zonas={"c_glaciar": (33, 29, 38, 30), "c_sombra": (71, 29, 24, 30), "c_tormenta": (95, 29, 38, 58),
               "c_selva": (33, 59, 32, 70), "c_ruinas": (65, 59, 30, 28), "c_volcan": (65, 87, 30, 42),
               "c_desierto": (95, 87, 38, 42), "c_paso_oeste": (0, 29, 33, 100), "c_paso_este": (133, 29, 29, 100)},
    )


ESPECS = {"gatos": GATOS, "perros": PERROS}

PEDAZO = 216        # bloques: las zonas más grandes que esto se parten en pedazos (un archivo cada uno)


def partir(k, d):
    """Parte una zona grande en pedazos de PEDAZO x PEDAZO bloques: {archivo: datos}. La zona sigue siendo una sola
    (un nombre, un nivel); el juego carga cada pedazo por separado (juego3d/mundo/mundo_zonas.gd), así unir sus tablas
    en el hilo principal es corto aunque la zona sea enorme (las del continente central)."""
    ox, oz, an, la = d["origen"]["x"], d["origen"]["z"], d["ancho"], d["largo"]
    nx, nz = -(-an // PEDAZO), -(-la // PEDAZO)
    if nx * nz == 1:
        return {k + ".json": d}
    partes = {}
    def de(x, z):
        i, j = min(nx - 1, max(0, int((x - ox) // PEDAZO))), min(nz - 1, max(0, int((z - oz) // PEDAZO)))
        return (i, j)
    for j in range(nz):
        for i in range(nx):
            p = {kk: v for kk, v in d.items() if kk not in ("cubos", "losas", "luces", "objetos", "uniones", "aparicion")}
            p.update(origen={"x": ox + i * PEDAZO, "z": oz + j * PEDAZO}, ancho=min(PEDAZO, an - i * PEDAZO),
                     largo=min(PEDAZO, la - j * PEDAZO), cubos=[], losas=[], luces=[], objetos=[], uniones=[], aparicion={})
            partes[(i, j)] = p
    c = d["cubos"]
    for n in range(0, len(c), 8):
        partes[de(c[n], c[n + 2])]["cubos"].extend(c[n:n + 8])
    l = d.get("losas", [])
    for n in range(0, len(l), 9):
        partes[de(l[n], l[n + 2])]["losas"].extend(l[n:n + 9])
    for lz in d.get("luces", []):
        partes[de(lz[0], lz[2])]["luces"].append(lz)
    for o in d.get("objetos", []):
        partes[de(o["x"], o["z"])]["objetos"].append(o)
    for u in d.get("uniones", []):
        partes[de(u["x"], u["z"])]["uniones"].append(u)
    for bando, a in d.get("aparicion", {}).items():
        partes[de(a["x"], a["z"])]["aparicion"][bando] = a
    return {f"{k}__{i}_{j}.json": p for (i, j), p in partes.items()}

# Isla de los gatos: nombres y bandos nuevos solo en indice.json (sus .json de zona no se tocan)
RENOMBRES_GATOS = {
    "montana": dict(nombre="Montañas Ronroneo", bando="gatos"), "fort": dict(nombre="Ciudadela del León", bando="gatos"),
    "puerto": dict(bando="gatos"), "pantano": dict(bando="gatos"),
}


def main():
    """python3 herramientas/generar_mundo_v2.py [perros] [--salida carpeta]
    Escribe las zonas del continente y las agrega (o reemplaza) en indice.json, sin tocar las de los otros.
    La isla de los gatos no se regenera: "gatos --forzar --salida /tmp/x" solo sirve para comprobar el generador."""
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    que = args[0] if args else "perros"
    salida_dir = SALIDA
    if "--salida" in sys.argv:
        salida_dir = sys.argv[sys.argv.index("--salida") + 1]
        args = [a for a in args if a != salida_dir]
    if que == "gatos" and ("--forzar" not in sys.argv or salida_dir == SALIDA):
        sys.exit("La isla de los gatos no se regenera (regla del dueño). Para comprobar: gatos --forzar --salida /tmp/x")
    S = dict(ESPECS[que]) if que != "centro" else _centro(salida_dir)
    if S["origen"] is None:
        S["origen"] = _origen(que)
    armar, validar, monstruos, estadisticas = generar(S)
    zonas = armar()
    os.makedirs(salida_dir, exist_ok=True)
    archivos = {}                   # zona -> [(archivo, datos)] (las grandes van en pedazos)
    for k, d in zonas.items():
        for f_ in os.listdir(salida_dir):                    # pedazos viejos de esta zona
            if f_.startswith(k + "__") and f_.endswith(".json"):
                os.remove(os.path.join(salida_dir, f_))
        archivos[k] = list(partir(k, d).items()) if que != "gatos" else [(k + ".json", d)]
        if que != "gatos" and len(archivos[k]) > 1 and os.path.exists(os.path.join(salida_dir, k + ".json")):
            os.remove(os.path.join(salida_dir, k + ".json"))
        for (archivo, p) in archivos[k]:
            with open(os.path.join(salida_dir, archivo), "w", encoding="utf-8") as f:
                json.dump(p, f, ensure_ascii=False, separators=(",", ":"))
    n, faltan, perros = validar()
    base = ([d["aparicion"][S["bando"]] for d in zonas.values() if S["bando"] in d["aparicion"]] or [None])[0]
    mons = monstruos()
    ruta = os.path.join(salida_dir, "indice.json")
    if que == "gatos":              # comprobación: el índice como lo escribía el generador
        indice = {"nombre": "Mundo", "inicio": base, "zonas": [], "monstruos": mons}
    else:
        indice = json.load(open(ruta, encoding="utf-8"))
        for z_ in indice["zonas"]:                       # nombres y bandos nuevos de la isla de los gatos
            z_.update(RENOMBRES_GATOS.get(z_["id"], {}))
        x0, z0 = S["origen"]
        lado = S.get("n", 72) * F * E
        dentro = lambda m: x0 <= m["x"] < x0 + lado and z0 <= m["z"] < z0 + lado and \
            (que != "centro" or (72 - CX0) * 9 <= m["x"] - x0 < (192 - CX0) * 9)
        indice["monstruos"] = [m for m in indice["monstruos"] if not dentro(m)] + mons
        indice["zonas"] = [z_ for z_ in indice["zonas"] if z_["id"] not in zonas]
        # base de cada bando (la lee juego3d/red/bases.gd antes que las "aparicion" de las zonas: la Fortaleza de la
        # isla de los gatos todavía trae la base perruna vieja en su archivo, que no se toca)
        indice.pop("inicios", None)
        indice.setdefault("aparicion", {"gatos": indice["inicio"]})
        if base:
            indice["aparicion"][S["bando"]] = base
        # muñeco de entrenamiento de cada bando (así el juego no abre todas las zonas para buscarlo)
        if "munecos" not in indice:
            indice["munecos"] = {}
            for z_ in ("bosque", "pueblo"):
                if not os.path.exists(os.path.join(salida_dir, z_ + ".json")):
                    continue
                for o in json.load(open(os.path.join(salida_dir, z_ + ".json"), encoding="utf-8")).get("objetos", []):
                    if o.get("tipo") == "muneco_entrenamiento":
                        indice["munecos"]["gatos"] = {"x": o["x"], "z": o["z"]}
        for d in zonas.values():
            for o in d["objetos"]:
                if o.get("tipo") == "muneco_entrenamiento":
                    indice["munecos"][S["bando"]] = {"x": o["x"], "z": o["z"]}
    for k, d in zonas.items():
        e = {"id": k, "archivo": archivos[k][0][0], "nombre": d["nombre"], "nivel": d["nivel"], "bando": d["bando"],
             "origen": d["origen"], "ancho": d["ancho"], "largo": d["largo"]}
        if len(archivos[k]) > 1:
            e["partes"] = [{"archivo": a, "origen": p["origen"], "ancho": p["ancho"], "largo": p["largo"]} for a, p in archivos[k]]
        indice["zonas"].append(e)
    with open(ruta, "w", encoding="utf-8") as f:
        json.dump(indice, f, ensure_ascii=False, indent=1)
    print("monstruos:", len(mons))
    tam = sum(os.path.getsize(os.path.join(salida_dir, a)) for k in zonas for (a, _p) in archivos[k]) / 1e6
    print(f"{que}: {estadisticas()}  archivos {tam:.1f} MB")
    print(f"celdas alcanzables desde la base: {n}; nodos sin llegar: {faltan or 'ninguno'}; puerta del castillo alcanzable: {perros}")
    if faltan or not perros:
        sys.exit(1)


if __name__ == "__main__":
    main()
