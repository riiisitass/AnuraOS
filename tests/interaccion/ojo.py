#!/usr/bin/env python3
"""Ventana testigo: dentro de una terminal anota en un archivo cada tecla y cada clic que le llegan.

    kitty --class prueba-a python3 ojo.py /tmp/prueba-a.log
Teclas: «t <texto>». Clics: «c <botón>» al pulsar (xterm 1006)."""
import os, re, sys, termios, tty

salida = open(sys.argv[1], "w", buffering=1)
fd = sys.stdin.fileno()
antes = termios.tcgetattr(fd)
tty.setraw(fd)
sys.stdout.write("\x1b[?1000h\x1b[?1006h" + sys.argv[1])
sys.stdout.flush()
salida.write("listo\n")
resto = ""
try:
    while True:
        d = os.read(fd, 4096)
        if not d:
            break
        resto += d.decode(errors="replace")
        for b, x, y, m in re.findall(r"\x1b\[<(\d+);(\d+);(\d+)([Mm])", resto):
            if m == "M" and int(b) < 3:
                salida.write(f"c {b}\n")
        resto = re.sub(r"\x1b\[<\d+;\d+;\d+[Mm]", "", resto)
        if "\x1b[<" in resto:           # informe del ratón a medias
            continue
        if resto:
            salida.write("t " + resto.replace("\r", "⏎").replace("\x1b", "␛") + "\n")
            resto = ""
finally:
    termios.tcsetattr(fd, termios.TCSADRAIN, antes)
