"""Recorta las montañas de los fondos incluidos para que la hora del bloqueo asome detrás de ellas.

    python scripts/crestas.py [nombre…]      # por defecto, los cuatro fondos de lago

El contorno es el camino, de lado a lado, por el primer borde claro que hay bajo el cielo. Solo se guarda la franja donde puede caer la hora
(lo de más abajo no la toca): shell/assets/crestas/<fondo>.webp, con las proporciones del fondo.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

RAIZ = Path(__file__).resolve().parent.parent
UMBRAL = {"lago-noche": 34, "lago-dia": 50, "horizonte-noche": 16, "horizonte-dia": 34}
W, H = 2560, 1440

for nombre in sys.argv[1:] or UMBRAL:
    im = Image.open(RAIZ / f"assets/wallpapers/{nombre}.jpg").convert("RGB").resize((W, H), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    lisa = np.stack([nd.median_filter(a[::2, ::2, c], 5) for c in range(3)], -1)     # sin estrellas
    # borde: cuánto cambia el color entre un poco más arriba y un poco más abajo. Pasado el umbral todos los
    # bordes valen igual, y gana el de más arriba: el contorno contra el cielo y no la nieve de las laderas
    d = np.abs(np.roll(lisa, 3, 0) - np.roll(lisa, -3, 0)).sum(-1)
    h, w = d.shape
    nota = np.minimum(d / UMBRAL[nombre], 1) - np.arange(h)[:, None] / h * 0.9
    nota[: int(h * 0.2)] = nota[int(h * 0.62):] = -9
    # el camino de izquierda a derecha con mejor nota, que sube o baja hasta PASO por columna
    PASO, total, de = 6, nota[:, 0].copy(), np.zeros((h, w), np.int32)
    for x in range(1, w):
        op = np.stack([np.roll(total, p) - abs(p) * 0.02 for p in range(-PASO, PASO + 1)])
        k = op.argmax(0); de[:, x] = np.arange(h) - (k - PASO); total = op.max(0) + nota[:, x]
    y, camino = int(total.argmax()), np.zeros(w)
    for x in range(w - 1, -1, -1):
        camino[x] = y; y = de[y, x] % h
    cresta = np.interp(np.arange(W) / 2, np.arange(w), camino) * 2 + 6      # el borde se nota 3 filas antes
    tierra = np.arange(H)[:, None] >= cresta[None]
    cresta = cresta / H
    alfa = nd.gaussian_filter(tierra.astype(np.float32), 0.8) * 255
    fin = int(H * 0.62)
    alfa[fin:] = 0
    alfa[fin - 60:fin] *= np.linspace(1, 0, 60)[:, None]
    rgb = a.copy(); rgb[alfa == 0] = 0
    sal = RAIZ / f"shell/assets/crestas/{nombre}.webp"
    Image.fromarray(np.dstack([rgb, alfa]).astype(np.uint8), "RGBA").save(sal, quality=88, alpha_quality=95, method=6)
    c = cresta[int(W * .3):int(W * .7)]
    print(f"{nombre}: cumbre al centro {c.min():.3f}-{c.max():.3f} (media {c.mean():.3f}), {sal.stat().st_size // 1024} KB")
