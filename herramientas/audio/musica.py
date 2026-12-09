"""Música de Gatos vs Perros: un tema por zona + título + jefe.

Uso: python3 herramientas/audio/musica.py [nombre ...]
Escribe juego/audio/musica/<nombre>.ogg (en bucle perfecto).
"""
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from sinte import *  # noqa

RAIZ = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
SALIDA = os.path.join(RAIZ, "juego", "audio", "musica")
rng = np.random.default_rng(11)


# ------------------------------------------------------------------ ayudas de partitura
def mel(s):
    """'E5:1 D5:.5 r:1' -> [(inicio, midi|None, dur)] en tiempos."""
    out = []
    t = 0.0
    for tok in s.split():
        n, d = tok.split(":")
        d = float(d)
        out.append((t, None if n == "r" else nota(n), d))
        t += d
    return out, t


def compases(lista):
    """['C', 'F G'] -> por compás, lista de (acorde, fracción inicio, fracción largo)."""
    out = []
    for c in lista:
        p = c.split()
        out.append([(x, i / len(p), 1 / len(p)) for i, x in enumerate(p)])
    return out


class Tema:
    def __init__(self, bpm, tiempos=4):
        self.b = 60.0 / bpm
        self.tiempos = tiempos
        self.secciones = []

    def seccion(self, nombre, acordes, **datos):
        self.secciones.append(dict(nombre=nombre, acordes=compases(acordes), **datos))

    @property
    def compas_seg(self):
        return self.b * self.tiempos

    def total_compases(self):
        return sum(len(s["acordes"]) for s in self.secciones)

    def recorrer(self):
        """(sección, índice en sección, t inicio compás, acordes del compás)."""
        k = 0
        for s in self.secciones:
            for i, ch in enumerate(s["acordes"]):
                yield s, i, k * self.compas_seg, ch
                k += 1

    def inicio(self, nombre_o_idx):
        k = 0
        for j, s in enumerate(self.secciones):
            if j == nombre_o_idx or s["nombre"] == nombre_o_idx:
                return k * self.compas_seg
            k += len(s["acordes"])


def humano(t, v, dt=0.006, dv=0.06):
    return t + rng.uniform(-dt, dt), float(np.clip(v + rng.uniform(-dv, dv), 0.05, 1.0))


def tocar(mz, inst, notas, t0, b, vol=1.0, pan=0.0, rev=0.25, transp=0, legato=0.95, vel=0.8, **kw):
    lista, _ = mel(notas) if isinstance(notas, str) else (notas, 0)
    for ini, m, d in lista:
        if m is None:
            continue
        t, v = humano(t0 + ini * b, vel)
        mz.poner(inst(frec(m + transp), d * b * legato, v, **kw), t, vol, pan, rev)


def comprobar(tema, nombre):
    for s in tema.secciones:
        for k, v in s.items():
            if k.startswith("mel") and v:
                _, largo = mel(v)
                esperado = len(s["acordes"]) * tema.tiempos
                assert abs(largo - esperado) < 1e-6, f"{nombre}/{s['nombre']}/{k}: {largo} != {esperado}"


def bateria(mz, patrones, t0, b, tiempos, vol=1.0, rev=0.12, pan=None):
    pan = pan or {}
    for k, p in patrones.items():
        paso = tiempos * b / len(p)
        for i, ch in enumerate(p):
            if ch == ".":
                continue
            v = 0.95 if ch.isupper() else 0.6
            t, v = humano(t0 + i * paso, v, 0.004, 0.08)
            mz.poner(BATERIA[k](v), t, vol, pan.get(k, 0.0), rev)


def acorde_sostenido(mz, inst, ch, t0, cs, desde, vol, pan=0.0, rev=0.35, cuantas=3, vel=0.7, **kw):
    for nombre, fi, fl in ch:
        for m in voces(nombre, desde, cuantas):
            t, v = humano(t0 + fi * cs, vel, 0.01, 0.04)
            mz.poner(inst(frec(m), fl * cs * 0.98, v, **kw), t, vol, pan, rev)


