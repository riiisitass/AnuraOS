# shellcheck shell=bash
# ribbit rollback [<id>]

# Número de la instantánea desde la que se arrancó, o vacío si fue un arranque normal.
_rollback_booted_snapshot() {
    local opts
    opts=$(findmnt -no OPTIONS /)
    if [[ $opts =~ subvol=/@snapshots/([0-9]+)/snapshot ]]; then
        echo "${BASH_REMATCH[1]}"
    fi
}

_rollback_exists() {
    grep -qx "$1" <<<"$(snapper -c root --csvout list --columns number,date,description | cut -d, -f1)"      # sin tubería: con pipefail, grep -q la corta y fallaba
}

_rollback_do() {  # <id> (vacío = la instantánea arrancada)
    local id=$1
    if [[ -n $id ]]; then
        snapper -c root --ambit classic rollback "$id" || ribbit_die "snapper no pudo hacer la vuelta atrás."
    else
        snapper -c root --ambit classic rollback || ribbit_die "snapper no pudo hacer la vuelta atrás."
    fi
    grub-mkconfig -o "$RIBBIT_ROOT/boot/grub/grub.cfg" >/dev/null ||
        ribbit_die "La vuelta atrás está hecha, pero no se pudo regenerar GRUB: ejecuta grub-mkconfig -o /boot/grub/grub.cfg"
}

# ribbit snapshots [--tsv]: «id<TAB>fecha<TAB>tipo<TAB>descripcion», sin la 0 (el sistema en marcha).
cmd_snapshots() {
    local tsv=0
    case ${1:-} in
        '') ;;
        --tsv) tsv=1 ;;
        *) ribbit_say err "Uso: ribbit snapshots [--tsv]"; exit 2 ;;
    esac
    local lista
    lista=$(snapper -c root --iso --csvout --separator $'\t' list --columns number,date,type,description) ||
        ribbit_die "snapper no pudo listar las instantáneas."
    lista=$(tail -n +2 <<<"$lista" | awk -F'\t' -v OFS='\t' '$1 != 0 {print $1, substr($2, 1, 16), $3, $4}')
    if ((tsv)); then
        [[ -z $lista ]] || printf '%s\n' "$lista"
    else
        [[ -n $lista ]] || { ribbit_say info "No hay instantáneas."; return 0; }
        awk -F'\t' '{printf "  %5s  %s  %-6s  %s\n", $1, $2, $3, $4}' <<<"$lista"
    fi
}

cmd_rollback() {
    local id=${1:-}
    if [[ -n $id && ! $id =~ ^[1-9][0-9]*$ ]]; then
        ribbit_say err "El id de la instantánea debe ser un número: ribbit rollback [<id>]"
        exit 2
    fi
    ribbit_need_root ${id:+"$id"}

    local arrancada
    arrancada=$(_rollback_booted_snapshot)
    if [[ -n $arrancada ]]; then
        [[ -n $id && $id != "$arrancada" ]] &&
            ribbit_say warn "Arrancaste desde la instantánea $arrancada: se vuelve a esa, no a la $id."
        ribbit_say info "Arrancaste desde la instantánea $arrancada. Volviendo a ella…"
        _rollback_do ""
        ribbit_say ok "Listo. Reinicia para volver a la instantánea $arrancada."
        return 0
    fi

    if [[ -z $id ]]; then
        ribbit_say info "Instantáneas disponibles:"
        snapper -c root --csvout list --columns number,date,description |
            tail -n +2 | awk -F, '{printf "  %5s  %s  %s\n", $1, $2, $3}'
        printf 'Escribe el número de la instantánea a la que quieres volver: '
        read -r id || true
        echo
        [[ -n $id ]] || ribbit_die "No elegiste ninguna instantánea. No se hizo nada."
        [[ $id =~ ^[1-9][0-9]*$ ]] || ribbit_die "«$id» no es una instantánea. No se hizo nada."
    fi

    _rollback_exists "$id" || ribbit_die "No existe la instantánea $id. No se hizo nada."
    _rollback_do "$id"
    ribbit_say ok "Listo. Reinicia para volver a la instantánea $id."
}
