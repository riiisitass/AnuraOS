# shellcheck shell=bash
# ribbit: funciones comunes.

RIBBIT_ROOT=${RIBBIT_ROOT:-/}
RIBBIT_ROOT=${RIBBIT_ROOT%/}
PACCONF=()      # opciones de pacman (ribbit update --from usa otra configuración)

# ribbit_say <ok|warn|err|info> <mensaje>: con colores de la paleta solo si la salida es una terminal.
ribbit_say() {
    local nivel=$1; shift
    local color=''
    case $nivel in
        ok) color='132;185;142' ;;    # #84b98e
        warn) color='224;175;104' ;;  # #e0af68
        err) color='247;118;142' ;;   # #f7768e
        *) color='122;162;247' ;;     # #7aa2f7
    esac
    local fd=1
    [[ $nivel == err || $nivel == warn ]] && fd=2
    if [[ -t $fd && -z ${NO_COLOR:-} ]]; then
        printf '\e[38;2;%sm› %s\e[0m\n' "$color" "$*" >&"$fd"
    else
        printf '› %s\n' "$*" >&"$fd"
    fi
}

# ribbit_marca <ok|warn|err>: «✓», «!» o «✗», con color solo en una terminal; sin salto de línea.
ribbit_marca() {
    local m c
    case $1 in
        ok) m='✓' c='132;185;142' ;;
        warn) m='!' c='224;175;104' ;;
        *) m='✗' c='247;118;142' ;;
    esac
    if [[ -t 1 && -z ${NO_COLOR:-} ]]; then printf '\e[1;38;2;%sm%s\e[0m' "$c" "$m"; else printf '%s' "$m"; fi
}

ribbit_die() { ribbit_say err "$1"; exit "${2:-1}"; }

# ribbit_need_root "$@": si no es root, se vuelve a ejecutar con sudo (conservando la sesión de Hyprland).
# RIBBIT_NO_ROOT=1 lo desactiva (tests).
ribbit_need_root() {
    [[ ${RIBBIT_NO_ROOT:-0} == 1 || $EUID -eq 0 ]] && return 0
    # Si ya se relanzó con sudo y sigue sin ser root, no insistir (evita un bucle).
    [[ ${RIBBIT_VIA_SUDO:-0} == 1 ]] && ribbit_die "sudo no dio permisos de administrador."
    exec sudo --preserve-env=HYPRLAND_INSTANCE_SIGNATURE,XDG_RUNTIME_DIR         env RIBBIT_VIA_SUDO=1 "$(readlink -f "$0")" "$RIBBIT_CMD" "$@"
}

# Modo --progreso (update, secureboot activar): stdout solo con líneas TSV para la interfaz
# (paso, log, aviso y «fin ok|err» al final).
RIBBIT_PROGRESO=0

ribbit_tsv() { local IFS=$'	'; printf '%s
' "$*"; }

ribbit_paso() {  # <clave> <texto>
    if ((RIBBIT_PROGRESO)); then ribbit_tsv paso "$1" "$2"; else ribbit_say info "$2"; fi
}

# Regenera el menú de arranque en el idioma del sistema. sudo y pkexec quitan LANG, y la barra de progreso pide los
# mensajes en inglés para leerlos: sin esto el menú quedaba con «Advanced options» en vez de «Opciones avanzadas».
ribbit_grub_mkconfig() {
    local idioma
    idioma=$(sed -n 's/^LANG=//p' "$RIBBIT_ROOT/etc/locale.conf" 2>/dev/null | tr -d '"' | tail -1)
    env -u LC_ALL -u LC_MESSAGES -u LANGUAGE LANG="${idioma:-C.UTF-8}" grub-mkconfig -o "$RIBBIT_ROOT/boot/grub/grub.cfg"
}

ribbit_aviso() {
    if ((RIBBIT_PROGRESO)); then ribbit_tsv aviso "$1"; else ribbit_say warn "$1"; fi
}

ribbit_paso_die() {
    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin err "$1"; exit 1; fi
    ribbit_die "$1"
}

# Ejecuta un comando; con --progreso cada línea de su salida sale como «log». Si la interfaz le puso una terminal
# propia (anura-progreso), va directo: así pacman y flatpak muestran su porcentaje.
ribbit_run() {
    if ((RIBBIT_PROGRESO)) && ! [[ -t 1 ]]; then
        "$@" 2>&1 | while IFS= read -r linea; do ribbit_tsv log "${linea//$'	'/ }"; done
        return "${PIPESTATUS[0]}"
    fi
    "$@"
}

# Ejecuta un comando como el usuario que llamó a sudo o pkexec (paru y hyprctl no deben correr como root).
ribbit_as_user() {
    local usuario=${SUDO_USER:-}
    [[ -z $usuario && -n ${PKEXEC_UID:-} ]] && usuario=$(id -nu "$PKEXEC_UID" 2>/dev/null)
    if [[ $EUID -eq 0 && -n $usuario ]]; then
        sudo -u "$usuario" env HYPRLAND_INSTANCE_SIGNATURE="${HYPRLAND_INSTANCE_SIGNATURE:-}" \
            XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u "$usuario")}" "$@"
    else
        "$@"
    fi
}

