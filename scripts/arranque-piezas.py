#!/usr/bin/env python3
"""Piezas del arranque (Plymouth y el fondo de GRUB) a partir de assets/branding/anura-logo-display.svg.

    python3 scripts/arranque-piezas.py        # necesita rsvg-convert, numpy, Pillow y la fuente Inter

Todo sale al doble de su tamaño a 1080p, para que en 4K no se vea borroso; el script del tema lo reduce.
El fondo va a tamaño normal y con tramado: un degradado tan oscuro en 8 bits se ve a franjas.
"""
import io, pathlib, re, subprocess
import numpy as np
from PIL import Image, ImageFilter

RAIZ = pathlib.Path(__file__).resolve().parent.parent
TEMA = RAIZ / "system/plymouth/anura-glass"
SVG = (RAIZ / "assets/branding/anura-logo-display.svg").read_text(encoding="utf-8")
GRUPO = re.search(r"<g [^>]*>", SVG).group().replace("currentColor", "#FFFFFF")
OLA_SUP, OLA_INF = re.findall(r"<path [^>]*/>", SVG)
GOTA = re.search(r"<circle [^>]*/>", SVG).group()
NEGRO = np.array([11, 11, 16], float)       # bootBlack
AZUL = np.array([59, 130, 246], float)      # zafiro


