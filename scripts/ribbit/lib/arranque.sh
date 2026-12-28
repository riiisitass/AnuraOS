# shellcheck shell=bash
# ribbit arranque: aspecto del menú de arranque (GRUB) y de la terminal de texto (TTY).
#   ribbit arranque                                 muestra lo elegido
#   ribbit arranque [--progreso] clave=valor…       lo cambia
#     fondo=original|/ruta/imagen  acento=#RRGGBB  espera=1..60
#     tty=anura|ambar|fosforo|clasico  letra=normal|mediana|grande
#   ribbit arranque restaurar [--progreso]          vuelve al de fábrica
# Lo elegido queda en /etc/anura/arranque.conf. El tema propio vive en /boot/grub/themes/anura-mio: el de
# fábrica (/usr/share/grub/themes/anura-glass) no se toca y siempre se puede volver a él.

_arr_conf=$RIBBIT_ROOT/etc/anura/arranque.conf
_arr_grub=$RIBBIT_ROOT/etc/default/grub
_arr_base=/usr/share/grub/themes/anura-glass
_arr_mio=/boot/grub/themes/anura-mio

_arr_espera_actual() { sed -nE 's/^GRUB_TIMEOUT="?([0-9]+)"?.*/\1/p' "$_arr_grub" 2>/dev/null | tail -1; }

_arr_leer() {
    fondo=original acento='#3B82F6' tty=anura letra=normal espera_fabrica='' espera=$(_arr_espera_actual)
    espera=${espera:-5}
    local k v
    [[ -r $_arr_conf ]] || return 0
    while IFS='=' read -r k v; do
        case $k in fondo | acento | tty | letra | espera_fabrica) printf -v "$k" %s "$v" ;; esac
    done <"$_arr_conf"
}

# clave=valor en /etc/default/grub (la agrega si no estaba)
_arr_poner() {
    sed -i -E "/^#?$1=/d" "$_arr_grub" && printf '%s=%s\n' "$1" "$2" >>"$_arr_grub"
}

