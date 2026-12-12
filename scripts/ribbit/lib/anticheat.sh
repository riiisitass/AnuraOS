# shellcheck shell=bash
# ribbit anticheat <juego>: consulta la lista de AreWeAntiCheatYet.

RIBBIT_ANTICHEAT_URL=${RIBBIT_ANTICHEAT_URL:-https://raw.githubusercontent.com/AreWeAntiCheatYet/AreWeAntiCheatYet/HEAD/games.json}

cmd_anticheat() {
    (($#)) || { ribbit_say err "Uso: ribbit anticheat <juego>"; exit 2; }
    local tmp
    tmp=$(mktemp) || ribbit_die "No se pudo crear un archivo temporal."
    # EXIT (no RETURN): ribbit_die y «exit 1» salen del proceso sin «retornar», y con
    # RETURN el temporal se quedaba colgado en esas rutas de error. INT/TERM cubren Ctrl-C.
    # shellcheck disable=SC2064
    trap "rm -f '$tmp'" EXIT INT TERM
    curl -fsSL --max-time 20 -o "$tmp" "$RIBBIT_ANTICHEAT_URL" ||
        ribbit_die "No se pudo descargar la lista de anticheats (¿sin internet?)."
    python3 - "$tmp" "$*" <<'PY' || exit 1
import json, sys
ESTADO = {
    "Supported": ("🟢", "Funciona (soporte oficial)"),
    "Running": ("🟢", "Funciona (sin soporte oficial)"),
    "Planned": ("🟡", "Planeado"),
    "Broken": ("🔴", "Roto"),
    "Denied": ("🔴", "Bloqueado por el desarrollador"),
}
juegos = json.load(open(sys.argv[1], encoding="utf-8"))
q = sys.argv[2].lower()
hallados = [j for j in juegos if q in j.get("name", "").lower()]
if not hallados:
    print(f"No encontré «{sys.argv[2]}» en la lista de juegos con anticheat.", file=sys.stderr)
    sys.exit(1)
for j in sorted(hallados, key=lambda j: j["name"])[:10]:
    e, texto = ESTADO.get(j.get("status"), ("🟡", j.get("status", "desconocido")))
    ac = ", ".join(j.get("anticheats") or []) or "anticheat desconocido"
    print(f"{e} {j['name']}: {texto} ({ac})")
if len(hallados) > 10:
    print(f"… y {len(hallados) - 10} más: afina la búsqueda.")
PY
}
