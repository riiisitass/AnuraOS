# shellcheck shell=bash
# ribbit theme reset: devuelve el tema de RanitaxOS a las carpetas que pone ranitax-desktop en /etc/skel.

RIBBIT_THEME_ITEMS=(hypr waybar rofi swaync kitty fastfetch gtk-3.0 gtk-4.0 qt6ct Kvantum MangoHud starship.toml)

cmd_theme() {
    if [[ ${1:-} != reset || $# -ne 1 ]]; then
        ribbit_say err "Uso: ribbit theme reset"
        exit 2
    fi
    local skel="$RIBBIT_ROOT/etc/skel/.config"
    [[ -d $skel ]] || ribbit_die "No existe $skel: ¿está instalado ranitax-desktop?"
    local conf=${XDG_CONFIG_HOME:-$HOME/.config}
    local copia
    copia="$conf.ribbit-backup-$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$conf"

    # 1) Copia de seguridad de todo lo que se va a reemplazar, antes de tocar nada.
    local i hay=()
    for i in "${RIBBIT_THEME_ITEMS[@]}"; do
        [[ -e $skel/$i ]] || continue
        hay+=("$i")
        if [[ -e $conf/$i ]]; then
            mkdir -p "$copia"
            cp -a "$conf/$i" "$copia/" || ribbit_die "No se pudo copiar $conf/$i a $copia. No se cambió nada."
        fi
    done
    ((${#hay[@]})) || ribbit_die "En $skel no hay nada del tema de RanitaxOS."

    # 2) Reemplazo por la versión de /etc/skel.
    for i in "${hay[@]}"; do
        rm -rf "${conf:?}/$i"
        cp -a "$skel/$i" "$conf/" || ribbit_die "No se pudo copiar $i. Tu configuración anterior está en $copia"
    done
    if [[ -d $copia ]]; then
        ribbit_say ok "Tema restaurado. Tu configuración anterior está en $copia"
    else
        ribbit_say ok "Tema restaurado."
    fi
    [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && ribbit_say info "Ejecuta hyprctl reload o cierra sesión para verlo."
    return 0
}