_arr_fin() { if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$1"; else ribbit_say ok "$1"; fi; }

cmd_arranque() {
    local fondo acento espera espera_fabrica tty letra a pedido=() restaurar=0
    _arr_leer
    if (($# == 0)); then
        printf '%s=%s\n' fondo "$fondo" acento "$acento" espera "$espera" tty "$tty" letra "$letra" espera_fabrica "$espera_fabrica"
        return
    fi
    for a in "$@"; do
        case $a in
            --progreso) RIBBIT_PROGRESO=1 ;;
            restaurar) restaurar=1 ;;
            fondo=original | fondo=/*) fondo=${a#*=}; pedido+=(grub) ;;
            acento=\#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) acento=${a#*=}; pedido+=(grub) ;;
            espera=[1-9] | espera=[1-5][0-9] | espera=60) [[ -n $espera_fabrica ]] || espera_fabrica=$espera; espera=${a#*=}; pedido+=(grub) ;;
            tty=anura | tty=ambar | tty=fosforo | tty=clasico) tty=${a#*=}; pedido+=(tty) ;;
            letra=normal | letra=mediana | letra=grande) letra=${a#*=}; pedido+=(tty) ;;
            *) ribbit_paso_die "No entiendo «$a». Mira: ribbit help" ;;
        esac
    done
    if ((restaurar)); then
        fondo=original acento='#3B82F6' tty=anura letra=normal pedido=(grub tty)
        espera=${espera_fabrica:-$espera}      # el instalador pone 2 o 5 s, según haya otro sistema
    fi
    ribbit_is_live && ribbit_paso_die "No disponible en la sesión en vivo: instala AnuraOS para usarlo."
    [[ $fondo == *$'\n'* ]] && ribbit_paso_die "Ese nombre de archivo no se puede usar."
    ribbit_need_root "$@"

    if [[ " ${pedido[*]} " == *" grub "* ]]; then
        [[ -f $_arr_grub && -d $RIBBIT_ROOT$_arr_base ]] || ribbit_paso_die "Este equipo no arranca con el menú de AnuraOS."
        # la imagen elegida antes ya no está y ahora se cambia otra cosa: no debe impedirlo
        [[ $fondo == original || -f $fondo || " $* " == *" fondo="* ]] || fondo=original
        [[ $fondo == original || -f $fondo ]] || ribbit_paso_die "No encuentro la imagen: $fondo"
        local antes; antes=$(mktemp) || ribbit_paso_die "No se pudo guardar una copia de la configuración."
        cp -- "$_arr_grub" "$antes"
        local tema=$_arr_base
        if [[ $fondo != original || ${acento^^} != '#3B82F6' ]]; then
            ribbit_paso tema "Preparando el menú de arranque"
            mkdir -p "$RIBBIT_ROOT/boot/grub/themes"
            python3 -I "$RIBBIT_LIB/arranque.py" "$RIBBIT_ROOT$_arr_base" "$RIBBIT_ROOT$_arr_mio" "$fondo" "$acento" 2>/dev/null ||
                { rm -rf -- "$antes" "$RIBBIT_ROOT$_arr_mio.nuevo"; ribbit_paso_die "No se pudo usar esa imagen. Prueba con otra (JPG o PNG)."; }
            tema=$_arr_mio
        fi
        _arr_poner GRUB_THEME "\"$tema/theme.txt\""
        _arr_poner GRUB_TIMEOUT "$espera"
        ribbit_paso grub "Guardando el menú de arranque"
        # grub-mkconfig revisa el resultado antes de reemplazar el que hay; si falla, el arranque sigue como estaba
        if [[ ${RIBBIT_NO_ROOT:-0} != 1 ]] && ! ribbit_grub_mkconfig >/dev/null 2>&1; then
            cat -- "$antes" >"$_arr_grub"; rm -f -- "$antes"
            ribbit_paso_die "No se pudo cambiar el menú de arranque. Todo quedó como estaba."
        fi
        rm -f -- "$antes"
        [[ $tema == "$_arr_mio" ]] || rm -rf -- "$RIBBIT_ROOT$_arr_mio"
    fi

    mkdir -p "${_arr_conf%/*}"
    printf '# Lo escribe «ribbit arranque» (Personalizar › Arranque)\nfondo=%s\nacento=%s\ntty=%s\nletra=%s\nespera_fabrica=%s\n' \
        "$fondo" "$acento" "$tty" "$letra" "$espera_fabrica" >"$_arr_conf"
    chmod 644 "$_arr_conf"

    if [[ " ${pedido[*]} " == *" tty "* ]]; then
        ribbit_paso tty "Aplicando la terminal de texto"
        local fuente='' v=$RIBBIT_ROOT/etc/vconsole.conf
        case $letra in mediana) fuente=LatGrkCyr-12x22 ;; grande) fuente=latarcyrheb-sun32 ;; esac
        touch "$v"
        sed -i '/^FONT=/d' "$v"
        [[ -z $fuente ]] || echo "FONT=$fuente" >>"$v"
        if [[ ${RIBBIT_NO_ROOT:-0} != 1 ]]; then
            systemctl restart systemd-vconsole-setup.service 2>/dev/null || true
            local t
            for t in $(systemctl list-units --plain --no-legend 'getty@tty*' 2>/dev/null | sed -nE 's/^getty@(tty[0-9]+)\..*/\1/p'); do
                /usr/lib/anura/tty-colores "$t" || true
            done
            /usr/lib/anura/tty-colores || ribbit_aviso "Los colores de la terminal se verán al reiniciar."
        fi
    fi
    if ((restaurar)); then _arr_fin "El arranque volvió al de fábrica."
    elif [[ " ${pedido[*]} " == *" grub "* ]]; then _arr_fin "Lo verás la próxima vez que enciendas el equipo."
    else _arr_fin "Ya está en tus terminales de texto."; fi
}
