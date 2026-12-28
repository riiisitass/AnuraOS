# shellcheck shell=bash
# ribbit tienda: datos y acciones de Anura Store (TSV para la interfaz).
#   catalogo --tsv                              «app<TAB>origen<TAB>id<TAB>nombre<TAB>resumen<TAB>categoria<TAB>instalada<TAB>destacada<TAB>icono»
#   colecciones --tsv                           «coleccion<TAB>clave<TAB>título<TAB>id,id,…» (portada: destacados + colecciones curadas)
#   detalle <origen> <id> --tsv                 «campo<TAB>clave<TAB>valor»
#   instalar|desinstalar <origen> <id> [--progreso]
#   instalar-varias <id,id,…> [--progreso]       varios paquetes del repositorio de una vez
#   actualizar                                  Refresca el AppStream de Flathub y rehace la caché.
# Flatpak va como usuario (Flathub es --system; polkit autoriza a wheel). El repo necesita root (pkexec).

_TIENDA_APPSTREAM=var/lib/flatpak/appstream/flathub/x86_64/active/appstream.xml
# Paquetes que la tienda nunca desinstala.
_TIENDA_PROTEGIDOS='^(base|base-devel|linux-firmware|linux-cachyos.*|ribbit|anura-.*|pacman|systemd|grub|sbctl|hyprland|quickshell|calamares|sddm|networkmanager|pipewire.*|wireplumber|mkinitcpio|plymouth|hypridle|xdg-desktop-portal.*|polkit|ufw|snapper|snap-pac|btrfs-progs|nvidia-utils|mesa|kitty|thunar|sudo|flatpak|paru)$'

_tienda_uso() { ribbit_say err "Uso: ribbit tienda catalogo --tsv | colecciones --tsv | detalle <origen> <id> --tsv | instalar|desinstalar <origen> <id> [--progreso] | actualizar"; exit 2; }

_tienda_cache() { echo "${XDG_CACHE_HOME:-$HOME/.cache}/anura/tienda.tsv"; }

_tienda_appstream() {
    local a=$RIBBIT_ROOT/$_TIENDA_APPSTREAM
    if [[ -f $a ]]; then echo "$a"
    elif [[ -f $a.gz ]]; then echo "$a.gz"
    fi
}

_tienda_py() { python3 "$RIBBIT_LIB/ribbit-tienda.py" "$@"; }

# <origen> <id>: sale 2 si no son válidos (nunca opciones ni rutas).
_tienda_validar() {
    [[ $1 == flatpak || $1 == repo ]] || { ribbit_say err "Origen desconocido: «$1» (flatpak o repo)."; exit 2; }
    [[ $2 =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]] || { ribbit_say err "Identificador no válido: «$2»."; exit 2; }
}

