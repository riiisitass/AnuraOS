# shellcheck shell=bash
# ribbit respaldo [exportar [<archivo>] | restaurar <archivo>]
# Lleva tu AnuraOS a otro equipo: preferencias de Personalizar, dock, escritorio, fondo propio,
# portapapeles fijado, atajos y ajustes de Hyprland propios, variables de juegos y la lista de apps (pacman y Flatpak).
# No guarda contraseñas, claves, historial del portapapeles ni tus documentos.

_resp_estado() { printf '%s/anura' "${XDG_STATE_HOME:-$HOME/.local/state}"; }

cmd_respaldo() {
    local accion=${1:-exportar}
    (($#)) && shift
    case $accion in
        exportar) _resp_exportar "$@" ;;
        restaurar) _resp_restaurar "$@" ;;
        *) ribbit_say err "Uso: ribbit respaldo [exportar [<archivo>] | restaurar <archivo>]"; exit 2 ;;
    esac
}

_resp_exportar() {
    ((EUID == 0)) && ribbit_die "Ejecútalo como tu usuario, sin sudo: el respaldo es de tu sesión."
    local destino=${1:-$HOME/anura-respaldo-$(date +%F).tar.gz} tmp estado f fondo foto
    estado=$(_resp_estado)
    tmp=$(mktemp -d) || ribbit_die "No se pudo crear una carpeta temporal: revisa el espacio en disco."
    _RESP_TMP=$tmp        # la función ya terminó cuando corre el trap: «tmp» no existiría
    trap 'rm -rf "$_RESP_TMP"' EXIT
    mkdir -p "$tmp/estado" "$tmp/hypr" "$tmp/fondos"

    ribbit_say info "Guardando preferencias, dock y escritorio…"
    # solo los .json (sin historial del portapapeles); los enlaces fondo/logo los rehace el escritorio
    for f in "$estado"/*.json; do
        [[ -f $f && ! -L $f ]] || continue
        [[ $(basename "$f") == clipboard-history.json ]] && continue
        cp "$f" "$tmp/estado/"
    done
    printf '%s\n' "$HOME" > "$tmp/home"

    # un fondo propio (no uno de los de AnuraOS) viaja dentro del respaldo
    fondo=$(sed -n 's/.*"current" *: *"\([^"]*\)".*/\1/p' "$estado/wallpaper.json" 2>/dev/null)
    if [[ -n $fondo && -f $fondo && $fondo != */assets/wallpapers/* ]]; then
        cp "$fondo" "$tmp/fondos/" && ribbit_say info "Fondo propio: $(basename "$fondo")"
    fi

    # la foto de perfil vive fuera de la carpeta de preferencias: sin ella se restauraba una ruta a nada
    foto=$(sed -n 's/.*"userPhoto" *: *"\([^"]*\)".*/\1/p' "$estado/prefs.json" 2>/dev/null)
    [[ -n $foto && -f $foto ]] && mkdir -p "$tmp/perfil" && cp "$foto" "$tmp/perfil/"

    # atajos.lua: los de Personalizar › Atajos
    for f in user.lua atajos.lua hypridle.conf hyprlock-reloj.conf; do
        [[ -f $HOME/.config/hypr/$f ]] && cp "$HOME/.config/hypr/$f" "$tmp/hypr/"
    done
    # interruptores de juegos (MangoHud, FSR, Proton en Wayland): sin sus archivos salían encendidos sin hacer nada
    mkdir -p "$tmp/env"
    for f in "${XDG_CONFIG_HOME:-$HOME/.config}"/environment.d/90-anura-*.conf; do
        [[ -f $f && $f != */90-anura-resumen.conf ]] && cp "$f" "$tmp/env/"
    done

    # actividades («Trabajo», «Juegos»…): viven fuera de la carpeta de preferencias
    [[ -f $HOME/.config/anura/actividades.json ]] && cp "$HOME/.config/anura/actividades.json" "$tmp/"

    ribbit_say info "Anotando tus apps…"
    pacman -Qqe > "$tmp/apps-pacman.txt"
    if command -v flatpak >/dev/null; then
        flatpak list --app --columns=application 2>/dev/null | sort -u > "$tmp/apps-flatpak.txt"
    fi

    printf 'AnuraOS respaldo 1\n%s\n' "$(date -Iseconds)" > "$tmp/VERSION"
    mkdir -p "$(dirname "$destino")"
    tar -czf "$destino" -C "$tmp" . || ribbit_die "No se pudo escribir $destino."
    ribbit_say ok "Respaldo listo: $destino ($(du -h "$destino" | cut -f1))"
    ribbit_say info "En el otro equipo: ribbit respaldo restaurar $(basename "$destino")"
}

# Copia los ajustes a su lugar. Se llama dos veces: al empezar y justo antes de reiniciar el escritorio, que mientras
# se instalan las apps sigue abierto y al tocar cualquier ajuste guarda los suyos encima.
_resp_copiar() {  # <carpeta del respaldo> <carpeta de estado>
    local f cfg=${XDG_CONFIG_HOME:-$HOME/.config}
    mkdir -p "$2" "$HOME/.config/hypr"
    for f in "$1"/estado/*.json; do [[ -f $f ]] && cp "$f" "$2/"; done
    [[ -f $1/actividades.json ]] && mkdir -p "$HOME/.config/anura" && cp "$1/actividades.json" "$HOME/.config/anura/"
    for f in "$1"/hypr/*; do [[ -f $f ]] && cp "$f" "$HOME/.config/hypr/"; done
    for f in "$1"/env/90-anura-*.conf; do [[ -f $f ]] && mkdir -p "$cfg/environment.d" && cp "$f" "$cfg/environment.d/"; done
    for f in "$1"/perfil/*; do
        [[ -f $f ]] && mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/anura/perfil" && cp "$f" "${XDG_DATA_HOME:-$HOME/.local/share}/anura/perfil/"
    done
    return 0
}

_resp_restaurar() {
    ((EUID == 0)) && ribbit_die "Ejecútalo como tu usuario, sin sudo: pide la contraseña solo para instalar apps."
    local archivo=${1:-} tmp estado viejo f faltan=() flats=() fondos nuevo
    [[ -n $archivo ]] || ribbit_die "Uso: ribbit respaldo restaurar <archivo>"
    [[ -f $archivo ]] || ribbit_die "No encuentro $archivo."
    tmp=$(mktemp -d) || ribbit_die "No se pudo crear una carpeta temporal: revisa el espacio en disco."
    _RESP_TMP=$tmp        # la función ya terminó cuando corre el trap: «tmp» no existiría
    trap 'rm -rf "$_RESP_TMP"' EXIT
    tar -xzf "$archivo" -C "$tmp" 2>/dev/null && grep -q '^AnuraOS respaldo' "$tmp/VERSION" 2>/dev/null \
        || ribbit_die "$archivo no es un respaldo de AnuraOS."

    estado=$(_resp_estado)
    viejo=$(cat "$tmp/home" 2>/dev/null)
    mkdir -p "$estado"

    # el fondo propio va a Imágenes/Fondos y el respaldo apunta ahí
    fondos="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Imágenes")/Fondos"
    for f in "$tmp"/fondos/*; do
        [[ -f $f ]] || continue
        mkdir -p "$fondos" && cp "$f" "$fondos/"
        nuevo=$(sed 's/[&|\\]/\\&/g' <<<"$fondos/$(basename "$f")")     # un «&» en el nombre rompía la ruta
        sed -i "s|\"current\" *: *\"[^\"]*\"|\"current\":\"$nuevo\"|" "$tmp/estado/wallpaper.json" 2>/dev/null
    done

    ribbit_say info "Restaurando preferencias, dock y escritorio…"
    for f in "$tmp"/estado/*.json; do
        [[ -f $f ]] || continue
        # rutas del otro equipo (otro usuario) pasan a las de este
        [[ -n $viejo && $viejo != "$HOME" ]] && sed -i "s|$viejo/|$HOME/|g" "$f"
    done
    # del otro equipo, no de tus gustos: su energía de antes de jugar, y un video de fondo que aquí no está
    rm -f "$tmp/estado/perfil-anterior.json"
    f=$(sed -n 's/.*"video" *: *"\([^"]*\)".*/\1/p' "$tmp/estado/fondo-video.json" 2>/dev/null)
    [[ -f $f ]] || rm -f "$tmp/estado/fondo-video.json"
    _resp_copiar "$tmp" "$estado"

    # apps de los repositorios que aún no están (las del AUR o de otros repos se avisan)
    if [[ -s $tmp/apps-pacman.txt ]]; then
        comm -23 <(sort -u "$tmp/apps-pacman.txt") <(pacman -Qq | sort -u) > "$tmp/no-estan.txt"
        local otras='' db=''
        if [[ -s $tmp/no-estan.txt ]]; then
            # sin listas del sistema (recién instalado) ninguna app parecía estar en los repositorios
            if ! ribbit_hay_listas; then
                source "$RIBBIT_LIB/tienda.sh"
                ribbit_say info "Leyendo la lista de paquetes…"
                db=$(_tienda_listas_usuario) || ribbit_say warn "No se pudo leer la lista de paquetes: revisa la conexión y repite la restauración."
            fi
            pacman -Slq ${db:+--dbpath "$db"} 2>/dev/null | sort -u > "$tmp/repos.txt"
            if [[ -s $tmp/repos.txt ]]; then
                # controladores y kernels son del otro equipo: con los de NVIDIA en uno que no los usa, la pantalla queda en negro
                local hw='^(linux(-.*)?|(lib32-)?nvidia.*|.*-ucode|virtualbox-guest.*|open-vm-tools|qemu-guest-agent|hyperv|xf86-video-.*|(lib32-)?vulkan-(radeon|intel|nouveau)|grub|calamares)$'
                mapfile -t faltan < <(comm -12 "$tmp/no-estan.txt" "$tmp/repos.txt" | grep -vE "$hw")
                otras=$(comm -23 "$tmp/no-estan.txt" "$tmp/repos.txt" | tr '\n' ' ')
            fi
        fi
        if ((${#faltan[@]})); then
            ribbit_say info "Instalando ${#faltan[@]} apps de los repositorios…"
            ribbit_instalar "${faltan[@]}" || ribbit_say warn "Algunas apps no se instalaron."
        fi
        [[ -n $otras ]] && ribbit_say warn "No están en los repositorios (instálalas a mano): $otras"
    fi
    if [[ -s $tmp/apps-flatpak.txt ]] && command -v flatpak >/dev/null; then
        mapfile -t flats < <(comm -23 "$tmp/apps-flatpak.txt" <(flatpak list --app --columns=application 2>/dev/null | sort -u))
        if ((${#flats[@]})); then
            ribbit_say info "Instalando ${#flats[@]} apps de Flathub…"
            sudo flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null
            flatpak install --system -y --noninteractive flathub "${flats[@]}" || ribbit_say warn "Algunas apps de Flathub no se instalaron."
        fi
    fi

    _resp_copiar "$tmp" "$estado"
    # el escritorio vuelve a leer todo: se cierra y se abre otra vez (anura-shell no repite un cierre pedido)
    hyprctl reload >/dev/null 2>&1 || true
    if pgrep -x qs >/dev/null && [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
        pkill -x qs
        # hasta que cierre de verdad: abrirlo antes dejaba dos escritorios a la vez
        for _ in {1..50}; do pgrep -x qs >/dev/null || break; sleep 0.1; done
        # si no quiso cerrar se fuerza, y entonces anura-shell lo vuelve a abrir solo
        pkill -KILL -x qs 2>/dev/null ||
            hyprctl dispatch 'function() hl.dispatch(hl.dsp.exec_cmd("anura-shell")) end' >/dev/null 2>&1
        ribbit_say info "El escritorio se reinició con tus ajustes."
    fi
    ribbit_say ok "Listo: tu AnuraOS quedó como en el otro equipo."
}
