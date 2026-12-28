#!/usr/bin/env bash
# AnuraOS: todas las comprobaciones rápidas del repositorio, sin compilar ni publicar nada (menos de un minuto).
# Uso (dentro de Arch o WSL, como builder):  bash scripts/check-all.sh
# Cada una sale como «bien», «FALLA» o «omitida» (falta la herramienta). Sale 1 si alguna falla.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fallas=0

prueba() {  # <nombre> <programa que necesita> <orden…>
    local nombre=$1 necesita=$2 r
    shift 2
    if ! command -v "$necesita" >/dev/null; then echo "omitida  $nombre (falta $necesita)"; return; fi
    "$@" >"$tmp/salida" 2>&1
    r=$?
    if ((r == 0)); then echo "bien     $nombre"
    else echo "FALLA    $nombre"; tail -n 40 "$tmp/salida" | sed 's/^/           /'; fallas=1; fi
}

# los programas no llevan extensión: se reconocen por la primera línea
con_interprete() {  # <expresión>
    git ls-files -z | while IFS= read -r -d '' f; do
        [[ -f $f ]] && IFS= read -r l 2>/dev/null <"$f" && [[ $l =~ $1 ]] && printf '%s\n' "$f"
    done
}
{ con_interprete '^#!.*[/ ](ba)?sh( |$)'; git ls-files 'scripts/*.sh' 'scripts/ribbit/lib/*.sh'; } 2>/dev/null | sort -u >"$tmp/sh"
{ con_interprete '^#!.*python3'; git ls-files '*.py'; } 2>/dev/null | sort -u >"$tmp/py"

de_shell() { xargs -d '\n' -P 8 -n 12 shellcheck -S warning -x -f gcc <"$tmp/sh"; }
de_python() {
    python3 - "$tmp/py" <<'P'
import ast, sys
mal = 0
for f in open(sys.argv[1], encoding="utf-8").read().split("\n"):
    if f:
        try:
            ast.parse(open(f, encoding="utf-8").read(), f)
        except (SyntaxError, UnicodeDecodeError) as e:
            mal = 1
            print(f"{f}: {e}")
sys.exit(mal)
P
}
de_json() {
    python3 - <<'P'
import json, subprocess, sys
mal = 0
for f in subprocess.run(["git", "ls-files", "*.json"], capture_output=True, text=True).stdout.split():
    if f.startswith("web/"):
        continue
    try:
        json.load(open(f, encoding="utf-8"))
    except (ValueError, OSError) as e:
        mal = 1
        print(f"{f}: {e}")
sys.exit(mal)
P
}
# en una carpeta propia: Hyprland lee sus archivos de al lado y no debe tocar los del usuario
de_hyprland() {
    local h=$tmp/casa
    mkdir -p "$h/.config/hypr" "$h/run" && chmod 700 "$h/run" && cp hypr/* "$h/.config/hypr/" || return 1
    HOME=$h XDG_CONFIG_HOME=$h/.config XDG_RUNTIME_DIR=$h/run timeout 30 \
        Hyprland --verify-config -c "$h/.config/hypr/hyprland.lua" 2>&1 | sed -n '/Config parsing result/,$p' | tee "$tmp/hypr"
    grep -qx 'config ok' "$tmp/hypr"
}
de_hyprbars() {
    [[ $(id -un) == builder ]] || { echo "se ejecuta como builder"; return 2; }
    bash scripts/check-hyprbars.sh
}

prueba "shellcheck ($(wc -l <"$tmp/sh") guiones)" shellcheck de_shell
prueba "Lua de Hyprland" luac luac -p hypr/*.lua
prueba "sintaxis de Python ($(wc -l <"$tmp/py") archivos)" python3 de_python
prueba "archivos JSON" python3 de_json
prueba "QML (qmllint)" /usr/lib/qt6/bin/qmllint python3 scripts/qml-lint.py
prueba "órdenes de Ribbit" node node tests/ribbit/frases.js
prueba "configuración de Hyprland" Hyprland de_hyprland
if [[ -d /srv/anura-repo && $(id -un) == builder ]]; then prueba "hyprbars contra el Hyprland de Arch" bsdtar de_hyprbars
else echo "omitida  hyprbars (se ejecuta como builder, con /srv/anura-repo)"; fi

((fallas)) && echo "Hay comprobaciones que fallan." || echo "Todo en orden."
exit "$fallas"
