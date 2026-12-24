#!/usr/bin/env python3
"""Pasa qmllint a shell/ y separa los avisos de verdad del ruido que da Quickshell. Lo usa check-all.sh.

Qué se descarta, y por qué (qmllint no conoce estos casos, pero en marcha funcionan):
  - «unqualified» cuando el nombre es un id o una propiedad del mismo archivo, un dato del modelo o Hyprland (su
    módulo no trae descripción de tipos). Si el nombre no existe en el archivo, es una errata: se muestra.
  - «missing-property» sobre tipos genéricos: item de un Loader, parent, itemAt(), values de Quickshell, márgenes.
  - PanelWindow «not creatable», «rect» sin resolver, singletons sin qmldir (Quickshell los registra solo).
  - lo de estilo: imports de más, comas, ids que tapan a una propiedad.
Los errores de sintaxis siempre se muestran. Sale 1 si queda algo.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

LINT = "/usr/lib/qt6/bin/qmllint"
ESTILO = {"unused-imports", "comma", "confusing-pluses", "confusing-expression-statement", "id-shadows-member",
          "property-override", "signal-handler-name-clash", "uncreatable-type"}
GENERICOS = re.compile(r'on type "(QObject|QQuickItem|Repeater|UntypedObjectModel|QuickshellScreenInfo|Margins)"'
                       r'|LazyLoader::item|createObject|Could not find property "(top|bottom|left|right|window)"')
TIPOS = re.compile(r"Type rect is used|AuthFlow|BluetoothAdapter")
MODULOS = re.compile(r"Quickshell\.Hyprland|not declared as singleton in qmldir")
SIEMPRE = {"modelData", "index", "model", "parent", "Hyprland", "rect"}      # rect: anchor.rect de las ventanas emergentes


def revisar(f):
    salida = subprocess.run([LINT, f], capture_output=True, text=True)
    lineas = (salida.stdout + salida.stderr).split("\n")
    fuente = open(f, encoding="utf-8").read()
    malos = []
    for i, l in enumerate(lineas):
        m = re.match(r"(Warning|Error|Info): (.*?)(?: \[([\w.-]+)\])?$", l)
        if not m:
            continue
        texto, clase = m[2], m[3] or ""
        if m[1] != "Error":
            if clase in ESTILO or m[1] == "Info":
                continue
            if clase == "missing-property" and GENERICOS.search(texto):
                continue
            if clase == "unresolved-type" and TIPOS.search(texto):
                continue
            if clase == "import" and MODULOS.search(texto):
                continue
            if clase == "incompatible-type" and "QVariantMap to QVariantHash" in texto:
                continue
            if clase == "unqualified" and i + 2 < len(lineas):
                a = lineas[i + 2].find("^")
                nombre = lineas[i + 1][a:a + lineas[i + 2].count("^")] if a >= 0 else ""
                if nombre in SIEMPRE or re.search(r"\bid:\s*%s\b|\bproperty\s+[\w<>.]+\s+%s\b" % (nombre, nombre), fuente):
                    continue
                texto += f": «{nombre}» no está definido en el archivo"
        malos.append(texto)
    return malos


def main():
    archivos = sys.argv[1:] or subprocess.run(["git", "ls-files", "shell/*.qml"], capture_output=True,
                                              text=True, check=True).stdout.split()
    with ThreadPoolExecutor(8) as p:
        malos = [m for r in p.map(revisar, archivos) for m in r]
    print("\n".join(malos + [f"{len(archivos)} archivos, {len(malos)} avisos"]))
    return 1 if malos else 0


if __name__ == "__main__":
    sys.exit(main())
