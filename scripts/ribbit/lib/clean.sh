# shellcheck shell=bash
# ribbit clean [--progreso]

cmd_clean() {
    if [[ $# == 1 && $1 == --progreso ]]; then RIBBIT_PROGRESO=1
    elif (($#)); then ribbit_say err "Uso: ribbit clean [--progreso]"; exit 2; fi
    ribbit_need_root "$@"
    local antes despues
    antes=$(df --output=avail -k / | tail -1)

    ribbit_soltar_pacman || ribbit_paso_die "Hay una instalación o actualización en curso. Espera a que termine."
    ribbit_paso cache "Borrando versiones viejas de la caché de paquetes (se guardan 2)…"
    paccache -rk2 || ribbit_aviso "paccache falló."

    local orphans=()
    mapfile -t orphans < <(pacman -Qdtq 2>/dev/null)
    if ((${#orphans[@]})); then
        ribbit_paso huerfanos "Quitando paquetes huérfanos: ${orphans[*]}"
        pacman -Rns --noconfirm "${orphans[@]}" || ribbit_aviso "No se pudieron quitar los huérfanos."
    else
        ((RIBBIT_PROGRESO)) || ribbit_say info "No hay paquetes huérfanos."
    fi

    ribbit_paso registros "Recortando los registros del sistema a 2 semanas…"
    journalctl --vacuum-time=2weeks >/dev/null || ribbit_aviso "journalctl falló."

    # Flatpak: runtimes que ya ninguna app usa (GNOME y KDE viejos pesan cientos de MB cada uno)
    if command -v flatpak >/dev/null; then
        ribbit_paso sinuso "Quitando runtimes de Flatpak que ya no se usan…"
        flatpak uninstall --system --unused -y --noninteractive >/dev/null 2>&1 || ribbit_aviso "Flatpak no pudo limpiar sus runtimes."
        ribbit_as_user flatpak uninstall --user --unused -y --noninteractive >/dev/null 2>&1 || true
    fi

    ribbit_paso viejas "Borrando instantáneas antiguas (se guardan las últimas 10)…"
    # sin configuración «root» (sesión en vivo, o instalado sin btrfs) no hay instantáneas que borrar
    if [[ -e /etc/snapper/configs/root ]]; then
        snapper -c root cleanup number || ribbit_aviso "snapper cleanup falló."
        # shellcheck source=/dev/null
        . "$RIBBIT_LIB/rollback.sh"; ribbit_rollback_limpiar
    else
        ((RIBBIT_PROGRESO)) || ribbit_say info "No hay instantáneas configuradas: nada que borrar."
    fi

    # cachés de shaders de Steam de juegos que ya no están instalados
    local home steam lib id d libs=() quedan=() libre=0 kb ausente=0
    home=$(getent passwd "${SUDO_USER:-${PKEXEC_UID:-$(id -u)}}" | cut -d: -f6)
    steam=$home/.local/share/Steam/steamapps
    if [[ -d $steam/shadercache ]]; then
        libs=("$steam")
        [[ -f $steam/libraryfolders.vdf ]] && while read -r lib; do libs+=("$lib/steamapps"); [[ -d $lib/steamapps ]] || ausente=1; done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"/\1/p' "$steam/libraryfolders.vdf")
        for lib in "${libs[@]}"; do for f in "$lib"/appmanifest_*.acf; do [[ -e $f ]] && quedan+=("$(basename "$f" .acf | cut -d_ -f2)"); done; done
        # con una biblioteca en un disco sin conectar no se sabe qué juegos quedan: no se borra nada
        ((ausente)) || for d in "$steam"/shadercache/*/; do
            id=$(basename "$d")
            # los números enormes son juegos agregados a mano a Steam: no tienen ficha y no están desinstalados
            [[ $id =~ ^[0-9]+$ ]] && ((${#id} < 10)) || continue
            [[ " ${quedan[*]} " == *" $id "* ]] && continue
            kb=$(du -sk "$d" | cut -f1); libre=$((libre + kb))
            rm -rf "$d"
        done
        if ((libre > 0)); then ((RIBBIT_PROGRESO)) || ribbit_say info "Cachés de shaders de juegos desinstalados: $((libre / 1024)) MB liberados."
        else ((RIBBIT_PROGRESO)) || ribbit_say info "No hay cachés de shaders de juegos desinstalados."; fi
    fi

    despues=$(df --output=avail -k / | tail -1)
    local mb=$(((despues - antes) / 1024)) texto="No había nada que sobrara."
    ((mb > 0)) && texto="Se liberaron $mb MB."
    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$texto"; else ribbit_say ok "Limpieza terminada. $texto"; fi
}
