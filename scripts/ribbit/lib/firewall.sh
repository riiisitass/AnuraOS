# shellcheck shell=bash
# ribbit firewall allow <perfil>

cmd_firewall() {
    if [[ ${1:-} != allow || -z ${2:-} ]]; then
        ribbit_say err "Uso: ribbit firewall allow <perfil>   (los perfiles salen en: sudo ufw app list)"
        exit 2
    fi
    local perfil=$2
    ribbit_need_root allow "$perfil"
    local perfiles=()
    mapfile -t perfiles < <(ufw app list | tail -n +2 | sed 's/^[[:space:]]*//')
    local p
    for p in "${perfiles[@]}"; do
        if [[ $p == "$perfil" ]]; then
            ufw allow "$perfil" || ribbit_die "ufw no pudo abrir $perfil."
            ribbit_say ok "Abierto en el cortafuegos: $perfil."
            return 0
        fi
    done
    ribbit_die "No existe el perfil «$perfil». Perfiles disponibles: ${perfiles[*]:-ninguno}"
}
