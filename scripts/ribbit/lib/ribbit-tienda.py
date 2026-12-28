#!/usr/bin/env python3
"""Catálogo de Anura Store para ribbit tienda (sin red: AppStream local de Flathub y lista curada).

ribbit-tienda.py catalogo --root R --curada F --cache C --appstream A --flatpaks F --paquetes F --propietarios F
ribbit-tienda.py detalle  --cache C --appstream A --curada F --id ID
"""
import argparse
import configparser
import gzip
import os
import sys
import xml.etree.ElementTree as ET

LANG = "{http://www.w3.org/XML/1998/namespace}lang"
CATEGORIAS = (
    ("juegos", {"Game"}),
    ("internet", {"Network", "WebBrowser", "Email", "Chat", "InstantMessaging", "FileTransfer"}),
    ("multimedia", {"AudioVideo", "Audio", "Video", "Graphics", "Player", "Photography"}),
    ("trabajo", {"Office", "Development", "Education", "Science", "TextEditor", "IDE"}),
    ("sistema", {"System", "Settings", "Utility", "Monitor", "FileManager", "TerminalEmulator", "PackageManager"}),
)
CAMPOS_CACHE = ("id", "nombre", "resumen", "categoria", "icono", "version", "licencia", "web",
                "desarrollador", "descripcion")


def limpio(texto):
    return " ".join((texto or "").replace("\t", " ").split())


def categoria(cats):
    cats = set(cats)
    for clave, nombres in CATEGORIAS:
        if cats & nombres:
            return clave
    return "otros"


def localizado(elem, etiqueta):
    """Texto en español si existe; si no, el que no tiene idioma."""
    base = es = None
    for hijo in elem.findall(etiqueta):
        idioma = hijo.get(LANG)
        if idioma is None:
            base = hijo
        elif idioma.split("_")[0] == "es" and es is None:
            es = hijo
    return es if es is not None else base


def descripcion(elem):
    nodo = localizado(elem, "description")
    if nodo is None:
        return ""
    partes = []
    for hijo in nodo:
        if hijo.tag == "p":
            partes.append(limpio("".join(hijo.itertext())))
        elif hijo.tag in ("ul", "ol"):
            partes.extend("- " + limpio("".join(li.itertext())) for li in hijo if li.tag == "li")
    return "\\n".join(p for p in partes if p)


def abrir(ruta):
    return gzip.open(ruta, "rb") if ruta.endswith(".gz") else open(ruta, "rb")


def leer_appstream(ruta):
    iconos = os.path.join(os.path.dirname(ruta), "icons")
    for _, comp in ET.iterparse(abrir(ruta), events=("end",)):
        if comp.tag != "component":
            continue
        if comp.get("type") not in ("desktop-application", "desktop", "console-application"):
            comp.clear()
            continue
        bundle = comp.findtext("bundle") or ""
        partes = bundle.split("/")
        app_id = partes[1] if len(partes) > 1 and partes[0] == "app" else (comp.findtext("id") or "")
        if app_id.endswith(".desktop"):
            app_id = app_id[:-8]
        if not app_id:
            comp.clear()
            continue
        icono = ""
        for tam in ("128x128", "64x64"):
            for ic in comp.findall("icon"):
                if ic.get("type") == "cached" and f"{ic.get('width', '')}x{ic.get('height', '')}" == tam:
                    candidato = os.path.join(iconos, tam, ic.text or "")
                    if os.path.isfile(candidato):
                        icono = candidato
                        break
            if icono:
                break
        lic = comp.findtext("project_license") or ""
        web = ""
        for url in comp.findall("url"):
            if url.get("type") == "homepage":
                web = url.text or ""
        dev = localizado(comp, "developer_name")
        if dev is None:
            dev_nodo = comp.find("developer")
            dev = localizado(dev_nodo, "name") if dev_nodo is not None else None
        version = ""
        rel = comp.find("releases/release")
        if rel is not None:
            version = rel.get("version", "")
        nombre = localizado(comp, "name")
        resumen = localizado(comp, "summary")
        yield {
            "id": app_id,
            "nombre": limpio(nombre.text if nombre is not None else app_id),
            "resumen": limpio(resumen.text if resumen is not None else ""),
            "categoria": categoria(c.text for c in comp.findall("categories/category")),
            "icono": icono,
            "version": limpio(version),
            "licencia": limpio(lic),
            "web": limpio(web),
            "desarrollador": limpio(dev.text if dev is not None else ""),
            "descripcion": descripcion(comp),
        }
        comp.clear()


def cache_flathub(appstream, cache):
    """Filas de Flathub; se rehace la caché si cambió el AppStream."""
    if not appstream or not os.path.isfile(appstream):
        return []
    marca = f"#fuente\t{appstream}\t{int(os.stat(appstream).st_mtime)}"
    try:
        with open(cache, encoding="utf-8") as f:
            if f.readline().rstrip("\n") == marca:
                return [dict(zip(CAMPOS_CACHE, l.rstrip("\n").split("\t"))) for l in f if l.strip()]
    except OSError:
        pass
    try:
        filas = list(leer_appstream(appstream))
    except (ET.ParseError, OSError, EOFError):      # descarga a medias: sin esto la Tienda quedaba vacía, también lo del sistema
        return []
    try:
        os.makedirs(os.path.dirname(cache), exist_ok=True)
        tmp = cache + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(marca + "\n")
            for fila in filas:
                f.write("\t".join(fila[c] for c in CAMPOS_CACHE) + "\n")
        os.replace(tmp, cache)
    except OSError:      # disco lleno: el catálogo se muestra igual, solo que sin guardarlo
        pass
    return filas