def arpegio(mz, inst, ch, t0, b, tiempos, desde, patron, vol, pan=0.0, rev=0.3, paso=0.5, vel=0.7, sonar=1.0):
    """patron: índices sobre las voces del acorde (4 voces desde `desde`)."""
    pasos = int(round(tiempos / paso))
    for i in range(pasos):
        tb = i * paso
        nombre = [n for n, fi, fl in ch if fi * tiempos <= tb + 1e-6][-1]
        vs = voces(nombre, desde, 5)
        m = vs[patron[i % len(patron)] % len(vs)]
        t, v = humano(t0 + tb * b, vel)
        mz.poner(inst(frec(m), paso * b * sonar, v), t, vol, pan, rev)


def linea_bajo(mz, inst, ch, t0, b, tiempos, patron, desde=36, vol=1.0, rev=0.08, **kw):
    """patron: [(tiempo, dur, 'r'|'5'|'o'|'3')]."""
    for tb, d, q in patron:
        nombre = [n for n, fi, fl in ch if fi * tiempos <= tb + 1e-6][-1]
        r = raiz(nombre, desde)
        _, iv = acorde(nombre)
        m = {"r": r, "5": r + iv[2], "o": r + 12, "3": r + iv[1], "-": r - 12}[q]
        t, v = humano(t0 + tb * b, 0.8)
        mz.poner(inst(frec(m), d * b * 0.92, v, **kw), t, vol, 0.0, rev)


# ================================================================== temas
def titulo():
    T = Tema(116)
    A = ("G4:.5 C5:.5 E5:1 D5:.5 C5:.5 G5:1 "
         "F5:.5 E5:.5 D5:1 B4:1 G4:1 "
         "A4:.5 C5:.5 E5:1 D5:.5 E5:.5 A5:1 "
         "G5:1 F5:.5 E5:.5 C5:2 "
         "E5:.5 G5:.5 C6:1.5 B5:.5 A5:.5 G5:.5 "
         "F5:.5 G5:.5 D5:2 B4:1 "
         "A4:.5 C5:.5 F5:1 G5:.5 F5:.5 D5:1 "
         "C5:3 r:1")
    B = ("E5:1.5 D5:.5 C5:1 E5:1 F5:1.5 E5:.5 C5:2 G5:1.5 F5:.5 E5:1 C5:1 D5:3 r:1 "
         "A5:1.5 G5:.5 E5:1 C5:1 F5:1 A5:1 C6:1 A5:1 G5:1.5 F5:.5 D5:1 F5:1 G5:2 B4:.5 C5:.5 D5:1")
    T.seccion("intro", ["C", "F", "G", "G"])
    T.seccion("A", ["C", "G", "Am", "F", "C", "G", "F G", "C"], mel=A)
    T.seccion("B", ["Am", "F", "C", "G", "Am", "F", "Dm", "G"], mel=B)
    T.seccion("A2", ["C", "G", "Am", "F", "C", "G", "F G", "C"], mel=A)
    comprobar(T, "titulo")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        # cuerdas cortas (ostinato) y colchón
        arpegio(mz, lambda f, d, v: cuerdas(f, d, v, corto=True), ch, t0, b, 4, nota("C4"),
                [0, 1, 2, 1, 0, 1, 2, 3], 0.55 if n == "intro" else 0.7, -0.3, 0.3)
        acorde_sostenido(mz, colchon, ch, t0, cs, nota("E3"), 0.8, 0.25, 0.4)
        if n != "intro":
            linea_bajo(mz, bajo, ch, t0, b, 4, [(0, .5, "r"), (.5, .5, "r"), (1, .5, "o"), (1.5, .5, "r"),
                                                (2, .5, "r"), (2.5, .5, "5"), (3, .5, "o"), (3.5, .5, "5")], vol=0.9)
            bateria(mz, {"k": "X.......x.x.....", "s": "....X.......X...", "h": "x.x.x.x.x.x.x.x."}, t0, b, 4, 0.8)
            arpegio(mz, punteo, ch, t0, b, 4, nota("G4"), [0, 2, 1, 3], 0.35, 0.4, 0.3, paso=1.0)
        else:
            mz.poner(timpani(frec(raiz(ch[0][0], 36)), 0.6 + 0.1 * i), t0, 0.9, 0, 0.3)
            if i == 3:
                for k in range(8):
                    mz.poner(timpani(frec(nota("G2")), 0.35 + k * 0.07), t0 + k * b / 2, 0.7, 0, 0.3)
                mz.poner(platillo_inverso(cs), t0, 0.8, 0, 0.3)
    mz.poner(crash(0.7), T.inicio("A"), 0.8, 0, 0.4)
    mz.poner(crash(0.6), T.inicio("A2"), 0.8, 0, 0.4)
    tocar(mz, metal, A, T.inicio("A"), b, 1.0, 0.0, 0.3, vel=0.85)
    tocar(mz, metal, A, T.inicio("A2"), b, 0.9, 0.0, 0.3, vel=0.9)
    tocar(mz, flauta, A, T.inicio("A2"), b, 0.7, 0.2, 0.35, transp=12)
    tocar(mz, cuerdas, B, T.inicio("B"), b, 1.4, -0.1, 0.4, vel=0.85)
    tocar(mz, campana, B, T.inicio("B"), b, 0.35, 0.35, 0.45, transp=12)
    return mz.final(2.4, 0.45)


