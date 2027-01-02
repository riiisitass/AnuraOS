"""Da a Tienda, Terminal e Instalar su propio color (Kevin: «demasiado azul en el dock»).

Los PNG comparten forma, luz y vidrio con anura-archivos; solo se gira el tono del fondo. El glifo
(blanco y casi sin saturación) no cambia porque el giro pesa según la saturación del píxel.
Se aplica sobre el original de git, así que correrlo dos veces da lo mismo:
  python scripts/recolor-iconos-dock.py
"""
import colorsys, io, subprocess, sys
import numpy as np
from PIL import Image

# nombre → (tono destino en grados, factor de saturación, factor de brillo)
DESTINO = {
    "anura-tienda":   (268, 0.95, 1.00),   # violeta
    "anura-instalar": (182, 0.95, 0.70),   # laguna (verde azulado)
    "anura-terminal": (222, 0.22, 0.36),   # grafito
}
CARPETAS = ("shell/assets/icons", "iso/anura-glass/icons")
BASE = sys.argv[1] if len(sys.argv) > 1 else "59a5479"   # commit con los originales azules


def recolor(im: Image.Image, hue: float, sat: float, val: float) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255
    rgb, al = a[..., :3], a[..., 3:]
    hsv = np.vectorize(colorsys.rgb_to_hsv, otypes=[float, float, float])(rgb[..., 0], rgb[..., 1], rgb[..., 2])
    h, s, v = [np.asarray(x) for x in hsv]
    w = np.clip((s - 0.12) / 0.35, 0, 1)            # peso: fondo azul 1, glifo blanco 0
    h2 = (h + w * (hue / 360 - 0.6)) % 1.0          # el azul de partida anda por 216°
    s2 = s * (1 - w + w * sat)
    v2 = v * (1 - w + w * val)
    out = np.vectorize(colorsys.hsv_to_rgb, otypes=[float, float, float])(h2, np.clip(s2, 0, 1), np.clip(v2, 0, 1))
    rgb2 = np.dstack(out)
    return Image.fromarray((np.dstack([rgb2, al]) * 255 + 0.5).astype(np.uint8), "RGBA")


for nombre, (hue, sat, val) in DESTINO.items():
    orig = subprocess.run(["git", "show", f"{BASE}:shell/assets/icons/{nombre}.png"], capture_output=True, check=True).stdout
    nuevo = recolor(Image.open(io.BytesIO(orig)), hue, sat, val)
    for c in CARPETAS:
        nuevo.save(f"{c}/{nombre}.png", optimize=True)
    print(nombre, "listo")
