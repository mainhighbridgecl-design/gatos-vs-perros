"""Sintetizador simple para la música y los efectos de Gatos vs Perros.

Todo se genera con numpy/scipy (sin muestras externas): instrumentos aditivos,
batería sintética, reverb por convolución con respuesta generada y mezcla en
bucle (lo que suena después del final del tema se suma al principio, así el
bucle no tiene cortes).
"""
import os
import subprocess
import numpy as np
from scipy import signal

SR = 44100
_rng = np.random.default_rng(20261208)


def ruido(n, semilla=None):
    r = np.random.default_rng(semilla) if semilla is not None else _rng
    return r.uniform(-1.0, 1.0, n)


# ------------------------------------------------------------------ notas y acordes
_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nota(s):
    """'C#5' -> midi."""
    n = _PC[s[0]]
    i = 1
    while i < len(s) and s[i] in "#b":
        n += 1 if s[i] == "#" else -1
        i += 1
    return 12 * (int(s[i:]) + 1) + n


def frec(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


_TIPOS = {
    "": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
    "maj7": (0, 4, 7, 11), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "dim": (0, 3, 6),
    "aug": (0, 4, 8), "add9": (0, 4, 7, 14), "m9": (0, 3, 7, 10, 14), "6": (0, 4, 7, 9),
}


def acorde(nombre):
    """'Am' -> (clase de la raíz, intervalos)."""
    r = _PC[nombre[0]]
    i = 1
    while i < len(nombre) and nombre[i] in "#b":
        r += 1 if nombre[i] == "#" else -1
        i += 1
    return r % 12, _TIPOS[nombre[i:]]


def voces(nombre, desde, cuantas=None):
    """Notas del acorde (midi) desde la nota `desde` hacia arriba."""
    r, iv = acorde(nombre)
    pcs = [(r + x) % 12 for x in iv]
    out = []
    m = desde
    while len(out) < (cuantas or len(pcs)):
        if m % 12 in pcs:
            out.append(m)
        m += 1
    return out


def raiz(nombre, desde):
    r, _ = acorde(nombre)
    m = desde
    while m % 12 != r:
        m += 1
    return m


# ------------------------------------------------------------------ envolventes
def envolvente(dur, a=0.01, d=0.15, s=0.7, r=0.2):
    g = max(int(dur * SR), 1)
    A = max(int(a * SR), 1)
    D = max(d * SR, 1.0)
    R = max(int(r * SR), 1)
    t = np.arange(g, dtype=float)
    e = np.where(t < A, t / A, s + (1 - s) * np.exp(-(t - A) / D * 3.0))
    lvl = e[-1]
    cola = lvl * np.exp(-np.arange(R) / R * 6.0)
    return np.concatenate([e, cola])


def fase(f, n, vib=0.0, vib_hz=5.5, vib_ret=0.25, desde=None, t_glis=0.05):
    t = np.arange(n) / SR
    fi = np.full(n, float(f))
    if desde:
        fi = f + (desde - f) * np.exp(-t / t_glis)
    if vib:
        prof = vib * np.clip((t - vib_ret) / 0.35, 0, 1)
        fi = fi * (1 + prof * np.sin(2 * np.pi * vib_hz * t + _rng.uniform(0, 6.28)))
    return 2 * np.pi * np.cumsum(fi) / SR


def aditivo(ph, f, amps, decaim=None, t=None, desfase=True):
    out = np.zeros(len(ph))
    for k, a in enumerate(amps, 1):
        if a == 0:
            continue
        if f * k > 17000:
            break
        h = np.sin(k * ph + (_rng.uniform(0, 6.28) if desfase else 0.0)) * a
        if decaim is not None:
            h *= np.exp(-t * decaim[k - 1])
        out += h
    return out


def paso_bajo(x, fc, orden=2):
    fc = min(fc, SR * 0.45)
    sos = signal.butter(orden, fc, "low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def paso_alto(x, fc, orden=2):
    sos = signal.butter(orden, fc, "high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def paso_banda(x, f1, f2, orden=2):
    f2 = min(f2, SR * 0.45)
    sos = signal.butter(orden, [f1, f2], "band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


# ------------------------------------------------------------------ instrumentos
_cache = {}


def _cacheado(fn):
    def w(f, dur, vel=0.8, **kw):
        k = (fn.__name__, round(f, 2), round(dur, 3), round(vel, 2), tuple(sorted(kw.items())))
        if k not in _cache:
            _cache[k] = fn(f, dur, vel, **kw)
        return _cache[k]
    w.__name__ = fn.__name__
    return w


@_cacheado
def punteo(f, dur, vel=0.8, brillo=1.0):
    """Guitarra/arpa punteada: armónicos que se apagan más rápido arriba."""
    largo = max(dur, 0.25) + 0.9
    n = int(largo * SR)
    t = np.arange(n) / SR
    ph = fase(f, n)
    p = 0.17
    K = 28
    amps = [abs(np.sin(np.pi * k * p)) / k ** (1.25 - 0.25 * brillo) for k in range(1, K + 1)]
    dec = [1.6 + 0.55 * k * (f / 220) ** 0.4 for k in range(1, K + 1)]
    x = aditivo(ph, f, amps, dec, t)
    x += 0.15 * paso_alto(ruido(n), 2000) * np.exp(-t / 0.004)
    corte = int((dur + 0.08) * SR)
    if corte < n:
        x[corte:] *= np.exp(-np.arange(n - corte) / (0.12 * SR))
    return x * vel * 0.5


@_cacheado
def marimba(f, dur, vel=0.8):
    n = int((min(dur, 1.2) + 0.9) * SR)
    t = np.arange(n) / SR
    ph = fase(f, n)
    x = (np.sin(ph) * np.exp(-t * 3.2)
         + 0.35 * np.sin(3.93 * ph) * np.exp(-t * 14)
         + 0.12 * np.sin(9.2 * ph) * np.exp(-t * 30))
    x += 0.2 * paso_banda(ruido(n), 1500, 6000) * np.exp(-t / 0.003)
    return x * vel * 0.55


@_cacheado
def campana(f, dur, vel=0.8):
    """Celesta / campanita."""
    n = int((dur + 2.2) * SR)
    t = np.arange(n) / SR
    ph = fase(f, n)
    rat = [1, 2.0, 2.76, 5.4, 8.93]
    amp = [1, 0.5, 0.35, 0.18, 0.08]
    dec = [1.4, 2.2, 3.0, 5.5, 9.0]
    x = np.zeros(n)
    for r, a, d in zip(rat, amp, dec):
        if f * r < 16000:
            x += a * np.sin(r * ph) * np.exp(-t * d)
    a = np.minimum(t / 0.002, 1)
    return x * a * vel * 0.4


@_cacheado
def flauta(f, dur, vel=0.8):
    e = envolvente(dur, a=0.07, d=0.3, s=0.85, r=0.18)
    n = len(e)
    ph = fase(f, n, vib=0.0055, vib_hz=5.2, vib_ret=0.3, desde=f * 0.985, t_glis=0.03)
    x = np.sin(ph) + 0.32 * np.sin(2 * ph + 0.3) + 0.12 * np.sin(3 * ph) + 0.04 * np.sin(4 * ph)
    soplo = paso_banda(ruido(n), f * 1.5, min(f * 5, 15000)) * 0.09
    t = np.arange(n) / SR
    soplo *= 0.4 + 0.6 * np.exp(-t / 0.08)
    return (x + soplo) * e * vel * 0.45


@_cacheado
def acordeon(f, dur, vel=0.8):
    e = envolvente(dur, a=0.025, d=0.2, s=0.85, r=0.1)
    n = len(e)
    amps = [1, 0.55, 0.6, 0.3, 0.38, 0.2, 0.22, 0.12, 0.12, 0.06, 0.06, 0.04]
    x = np.zeros(n)
    for cents in (-6, 6):
        g = f * 2 ** (cents / 1200)
        x += aditivo(fase(g, n), g, amps)
    trem = 1 + 0.04 * np.sin(2 * np.pi * 5.0 * np.arange(n) / SR)
    return paso_bajo(x, 5000) * e * trem * vel * 0.22


@_cacheado
def clarinete(f, dur, vel=0.8):
    e = envolvente(dur, a=0.04, d=0.3, s=0.85, r=0.12)
    n = len(e)
    ph = fase(f, n, vib=0.003, vib_hz=5.0, vib_ret=0.35)
    amps = [1, 0.04, 0.55, 0.03, 0.3, 0.02, 0.16, 0.01, 0.08, 0, 0.04]
    return aditivo(ph, f, amps) * e * vel * 0.33


@_cacheado
def metal(f, dur, vel=0.8):
    """Corno/trompeta: se abre el brillo al atacar."""
    e = envolvente(dur, a=0.045, d=0.35, s=0.8, r=0.16)
    n = len(e)
    t = np.arange(n) / SR
    ph = fase(f, n, vib=0.004, vib_hz=5.3, vib_ret=0.35, desde=f * 0.96, t_glis=0.035)
    brillo = 0.55 + 0.45 * np.exp(-t / 0.25) * np.minimum(t / 0.03, 1) + 0.2 * vel
    x = np.zeros(n)
    for k in range(1, 22):
        if f * k > 14000:
            break
        x += np.sin(k * ph) / k * np.exp(-(k - 1) * 0.42 / brillo)
    return x * e * vel * 0.5


@_cacheado
def cuerdas(f, dur, vel=0.8, corto=False):
    if corto:
        e = envolvente(dur, a=0.012, d=0.08, s=0.35, r=0.09)
    else:
        e = envolvente(dur, a=0.16, d=0.5, s=0.9, r=0.45)
    n = len(e)
    x = np.zeros(n)
    amps = [1 / k ** 1.15 for k in range(1, 40)]
    for cents in (-8, 0, 7):
        g = f * 2 ** (cents / 1200)
        x += aditivo(fase(g, n, vib=0.0045, vib_hz=5.1 + cents * 0.02, vib_ret=0.2), g, amps)
    x = paso_bajo(x, 3500 + 3000 * vel)
    return x * e * vel * 0.16


@_cacheado
def colchon(f, dur, vel=0.8):
    e = envolvente(dur, a=0.7, d=1.0, s=0.95, r=1.2)
    n = len(e)
    x = np.zeros(n)
    amps = [1 / k ** 1.9 for k in range(1, 16)]
    for cents in (-11, -4, 4, 11):
        g = f * 2 ** (cents / 1200)
        x += aditivo(fase(g, n), g, amps)
    return x * e * vel * 0.14


_VOCALES = {
    "a": [(730, 1.0, 90), (1100, 0.5, 110), (2450, 0.18, 150)],
    "o": [(500, 1.0, 80), (850, 0.55, 90), (2500, 0.08, 150)],
    "u": [(330, 1.0, 70), (750, 0.3, 90), (2300, 0.05, 150)],
}


@_cacheado
def coro(f, dur, vel=0.8, vocal="a"):
    e = envolvente(dur, a=0.3, d=0.6, s=0.92, r=0.6)
    n = len(e)
    x = np.zeros(n)
    form = _VOCALES[vocal]
    amps = []
    for k in range(1, 40):
        h = k * f
        w = sum(a * np.exp(-((h - F) / (bw * 1.6)) ** 2) for F, a, bw in form) + 0.02 / k
        amps.append(w)
    for cents in (-9, 0, 8):
        g = f * 2 ** (cents / 1200)
        x += aditivo(fase(g, n, vib=0.007, vib_hz=5.4 + cents * 0.03, vib_ret=0.15), g, amps)
    return x * e * vel * 0.28


@_cacheado
def bajo(f, dur, vel=0.8, punteado=True):
    if punteado:
        e = envolvente(dur, a=0.006, d=0.45, s=0.45, r=0.08)
    else:
        e = envolvente(dur, a=0.02, d=0.4, s=0.8, r=0.1)
    n = len(e)
    ph = fase(f, n)
    t = np.arange(n) / SR
    amps = [1, 0.5, 0.25, 0.14, 0.08, 0.05, 0.03]
    dec = [0.6, 1.5, 3, 5, 7, 9, 11] if punteado else None
    x = aditivo(ph, f, amps, dec, t) + 0.5 * np.sin(ph)
    return x * e * vel * 0.42


@_cacheado
def pizz(f, dur, vel=0.8):
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    ph = fase(f, n)
    amps = [1 / k ** 1.3 for k in range(1, 16)]
    dec = [6 + 3 * k for k in range(1, 16)]
    return aditivo(ph, f, amps, dec, t) * np.minimum(t / 0.002, 1) * vel * 0.4


@_cacheado
def chip(f, dur, vel=0.8, ancho=0.25):
    """Pulso suave estilo consola (para jingles)."""
    e = envolvente(dur, a=0.005, d=0.25, s=0.6, r=0.08)
    n = len(e)
    ph = fase(f, n, vib=0.004, vib_ret=0.2)
    amps = [np.sin(np.pi * k * ancho) / k for k in range(1, 30)]
    return paso_bajo(aditivo(ph, f, amps, desfase=False), 6000) * e * vel * 0.35


# ------------------------------------------------------------------ batería
def _t(seg):
    n = int(seg * SR)
    return n, np.arange(n) / SR


def bombo(vel=0.9):
    n, t = _t(0.5)
    fi = 48 + 120 * np.exp(-t / 0.03)
    x = np.sin(2 * np.pi * np.cumsum(fi) / SR) * np.exp(-t / 0.2)
    x += 0.25 * paso_bajo(ruido(n, 1), 3000) * np.exp(-t / 0.004)
    return x * vel


def caja(vel=0.8):
    n, t = _t(0.35)
    tono = (np.sin(2 * np.pi * 190 * t) + 0.5 * np.sin(2 * np.pi * 330 * t)) * np.exp(-t / 0.06)
    r = paso_alto(ruido(n, 2), 1200) * np.exp(-t / 0.11)
    return (0.5 * tono + 0.8 * r) * vel * 0.7


def platillo_cerrado(vel=0.5):
    n, t = _t(0.12)
    return paso_alto(ruido(n, 3), 7000, 4) * np.exp(-t / 0.025) * vel * 0.5


def platillo_abierto(vel=0.5):
    n, t = _t(0.6)
    return paso_alto(ruido(n, 4), 6500, 4) * np.exp(-t / 0.18) * vel * 0.45


def maraca(vel=0.5):
    n, t = _t(0.15)
    e = np.minimum(t / 0.015, 1) * np.exp(-t / 0.05)
    return paso_banda(ruido(n, 5), 4000, 10000) * e * vel * 0.5


def timbal(f=90, vel=0.8):
    n, t = _t(0.6)
    fi = f + f * 0.5 * np.exp(-t / 0.04)
    x = np.sin(2 * np.pi * np.cumsum(fi) / SR) * np.exp(-t / 0.22)
    x += 0.2 * paso_bajo(ruido(n, 6), 1200) * np.exp(-t / 0.02)
    return x * vel * 0.9


def timpani(f=65, vel=0.8):
    n, t = _t(2.2)
    ph = 2 * np.pi * f * t
    x = (np.sin(ph) * np.exp(-t * 1.6) + 0.5 * np.sin(1.5 * ph) * np.exp(-t * 2.5)
         + 0.35 * np.sin(1.99 * ph) * np.exp(-t * 3) + 0.2 * np.sin(2.44 * ph) * np.exp(-t * 4))
    x += 0.3 * paso_bajo(ruido(n, 7), 900) * np.exp(-t / 0.03)
    return x * vel * 0.8


def aplauso(vel=0.7):
    n, t = _t(0.3)
    e = np.zeros(n)
    for d in (0.0, 0.011, 0.023):
        i = int(d * SR)
        e[i:] += np.exp(-(t[: n - i]) / (0.008 if d < 0.02 else 0.08))
    return paso_banda(ruido(n, 8), 900, 3000) * e * vel * 0.6


def crash(vel=0.6):
    n, t = _t(2.5)
    x = paso_alto(ruido(n, 9), 4000, 2) * np.exp(-t / 0.7)
    return x * vel * 0.35


def platillo_inverso(seg=1.5, vel=0.5):
    n, t = _t(seg)
    x = paso_alto(ruido(n, 10), 4500, 2) * (t / seg) ** 3
    return x * vel * 0.4


def pandero(vel=0.6):
    """Bodhrán / tambor de marco."""
    n, t = _t(0.4)
    fi = 85 + 60 * np.exp(-t / 0.02)
    x = np.sin(2 * np.pi * np.cumsum(fi) / SR) * np.exp(-t / 0.12)
    x += 0.35 * paso_banda(ruido(n, 11), 200, 2000) * np.exp(-t / 0.03)
    return x * vel


BATERIA = {
    "k": bombo, "s": caja, "h": platillo_cerrado, "o": platillo_abierto, "m": maraca,
    "c": aplauso, "b": pandero,
}


# ------------------------------------------------------------------ reverb y mezcla
def respuesta_sala(seg=2.2, oscuro=0.5, semilla=3):
    n = int(seg * SR)
    t = np.arange(n) / SR
    canales = []
    for c in range(2):
        r = ruido(n, semilla + c)
        grave = paso_bajo(r, 1800) * np.exp(-t * 6.9 / seg)
        agudo = paso_alto(r, 1800) * np.exp(-t * 6.9 / (seg * (1 - oscuro * 0.7)))
        x = grave + agudo * (1 - oscuro * 0.5)
        x[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        x = np.concatenate([np.zeros(int((0.018 + 0.004 * c) * SR)), x])
        canales.append(x / np.sqrt(np.sum(x ** 2)))
    m = max(len(c) for c in canales)
    return np.array([np.pad(c, (0, m - len(c))) for c in canales])


class Mezcla:
    def __init__(self, seg, bucle=True):
        self.n = int(round(seg * SR))
        self.bucle = bucle
        self.seco = np.zeros((2, self.n))
        self.envio = np.zeros((2, self.n))

    def _sumar(self, dest, x, i):
        if i < 0:
            if self.bucle:
                i %= self.n
            else:
                x = x[:, -i:]
                i = 0
        while x.shape[1] > 0:
            if i >= self.n:
                if not self.bucle:
                    return
                i -= self.n
            k = min(x.shape[1], self.n - i)
            dest[:, i:i + k] += x[:, :k]
            x = x[:, k:]
            i += k

    def poner(self, mono, t, vol=1.0, pan=0.0, rev=0.2):
        if mono is None or len(mono) == 0:
            return
        a = (pan + 1) * np.pi / 4
        st = np.vstack([mono * np.cos(a), mono * np.sin(a)]) * vol * 1.41
        i = int(round(t * SR))
        self._sumar(self.seco, st, i)
        if rev > 0:
            self._sumar(self.envio, st * rev, i)

    def final(self, sala=2.2, oscuro=0.5, mezcla_rev=1.0, sonoridad=-15.0):
        ir = respuesta_sala(sala, oscuro)
        moj = np.zeros_like(self.seco)
        for c in range(2):
            y = signal.oaconvolve(self.envio[c], ir[c])
            moj[c, : self.n] += y[: self.n]
            cola = y[self.n:]
            if self.bucle:
                while len(cola):
                    k = min(len(cola), self.n)
                    moj[c, :k] += cola[:k]
                    cola = cola[k:]
        x = self.seco + moj * mezcla_rev
        x = paso_alto(x, 28)
        return dominar(x, sonoridad)


def dominar(x, sonoridad=-15.0, techo=0.93):
    """Normaliza a una sonoridad RMS y limita los picos con saturación suave."""
    rms = np.sqrt(np.mean(x ** 2)) + 1e-9
    x = x * (10 ** (sonoridad / 20) / rms)
    pico = np.max(np.abs(x))
    if pico > techo * 0.7:
        u = techo * 0.7
        s = np.sign(x)
        a = np.abs(x)
        sobra = a > u
        a[sobra] = u + (techo - u) * np.tanh((a[sobra] - u) / (techo - u))
        x = s * a
    return x


# ------------------------------------------------------------------ exportar
def guardar(x, ruta, calidad=4):
    """x: (2, n) estéreo o (n,) mono en [-1, 1]. Guarda .ogg (vorbis), .mp3 o .wav según extensión."""
    canales = 1 if x.ndim == 1 else 2
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2").T.tobytes()
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    args = ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(canales), "-i", "-"]
    if ruta.endswith(".ogg"):
        args += ["-c:a", "libvorbis", "-q:a", str(calidad)]
    elif ruta.endswith(".mp3"):
        args += ["-c:a", "libmp3lame", "-q:a", "3"]
    args.append(ruta)
    subprocess.run(args, input=pcm, check=True)