def svg(cuerpo, caja, ancho, alto):
    s = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{caja}" width="{ancho}" height="{alto}">{cuerpo}</svg>'
    png = subprocess.run(["rsvg-convert"], input=s.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def guarda(im, nombre):
    im.save(TEMA / nombre, optimize=True)
    print(f"  {nombre} {im.width}×{im.height}, {(TEMA / nombre).stat().st_size // 1024} KB")


def con_alfa(color, alfa):
    a = np.clip(alfa, 0, 1)
    px = np.empty(a.shape + (4,), np.uint8)
    px[..., :3] = color
    px[..., 3] = np.round(a * 255)
    return Image.fromarray(px)


def fondo():
    w, h = 1500, 1000
    y, x = np.mgrid[0:h, 0:w].astype(float)
    d = np.hypot((x - w / 2) / (w / 2), (y - 450) / 450)
    luz = np.clip(1 - d, 0, 1)
    luz = luz * luz * (3 - 2 * luz) * 0.17
    rgb = NEGRO + (AZUL * 0.9 - NEGRO) * luz[..., None]
    guarda(Image.fromarray(tramar(rgb, luz > 0, 7)), "fondo.png")


def tramar(rgb, donde, semilla):
    ruido = np.random.default_rng(semilla).random(donde.shape) - 0.5   # el mismo en los tres canales: sin motas de color
    return np.round(np.where(donde[..., None], rgb + ruido[..., None], rgb)).clip(0, 255).astype(np.uint8)


def grub():
    """Fondo del menú (brillo arriba, detrás del logo) y su recorte para la terminal, que lleva medio subtítulo encima."""
    tema = RAIZ / "system/grub/anura-glass"
    x0, y0, x1, y1 = 357, 273, 1563, 807          # la caja de 01_anura-silencio
    viejo = np.asarray(Image.open(tema / "fondo.png").convert("RGB"), int)[y0:y1, x0:x1]
    letras = np.asarray(Image.open(tema / "term_bg.png").convert("RGB"), int) - viejo
    letras[np.abs(letras).max(axis=2) < 8] = 0
    y, x = np.mgrid[0:1080, 0:1920].astype(float)
    luz = np.clip(1 - np.hypot((x - 959.5) / 768, y / 490), 0, 1)
    luz = luz * luz * (3 - 2 * luz)
    nuevo = tramar(NEGRO + (np.array([24, 37, 62.]) - NEGRO) * luz[..., None], luz > 0, 11)
    Image.fromarray(nuevo).save(tema / "fondo.png", optimize=True)
    caja = (nuevo[y0:y1, x0:x1].astype(int) + letras).clip(0, 255).astype(np.uint8)
    Image.fromarray(caja).save(tema / "term_bg.png", optimize=True)
    print(f"  grub: fondo.png {(tema / 'fondo.png').stat().st_size // 1024} KB, term_bg.png {(tema / 'term_bg.png').stat().st_size // 1024} KB")


def onda():
    w, h = 1120, 260
    y, x = np.mgrid[0:h, 0:w].astype(float)
    nx, ny = (x - w / 2 + .5) / (w / 2 - 12), (y - h / 2 + .5) / (h / 2 - 12)
    r = np.hypot(nx, ny)
    # grosor parejo en píxeles aunque la elipse esté achatada
    grad = np.hypot(nx / (w / 2 - 12), ny / (h / 2 - 12)) / np.maximum(r, 1e-6)
    lejos = np.abs(r - 1) / np.maximum(grad, 1e-6)
    a = np.exp(-(lejos / 2.2) ** 2) + 0.28 * np.exp(-(lejos / 8) ** 2)
    a *= 0.55 + 0.45 * (ny + 1) / 2                         # la orilla cercana brilla más
    guarda(con_alfa((190, 216, 255), a), "onda.png")


def linea(nombre, alto, nucleo, halo, color):
    w = 1280
    y, x = np.mgrid[0:alto, 0:w].astype(float)
    n = np.abs(x - w / 2 + .5) / (w / 2)
    lado = np.cos(np.clip(n, 0, 1) * np.pi / 2) ** 1.4
    v = np.abs(y - alto / 2 + .5)
    a = np.exp(-(v / nucleo) ** 2) * lado + halo * np.exp(-(v / (alto * .2)) ** 2) * lado ** 2
    guarda(con_alfa(color, a), nombre)


def quieto():
    """Último cuadro de «La gota» para el escritorio (anura-gota): mismas piezas y sitios que anura-glass.script, a 1080p."""
    lienzo = Image.new("RGBA", (1920, 1080), (11, 11, 16, 255))
    for nombre, factor, x, y, alfa in (("fondo", 1, 0, -40, 1), ("reflejo", .5, 0, 82, 1), ("linea", .5, 0, -4, .3), ("luz", .5, 0, -4, 1),
                                       ("nombre", .5, 0, 96, 1), ("logo-ola-sup", .5, 0, -90, 1), ("logo-ola-inf", .5, 0, -90, 1), ("logo-gota", .5, 42, -117, 1)):
        im = Image.open(TEMA / f"{nombre}.png").convert("RGBA")
        if factor != 1:
            im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
        if alfa != 1:
            im.putalpha(im.getchannel("A").point(lambda v: int(v * alfa)))
        lienzo.alpha_composite(im, (960 + x - im.width // 2, 540 + y - im.height // 2))
    lienzo.convert("RGB").save(RAIZ / "shell/assets/arranque.png", optimize=True)


def main():
    print("» Símbolo")
    for nombre, pieza in (("ola-sup", OLA_SUP), ("ola-inf", OLA_INF)):
        guarda(svg(f"{GRUPO}{pieza}</g>", "-2 -2 68 68", 314, 314), f"logo-{nombre}.png")
    guarda(svg('<circle cx="16" cy="16" r="11.8" fill="#FFF"/>', "0 0 32 32", 64, 64), "logo-gota.png")
    entero = svg(f"{GRUPO}{OLA_SUP}{OLA_INF}{GOTA}</g>", "-2 -2 68 68", 314, 314)
    reflejo = np.asarray(entero.transpose(Image.FLIP_TOP_BOTTOM).filter(ImageFilter.GaussianBlur(3)), float) / 255
    baja = np.clip(1 - np.linspace(0, 1, 314) / .62, 0, 1)[:, None] ** 1.5
    guarda(con_alfa((150, 190, 255), reflejo[..., 3] * baja * .34), "reflejo.png")
    print("» Agua y luz")
    fondo()
    grub()
    onda()
    linea("linea.png", 8, 1.1, 0, (190, 212, 245))
    linea("luz.png", 64, 1.7, .30, (150, 196, 255))
    print("» Nombre y contraseña")
    letra = 'font-family="Inter" text-anchor="middle" fill="#FFFFFF"'
    guarda(svg(f'<text x="180" y="42" {letra} font-size="34" font-weight="600" letter-spacing="-0.4" fill-opacity=".96">AnuraOS</text>',
               "0 0 360 60", 720, 120), "nombre.png")
    # los textos fijos van dibujados: en el initramfs no está Inter (entera pesa megas) y saldrían en otra letra
    for archivo, texto, alfa in (("t-clave", "Escribe la contraseña del disco para continuar", .7), ("t-mal", "Contraseña incorrecta. Inténtalo de nuevo", .9),
                                 ("t-pista", "Contraseña", .45), ("t-apagando", "Apagando…", .6), ("t-reiniciando", "Reiniciando…", .6)):
        im = svg(f'<text x="200" y="20" {letra} font-size="15.5" fill-opacity="{alfa}">{texto}</text>', "0 0 400 28", 800, 56)
        caja = im.getbbox()
        guarda(im.crop((caja[0], 0, caja[2], 56)), archivo + ".png")
    campo = ('<rect x="1" y="1" width="358" height="50" rx="25" fill="#FFFFFF" fill-opacity=".09"/>'
             '<rect x="1.5" y="1.5" width="357" height="49" rx="24.5" fill="none" stroke="#FFFFFF" stroke-opacity=".20"/>'
             '<g fill="none" stroke="#FFFFFF" stroke-opacity=".62" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'
             '<rect x="21" y="24.5" width="13" height="10.5" rx="2.6"/><path d="M23.6 24.5v-3.4a3.9 3.9 0 0 1 7.8 0v3.4"/></g>')
    guarda(svg(campo, "0 0 360 52", 720, 104), "campo.png")
    guarda(svg('<circle cx="6" cy="6" r="4.2" fill="#FFF" fill-opacity=".95"/>', "0 0 12 12", 24, 24), "punto.png")
    quieto()


if __name__ == "__main__":
    main()
