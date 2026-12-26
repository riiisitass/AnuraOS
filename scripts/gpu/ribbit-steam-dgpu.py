#!/usr/bin/env python3
"""ribbit steam dgpu: antepone anura-dgpu-run a las opciones de lanzamiento de los juegos de Steam instalados.

Uso: ribbit-steam-dgpu.py <carpeta de Steam> [--check] [--quiet]
  --check  solo cuenta los juegos instalados que aún no usan la NVIDIA (imprime el número).
"""
import datetime
import glob
import os
import shutil
import sys

import vdf

WRAP = "anura-dgpu-run"
# Herramientas de Steam con appmanifest que no son juegos (runtimes y Proton).
TOOL_APPIDS = {"228980", "1070560", "1391110", "1628350", "2180100"}
TOOL_PREFIXES = ("proton", "steamlinuxruntime", "steamworks")


def nuevo_lanzamiento(s):
    if "prime-run" in s or WRAP in s or "anura-juego" in s:      # anura-juego ya elige la gráfica
        return s
    if "%command%" in s:
        return s.replace("%command%", WRAP + " %command%", 1)
    s = s.strip()
    return WRAP + " %command%" + (" " + s if s else "")


def cargar(path, **kw):
    with open(path, encoding="utf-8") as f:
        return vdf.load(f, **kw)


def hijos(nodos, clave):
    """Todos los hijos con ese nombre, sin distinguir mayúsculas; si no hay ninguno, lo crea en el primero."""
    r = [v for n in nodos for k, v in n.items() if k.lower() == clave.lower() and isinstance(v, dict)]
    if not r and nodos:
        nodos[0][clave] = vdf.VDFDict()
        r = [nodos[0][clave]]
    return r


def opciones(apps, appid):
    """Opciones de lanzamiento del juego («» si no tiene)."""
    return next((v for n in apps for k, a in n.items() if k == appid and isinstance(a, dict)
                 for c, v in a.items() if c.lower() == "launchoptions"), "")


def poner(apps, appid, texto):
    for a in hijos(apps, appid):
        veces, hay = {}, False
        for k in [k for k, _ in a.items()]:
            n = veces.get(k, 0)
            veces[k] = n + 1
            if k.lower() == "launchoptions":
                a[(n, k)] = texto
                hay = True
        if not hay:
            a["LaunchOptions"] = texto


def juegos_instalados(steam):
    bibliotecas = {os.path.realpath(steam)}
    lf = os.path.join(steam, "steamapps", "libraryfolders.vdf")
    if os.path.exists(lf):
        for entrada in cargar(lf).get("libraryfolders", {}).values():
            if isinstance(entrada, dict) and entrada.get("path"):
                bibliotecas.add(os.path.realpath(entrada["path"]))
    ids = set()
    for b in bibliotecas:
        for acf in glob.glob(os.path.join(b, "steamapps", "appmanifest_*.acf")):
            try:
                st = cargar(acf).get("AppState", {})
            except (OSError, SyntaxError, UnicodeDecodeError):
                continue
            appid = str(st.get("appid", ""))
            nombre = st.get("name", "").replace(" ", "").lower()
            if appid and appid not in TOOL_APPIDS and not nombre.startswith(TOOL_PREFIXES):
                ids.add(appid)
    return ids


def leer_cuenta(lc):
    # Steam repite claves en este archivo: VDFDict las conserva todas, un dict normal perdería datos al guardar
    return cargar(lc, mapper=vdf.VDFDict, merge_duplicate_keys=False)


def leer_cuentas(steam):
    """(archivo, datos, apps) de cada cuenta de Steam; apps es una lista, por si la sección está repetida."""
    for lc in sorted(glob.glob(os.path.join(steam, "userdata", "*", "config", "localconfig.vdf"))):
        datos = leer_cuenta(lc)
        apps = [datos]
        for clave in ("UserLocalConfigStore", "Software", "Valve", "Steam", "apps"):
            apps = hijos(apps, clave)
        yield lc, datos, apps


def guardar(lc, datos):
    """Escribe la cuenta con copia de seguridad. Devuelve la ruta de la copia, o None si la validación falló."""
    texto = vdf.dumps(datos, pretty=True)
    tmp = lc + ".ribbit-tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(texto)
    # Validación: el resultado se vuelve a leer igual.
    if vdf.dumps(leer_cuenta(tmp), pretty=True) != texto:
        os.unlink(tmp)
        print(f"La validación de {lc} falló: no se modificó.", file=sys.stderr)
        return None
    copia = lc + ".ribbit-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    shutil.copy2(lc, copia)
    os.replace(tmp, lc)
    return copia


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    check = "--check" in sys.argv
    quiet = "--quiet" in sys.argv
    if len(args) != 1:
        print(__doc__, file=sys.stderr)
        return 2
    steam = args[0]
    ids = juegos_instalados(steam)
    faltan = 0
    for lc, datos, apps in leer_cuentas(steam):
        cambios = 0
        for appid in sorted(ids):
            viejo = opciones(apps, appid)
            nuevo = nuevo_lanzamiento(viejo)
            if nuevo != viejo:
                cambios += 1
                poner(apps, appid, nuevo)
        if check:
            faltan += cambios
            continue
        if not cambios:
            continue
        copia = guardar(lc, datos)
        if not copia:
            return 1
        if not quiet:
            print(f"{cambios} juego(s) ahora usan la NVIDIA. Copia de seguridad: {copia}")
    if check:
        print(faltan)
    return 0


if __name__ == "__main__":
    sys.exit(main())