# Sesión en vivo de la ISO (archiso monta /run/archiso).
ribbit_is_live() { [[ -d $RIBBIT_ROOT/run/archiso ]]; }
# Instalado a mano en ext4 u otro formato: no hay subvolúmenes ni puntos de restauración
ribbit_sin_btrfs() { [[ ! -e $RIBBIT_ROOT/etc/snapper/configs/root && $(stat -f -c %T "$RIBBIT_ROOT/" 2>/dev/null) != btrfs ]]; }

# Listas de paquetes del sistema (faltan en el live y en un sistema recién instalado).
ribbit_hay_listas() { [[ -s $RIBBIT_ROOT/var/lib/pacman/sync/core.db && -s $RIBBIT_ROOT/var/lib/pacman/sync/extra.db ]]; }

# ribbit_soltar_pacman: si quedó el candado de pacman de un corte (luz, cuelgue) y ya nadie lo usa, lo quita: sin esto
# no se podía instalar ni actualizar nunca más. Sale 1 si de verdad hay otra instalación en curso.
ribbit_soltar_pacman() {
    local lck="$RIBBIT_ROOT/var/lib/pacman/db.lck"
    [[ -e $lck ]] || return 0
    pgrep -x 'pacman|paru|yay|pamac|pamac-daemon|packagekitd' >/dev/null && return 1
    # recién creado: puede ser un pacman que todavía no se ve
    (($(date +%s) - $(stat -c %Y "$lck") < 5)) && return 1
    ribbit_say info "Una instalación anterior quedó a medias: se quita su bloqueo."
    if [[ $EUID -eq 0 ]]; then rm -f "$lck"; else sudo rm -f "$lck"; fi
}

# ── Poner al día el sistema sin dejarlo a medias ──
# Con «pacman -Syu» las listas nuevas quedan puestas antes de bajar los programas: si se cancela o se corta la conexión,
# lo siguiente que se instale pide versiones que el sistema todavía no tiene. Aquí las listas y los paquetes se bajan
# aparte (como checkupdates) y las listas solo se ponen con todo ya descargado. Si pacman no llega a cambiar nada,
# vuelven las de antes.
RIBBIT_LISTAS=$RIBBIT_ROOT/var/lib/anura-actualizar
_ribbit_admin() { if ((EUID)) && [[ ${RIBBIT_NO_ROOT:-0} != 1 ]]; then sudo "$@"; else "$@"; fi; }

