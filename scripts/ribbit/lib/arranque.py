#!/usr/bin/env python3
"""Tema del menú de arranque a gusto del usuario (lo llama «ribbit arranque» como root).

arranque.py <tema base> <tema nuevo> <imagen o «original»> <#acento>

Parte de una copia del tema anura-glass y le cambia el fondo y el color de la entrada elegida.
"""
import colorsys, os, re, shutil, sys
from PIL import Image, ImageOps

ANCHO, ALTO = 1920, 1080
# recorte de la terminal de GRUB al arrancar (ver 01_anura-silencio)
CAJA = (357, 273, 1563, 807)
NEGRO = (11, 11, 16)
Image.MAX_IMAGE_PIXELS = 120_000_000


def fondo(ruta):
    with Image.open(ruta) as im:
        im = ImageOps.exif_transpose(im).convert("RGB")
        im = ImageOps.fit(im, (ANCHO, ALTO), Image.LANCZOS)
    # oscurecida: los textos del menú son blancos y tienen que leerse sobre cualquier foto
    return Image.blend(im, Image.new("RGB", im.size, NEGRO), 0.58)


def acento(carpeta, color):
    """La entrada elegida (sel_*.png) y la cuenta regresiva toman el color; se conserva la luz de cada píxel."""
    r, g, b = (int(color[i:i + 2], 16) / 255 for i in (1, 3, 5))
    tono, _, fuerza = colorsys.rgb_to_hls(r, g, b)
    for n in os.listdir(carpeta):
        if not re.fullmatch(r"sel_\w+\.png", n):
            continue
        ruta = os.path.join(carpeta, n)
        im = Image.open(ruta).convert("RGBA")
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                pr, pg, pb, pa = px[x, y]
                _, luz, sat = colorsys.rgb_to_hls(pr / 255, pg / 255, pb / 255)
                px[x, y] = tuple(round(v * 255) for v in colorsys.hls_to_rgb(tono, luz, min(sat, fuerza))) + (pa,)
        im.save(ruta)


def main():
    base, nuevo, imagen, color = sys.argv[1:5]
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
        sys.exit("color no válido")
    obra = nuevo + ".nuevo"
    shutil.rmtree(obra, ignore_errors=True)
    shutil.copytree(base, obra)
    tema = os.path.join(obra, "theme.txt")
    with open(tema, encoding="utf-8") as f:
        t = f.read()
    if imagen != "original":
        im = fondo(imagen)
        im.save(os.path.join(obra, "fondo.png"))
        im.crop(CAJA).save(os.path.join(obra, "term_bg.png"))
        # el subtítulo sube para no quedar a medias bajo esa caja al arrancar
        t = t.replace("top = 7%+150", "top = 7%+144").replace("top = 7%+188", "top = 7%+177")
    acento(obra, color)
    t = t.replace('color = "#60A5FA"', f'color = "{color.upper()}"')
    with open(tema, "w", encoding="utf-8") as f:
        f.write(t)
    viejo = nuevo + ".viejo"
    shutil.rmtree(viejo, ignore_errors=True)
    if os.path.isdir(nuevo):
        os.rename(nuevo, viejo)
    os.rename(obra, nuevo)
    shutil.rmtree(viejo, ignore_errors=True)


if __name__ == "__main__":
    main()
