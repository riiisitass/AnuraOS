# shellcheck shell=bash
# ribbit theme reset: vuelve a la configuración de fábrica del escritorio (/etc/skel), con copia de la anterior.
# Los ajustes de Personalizar, los atajos propios (atajos.lua), user.lua y los monitores se conservan.

cmd_theme() {
    if [[ ${1:-} != reset || $# -ne 1 ]]; then
        ribbit_say err "Uso: ribbit theme reset"
        exit 2
    fi
    local skel="$RIBBIT_ROOT/etc/skel/.config"
    [[ -d $skel ]] || ribbit_die "No existe $skel: ¿está instalado anura-glass?"
    local conf=${XDG_CONFIG_HOME:-$HOME/.config}
    local copia f n=0
    copia="$conf.ribbit-backup-$(date +%Y%m%d-%H%M%S)"

    while IFS= read -r -d '' f; do
        # los escribe Personalizar (tiempos de suspensión y reloj del bloqueo): de fábrica no coincidían con lo elegido
        case $f in hypr/hypridle.conf | hypr/hyprlock-reloj.conf) [[ -e $conf/$f ]] && continue ;; esac
        cmp -s "$skel/$f" "$conf/$f" && continue
        # primero la copia: si no se puede guardar, ese archivo no se cambia
        if [[ -e $conf/$f ]]; then
            mkdir -p "$copia/$(dirname "$f")"
            cp -a "$conf/$f" "$copia/$f" || ribbit_die "No se pudo copiar $conf/$f a $copia. Ese archivo no se cambió."
        fi
        mkdir -p "$conf/$(dirname "$f")"
        cp --remove-destination "$skel/$f" "$conf/$f" || ribbit_die "No se pudo escribir $conf/$f. Lo anterior está en $copia"
        n=$((n + 1))
    done < <(cd "$skel" && find . -type f -printf '%P\0')

    if ((n == 0)); then
        ribbit_say ok "Ya tienes la configuración de fábrica."
        return 0
    fi
    if [[ -d $copia ]]; then
        ribbit_say ok "Configuración de fábrica restaurada ($n archivos). La anterior está en $copia"
    else
        ribbit_say ok "Configuración de fábrica restaurada ($n archivos)."
    fi
    ribbit_say info "Cierra sesión y vuelve a entrar para verla completa."
    return 0
}