def bosque():
    T = Tema(92)
    A = ("D5:1 B4:.5 D5:.5 G5:1.5 F#5:.5 E5:1 D5:1 A4:2 "
         "B4:1 D5:.5 E5:.5 G5:1 F#5:.5 E5:.5 E5:1.5 D5:.5 C5:1 B4:1 "
         "D5:1 G5:1 B5:1.5 A5:.5 G5:1 E5:1 C5:1 E5:1 "
         "D5:1.5 E5:.5 F#5:1 A5:1 G5:3 r:1")
    B = ("B5:2 G5:1 E5:1 C6:1.5 B5:.5 G5:2 D5:1 G5:1 B5:1 D6:1 C6:1 B5:.5 A5:.5 F#5:2 "
         "E5:1 G5:1 B5:2 A5:1 G5:.5 E5:.5 C5:2 E5:1 A5:1 C6:1 B5:.5 A5:.5 A5:2 F#5:1 D5:1")
    pA = ["G", "D", "Em", "C", "G", "Am", "D", "G"]
    pB = ["Em", "C", "G", "D", "Em", "C", "Am", "D"]
    T.seccion("intro", ["G", "C", "G", "D"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    comprobar(T, "bosque")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        arpegio(mz, punteo, ch, t0, b, 4, nota("G3"), [0, 1, 2, 3, 4, 3, 2, 1], 0.75, -0.25, 0.3)
        acorde_sostenido(mz, colchon, ch, t0, cs, nota("B3"), 0.55, 0.2, 0.4)
        linea_bajo(mz, bajo, ch, t0, b, 4, [(0, 1.5, "r"), (1.5, .5, "5"), (2, 2, "o" if i % 2 else "5")], vol=0.75)
        if n != "intro":
            bateria(mz, {"m": "..x...x...x...x.", "k": "x.......x......."}, t0, b, 4, 0.55, pan={"m": 0.4})
        if n in ("B2",):
            arpegio(mz, campana, ch, t0, b, 4, nota("G5"), [0, 2, 1, 3], 0.25, 0.5, 0.5, paso=1.0)
    tocar(mz, flauta, A, T.inicio("A"), b, 1.0, 0.1, 0.35)
    tocar(mz, marimba, A, T.inicio("A2"), b, 0.9, -0.15, 0.3)
    tocar(mz, flauta, A, T.inicio("A2"), b, 0.55, 0.2, 0.35, transp=12, vel=0.6)
    tocar(mz, flauta, B, T.inicio("B"), b, 1.0, 0.1, 0.35)
    tocar(mz, clarinete, B, T.inicio("B2"), b, 0.9, -0.1, 0.35, transp=-12)
    tocar(mz, flauta, B, T.inicio("B2"), b, 0.9, 0.15, 0.35)
    # pajaritos de fondo
    for k in range(14):
        t = rng.uniform(0, mz.n / SR)
        f0 = rng.uniform(2600, 3600)
        for j in range(rng.integers(2, 4)):
            mz.poner(trino(f0 * rng.uniform(0.95, 1.08)), t + j * 0.13, 0.08, rng.uniform(-0.8, 0.8), 0.5)
    return mz.final(2.2, 0.5)


def trino(f):
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    fi = f * (1 + 0.25 * np.sin(np.pi * t / 0.09))
    return np.sin(2 * np.pi * np.cumsum(fi) / SR) * np.sin(np.pi * t / 0.09) ** 2


def pueblo():
    T = Tema(112)
    A = ("C5:.5 F5:.5 A5:.5 F5:.5 C6:1 A5:1 G5:.5 E5:.5 C5:.5 E5:.5 G5:2 "
         "F5:.5 A5:.5 D6:1 C6:.5 A5:.5 F5:1 D5:1 F5:1 Bb5:1.5 A5:.5 "
         "A5:.5 G5:.5 F5:.5 A5:.5 C6:1.5 A5:.5 G5:1 C5:1 E5:1 G5:1 "
         "F5:.5 G5:.5 A5:.5 Bb5:.5 G5:1 E5:1 F5:2 r:2")
    B = ("D6:1 C6:.5 Bb5:.5 F5:2 C6:1 A5:.5 F5:.5 C5:2 E5:.5 F5:.5 G5:1 C6:1 Bb5:1 A5:3 r:1 "
         "Bb5:.5 C6:.5 D6:1 Bb5:1 F5:1 A5:.5 Bb5:.5 C6:1 A5:1 F5:1 G5:1 Bb5:1 E5:1 G5:1 F5:3 r:1")
    pA = ["F", "C", "Dm", "Bb", "F", "C", "Bb C", "F"]
    pB = ["Bb", "F", "C", "F", "Bb", "F", "Gm C", "F"]
    T.seccion("intro", ["F", "Bb", "C", "C7"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    comprobar(T, "pueblo")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        linea_bajo(mz, bajo, ch, t0, b, 4, [(0, 1, "r"), (2, 1, "5")], desde=36, vol=0.95)
        for tb in (1, 3):
            nombre = [x for x, fi, fl in ch if fi * 4 <= tb][-1]
            for m in voces(nombre, nota("A3"), 3):
                t, v = humano(t0 + tb * b, 0.7)
                mz.poner(pizz(frec(m), 0.3, v), t, 0.75, 0.3, 0.25)
        bateria(mz, {"k": "x.......x.......", "c": "....x.......x..." if n != "intro" else "................",
                     "h": "..x...x...x...x."}, t0, b, 4, 0.6, pan={"h": -0.3})
        if n in ("B", "B2"):
            arpegio(mz, marimba, ch, t0, b, 4, nota("F4"), [0, 1, 2, 1], 0.4, -0.4, 0.25, paso=0.5)
    tocar(mz, acordeon, A, T.inicio("A"), b, 1.0, 0.1, 0.25)
    tocar(mz, clarinete, B, T.inicio("B"), b, 1.0, 0.1, 0.3)
    tocar(mz, acordeon, A, T.inicio("A2"), b, 0.85, 0.1, 0.25)
    tocar(mz, marimba, A, T.inicio("A2"), b, 0.6, -0.3, 0.25)
    tocar(mz, acordeon, B, T.inicio("B2"), b, 0.9, 0.1, 0.25)
    tocar(mz, flauta, B, T.inicio("B2"), b, 0.5, -0.2, 0.3, transp=12, vel=0.6)
    return mz.final(1.6, 0.5)


def puerto():
    T = Tema(264, tiempos=6)  # 6/8: el "tiempo" es la corchea
    A = ("A4:2 D5:1 D5:2 E5:1 F5:2 E5:1 D5:3 E5:2 C5:1 C5:2 D5:1 E5:2 F5:1 G5:3 "
         "A5:2 F5:1 D5:2 F5:1 G5:2 F5:1 D5:2 Bb4:1 C5:2 E5:1 G5:2 E5:1 D5:6")
    B = ("A5:3 C6:3 G5:2 E5:1 C5:3 F5:2 G5:1 A5:2 F5:1 E5:3 C#5:3 "
         "F5:2 A5:1 C6:2 A5:1 G5:2 E5:1 G5:2 C6:1 D6:2 Bb5:1 A5:2 E5:1 D5:6")
    pA = ["Dm", "Dm", "C", "C", "Dm", "Bb", "C", "Dm"]
    pB = ["F", "C", "Dm", "A", "F", "C", "Bb A", "Dm"]
    T.seccion("intro", ["Dm", "C", "Dm", "A"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    T.seccion("A3", pA, mel=A)
    comprobar(T, "puerto")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        linea_bajo(mz, bajo, ch, t0, b, 6, [(0, 3, "r"), (3, 3, "5")], desde=38, vol=0.9)
        for tb in (1, 2, 4, 5):
            nombre = [x for x, fi, fl in ch if fi * 6 <= tb][-1]
            for j, m in enumerate(voces(nombre, nota("D4"), 3)):
                t, v = humano(t0 + tb * b + j * 0.012, 0.55 if tb in (2, 5) else 0.7)
                mz.poner(punteo(frec(m), b * 0.9, v), t, 0.65, -0.3, 0.25)
        bateria(mz, {"b": "X..x..X..x..", "m": "x.xx.xx.xx.x" if n != "intro" else "............",
                     "c": "......x....." if n in ("B", "B2") else "............"}, t0, b, 6, 0.75, pan={"m": 0.35})
    tocar(mz, acordeon, A, T.inicio("A"), b, 1.0, 0.15, 0.3, legato=0.9)
    tocar(mz, acordeon, B, T.inicio("B"), b, 1.0, 0.15, 0.3, legato=0.9)
    tocar(mz, clarinete, A, T.inicio("A2"), b, 0.9, 0.15, 0.3)
    tocar(mz, acordeon, A, T.inicio("A2"), b, 0.5, -0.2, 0.3, transp=-12, legato=0.9)
    tocar(mz, acordeon, B, T.inicio("B2"), b, 1.0, 0.15, 0.3, legato=0.9)
    tocar(mz, flauta, B, T.inicio("B2"), b, 0.5, -0.25, 0.35, transp=12, vel=0.55)
    tocar(mz, flauta, A, T.inicio("A3"), b, 1.0, 0.1, 0.35, transp=12)
    # olas suaves
    n = mz.n
    tt = np.arange(n) / SR
    ola = paso_bajo(ruido(n, 21), 900) * (0.5 + 0.5 * np.sin(2 * np.pi * tt / (n / SR / 8)) ** 2)
    mz.poner(ola * 0.25, 0, 1.0, -0.5, 0.2)
    return mz.final(1.8, 0.5)


def pantano():
    T = Tema(80)
    A = ("E5:1.5 G5:.5 B5:1 A5:1 G5:1 E5:1 B4:2 C5:1.5 E5:.5 A5:1 G5:1 F#5:2 D#5:2 "
         "B4:1 E5:1 G5:1 B5:1 C6:1.5 B5:.5 G5:1 E5:1 F#5:1 A5:1 D6:1 C6:1 B5:2 F#5:1 D#5:1")
    B = ("A4:2 C5:1 E5:1 G5:1.5 F#5:.5 E5:2 E5:1 G5:1 C6:1 B5:1 B5:2 A5:1 F#5:1 "
         "A5:1.5 G5:.5 E5:1 C5:1 B4:2 E5:1 G5:1 A5:1.5 G5:.5 F5:1 C5:1 D#5:2 F#5:1 B4:1")
    pA = ["Em", "C", "Am", "B", "Em", "C", "D", "B"]
    pB = ["Am", "Em", "C", "B", "Am", "Em", "F", "B"]
    T.seccion("intro", ["Em", "C", "Em", "B"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    comprobar(T, "pantano")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        acorde_sostenido(mz, colchon, ch, t0, cs, nota("G3"), 0.9, 0.0, 0.5)
        linea_bajo(mz, bajo, ch, t0, b, 4, [(0, 4, "r")], desde=28, vol=0.8, punteado=False)
        arpegio(mz, punteo, ch, t0, b, 4, nota("E3"), [0, 2, 1, 3], 0.55, -0.35, 0.4, paso=1.0, vel=0.55)
        if n != "intro":
            bateria(mz, {"b": "x.....x...x.....", "m": "....x.......x..."}, t0, b, 4, 0.5, rev=0.3)
    tocar(mz, campana, A, T.inicio("A"), b, 0.9, 0.25, 0.5)
    tocar(mz, flauta, B, T.inicio("B"), b, 1.0, 0.1, 0.45, transp=-12)
    tocar(mz, campana, A, T.inicio("A2"), b, 0.7, 0.25, 0.5)
    tocar(mz, clarinete, A, T.inicio("A2"), b, 0.8, -0.15, 0.45, transp=-12)
    tocar(mz, flauta, B, T.inicio("B2"), b, 1.0, 0.1, 0.45)
    tocar(mz, coro, B, T.inicio("B2"), b, 0.35, -0.2, 0.5, transp=-12, vocal="u")
    # gotas y burbujas
    for k in range(40):
        t = rng.uniform(0, mz.n / SR)
        mz.poner(gota(rng.uniform(900, 1900)), t, 0.18, rng.uniform(-0.9, 0.9), 0.5)
    return mz.final(3.2, 0.55)


def gota(f):
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    fi = f * (1 + 1.2 * t / 0.12)
    return np.sin(2 * np.pi * np.cumsum(fi) / SR) * np.exp(-t / 0.03) * np.minimum(t / 0.002, 1)


def montana():
    T = Tema(88)
    A = ("E4:1 A4:1 C5:1.5 B4:.5 A4:1 F4:1 C5:2 E5:1.5 D5:.5 C5:1 G4:1 B4:2 D5:2 "
         "E5:1 A5:1 G5:1.5 E5:.5 F5:1 E5:1 C5:2 D5:1 E5:.5 F5:.5 G5:1 B4:1 G#4:2 B4:1 E5:1")
    B = ("A5:2 C6:2 B5:1.5 A5:.5 G5:2 G5:1 E5:1 B5:2 A5:3 E5:1 "
         "F5:1 A5:1 C6:2 D6:1.5 C6:.5 B5:1 G5:1 G#5:1 B5:1 E6:2 A5:4")
    pA = ["Am", "F", "C", "G", "Am", "F", "G", "E"]
    pB = ["F", "G", "Em", "Am", "F", "G", "E", "Am"]
    T.seccion("intro", ["Am", "F", "G", "E"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    comprobar(T, "montana")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        acorde_sostenido(mz, cuerdas, ch, t0, cs, nota("A3"), 1.1, -0.2, 0.45, vel=0.6)
        linea_bajo(mz, bajo, ch, t0, b, 4, [(0, 2, "r"), (2, 2, "r")], desde=33, vol=0.75, punteado=False)
        arpegio(mz, punteo, ch, t0, b, 4, nota("A4"), [0, 1, 2, 3, 4, 3, 2, 1], 0.4, 0.45, 0.45, vel=0.55)
        if i % 2 == 0:
            mz.poner(timpani(frec(raiz(ch[0][0], 33)), 0.75), t0, 0.9, 0, 0.35)
        if n != "intro":
            for k, tb in enumerate((0, 1.5, 3, 3.5)):
                mz.poner(timbal(110 if k < 2 else 85, 0.6 if k else 0.8), t0 + tb * b, 0.55, 0.15, 0.3)
    tocar(mz, metal, A, T.inicio("A"), b, 1.1, 0.0, 0.4)
    tocar(mz, cuerdas, B, T.inicio("B"), b, 1.5, 0.1, 0.45, vel=0.85)
    tocar(mz, flauta, B, T.inicio("B"), b, 0.5, 0.3, 0.45, vel=0.6)
    tocar(mz, metal, A, T.inicio("A2"), b, 1.0, 0.0, 0.4, vel=0.9)
    tocar(mz, cuerdas, A, T.inicio("A2"), b, 1.0, 0.15, 0.45, transp=12, vel=0.75)
    tocar(mz, cuerdas, B, T.inicio("B2"), b, 1.5, 0.1, 0.45, vel=0.9)
    tocar(mz, metal, B, T.inicio("B2"), b, 0.6, -0.15, 0.4, transp=-12, vel=0.75)
    tocar(mz, coro, B, T.inicio("B2"), b, 0.4, -0.3, 0.5, transp=-12, vocal="a")
    # viento
    n = mz.n
    tt = np.arange(n) / SR
    v = paso_banda(ruido(n, 31), 300, 1400) * (0.4 + 0.6 * np.sin(2 * np.pi * tt / (n / SR / 5)) ** 2)
    mz.poner(v * 0.12, 0, 1.0, 0.3, 0.3)
    return mz.final(3.0, 0.45)


def fortaleza():
    T = Tema(132)
    A = ("C5:1.5 G4:.5 C5:1 Eb5:1 Eb5:1 C5:1 Ab4:2 G4:1 Bb4:1 Eb5:1.5 D5:.5 D5:2 F5:2 "
         "G5:1.5 F5:.5 Eb5:1 C5:1 Ab5:1.5 G5:.5 Eb5:2 F5:1 Ab5:1 G5:1 F5:1 D5:1 B4:1 G4:2")
    B = ("C5:1 Eb5:1 Ab5:2 Bb5:1.5 Ab5:.5 F5:2 G5:1 Bb5:1 D6:2 C6:3 r:1 "
         "Eb6:1.5 C6:.5 Ab5:2 D6:1.5 Bb5:.5 F5:2 Ab5:1 G5:1 F5:1 Eb5:1 D5:2 B4:1 G4:1")
    pA = ["Cm", "Ab", "Eb", "Bb", "Cm", "Ab", "Fm", "G"]
    pB = ["Ab", "Bb", "Gm", "Cm", "Ab", "Bb", "Fm", "G"]
    T.seccion("intro", ["Cm", "Cm", "Ab", "G"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    comprobar(T, "fortaleza")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        linea_bajo(mz, lambda f, d, v: cuerdas(f, d, v, corto=True), ch, t0, b, 4,
                   [(k * .5, .5, "roro5oro"[k]) for k in range(8)], desde=43, vol=1.3, rev=0.25)
        linea_bajo(mz, bajo, ch, t0, b, 4, [(k * .5, .5, "r") for k in range(8)], desde=31, vol=0.8)
        acorde_sostenido(mz, coro, ch, t0, cs, nota("G3"), 0.7, 0.2, 0.45, vocal="o")
        if n != "intro" or i >= 2:
            bateria(mz, {"k": "X..x..x.X..x..x.", "s": "....X.......X..x", "h": "x.x.x.x.x.x.x.x."}, t0, b, 4, 0.85)
        mz.poner(timpani(frec(raiz(ch[0][0], 36)), 0.8), t0, 0.8, 0, 0.3)
    for sec in ("A", "B", "A2", "B2"):
        mz.poner(crash(0.7), T.inicio(sec), 0.8, 0, 0.4)
    mz.poner(platillo_inverso(T.compas_seg), T.inicio("A") - T.compas_seg, 0.7, 0, 0.3)
    tocar(mz, metal, A, T.inicio("A"), b, 1.1, 0.0, 0.35, vel=0.9)
    tocar(mz, cuerdas, B, T.inicio("B"), b, 1.6, 0.0, 0.4, vel=0.9)
    tocar(mz, metal, A, T.inicio("A2"), b, 1.0, 0.0, 0.35, vel=0.95)
    tocar(mz, metal, A, T.inicio("A2"), b, 0.5, -0.2, 0.35, transp=-12, vel=0.8)
    tocar(mz, cuerdas, B, T.inicio("B2"), b, 1.5, 0.0, 0.4, vel=0.95)
    tocar(mz, coro, B, T.inicio("B2"), b, 0.5, 0.2, 0.45, vocal="a")
    return mz.final(2.4, 0.55)


def jefe():
    T = Tema(150)
    A = ("D5:.5 F5:.5 A5:1 G5:.5 F5:.5 E5:1 F5:.5 D5:.5 Bb4:1 D5:1 F5:1 "
         "E5:.5 G5:.5 C6:1 Bb5:.5 A5:.5 G5:1 A5:2 C#5:2 "
         "D6:1 C6:.5 A5:.5 F5:1 A5:1 Bb5:1 A5:.5 F5:.5 D5:2 "
         "G5:.5 A5:.5 Bb5:1 A5:1 G5:1 E5:1 C#5:1 A4:2")
    B = ("G5:1.5 A5:.5 Bb5:2 A5:1.5 F5:.5 D5:2 F5:1 Bb5:1 D6:2 C#6:3 r:1 "
         "D6:1 Bb5:1 G5:1 Bb5:1 A5:1 F5:1 D5:2 Eb5:1 G5:1 Bb5:1 G5:1 A5:2 E5:1 C#5:1")
    pA = ["Dm", "Bb", "C", "A", "Dm", "Bb", "Gm", "A"]
    pB = ["Gm", "Dm", "Bb", "A", "Gm", "Dm", "Eb", "A"]
    T.seccion("intro", ["Dm", "Dm", "Bb", "A"])
    T.seccion("A", pA, mel=A)
    T.seccion("B", pB, mel=B)
    T.seccion("A2", pA, mel=A)
    T.seccion("B2", pB, mel=B)
    comprobar(T, "jefe")
    b, cs = T.b, T.compas_seg
    mz = Mezcla(T.total_compases() * cs)
    for s, i, t0, ch in T.recorrer():
        n = s["nombre"]
        linea_bajo(mz, lambda f, d, v: cuerdas(f, d, v, corto=True), ch, t0, b, 4,
                   [(k * .5, .5, "rro5rro3"[k]) for k in range(8)], desde=50, vol=1.3, rev=0.25)
        linea_bajo(mz, bajo, ch, t0, b, 4, [(k * .5, .5, "r" if k % 4 else "-") for k in range(8)], desde=38, vol=0.85)
        acorde_sostenido(mz, cuerdas, ch, t0, cs, nota("D4"), 0.7, -0.25, 0.4, vel=0.55)
        if n != "intro":
            bateria(mz, {"k": "X.x...x.X.x...x.", "s": "....X.......X.xx", "h": "xxxxxxxxxxxxxxxx"}, t0, b, 4, 0.9)
        else:
            for k in range(4):
                mz.poner(timpani(frec(raiz(ch[0][0], 36)), 0.5 + 0.1 * k), t0 + k * b, 0.8, 0, 0.3)
        if n != "intro" and i % 4 == 0:
            mz.poner(crash(0.6), t0, 0.7, 0, 0.4)
    tocar(mz, metal, A, T.inicio("A"), b, 1.1, 0.0, 0.35, vel=0.9)
    tocar(mz, cuerdas, B, T.inicio("B"), b, 1.6, 0.0, 0.4, vel=0.9)
    tocar(mz, coro, B, T.inicio("B"), b, 0.45, 0.25, 0.45, transp=-12, vocal="a")
    tocar(mz, metal, A, T.inicio("A2"), b, 1.0, 0.0, 0.35, vel=0.95)
    tocar(mz, cuerdas, A, T.inicio("A2"), b, 0.8, 0.2, 0.4, transp=12, vel=0.75)
    tocar(mz, cuerdas, B, T.inicio("B2"), b, 1.5, 0.0, 0.4, vel=0.95)
    tocar(mz, metal, B, T.inicio("B2"), b, 0.6, -0.2, 0.35, transp=-12)
    tocar(mz, coro, B, T.inicio("B2"), b, 0.5, 0.25, 0.45, transp=-12, vocal="a")
    return mz.final(2.0, 0.5)


TEMAS = {
    "titulo": titulo, "bosque": bosque, "pueblo": pueblo, "puerto": puerto,
    "pantano": pantano, "montana": montana, "fortaleza": fortaleza, "jefe": jefe,
}

if __name__ == "__main__":
    import time
    nombres = sys.argv[1:] or list(TEMAS)
    for nombre in nombres:
        t = time.time()
        x = TEMAS[nombre]()
        ruta = os.path.join(SALIDA, nombre + ".ogg")
        guardar(x, ruta, calidad=4)
        print(f"{nombre}: {x.shape[1] / SR:.1f} s, pico {np.max(np.abs(x)):.2f}, "
              f"{os.path.getsize(ruta) / 1e6:.2f} MB, {time.time() - t:.1f} s de cálculo")
