#!/usr/bin/env python3
"""Genera los sonidos de cada tema (assets/sonidos/<tema>/<evento>.wav) y su dibujo (shell/services/SoundShapes.js).

Eventos: aviso (notificaciones), captura, conectado (USB), papelera, listo (Modo Juego) y tiempo (temporizador).

Son tonos sintetizados (sin muestras de terceros): cada tema es una pequeña
secuencia de notas con su propio timbre y envolvente. Uso: python3 scripts/gen-sonidos.py
"""
import json, math, os, random, struct, wave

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


# lo que cambia de un tema a otro en los demás sonidos: timbre, tres notas, cuánto dura cada una y eco (retardo, fuerza)
VOCES = {
    "original":  (campana, (880, 1108.7, 1318.5), 7, None),
    "cristal":   (campana, (1568, 1975.5, 2349.3), 8, None),
    "zen":       (kalimba, (523.25, 659.25, 783.99), 5, None),
    "espacial":  (sierra, (440, 554.4, 660), 9, (.16, .3)),
    "minimo":    (seno, (1000, 1200, 1400), 28, None),
    "burbujas":  (burbuja, (500, 700, 950), 24, None),
    "piano":     (piano, (523.25, 659.25, 783.99), 4.5, None),
    "synthwave": (sierra, (220, 277.2, 329.63), 9, (.12, .28)),
}


def soplo(dur, sube, vol=.3):
    """Ruido suavizado, siempre el mismo: el papel de la papelera y el obturador de la captura."""
    r, n, out, y = random.Random(7), int(SR * dur), [], 0.0
    for i in range(n):
        x = i / n
        k = .08 + .5 * (x if sube else 1 - x) ** 2
        y += k * (r.uniform(-1, 1) - y)
        out.append(vol * y * math.sin(math.pi * x) ** 1.5)
    return out


def eventos(tema):
    t, (a, b, c), q, e = VOCES[tema]
    d = min(.7, 3.2 / q + .06)
    fin = lambda partes, total: eco(mezclar(partes, total + .35), *e) if e else mezclar(partes, total)
    return {
        "captura":   fin([(0, soplo(.035, False, .9)), (.07, soplo(.045, False, .7)), (.075, nota(c, d * .7, t, caida=q * 1.7, vol=.22))], .1 + d * .7),
        "conectado": fin([(0, nota(a, d, t, caida=q * 1.3, vol=.4)), (.1, nota(c, d, t, caida=q, vol=.42))], .1 + d),
        "papelera":  fin([(0, soplo(.28, False, .9)), (.05, nota(b / 2, d, t, caida=q * 1.4, vol=.3)), (.17, nota(a / 2, d, t, caida=q * 1.2, vol=.34))], .17 + d),
        "listo":     fin([(i * .085, nota(f, d * (1.2 if i == 2 else .8), t, caida=q, vol=.36)) for i, f in enumerate((a, b, c))], .17 + d * 1.2),
        "tiempo":    fin([(k * .62 + i * .13, nota(f, min(d, .5), t, caida=q * 1.1, vol=.42)) for k in range(3) for i, f in enumerate((c, a))], 1.37 + min(d, .5)),
    }


def forma(buf, n=36):
    """Alto de cada barrita del dibujo, de 0 a 100."""
    paso = max(1, len(buf) // n)
    v = [math.sqrt(sum(x * x for x in buf[i * paso:(i + 1) * paso]) / paso) for i in range(n)]
    m = max(v) or 1
    return [round(100 * (x / m) ** .6) for x in v]


def guardar(ruta, buf):
    # los últimos 15 ms bajan a cero: cortado de golpe se oía un clic
    k = min(len(buf), int(SR * .015))
    for i in range(k):
        buf[-1 - i] *= i / k
    pico = max(1e-9, max(abs(v) for v in buf))
    k = 0.8 / pico
    with wave.open(ruta, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v * k)) * 32767)) for v in buf))


formas = {}
for tema, gen in TEMAS.items():
    d = os.path.join(RAIZ, tema)
    os.makedirs(d, exist_ok=True)
    todos = {"aviso": gen(), **eventos(tema)}
    formas[tema] = {}
    for ev, buf in todos.items():
        guardar(os.path.join(d, ev + ".wav"), buf)
        formas[tema][ev] = {"ms": round(len(buf) / SR * 1000), "v": forma(buf)}
    print("ok", tema)

with open(os.path.join(RAIZ, "..", "..", "shell", "services", "SoundShapes.js"), "w", encoding="utf-8", newline="\n") as h:
    h.write(".pragma library\n// Lo escribe scripts/gen-sonidos.py: duración y dibujo de cada sonido\nvar shapes = " + json.dumps(formas, separators=(",", ":")).replace("},\"", "},\n\"") + "\n")
