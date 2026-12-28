#!/usr/bin/env python3
# Apps instaladas que se abren con una ventana, para «Instaladas» de la Tienda. Solo lee.
# Salida: JSON [{ n, d, src, id, icon, c }]. Del repositorio, solo las que pidió alguien (no las dependencias).
import glob, json, os, re, subprocess

IDIOMA = ("es_ES", "es_419", "es_MX", "es", "")
# el propio sistema no se ofrece para quitar (scripts/ribbit/lib/tienda.sh también lo rechaza)
SISTEMA = re.compile(r"^(cups|vulkan-tools|nm-connection-editor|anura-.*|ribbit|hyprland|quickshell|calamares|sddm|kitty|thunar.*|xdg-.*|polkit.*|flatpak|avahi|qt[56]-.*|fcitx5.*|jdk.*|jre.*)$")


def orden(*a):
    try:
        return subprocess.run(a, capture_output=True, text=True, timeout=30, env={**os.environ, "LC_ALL": "C.UTF-8"}).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def lanzador(ruta):
    """Los campos de [Desktop Entry]; None si no se muestra en el menú."""
    d, dentro = {}, False
    try:
        with open(ruta, encoding="utf-8", errors="replace") as f:
            for l in f:
                l = l.strip()
                if l.startswith("["):
                    dentro = l == "[Desktop Entry]"
                elif dentro and "=" in l:
                    k, v = l.split("=", 1)
                    d.setdefault(k.strip(), v.strip())
    except OSError:
        return None
    if d.get("Type") != "Application" or "true" in (d.get("NoDisplay", "").lower(), d.get("Hidden", "").lower(), d.get("Terminal", "").lower()):
        return None
    return d


def campo(d, k):
    return next((d[c] for c in (f"{k}[{i}]" if i else k for i in IDIOMA) if d.get(c)), "")


def main():
    out, vistos = [], set()
    for l in orden("flatpak", "list", "--app", "--columns=application,name,description").splitlines():
        p = l.split("\t")
        if p[0] and p[0] not in vistos and "." in p[0]:
            vistos.add(p[0])
            out.append({"n": p[1] if len(p) > 1 and p[1] else p[0], "d": p[2] if len(p) > 2 else "", "src": "flatpak", "id": p[0], "icon": p[0], "c": ""})
    pedidos = set(orden("pacman", "-Qqe").split())
    rutas = sorted(glob.glob("/usr/share/applications/*.desktop"))
    for l in orden("pacman", "-Qo", *rutas).splitlines() if rutas else []:
        m = re.match(r"(/.+\.desktop) is owned by (\S+) ", l)
        if not m or m[2] in vistos or m[2] not in pedidos or SISTEMA.match(m[2]):
            continue
        d = lanzador(m[1])
        if d and campo(d, "Name"):
            vistos.add(m[2])
            out.append({"n": campo(d, "Name"), "d": campo(d, "Comment"), "src": "repo", "id": m[2], "icon": d.get("Icon", m[2]), "c": ""})
    out.sort(key=lambda a: a["n"].casefold())
    json.dump(out, sys.stdout, ensure_ascii=False)


if __name__ == "__main__":
    import sys
    main()
