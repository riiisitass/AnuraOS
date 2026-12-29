# shellcheck shell=bash
# ribbit update [--from <carpeta>] [--drivers] [--progreso]
# --progreso: stdout solo con líneas TSV para la interfaz (paso, log, aviso y fin al final).

# Comprueba que cada kernel CachyOS que sube tenga su módulo NVIDIA con la misma versión en los repos.
_update_check_nvidia() {
    local pkg _vieja flecha nueva modulo ver_mod
    while read -r pkg _vieja flecha nueva; do
        [[ $flecha == '->' ]] || continue
        case $pkg in linux-cachyos | linux-cachyos-lts) ;; *) continue ;; esac
        modulo="$pkg-nvidia-open"
        # Sin el módulo instalado no puede haber desajuste.
        pacman "${PACCONF[@]}" -Q "$modulo" &>/dev/null || continue
        ver_mod=$(LC_ALL=C pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -Si "$modulo" 2>/dev/null | awk -F' : ' '/^Version/{print $2; exit}')
        if [[ $ver_mod != "$nueva" ]]; then
            ribbit_paso_die "El módulo NVIDIA para el kernel $nueva aún no está publicado. Hoy no se actualiza nada; prueba mañana."
        fi
    done < <(pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -Qu 2>/dev/null)
}

