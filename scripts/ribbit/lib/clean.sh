# shellcheck shell=bash
# ribbit clean

cmd_clean() {
    (($#)) && { ribbit_say err "ribbit clean no lleva argumentos."; exit 2; }
    ribbit_need_root

    ribbit_say info "Borrando versiones viejas de la caché de paquetes (se guardan 2)…"
    paccache -rk2 || ribbit_say warn "paccache falló."

    local orphans=()
    mapfile -t orphans < <(pacman -Qdtq 2>/dev/null)
    if ((${#orphans[@]})); then
        ribbit_say info "Quitando paquetes huérfanos: ${orphans[*]}"
        pacman -Rns --noconfirm "${orphans[@]}" || ribbit_say warn "No se pudieron quitar los huérfanos."
    else
        ribbit_say info "No hay paquetes huérfanos."
    fi

    ribbit_say info "Recortando los registros del sistema a 2 semanas…"
    journalctl --vacuum-time=2weeks >/dev/null || ribbit_say warn "journalctl falló."

    ribbit_say info "Borrando instantáneas antiguas (se guardan las últimas 10)…"
    snapper -c root cleanup number || ribbit_say warn "snapper cleanup falló."

    ribbit_say ok "Limpieza terminada."
}
