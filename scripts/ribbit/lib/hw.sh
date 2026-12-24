# shellcheck shell=bash
# ribbit gpu / fan / battery

# Otra gráfica además de la NVIDIA: solo entonces hay algo que elegir.
_gpu_dual() {
    local d n=0
    ribbit_dgpu >/dev/null || return 1
    for d in "$RIBBIT_ROOT"/sys/bus/pci/devices/*; do
        [[ $(cat "$d/class" 2>/dev/null) == 0x03* ]] && n=$((n + 1))
    done
    ((n > 1))
}

# hybrid | integrated | none. El servicio supergfxd no viene encendido (solo hace falta para cambiar de modo): apagado,
# un equipo con dos gráficas está en híbrido. En integrado la NVIDIA ni aparece en el bus PCI: manda el servicio.
_gpu_modo() {
    local m=''
    systemctl is-active --quiet supergfxd.service && m=$(supergfxctl -g 2>/dev/null)
    case $m in
        Integrated) echo integrated ;;
        *) if _gpu_dual; then echo hybrid; else echo none; fi ;;
    esac
}

_gpu_poner() {
    if ! systemctl is-active --quiet supergfxd.service; then
        ribbit_need_root "$1"
        systemctl enable --now supergfxd.service >/dev/null 2>&1 ||
            ribbit_die "No arrancó el servicio que cambia la gráfica (supergfxd). Mira el motivo con: systemctl status supergfxd"
    fi
    supergfxctl -m "$2" >/dev/null 2>&1 || ribbit_die "No se pudo cambiar el modo de la gráfica. Reinicia e inténtalo de nuevo."
}

cmd_gpu() {
    if [[ ${1:-} == --tsv ]]; then      # para Personalizar: una palabra
        if ribbit_is_live || ! command -v supergfxctl >/dev/null; then echo none; else _gpu_modo; fi
        return
    fi
    case ${1:-} in '' | hybrid | integrated) ;; *) ribbit_say err "Modo desconocido: usa hybrid o integrated."; exit 2 ;; esac
    command -v supergfxctl >/dev/null || ribbit_die "supergfxctl no está instalado: este equipo no tiene gráfica dual."
    # En el USB en vivo supergfxctl no puede cambiar el modo (y responde «Graphics mode change error.» en inglés).
    if [[ -n ${1:-} ]] && ribbit_is_live; then
        ribbit_die "El cambio de gráfica no está disponible en la sesión en vivo. Instala AnuraOS para usarlo."
    fi
    local modo; modo=$(_gpu_modo)
    if [[ -z ${1:-} ]]; then
        case $modo in
            hybrid) ribbit_say info "Modo híbrido: el escritorio en la gráfica integrada y los juegos en la NVIDIA." ;;
            integrated) ribbit_say info "Modo integrado: la NVIDIA está apagada." ;;
            none) ribbit_say info "Este equipo no tiene una gráfica integrada y una NVIDIA entre las que elegir." ;;
        esac
        return
    fi
    [[ $modo == none ]] && ribbit_die "Este equipo no tiene una gráfica integrada y una NVIDIA entre las que elegir."
    if [[ $1 == hybrid ]]; then
        _gpu_poner hybrid Hybrid
        ribbit_say ok "Modo híbrido: el escritorio en la gráfica integrada y los juegos en la NVIDIA. Cierra sesión para aplicarlo."
    else
        ribbit_say warn "En modo integrado la NVIDIA queda apagada del todo y el puerto HDMI no dará imagen."
        _gpu_poner integrated Integrated
        ribbit_say ok "Modo integrado. Cierra sesión para aplicarlo. Para volver: ribbit gpu hybrid"
    fi
}

cmd_fan() {
    local perfil
    case ${1:-} in
        '') perfil='' ;;
        quiet) perfil=Quiet ;;
        balanced) perfil=Balanced ;;
        turbo) perfil=Performance ;;
        *) ribbit_say err "Perfil desconocido: usa quiet, balanced o turbo."; exit 2 ;;
    esac
    command -v asusctl >/dev/null || ribbit_die "asusctl no está instalado: los perfiles de ventilador solo funcionan en portátiles ASUS."
    if [[ -z $perfil ]]; then
        asusctl profile get
        return
    fi
    asusctl profile set "$perfil" || ribbit_die "asusctl no pudo cambiar el perfil."
    ribbit_say ok "Perfil de ventilador: $1."
}

cmd_battery() {
    local n=${1:-}
    if [[ ! $n =~ ^[0-9]+$ ]] || ((10#$n < 50 || 10#$n > 100)); then
        ribbit_say err "Uso: ribbit battery <50-100> (porcentaje máximo de carga)."
        exit 2
    fi
    n=$((10#$n))
    # Primero, que el equipo lo permita: sin el umbral del kernel no hay límite posible
    # (asusctl responde «ok» aunque el equipo no sea ASUS, y daba un falso «cargará hasta…»).
    local f archivos=()
    for f in "$RIBBIT_ROOT"/sys/class/power_supply/BAT*/charge_control_end_threshold; do
        [[ -e $f ]] && archivos+=("$f")
    done
    ((${#archivos[@]})) || ribbit_die "Este equipo no permite limitar la carga de la batería."
    if command -v asusctl >/dev/null && asusctl battery limit "$n" >/dev/null 2>&1; then
        ribbit_say ok "La batería cargará hasta el $n %."
        return
    fi
    # Respaldo: el umbral del kernel, que se vuelve a poner al arrancar (regla de udev).
    ribbit_need_root "$n"
    for f in "${archivos[@]}"; do
        echo "$n" > "$f" || ribbit_die "No se pudo escribir en $f."
    done
    # se guarda para volver a ponerlo al arrancar (regla de udev de anura-glass)
    install -d "$RIBBIT_ROOT/etc/anura" && echo "$n" > "$RIBBIT_ROOT/etc/anura/bateria"
    ribbit_say ok "La batería cargará hasta el $n %."
}
