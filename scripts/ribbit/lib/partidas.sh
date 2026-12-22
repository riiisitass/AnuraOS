# shellcheck shell=bash
# ribbit partidas: respaldo de partidas guardadas con Ludusavi (Flathub), también de juegos sin nube:
# Steam, Heroic, Lutris, juegos sueltos y prefijos de Proton. Ludusavi trae la lista de dónde guarda
# cada juego (PCGamingWiki), así que no hace falta saber dónde están.
#   ribbit partidas [respaldar] [carpeta]   respalda en la carpeta (por defecto ~/Respaldos/Partidas)
#   ribbit partidas restaurar [carpeta]     devuelve las partidas del último respaldo a su lugar

_LUDUSAVI=com.github.mtkennerly.ludusavi

_partidas_ludusavi() {
    if ! flatpak info "$_LUDUSAVI" >/dev/null 2>&1; then
        ribbit_say info "La primera vez se instala Ludusavi desde Flathub (unos 20 MB)…"
        # en la cuenta del usuario: sin contraseña (Flathub viene como remoto del sistema)
        flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null
        flatpak install -y --user --noninteractive flathub "$_LUDUSAVI" ||
            ribbit_die "No se pudo instalar Ludusavi (¿sin internet?)."
    fi
}

cmd_partidas() {
    local orden=${1:-respaldar} dir
    [[ $orden == respaldar || $orden == restaurar ]] || { dir=$orden; orden=respaldar; }
    ((EUID)) || ribbit_die "Usa ribbit partidas sin sudo: las partidas son de tu usuario."
    dir=${dir:-${2:-$HOME/Respaldos/Partidas}}
    command -v flatpak >/dev/null || ribbit_die "Falta flatpak."
    _partidas_ludusavi
    mkdir -p "$dir" || ribbit_die "No se pudo crear $dir."
    # Ludusavi en Flatpak ve la carpeta personal; la de destino puede estar en otro disco (USB)
    local run=(flatpak run --filesystem="$dir" --filesystem=home "$_LUDUSAVI")
    if [[ $orden == respaldar ]]; then
        ribbit_say info "Buscando partidas de tus juegos…"
        "${run[@]}" backup --force --path "$dir" || ribbit_die "El respaldo no terminó bien."
        ribbit_say ok "Partidas respaldadas en $dir."
    else
        [[ -d $dir ]] && [[ -n $(ls -A "$dir" 2>/dev/null) ]] || ribbit_die "No hay respaldo en $dir."
        ribbit_say info "Devolviendo las partidas a su lugar…"
        "${run[@]}" restore --force --path "$dir" || ribbit_die "La restauración no terminó bien."
        ribbit_say ok "Partidas restauradas."
    fi
}
