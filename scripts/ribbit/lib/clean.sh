# shellcheck shell=bash
# ribbit clean

cmd_clean() {
    (($#)) && { ribbit_say err "ribbit clean no lleva argumentos."; exit 2; }
    ribbit_need_root

    ribbit_soltar_pacman || ribbit_die "Hay una instalación o actualización en curso. Espera a que termine."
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

    # Flatpak: runtimes que ya ninguna app usa (GNOME y KDE viejos pesan cientos de MB cada uno)
    if command -v flatpak >/dev/null; then
        ribbit_say info "Quitando runtimes de Flatpak que ya no se usan…"
        flatpak uninstall --system --unused -y --noninteractive >/dev/null 2>&1 || ribbit_say warn "Flatpak no pudo limpiar sus runtimes."
        ribbit_as_user flatpak uninstall --user --unused -y --noninteractive >/dev/null 2>&1 || true
    fi

    ribbit_say info "Borrando instantáneas antiguas (se guardan las últimas 10)…"
    # sin configuración «root» (sesión en vivo, o instalado sin btrfs) no hay instantáneas que borrar
    if [[ -e /etc/snapper/configs/root ]]; then
        snapper -c root cleanup number || ribbit_say warn "snapper cleanup falló."
    else
        ribbit_say info "No hay instantáneas configuradas: nada que borrar."
    fi

    # cachés de shaders de Steam de juegos que ya no están instalados
    local home steam lib id d libs=() quedan=() libre=0 kb
    home=$(getent passwd "${SUDO_USER:-$(id -un)}" | cut -d: -f6)
    steam=$home/.local/share/Steam/steamapps
    if [[ -d $steam/shadercache ]]; then
        libs=("$steam")
        [[ -f $steam/libraryfolders.vdf ]] && while read -r lib; do libs+=("$lib/steamapps"); done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"/\1/p' "$steam/libraryfolders.vdf")
        for lib in "${libs[@]}"; do for f in "$lib"/appmanifest_*.acf; do [[ -e $f ]] && quedan+=("$(basename "$f" .acf | cut -d_ -f2)"); done; done
        for d in "$steam"/shadercache/*/; do
            id=$(basename "$d")
            [[ $id =~ ^[0-9]+$ ]] || continue
            printf '%s\n' "${quedan[@]}" | grep -qx "$id" && continue
            kb=$(du -sk "$d" | cut -f1); libre=$((libre + kb))
            rm -rf "$d"
        done
        if ((libre > 0)); then ribbit_say info "Cachés de shaders de juegos desinstalados: $((libre / 1024)) MB liberados."
        else ribbit_say info "No hay cachés de shaders de juegos desinstalados."; fi
    fi

    ribbit_say ok "Limpieza terminada."
}