# ribbit_leer_listas: baja las listas nuevas a RIBBIT_LISTAS. Sale 124 o 137 si los servidores no responden.
ribbit_leer_listas() {
    local real=$RIBBIT_ROOT/var/lib/pacman lista
    _ribbit_admin rm -rf -- "$RIBBIT_LISTAS"
    _ribbit_admin install -d -m755 "$RIBBIT_LISTAS/sync" && _ribbit_admin ln -s "$real/local" "$RIBBIT_LISTAS/local" || return 1
    # las que ya hay se copian: pacman solo vuelve a bajar las que cambiaron. Las firmadas no: si el servidor tiene una
    # más vieja (tras actualizar desde un USB, o un espejo atrasado) baja solo su firma y la da por inválida
    for lista in "$real"/sync/*.db; do
        [[ ! -f $lista || -e $lista.sig ]] || _ribbit_admin cp -p "$lista" "$RIBBIT_LISTAS/sync/"
    done
    # --foreground: sin él, Ctrl+C no llegaba a pacman y cancelar esperaba a que terminara
    ribbit_run _ribbit_admin timeout --foreground -k 10 "${RIBBIT_SYNC_TIMEOUT:-120}" \
        pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -Sy
}

# ribbit_renovar_llaves: si hay versión nueva de las llaves que comprueban los paquetes, se instalan antes que lo demás:
# con las de una ISO de hace meses, pacman rechaza lo firmado con una llave más nueva. Usa las listas de RIBBIT_LISTAS,
# así que las del sistema no cambian y no queda una actualización a medias. Si falla se sigue: puede no hacer falta.
RIBBIT_LLAVES=(archlinux-keyring cachyos-keyring anura-keyring)
ribbit_renovar_llaves() {
    local p nuevas=()
    for p in "${RIBBIT_LLAVES[@]}"; do
        pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -Qu "$p" &>/dev/null && nuevas+=("$p")
    done
    ((${#nuevas[@]})) || return 0
    ribbit_paso llaves "Renovando las llaves de seguridad…"
    # sin instantánea propia (snap-pac): la de la actualización se crea después
    ribbit_run _ribbit_admin env SNAP_PAC_SKIP=y pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -S --noconfirm "${nuevas[@]}" && return 0
    # el propio paquete de llaves puede venir firmado con una que aquí no está: Arch las publica también en su web
    if command -v archlinux-keyring-wkd-sync >/dev/null; then
        ribbit_run _ribbit_admin timeout --foreground -k 5 90 archlinux-keyring-wkd-sync
        ribbit_run _ribbit_admin env SNAP_PAC_SKIP=y pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -S --noconfirm "${nuevas[@]}" && return 0
    fi
    ribbit_aviso "No se pudieron renovar las llaves de seguridad. Se continúa con las actuales."
}

# ribbit_bajar_todo [paquete…]: deja en la caché todo lo que se va a instalar.
ribbit_bajar_todo() { ribbit_run _ribbit_admin pacman "${PACCONF[@]}" --dbpath "$RIBBIT_LISTAS" -Suw --noconfirm "$@"; }

# ribbit_poner_todo [paquete…]: pone las listas nuevas y actualiza con lo descargado.
ribbit_poner_todo() (
    real=$RIBBIT_ROOT/var/lib/pacman
    antes=$(pacman -Q | sha256sum)
    _ribbit_admin install -d "$RIBBIT_LISTAS/antes" || exit 1
    _ribbit_admin cp -p "$real"/sync/*.db* "$RIBBIT_LISTAS/antes/" 2>/dev/null
    terminar() {
        local rc=$?
        trap '' INT TERM
        if ((rc)) && [[ $(pacman -Q | sha256sum) == "$antes" ]]; then
            _ribbit_admin rm -f "$real"/sync/*.db*
            _ribbit_admin cp -p "$RIBBIT_LISTAS"/antes/*.db* "$real/sync/" 2>/dev/null
        fi
        _ribbit_admin rm -rf -- "$RIBBIT_LISTAS"
    }
    trap terminar EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    _ribbit_admin install -d -m755 "$real/sync" && _ribbit_admin cp -p "$RIBBIT_LISTAS"/sync/*.db* "$real/sync/" || exit 1
    ribbit_run _ribbit_admin pacman "${PACCONF[@]}" -Su --noconfirm "$@"
)

# ribbit_al_dia <paquete…>: actualiza todo e instala esos paquetes en la misma operación.
ribbit_al_dia() { ribbit_leer_listas && ribbit_renovar_llaves && ribbit_bajar_todo --needed "$@" && ribbit_poner_todo --needed "$@"; }

# ribbit_instalar <paquete…>: con listas viejas o sin ellas se pone al día todo junto, nunca solo la lista
# (actualización parcial). En el live solo se leen las listas: lo demás iría a la memoria.
ribbit_instalar() {
    ribbit_soltar_pacman || { ribbit_say err "Hay otra instalación en curso: espera a que termine."; return 1; }
    if ribbit_is_live; then
        ribbit_hay_listas || sudo pacman -Sy || return
        sudo pacman -S --needed --noconfirm "$@"
        return
    fi
    ribbit_hay_listas && sudo pacman -S --needed --noconfirm "$@" && return 0
    ribbit_say info "Poniendo al día el sistema para instalar sin dejarlo a medias…"
    ribbit_al_dia "$@"
}

ribbit_has_network() {
    curl -fsSI --max-time 5 -o /dev/null https://geo.mirror.pkgbuild.com
}

# Carpeta PCI de la gráfica NVIDIA (vendor 0x10de, clase de pantalla 0x03xxxx); nunca una dirección fija.
ribbit_dgpu() {
    local d
    for d in "$RIBBIT_ROOT"/sys/bus/pci/devices/*; do
        [[ -r $d/vendor && -r $d/class ]] || continue
        if [[ $(<"$d/vendor") == 0x10de && $(<"$d/class") == 0x03* ]]; then
            echo "$d"
            return 0
        fi
    done
    return 1
}

# Ubicación de ribbit-steam-dgpu.py: en el repo vive en scripts/gpu/ (junto a
# anura-dgpu-run); instalado, junto al resto en $RIBBIT_LIB o /usr/lib/ribbit.
ribbit_dgpu_py() {
    local c
    for c in "$RIBBIT_LIB/ribbit-steam-dgpu.py" "$RIBBIT_LIB/../../gpu/ribbit-steam-dgpu.py" /usr/lib/ribbit/ribbit-steam-dgpu.py; do
        [[ -f $c ]] && { printf '%s\n' "$c"; return 0; }
    done
    return 1
}
