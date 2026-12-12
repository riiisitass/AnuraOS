#!/usr/bin/env python3
"""ribbit steam dgpu: antepone ranitax-dgpu-run a las opciones de lanzamiento de los juegos de Steam instalados.

Uso: ribbit-steam-dgpu.py <carpeta de Steam> [--check] [--quiet]
  --check  solo cuenta los juegos instalados que aún no usan la NVIDIA (imprime el número).
"""
import datetime
import glob
import os
import shutil
import sys

import vdf

WRAP = "ranitax-dgpu-run"
# Herramientas de Steam con appmanifest que no son juegos (runtimes y Proton).
TOOL_APPIDS = {"228980", "1070560", "1391110", "1628350", "2180100"}
TOOL_PREFIXES = ("proton", "steamlinuxruntime", "steamworks")


def nuevo_lanzamiento(s):
    if "prime-run" in s or WRAP in s:
        return s
    if "%command%" in s:
        return s.replace("%command%", WRAP + " %command%", 1)
    s = s.strip()
    return WRAP + " %command%" + (" " + s if s else "")


def cargar(path, **kw):
    with open(path, encoding="utf-8") as f:
        return vdf.load(f, **kw)


def contar(nodo):
    """Número total de claves (con duplicados si el nodo es VDFDict)."""
    if not isinstance(nodo, dict):
        return 0
    return sum(1 + contar(v) for _, v in nodo.items())


def bajar(d, clave):
    """Hijo por nombre sin distinguir mayúsculas; lo crea si no existe."""
    for k in d:
        if k.lower() == clave.lower():
            return d[k]
    d[clave] = {}
    return d[clave]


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
    for lc in sorted(glob.glob(os.path.join(steam, "userdata", "*", "config", "localconfig.vdf"))):
        datos = cargar(lc)
        # Claves duplicadas: un dict normal las perdería al guardar. Si las hay, no se toca el archivo.
        if contar(cargar(lc, mapper=vdf.VDFDict)) != contar(datos):
            print(f"{lc} tiene claves repetidas: no se modifica.", file=sys.stderr)
            continue
        apps = datos.setdefault("UserLocalConfigStore", {})
        for clave in ("Software", "Valve", "Steam", "apps"):
            apps = bajar(apps, clave)
        cambios = 0
        for appid in sorted(ids):
            app = apps.setdefault(appid, {})
            viejo = app.get("LaunchOptions", "")
            nuevo = nuevo_lanzamiento(viejo)
            if nuevo != viejo:
                cambios += 1
                app["LaunchOptions"] = nuevo
        if check:
            faltan += cambios
            continue
        if not cambios:
            continue
        texto = vdf.dumps(datos, pretty=True)
        tmp = lc + ".ribbit-tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(texto)
        # Validación: el resultado se vuelve a leer igual.
        if vdf.dumps(cargar(tmp), pretty=True) != texto:
            os.unlink(tmp)
            print(f"La validación de {lc} falló: no se modificó.", file=sys.stderr)
            return 1
        copia = lc + ".ribbit-" + datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
        shutil.copy2(lc, copia)
        os.replace(tmp, lc)
        if not quiet:
            print(f"{cambios} juego(s) ahora usan la NVIDIA. Copia de seguridad: {copia}")
    if check:
        print(faltan)
    return 0


if __name__ == "__main__":
    sys.exit(main())
