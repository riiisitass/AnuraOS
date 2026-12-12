# shellcheck shell=bash
# ribbit steam dgpu [--quiet]

cmd_steam() {
    local sub=${1:-} quiet=0
    [[ $sub == dgpu ]] || { ribbit_say err "Uso: ribbit steam dgpu [--quiet]"; exit 2; }
    shift
    case ${1:-} in
        '') ;;
        --quiet) quiet=1 ;;
        *) ribbit_say err "Opción desconocida: $1"; exit 2 ;;
    esac
    _info() { ((quiet)) || ribbit_say info "$1"; }

    # Steam reescribe localconfig.vdf al cerrarse: con Steam abierto se perderían los cambios.
    if pgrep -x steam >/dev/null; then
        ribbit_die "Steam está abierto. Ciérralo (menú Steam → Salir) y vuelve a ejecutar: ribbit steam dgpu"
    fi
    if ! ribbit_dgpu >/dev/null; then
        _info "Este equipo no tiene NVIDIA: no hay nada que cambiar."
        return 0
    fi
    local steam=${RIBBIT_STEAM:-$HOME/.local/share/Steam}
    if [[ ! -d $steam/userdata ]]; then
        _info "Steam aún no se ha usado en esta cuenta: no hay nada que cambiar."
        return 0
    fi
    local args=("$steam")
    ((quiet)) && args+=(--quiet)
    python3 "$RIBBIT_LIB/ribbit-steam-dgpu.py" "${args[@]}" || ribbit_die "No se pudieron cambiar las opciones de lanzamiento de Steam."
}
