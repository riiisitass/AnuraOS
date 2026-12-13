#!/usr/bin/env python3
"""Genera los sonidos de aviso de cada tema (assets/sonidos/<tema>/aviso.wav).

Son tonos sintetizados (sin muestras de terceros): cada tema es una pequeña
secuencia de notas con su propio timbre y envolvente. Uso: python3 scripts/gen-sonidos.py
"""
import math, os, struct, wave

SR = 44100
RAIZ = os.path.join(os.path.dirname(__file__), "..", "assets", "sonidos")


def nota(f, dur, timbre, ataque=0.005, caida=6.0, vol=0.5):
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        env = min(1.0, t / ataque) * math.exp(-caida * t)
        out.append(vol * env * timbre(f, t))
    return out


def seno(f, t): return math.sin(2 * math.pi * f * t)
def campana(f, t): return 0.6 * seno(f, t) + 0.25 * seno(f * 2.76, t) + 0.15 * seno(f * 5.4, t)
def kalimba(f, t): return 0.8 * seno(f, t) + 0.2 * seno(f * 6.0, t) * math.exp(-30 * t)
def piano(f, t): return 0.6 * seno(f, t) + 0.3 * seno(2 * f, t) + 0.1 * seno(3 * f, t)
def sierra(f, t):
    p = (f * t) % 1.0
    return 0.35 * (2 * p - 1) + 0.4 * seno(f, t)
def burbuja(f, t): return seno(f * (1 + 1.8 * t), t)


def mezclar(partes, total):
    buf = [0.0] * int(SR * total)
    for inicio, muestras in partes:
        o = int(SR * inicio)
        for i, v in enumerate(muestras):
            if o + i < len(buf):
                buf[o + i] += v
    return buf


def eco(buf, retardo=0.16, fb=0.35):
    d = int(SR * retardo)
    for i in range(d, len(buf)):
        buf[i] += fb * buf[i - d]
    return buf


TEMAS = {
    "original":  lambda: mezclar([(0, nota(880, .6, campana, caida=5)), (.12, nota(1318.5, .7, campana, caida=5, vol=.4))], .9),
    "cristal":   lambda: mezclar([(0, nota(1568, .5, campana, caida=7, vol=.4)), (.08, nota(2093, .5, campana, caida=7, vol=.35)), (.16, nota(2637, .6, campana, caida=6, vol=.3))], .8),
    "zen":       lambda: mezclar([(0, nota(523.25, .8, kalimba, caida=4)), (.22, nota(659.25, .9, kalimba, caida=4, vol=.4))], 1.2),
    "espacial":  lambda: eco(mezclar([(0, nota(440, .35, sierra, ataque=.02, caida=8, vol=.3)), (.1, nota(660, .4, sierra, ataque=.02, caida=8, vol=.25))], 1.1)),
    "minimo":    lambda: mezclar([(0, nota(1200, .12, seno, caida=30, vol=.45))], .2),
    "burbujas":  lambda: mezclar([(0, nota(500, .12, burbuja, caida=25)), (.09, nota(700, .12, burbuja, caida=25, vol=.4)), (.18, nota(950, .14, burbuja, caida=22, vol=.35))], .45),
    "piano":     lambda: mezclar([(0, nota(523.25, .9, piano, caida=3.5, vol=.4)), (.15, nota(783.99, 1.0, piano, caida=3.5, vol=.35))], 1.3),
    "synthwave": lambda: eco(mezclar([(0, nota(220, .25, sierra, caida=9, vol=.35)), (.12, nota(329.63, .25, sierra, caida=9, vol=.3)), (.24, nota(440, .4, sierra, caida=7, vol=.3))], 1.0), .12, .3),
}


def guardar(ruta, buf):
    pico = max(1e-9, max(abs(v) for v in buf))
    k = 0.8 / pico
    with wave.open(ruta, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in buf))


for tema, gen in TEMAS.items():
    d = os.path.join(RAIZ, tema)
    os.makedirs(d, exist_ok=True)
    guardar(os.path.join(d, "aviso.wav"), gen())
    print("ok", tema)