_tienda_catalogo() {
    [[ ${1:-} == --tsv && $# -eq 1 ]] || _tienda_uso
    local tmp
    tmp=$(mktemp -d) || ribbit_die "No se pudo crear una carpeta temporal."
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp'" EXIT
    if command -v flatpak >/dev/null; then
        flatpak list --app --columns=application 2>/dev/null > "$tmp/flatpaks"
    fi
    pacman -Qq 2>/dev/null > "$tmp/paquetes"
    local desktops=("$RIBBIT_ROOT"/usr/share/applications/*.desktop)
    if [[ -e ${desktops[0]} ]]; then
        LC_ALL=C pacman -Qo "${desktops[@]#"$RIBBIT_ROOT"}" 2>/dev/null > "$tmp/propietarios"
    fi
    _tienda_py catalogo --root "$RIBBIT_ROOT" --curada "$RIBBIT_LIB/tienda-curada.tsv" --cache "$(_tienda_cache)" \
        --appstream "$(_tienda_appstream)" --flatpaks "$tmp/flatpaks" --paquetes "$tmp/paquetes" \
        --propietarios "$tmp/propietarios"
}

# Colecciones curadas de la portada: «coleccion<TAB>clave<TAB>título<TAB>id,id,…» (no necesita red ni caché).
_tienda_colecciones() {
    [[ ${1:-} == --tsv && $# -eq 1 ]] || _tienda_uso
    _tienda_py colecciones --curada "$RIBBIT_LIB/tienda-curada.tsv"
}

# Listas de paquetes propias del usuario (como checkupdates): en el live archiso borra las del sistema y, para ver
# el detalle, no hace falta ser root. Se guardan en la caché y se vuelven a leer si tienen más de una hora.
_tienda_listas_usuario() {
    command -v fakeroot >/dev/null || return 1
    local db=${XDG_CACHE_HOME:-$HOME/.cache}/anura/pacman-db
    mkdir -p "$db" || return 1
    ln -sfn "$RIBBIT_ROOT/var/lib/pacman/local" "$db/local"
    if [[ -z $(find "$db/sync" -maxdepth 1 -name '*.db' -mmin -60 2>/dev/null) ]]; then
        timeout -k 5 "${RIBBIT_SYNC_TIMEOUT:-60}" fakeroot -- pacman -Sy --dbpath "$db" --logfile /dev/null >/dev/null 2>&1 ||
            return 1
    fi
    echo "$db"
}

# Campo de «pacman -Si/-Qi» (en inglés con LC_ALL=C).
_tienda_campo_pacman() { awk -F' *: ' -v c="$1" '$1 == c {sub(/^[^:]*: */, ""); print; exit}'; }

_tienda_detalle() {
    (($# == 3)) && [[ $3 == --tsv ]] || _tienda_uso
    _tienda_validar "$1" "$2"
    if [[ $1 == flatpak ]]; then
        _tienda_py detalle --cache "$(_tienda_cache)" --appstream "$(_tienda_appstream)" --id "$2"
        return
    fi
    local info curada nombre resumen db
    info=$(LC_ALL=C pacman -Si "$2" 2>/dev/null) || info=$(LC_ALL=C pacman -Qi "$2" 2>/dev/null) || {
        ribbit_has_network || ribbit_die "$_TIENDA_SIN_RED"
        # sin listas (live) o viejas: se leen en la caché del usuario y se pregunta otra vez
        { db=$(_tienda_listas_usuario) && info=$(LC_ALL=C pacman -Si --dbpath "$db" "$2" 2>/dev/null); } ||
            ribbit_die "El paquete «$2» no está en los repositorios."
    }
    curada=$(awk -F'\t' -v id="$2" '$1 == "repo" && $2 == id' "$RIBBIT_LIB/tienda-curada.tsv")
    nombre=$(cut -f5 <<<"$curada")
    resumen=$(cut -f6 <<<"$curada")
    ribbit_tsv campo nombre "${nombre:-$2}"
    [[ -n $resumen ]] && ribbit_tsv campo resumen "$resumen"
    ribbit_tsv campo descripcion "$(_tienda_campo_pacman Description <<<"$info")"
    ribbit_tsv campo version "$(_tienda_campo_pacman Version <<<"$info")"
    ribbit_tsv campo licencia "$(_tienda_campo_pacman Licenses <<<"$info")"
    ribbit_tsv campo tamano "$(_tienda_campo_pacman 'Installed Size' <<<"$info")"
    ribbit_tsv campo web "$(_tienda_campo_pacman URL <<<"$info")"
}

# Sin internet no se puede buscar ni instalar: se dice eso (y no que la app «no está en los repositorios»).
_TIENDA_SIN_RED="Sin conexión a internet — Conéctate a una red para buscar o instalar aplicaciones."
_tienda_red_o_die() {
    if command -v nmcli >/dev/null; then
        case $(timeout 8 nmcli -t networking connectivity check 2>/dev/null) in
            none | limited | portal) ribbit_paso_die "$_TIENDA_SIN_RED" ;;
        esac
    fi
    ribbit_has_network || ribbit_paso_die "$_TIENDA_SIN_RED"
}

# Sober crea su ventana solo para Vulkan: si Vulkan falla (portátil con dos gráficas) ya no puede pasar a OpenGL y se
# cierra con «couldn't find a supported graphics device». Se deja en OpenGL; se cambia en los ajustes de Sober.
_tienda_sober_opengl() {
    local c=$HOME/.var/app/org.vinegarhq.Sober/config/sober/config.json
    if [[ ! -s $c ]]; then
        mkdir -p "${c%/*}" && printf '{\n    "use_opengl": true\n}\n' > "$c"
    else   # lleva comentarios, no es JSON puro
        sed -i -E 's/^([[:space:]]*"use_opengl"[[:space:]]*:[[:space:]]*)false/\1true/' "$c"
    fi || true
}

# Ajustes puntuales para Flatpaks sensibles a Wayland con gráfica híbrida/NVIDIA.
_tienda_post_install_flatpak() {
    local id=$1
    case $id in
        org.vinegarhq.Sober)
            if [[ -e /dev/dri/anura-dgpu || -d /proc/driver/nvidia ]]; then
                flatpak override --user --nosocket=wayland --socket=x11 org.vinegarhq.Sober 2>/dev/null || true
                _tienda_sober_opengl
            fi
            # dos gráficas con NVIDIA: que dibuje en la dedicada también si se abre desde un enlace de roblox.com
            if [[ -e /dev/dri/anura-dgpu ]]; then
                flatpak override --user --env=__NV_PRIME_RENDER_OFFLOAD=1 --env=__VK_LAYER_NV_optimus=NVIDIA_only --env=__GLX_VENDOR_LIBRARY_NAME=nvidia org.vinegarhq.Sober 2>/dev/null || true
            fi
            ;;
    esac
}

# Instalado con listas viejas o sin ellas (el paquete ya no está en los espejos o no aparece): se pone al día todo
# junto, nunca solo la lista (actualización parcial). En el live no se actualiza: se sale con <mensaje>.
_tienda_instalar_al_dia() {  # <id> <mensaje>
    ribbit_is_live && ribbit_paso_die "$2"
    ribbit_paso instalar "Poniendo al día el sistema e instalando $1"
    ribbit_al_dia "$1" || ribbit_paso_die "$2"
    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$1 instalado"
    else ribbit_say ok "$1 instalado."; fi
    exit 0
}

_tienda_accion() {  # instalar|desinstalar <origen> <id> [--progreso]
    local accion=$1; shift
    (($# == 2 || $# == 3)) || _tienda_uso
    if (($# == 3)); then [[ $3 == --progreso ]] || _tienda_uso; RIBBIT_PROGRESO=1; fi
    _tienda_validar "$1" "$2"
    local origen=$1 id=$2
    # cancelado desde la Tienda (Ctrl+C): se sale ahí mismo, sin intentar el camino de respaldo
    trap 'exit 130' INT
    # flatpak solo muestra el porcentaje en una terminal y sin este modo
    local callado=(--noninteractive); [[ -t 1 ]] && callado=()
    if [[ $origen == repo ]]; then
        local reexec=("$accion" "$origen" "$id")
        ((RIBBIT_PROGRESO)) && reexec+=(--progreso)
        ribbit_need_root "${reexec[@]}"
    fi

    if [[ $origen == repo ]]; then
        ribbit_soltar_pacman >&2 || ribbit_paso_die "Hay otra instalación en curso: espera a que termine."
    fi
    ribbit_paso preparar "Preparando $id"
    [[ $accion == instalar ]] && _tienda_red_o_die
    if [[ $origen == flatpak ]]; then
        command -v flatpak >/dev/null || ribbit_paso_die "Flatpak no está instalado."
        if [[ $accion == instalar ]]; then
            flatpak remotes --system --columns=name 2>/dev/null | grep -qx flathub ||
                flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >&2 ||
                ribbit_paso_die "No se pudo conectar con Flathub. Revisa tu conexión e inténtalo de nuevo."
            ribbit_paso descargar "Descargando $id"
            ribbit_run flatpak install --system -y "${callado[@]}" --no-deploy flathub "$id" ||
                ribbit_paso_die "No se pudo descargar $id de Flathub."
            ribbit_paso instalar "Instalando $id"
            ribbit_run flatpak install --system -y "${callado[@]}" flathub "$id" ||
                ribbit_paso_die "No se pudo instalar $id."
            _tienda_post_install_flatpak "$id"
        else
            ribbit_paso instalar "Desinstalando $id"
            # la instalación donde está (sistema o tu cuenta): con Flathub en las dos, sin elegir flatpak se niega
            local inst=--system
            flatpak info --user "$id" >/dev/null 2>&1 && ! flatpak info --system "$id" >/dev/null 2>&1 && inst=--user
            ribbit_run flatpak uninstall "$inst" -y "${callado[@]}" "$id" || ribbit_paso_die "No se pudo desinstalar $id."
        fi
    elif [[ $accion == instalar ]]; then
        # el live no trae listas de paquetes (archiso las borra al armar la ISO): se leen antes. No se actualiza
        # el resto porque en el live todo iría a la memoria.
        if ribbit_is_live; then
            ribbit_paso listas "Leyendo la lista de paquetes"
            ribbit_run timeout -k 10 "${RIBBIT_SYNC_TIMEOUT:-120}" pacman -Sy ||
                ribbit_paso_die "No se pudo leer la lista de paquetes: revisa la conexión e inténtalo de nuevo."
        fi
        if pacman -Si "$id" >/dev/null 2>&1; then
            ribbit_paso descargar "Descargando $id"
            ribbit_run pacman -Sw --noconfirm --needed "$id" || _tienda_instalar_al_dia "$id" "No se pudo descargar $id."
            ribbit_paso instalar "Instalando $id"
            ribbit_run pacman -S --noconfirm --needed "$id" || _tienda_instalar_al_dia "$id" "No se pudo instalar $id."
        else
            _tienda_instalar_al_dia "$id" "El paquete «$id» no está en los repositorios."
        fi
    else
        [[ $id =~ $_TIENDA_PROTEGIDOS ]] && ribbit_paso_die "$id es parte de AnuraOS: no se desinstala desde la tienda."
        pacman -Q "$id" >/dev/null 2>&1 || ribbit_paso_die "$id no está instalado."
        ribbit_paso instalar "Desinstalando $id"
        ribbit_run pacman -Rns --noconfirm "$id" ||
            ribbit_paso_die "pacman no pudo desinstalar $id (puede que otro paquete lo necesite)."
    fi

    local hecho=instalado
    [[ $accion == desinstalar ]] && hecho=desinstalado
    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$id $hecho"
    else ribbit_say ok "$id $hecho."; fi
}

# Un pack: varios paquetes del repositorio en una sola operación (una contraseña y una descarga).
_tienda_varias() {  # <id,id,…> [--progreso]
    (($# == 1 || $# == 2)) || _tienda_uso
    if (($# == 2)); then [[ $2 == --progreso ]] || _tienda_uso; RIBBIT_PROGRESO=1; fi
    local ids=() hay=() faltan=() id
    IFS=, read -ra ids <<<"$1"
    ((${#ids[@]} > 0 && ${#ids[@]} <= 40)) || _tienda_uso
    for id in "${ids[@]}"; do _tienda_validar repo "$id"; done
    trap 'exit 130' INT
    local reexec=(instalar-varias "$1")
    ((RIBBIT_PROGRESO)) && reexec+=(--progreso)
    ribbit_need_root "${reexec[@]}"
    ribbit_soltar_pacman >&2 || ribbit_paso_die "Hay otra instalación en curso: espera a que termine."
    ribbit_paso preparar "Preparando"
    _tienda_red_o_die
    if ribbit_is_live; then
        ribbit_paso listas "Leyendo la lista de paquetes"
        ribbit_run timeout -k 10 "${RIBBIT_SYNC_TIMEOUT:-120}" pacman -Sy ||
            ribbit_paso_die "No se pudo leer la lista de paquetes: revisa la conexión e inténtalo de nuevo."
    fi
    # una app que ya no esté en los repositorios no debe dejar sin instalar a las demás
    for id in "${ids[@]}"; do if pacman -Si "$id" >/dev/null 2>&1; then hay+=("$id"); else faltan+=("$id"); fi; done
    local listo=0
    if ((${#hay[@]})); then
        ribbit_paso descargar "Descargando"
        if ribbit_run pacman -Sw --noconfirm --needed "${hay[@]}"; then
            ribbit_paso instalar "Instalando"
            ribbit_run pacman -S --noconfirm --needed "${hay[@]}" && listo=1
        fi
    else hay=("${ids[@]}"); faltan=(); fi
    if ((!listo)); then
        ribbit_is_live && ribbit_paso_die "No se pudieron instalar las apps."
        ribbit_paso instalar "Poniendo al día el sistema e instalando"
        ribbit_al_dia "${hay[@]}" || ribbit_paso_die "No se pudieron instalar las apps."
    fi
    local fin="Instaladas: ${#hay[@]}"
    ((${#faltan[@]})) && fin+=". Ya no están en los repositorios: ${faltan[*]}"
    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$fin"; else ribbit_say ok "$fin."; fi
}

_tienda_actualizar() {
    (($# == 0)) || _tienda_uso
    command -v flatpak >/dev/null || ribbit_die "Flatpak no está instalado."
    ribbit_has_network || ribbit_die "$_TIENDA_SIN_RED"
    flatpak update --appstream --system flathub >/dev/null || ribbit_die "No se pudo descargar el catálogo de Flathub."
    rm -f "$(_tienda_cache)"
    _tienda_catalogo --tsv >/dev/null
    ribbit_say ok "Catálogo actualizado."
}

cmd_tienda() {
    local orden=${1:-}
    (($#)) && shift
    case $orden in
        catalogo) _tienda_catalogo "$@" ;;
        colecciones) _tienda_colecciones "$@" ;;
        detalle) _tienda_detalle "$@" ;;
        instalar-varias) _tienda_varias "$@" ;;
        instalar | desinstalar) _tienda_accion "$orden" "$@" ;;
        actualizar) _tienda_actualizar "$@" ;;
        *) _tienda_uso ;;
    esac
}