# Paquetes de la gráfica de este equipo, para volver a instalarlos (--drivers). Los de NVIDIA salen de [cachyos], igual
# que sus módulos del kernel (iso/profile/packages.x86_64): mezclados con los de Arch, pacman no resuelve.
_update_drivers() {
    local d id k repo='' nuevas=0
    grep -q '^\[cachyos\]' "$RIBBIT_ROOT/etc/pacman.conf" && repo=cachyos/
    local -A p=([mesa]=1 [lib32-mesa]=1 [linux-firmware]=1)
    for d in "$RIBBIT_ROOT"/sys/bus/pci/devices/*; do
        [[ $(cat "$d/class" 2>/dev/null) == 0x03* ]] || continue
        case $(cat "$d/vendor" 2>/dev/null) in
            0x1002) p[vulkan-radeon]=1; p[lib32-vulkan-radeon]=1 ;;
            0x8086) p[vulkan-intel]=1; p[lib32-vulkan-intel]=1 ;;
            0x10de)     # nvidia-open solo sirve de Turing (0x1e00) en adelante; las anteriores usan nouveau
                id=$(cat "$d/device" 2>/dev/null)
                [[ $id =~ ^0x[0-9a-fA-F]+$ ]] && ((id >= 0x1e00)) && nuevas=1 ;;
        esac
    done
    if ((nuevas)); then
        p[${repo}nvidia-utils]=1; p[${repo}lib32-nvidia-utils]=1
        for k in linux-cachyos linux-cachyos-lts; do
            pacman -Q "$k" &>/dev/null && p[${repo}$k-nvidia-open]=1
        done
    fi
    printf '%s\n' "${!p[@]}" | sort
}

# pacman.conf temporal con solo [options] del sistema y [anura] apuntando a la carpeta del USB.
_update_from_conf() {
    local dir=$1 conf
    conf=$(mktemp --suffix=.conf /tmp/ribbit-pacman.XXXXXX) || return 1
    awk '/^\[options\]/{o=1} /^\[/ && !/^\[options\]/{o=0} o' "$RIBBIT_ROOT/etc/pacman.conf" > "$conf"
    printf '\n[anura]\nSigLevel = Required\nServer = file://%s\n' "$dir" >> "$conf"
    echo "$conf"
}

# Con --progreso la interfaz puede cancelar: lanza «pkexec ribbit» desde un sh propio y, para cancelar, mata ese sh
# (no puede matar a ribbit, que corre como root). Al morir ese padre, ribbit termina con todos sus hijos (pacman incluido:
# con SIGTERM pacman suelta su db.lck solo).
_update_matar_arbol() {     # <pid> <pid que se salta (el vigilante)>
    local hijo
    for hijo in $(ps -o pid= --ppid "$1" 2>/dev/null); do
        [[ $hijo == "$2" ]] || _update_matar_arbol "$hijo" "$2"
    done
    kill -TERM "$1" 2>/dev/null
}
_update_vigilar_padre() {
    local padre=$PPID yo=$BASHPID
    [[ $padre -gt 1 ]] || return 0
    (
        while kill -0 "$yo" 2>/dev/null; do
            if ! kill -0 "$padre" 2>/dev/null; then
                _update_matar_arbol "$yo" "$BASHPID"
                break
            fi
            sleep 1
        done
    ) </dev/null >/dev/null 2>&1 &
    disown 2>/dev/null || true
}

cmd_update() {
    local from='' drivers=()
    while (($#)); do
        case $1 in
            --from)
                [[ -n ${2:-} ]] || { ribbit_say err "Falta la carpeta: ribbit update --from <carpeta>"; exit 2; }
                from=$(readlink -f "$2"); shift 2 ;;
            --progreso) RIBBIT_PROGRESO=1; shift ;;
            --drivers) mapfile -t drivers < <(_update_drivers); shift ;;
            *) ribbit_say err "Opción desconocida: $1"; exit 2 ;;
        esac
    done
    if ((${#drivers[@]})); then
        [[ -z $from ]] || { ribbit_say err "--drivers y --from no van juntos."; exit 2; }
        ribbit_is_live && ribbit_paso_die "Los drivers se reparan en el sistema instalado, no en la sesión en vivo."
    fi
    local reexec=()
    ((${#drivers[@]})) && reexec+=(--drivers)
    [[ -n $from ]] && reexec+=(--from "$from")
    ((RIBBIT_PROGRESO)) && reexec+=(--progreso)
    ribbit_need_root "${reexec[@]}"

    PACCONF=()
    if [[ -n $from ]]; then
        [[ -f $from/anura.db ]] || ribbit_paso_die "En $from no hay un repositorio [anura] (falta anura.db)."
        [[ -f $from/anura.db.sig ]] || ribbit_paso_die "El repositorio de $from no está firmado: no se usa."
        # pacman.conf temporal que vive toda la actualización; se borra pase lo que pase
        # (éxito, error con ribbit_paso_die, o cancelación con SIGTERM). Global a propósito:
        # el trap EXIT corre fuera del ámbito de la función.
        _UPDATE_TMPCONF=$(_update_from_conf "$from") || ribbit_paso_die "No se pudo preparar la configuración temporal del repositorio."
        # INT y TERM tienen que salir: solo con borrar, Ctrl+C seguía con la actualización y sin su configuración
        trap 'rm -f "$_UPDATE_TMPCONF"' EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM
        PACCONF=(--config "$_UPDATE_TMPCONF")
    elif ! ribbit_has_network; then
        ribbit_paso_die "No hay internet. Conéctate a una red para buscar actualizaciones."
    fi
    ((RIBBIT_PROGRESO)) && { _update_vigilar_padre; trap 'rm -f "${_UPDATE_TMPCONF:-}"; exit 130' INT; }

    # (con --progreso su aviso iría a la salida de datos: se manda a stderr)
    ribbit_soltar_pacman >&2 || ribbit_paso_die "Hay otra instalación o actualización en curso. Espera a que termine e inténtalo de nuevo."

    # en vivo, [anura] es la copia que trae el USB: «Sistema actualizado» hacía creer que AnuraOS ya era el último
    local vivo=0; ribbit_is_live && grep -A3 '^\[anura\]' "$RIBBIT_ROOT/etc/pacman.conf" | grep -q 'file://' && vivo=1
    local antes; antes=$(pacman -Q anura-glass 2>/dev/null)
    ribbit_paso buscar "Buscando actualizaciones…"
    local rc=0
    ribbit_leer_listas || rc=$?
    if ((rc == 124 || rc == 137)); then
        ribbit_paso_die "Los servidores no respondieron a tiempo. Revisa tu conexión a internet e inténtalo de nuevo."
    elif ((rc != 0)); then
        ribbit_paso_die "No se pudo leer la lista de paquetes."
    fi
    _update_check_nvidia

    ribbit_is_live || ribbit_renovar_llaves

    # con --drivers, además vuelve a instalar los de la gráfica. Va junto a la actualización: solos quedarían de otra
    # versión que el kernel, que es justo lo que los rompe
    ribbit_paso paquetes "Descargando actualizaciones…"
    ribbit_bajar_todo "${drivers[@]}" ||
        ribbit_paso_die "No se pudieron descargar las actualizaciones. Tu sistema quedó como estaba; inténtalo de nuevo."

    if ribbit_is_live; then
        # El live no tiene configuración de snapper: la crea el instalador en el sistema instalado.
        export SNAP_PAC_SKIP=y
        ribbit_aviso "Sesión en vivo: sin instantánea."
    elif ribbit_sin_btrfs; then
        ribbit_aviso "Este disco no usa Btrfs: se actualiza sin punto de restauración."
    else
        ribbit_paso instantanea "Creando una instantánea antes de actualizar…"
        snapper -c root create -d "ribbit update" >/dev/null 2>&1 ||
            ribbit_paso_die "No se pudo crear la instantánea. No se actualiza nada."
    fi

    ribbit_paso paquetes "Preparando la instalación…"
    ribbit_poner_todo "${drivers[@]}" || ribbit_paso_die "pacman falló. Puedes volver atrás con: ribbit rollback"
    if ((${#drivers[@]})); then
        ribbit_paso arranque "Preparando el arranque…"
        ribbit_run mkinitcpio -P || ribbit_aviso "mkinitcpio terminó con avisos."
        if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "Reinicia el equipo para usarlos."
        else ribbit_say ok "Drivers reinstalados. Reinicia el equipo para usarlos."; fi
        return
    fi

    if [[ -z $from ]]; then
        if command -v paru >/dev/null; then
            if ((RIBBIT_PROGRESO)); then
                ribbit_aviso "Los paquetes de AUR se actualizan desde la terminal con: ribbit update"
            else
                ribbit_as_user paru -Sua --noconfirm || ribbit_say warn "paru no pudo actualizar los paquetes de AUR."
            fi
        fi
        if command -v flatpak >/dev/null; then
            ribbit_paso flatpak "Actualizando Flatpak…"
            local callado=(--noninteractive); [[ -t 1 ]] && callado=()
            ribbit_run flatpak update --system -y "${callado[@]}" || ribbit_aviso "Flatpak no pudo actualizar."
            # las de tu cuenta (un .flatpakref, Ludusavi): como root no se veían y quedaban pendientes para siempre
            if [[ -n $(ribbit_as_user flatpak list --user --columns=application 2>/dev/null) ]]; then
                ribbit_run ribbit_as_user flatpak update --user -y "${callado[@]}" || ribbit_aviso "Flatpak no pudo actualizar las apps de tu cuenta."
            fi
        fi
        if command -v fwupdmgr >/dev/null; then
            ribbit_paso firmware "Consultando el firmware…"
            fwupdmgr refresh >/dev/null 2>&1
            ribbit_run fwupdmgr get-updates </dev/null
            case $? in 0 | 2) ;; *) ribbit_aviso "No se pudo consultar el firmware (fwupd)." ;; esac
            systemctl stop fwupd.service 2>/dev/null     # si no, quedaba 2 horas en memoria (~50 MB) sin hacer nada
        fi
    fi

    if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        local errores
        errores=$(ribbit_as_user hyprctl configerrors 2>&1)
        if [[ -n $errores && $errores != *"no errors"* ]]; then
            ribbit_aviso "La configuración de Hyprland tiene errores tras actualizar:"
            if ((RIBBIT_PROGRESO)); then
                while IFS= read -r linea; do ribbit_tsv log "$linea"; done <<<"$errores"
            else
                printf '%s\n' "$errores" >&2
            fi
        fi
    elif ! ((RIBBIT_PROGRESO)); then
        ribbit_say info "Sin sesión de Hyprland: no se revisa su configuración."
    fi
    # pacman quita los módulos del kernel en uso al poner otro: hasta reiniciar, lo que se conecte y no estuviera
    # cargado (memorias USB, mandos, VPN) puede no funcionar
    local final="Sistema actualizado."
    [[ -d $RIBBIT_ROOT/usr/lib/modules/$(uname -r) ]] || ribbit_is_live ||
        final="Reinicia el equipo: hasta entonces, algunos dispositivos que conectes pueden no funcionar."
    if ((vivo)); then final="AnuraOS se actualiza después de instalarlo: esta sesión de prueba usa la versión del USB."
    elif [[ $final == Sistema* && $(pacman -Q anura-glass 2>/dev/null) != "$antes" ]]; then
        final="Cierra sesión o reinicia para usar el escritorio nuevo."
    fi
    if ((RIBBIT_PROGRESO)); then
        ribbit_paso fin "Sistema actualizado."
        ribbit_tsv fin ok "$final"
    else
        ribbit_say ok "Sistema actualizado."
        [[ $final == Sistema* ]] || ribbit_say warn "$final"
    fi
}