def leer_curada(ruta):
    filas = []
    with open(ruta, encoding="utf-8") as f:
        for l in f:
            if not l.strip() or l.startswith("#"):
                continue
            c = (l.rstrip("\n").split("\t") + [""] * 7)[:7]
            filas.append(dict(zip(("origen", "id", "destacada", "categoria", "nombre", "resumen", "icono"), c)))
    return filas


def lineas(ruta):
    try:
        with open(ruta, encoding="utf-8") as f:
            return {l.strip() for l in f if l.strip()}
    except OSError:
        return set()


def desktop_instaladas(root, propietarios, ocultos):
    """Apps del repo instaladas con .desktop visible: {paquete: fila}. Por paquete, el .desktop que lleva su nombre."""
    dueno = {}
    try:
        with open(propietarios, encoding="utf-8") as f:
            for l in f:
                # «/usr/share/applications/x.desktop is owned by paquete 1.0-1»
                if " is owned by " in l:
                    ruta, resto = l.rstrip("\n").split(" is owned by ", 1)
                    dueno[ruta] = resto.split()[0]
    except OSError:
        pass
    def preferencia(ruta):
        base = os.path.basename(ruta)[:-8].lower()
        paquete = dueno[ruta].lower()
        return (base != paquete and not base.endswith("." + paquete), base)

    apps = {}
    for ruta in sorted(dueno, key=preferencia):
        paquete = dueno[ruta]
        if paquete in apps or paquete in ocultos or paquete.startswith(("anura-", "lib")):
            continue
        cp = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            cp.read(root + ruta, encoding="utf-8")
            d = cp["Desktop Entry"]
        except (configparser.Error, KeyError, UnicodeDecodeError):
            continue
        if d.get("Type") != "Application" or not d.get("Categories") or any(
                d.get(k, "").lower() == "true" for k in ("NoDisplay", "Hidden", "Terminal")):
            continue
        apps[paquete] = {
            "nombre": limpio(d.get("Name[es]") or d.get("Name") or paquete),
            "resumen": limpio(d.get("Comment[es]") or d.get("Comment") or ""),
            "categoria": categoria(d.get("Categories", "").split(";")),
            "icono": limpio(d.get("Icon", "")),
        }
    return apps


def cmd_catalogo(a):
    curada = leer_curada(a.curada)
    destacadas = {(c["origen"], c["id"]) for c in curada if c["destacada"] == "1"}
    flatpaks = lineas(a.flatpaks)
    paquetes = lineas(a.paquetes)
    salida = sys.stdout

    def emitir(origen, app_id, nombre, resumen, cat, instalada, icono):
        dest = "1" if (origen, app_id) in destacadas else "0"
        salida.write("\t".join(("app", origen, app_id, limpio(nombre), limpio(resumen), cat,
                                "1" if instalada else "0", dest, icono)) + "\n")

    flathub = cache_flathub(a.appstream, a.cache)
    if not flathub:
        salida.write("aviso\tFalta el catálogo local de Flathub: usa «Actualizar catálogo».\n")
    for f in flathub:
        emitir("flatpak", f["id"], f["nombre"], f["resumen"], f["categoria"], f["id"] in flatpaks, f["icono"])

    vistos = set()
    for c in curada:
        if c["origen"] != "repo":
            continue
        vistos.add(c["id"])
        emitir("repo", c["id"], c["nombre"], c["resumen"], c["categoria"] or "otros",
               c["id"] in paquetes, c["icono"])
    ocultos = {c["id"] for c in curada if c["origen"] == "ocultar"}
    for paquete, d in sorted(desktop_instaladas(a.root, a.propietarios, ocultos).items()):
        if paquete not in vistos and paquete in paquetes:
            emitir("repo", paquete, d["nombre"], d["resumen"], d["categoria"], True, d["icono"])


def cmd_detalle(a):
    for f in cache_flathub(a.appstream, a.cache):
        if f["id"] == a.id:
            for clave in ("nombre", "resumen", "descripcion", "version", "licencia", "web", "desarrollador"):
                if f[clave]:
                    print(f"campo\t{clave}\t{f[clave]}")
            return 0
    print(f"No hay datos de {a.id} en el catálogo local.", file=sys.stderr)
    return 1


def cmd_colecciones(a):
    """Colecciones curadas para la portada de la Store (líneas «coleccion<TAB>clave<TAB>título<TAB>id,id,…»).
    «destacados» se calcula de la columna destacada; el resto son filas «coleccion» de la lista curada."""
    curada = leer_curada(a.curada)
    destacados = [c["id"] for c in curada if c["destacada"] == "1" and c["origen"] in ("repo", "flatpak")]
    if destacados:
        print("coleccion\tdestacados\tDestacados\t" + ",".join(destacados))
    for c in curada:
        if c["origen"] != "coleccion":
            continue
        clave, titulo, ids = c["id"], c["destacada"], c["categoria"]
        if clave and titulo and ids:
            print(f"coleccion\t{clave}\t{limpio(titulo)}\t{ids}")
    return 0


def main():
    p = argparse.ArgumentParser()
    p.add_argument("orden", choices=("catalogo", "detalle", "colecciones"))
    for op in ("--root", "--curada", "--cache", "--appstream", "--flatpaks", "--paquetes", "--propietarios", "--id"):
        p.add_argument(op, default="")
    a = p.parse_args()
    if a.orden == "catalogo":
        return cmd_catalogo(a) or 0
    if a.orden == "colecciones":
        return cmd_colecciones(a)
    return cmd_detalle(a)


if __name__ == "__main__":
    sys.exit(main())
