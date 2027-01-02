#!/usr/bin/env python3
"""Fondo del menú de arranque BIOS (syslinux): 640×480, con el logo y la marca de AnuraOS.

Uso: gen-splash-bios.py logo-blanco.png InterVariable.ttf salida.png
El logo se rasteriza antes (rsvg-convert -w 192 de assets/branding/anura-logo-display.svg con fill blanco).
vesamenu dibuja el menú encima desde la fila 10 (y ≈ 160): arriba queda libre para la marca.
"""
import math, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 640, 480
logo_p, font_p, out_p = sys.argv[1:4]

# fondo: el azul noche del escritorio, con un resplandor suave detrás del logo
bg = Image.new("RGB", (W, H))
top, bot = (9, 14, 28), (14, 24, 46)
px = bg.load()
for y in range(H):
    t = y / (H - 1)
    for x in range(W):
        d = math.hypot((x - W / 2) / 260, (y - 78) / 150)
        g = max(0.0, 1 - d) ** 2 * 0.55
        px[x, y] = tuple(int(top[i] + (bot[i] - top[i]) * t + (59, 130, 246)[i] * g * 0.35) for i in range(3))

# logo en una pastilla redonda, como el de la barra; se dibuja a 4× y se reduce (bordes suaves)
S = 4
cx, cy, r = W // 2, 74, 34
def layer(draw_fn, blur=0):
    big = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(big))
    small = big.resize((W, H), Image.LANCZOS)
    return small.filter(ImageFilter.GaussianBlur(blur)) if blur else small
sh = layer(lambda d: d.ellipse(((cx - r) * S, (cy - r + 6) * S, (cx + r) * S, (cy + r + 6) * S), fill=(0, 0, 0, 120)), 8)
badge = layer(lambda d: d.ellipse(((cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S), fill=(59, 130, 246, 255)))
hi = layer(lambda d: d.ellipse(((cx - r) * S + 2, (cy - r) * S + 2, (cx + r) * S - 2, (cy + r) * S - 2), outline=(255, 255, 255, 70), width=S))
logo = Image.open(logo_p).convert("RGBA").resize((44, 44), Image.LANCZOS)
img = bg.convert("RGBA")
for l in (sh, badge, hi):
    img = Image.alpha_composite(img, l)
img.alpha_composite(logo, (cx - 22, cy - 22))

# marca
f = ImageFont.truetype(font_p, 26)
try: f.set_variation_by_name("SemiBold")
except Exception: pass
d = ImageDraw.Draw(img)
text = "AnuraOS"
w = d.textlength(text, font=f)
d.text(((W - w) / 2, 118), text, font=f, fill=(236, 242, 252))
img.convert("RGB").save(out_p, optimize=True)
