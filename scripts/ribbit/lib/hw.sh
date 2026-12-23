# shellcheck shell=bash
# ribbit gpu / fan / battery

cmd_gpu() {
    command -v supergfxctl >/dev/null || ribbit_die "supergfxctl no está instalado: este equipo no tiene gráfica dual."
    # En el USB en vivo supergfxctl no puede cambiar el modo (y responde «Graphics mode change error.» en inglés).
    if [[ -n ${1:-} ]] && ribbit_is_live; then
        ribbit_die "El cambio de gráfica no está disponible en la sesión en vivo. Instala AnuraOS para usarlo."
    fi
    case ${1:-} in
        '') ribbit_say info "Modo de la gráfica: $(supergfxctl -g)" ;;
        hybrid)
            supergfxctl -m Hybrid 2>/dev/null || ribbit_die "No se pudo cambiar el modo de la gráfica. Reinicia e inténtalo de nuevo."
            ribbit_say ok "Modo híbrido: el escritorio en la gráfica integrada y los juegos en la NVIDIA. Cierra sesión para aplicarlo." ;;
        integrated)
            ribbit_say warn "En modo integrado la NVIDIA queda apagada del todo y el puerto HDMI no dará imagen."
            supergfxctl -m Integrated 2>/dev/null || ribbit_die "No se pudo cambiar el modo de la gráfica. Reinicia e inténtalo de nuevo."
            ribbit_say ok "Modo integrado. Cierra sesión para aplicarlo. Para volver: ribbit gpu hybrid" ;;
        *) ribbit_say err "Modo desconocido: usa hybrid o integrated."; exit 2 ;;
    esac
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
