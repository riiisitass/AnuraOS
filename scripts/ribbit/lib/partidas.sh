# shellcheck shell=bash
# ribbit partidas: respaldo de partidas guardadas con Ludusavi (Flathub), también de juegos sin nube:
# Steam, Heroic, Lutris, juegos sueltos y prefijos de Proton. Ludusavi trae la lista de dónde guarda
# cada juego (PCGamingWiki), así que no hace falta saber dónde están.
#   ribbit partidas [respaldar] [carpeta]   respalda en la carpeta (por defecto ~/Respaldos/Partidas)
#   ribbit partidas restaurar [carpeta]     devuelve las partidas del último respaldo a su lugar; antes guarda
#                                           las de ahora en «<carpeta> antes de restaurar <fecha>»

_LUDUSAVI=com.github.mtkennerly.ludusavi

_partidas_ludusavi() {
    if ! flatpak info "$_LUDUSAVI" >/dev/null 2>&1; then
        ribbit_say info "La primera vez se instala Ludusavi desde Flathub (unos 45 MB; bastante más si es tu primera app de Flathub)…"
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
    [[ $dir == /* ]] || dir=$PWD/$dir      # Flatpak no entiende rutas relativas
    command -v flatpak >/dev/null || ribbit_die "Falta flatpak."
    _partidas_ludusavi
    mkdir -p "$dir" || ribbit_die "No se pudo crear $dir."
    # Ludusavi en Flatpak ve la carpeta personal; la de destino puede estar en otro disco (USB)
    local antes
    antes="${dir%/} antes de restaurar $(date +%F-%H%M)"      # con fecha: restaurar dos veces no la pisa
    local run=(flatpak run --filesystem="$dir" --filesystem="$antes" --filesystem=home "$_LUDUSAVI")
    if [[ $orden == respaldar ]]; then
        ribbit_say info "Buscando partidas de tus juegos…"
        "${run[@]}" backup --force --path "$dir" || ribbit_die "El respaldo no terminó bien."
        ribbit_say ok "Partidas respaldadas en $dir."
    else
        [[ -d $dir ]] && [[ -n $(ls -A "$dir" 2>/dev/null) ]] || ribbit_die "No hay respaldo en $dir."
        # restaurar reemplaza: si el respaldo es viejo, lo avanzado desde entonces se perdía sin vuelta atrás
        ribbit_say info "Guardando antes las partidas de ahora en $antes…"
        if ! { mkdir -p "$antes" && "${run[@]}" backup --force --path "$antes"; }; then
            local r=''
            printf 'No se pudieron guardar las partidas de ahora. ¿Restaurar igual y reemplazarlas? [s/N] '
            read -r r || true
            [[ $r == [sS]* ]] || ribbit_die "No se cambió nada."
        fi
        ribbit_say info "Devolviendo las partidas a su lugar…"
        "${run[@]}" restore --force --path "$dir" || ribbit_die "La restauración no terminó bien."
        ribbit_say ok "Partidas restauradas. Las que tenías quedaron en $antes."
    fi
}
