# shellcheck shell=bash
# ribbit caja [ubuntu|fedora|debian] [-- <orden>] | lista | borrar <nombre>
# Una «caja» es otro Linux dentro de AnuraOS (Distrobox + Podman): sirve para instalar un .deb o
# una herramienta que solo existe para Ubuntu o Fedora sin tocar el sistema. Comparte tu carpeta
# personal, el sonido y las ventanas; lo que instales dentro queda dentro.

_caja_imagen() {
    case $1 in
        ubuntu) echo docker.io/library/ubuntu:latest ;;
        fedora) echo registry.fedoraproject.org/fedora:latest ;;
        debian) echo docker.io/library/debian:stable ;;
        *) return 1 ;;
    esac
}

_caja_herramientas() {
    local yo
    yo=$(id -un)
    if ! command -v distrobox >/dev/null || ! command -v podman >/dev/null; then
        ribbit_say info "Instalando Distrobox y Podman (una sola vez)…"
        # fuse-overlayfs: sin él Podman no funciona donde / es overlay (sesión en vivo)
        sudo pacman -S --needed --noconfirm distrobox podman fuse-overlayfs || ribbit_die "No se pudieron instalar Distrobox y Podman."
    fi
    # Podman sin root necesita un rango de IDs propio para los usuarios de dentro de la caja
    if ! grep -q "^$yo:" /etc/subuid 2>/dev/null || ! grep -q "^$yo:" /etc/subgid 2>/dev/null; then
        ribbit_say info "Preparando los permisos de las cajas para $yo…"
        sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$yo" || ribbit_die "No se pudo preparar el rango de IDs."
        podman system migrate >/dev/null 2>&1 || true
    fi
}

cmd_caja() {
    ((EUID == 0)) && ribbit_die "Ejecútalo como tu usuario, sin sudo: la caja es tuya."
    local que=${1:-ubuntu}
    (($#)) && shift
    case $que in
        lista)
            command -v distrobox >/dev/null || { ribbit_say info "Todavía no tienes cajas: ribbit caja ubuntu"; return 0; }
            distrobox list
            ;;
        borrar)
            [[ -n ${1:-} ]] || ribbit_die "Uso: ribbit caja borrar <nombre> (ver ribbit caja lista)"
            _caja_herramientas
            distrobox rm --force "$1" && ribbit_say ok "Caja $1 borrada (tus archivos de la carpeta personal siguen ahí)."
            ;;
        ubuntu | fedora | debian)
            local nombre="anura-$que" imagen
            imagen=$(_caja_imagen "$que")
            _caja_herramientas
            if ! distrobox list --no-color 2>/dev/null | awk -F'|' '{gsub(/ /, "", $2); print $2}' | grep -qx "$nombre"; then
                ribbit_say info "Creando la caja $nombre ($imagen); la primera vez descarga unos 30-80 MB…"
                distrobox create --yes --name "$nombre" --image "$imagen" || ribbit_die "No se pudo crear la caja."
            fi
            if [[ ${1:-} == -- ]]; then
                shift
                distrobox enter "$nombre" -- "$@"
            else
                ribbit_say ok "Entrando en $nombre: instala con su gestor (apt / dnf). Para salir: exit"
                distrobox enter "$nombre"
            fi
            ;;
        *) ribbit_say err "Uso: ribbit caja [ubuntu|fedora|debian] [-- <orden>] | lista | borrar <nombre>"; exit 2 ;;
    esac
}
