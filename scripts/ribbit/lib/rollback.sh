# shellcheck shell=bash
# ribbit rollback [<id>] [--progreso]

# El sistema vive en el subvolumen «@», y tanto GRUB como fstab lo piden por ese nombre. Por eso no sirve «snapper
# rollback», que solo cambia el subvolumen predeterminado de Btrfs: decía «listo» y al reiniciar todo seguía igual.
# Aquí se crea una copia editable de la instantánea (@nuevo) y se intercambia con «@»; el sistema de antes queda como
# @anterior-FECHA (ribbit clean lo borra a los 14 días). La raíz del disco se monta siempre en /run/ribbit-btrfs.

# Número de la instantánea desde la que se arrancó, o vacío si fue un arranque normal. Desde el menú de GRUB la raíz
# es un overlay (grub-btrfs-overlayfs) y no lo dice: se mira también la línea de arranque.
_rollback_booted_snapshot() {
    local opts
    opts="$(findmnt -no OPTIONS /) $(cat /proc/cmdline)"
    if [[ $opts =~ subvol=\"?/?@snapshots/([0-9]+)/snapshot ]]; then
        echo "${BASH_REMATCH[1]}"
    fi
}

_rollback_cerrar() { umount /run/ribbit-btrfs && rmdir /run/ribbit-btrfs; }
_rollback_fuera() { _rollback_cerrar; ribbit_paso_die "$1"; }
_rollback_abrir() {  # monta la raíz del disco Btrfs, donde están «@» y «@snapshots»
    local dev
    dev=$(findmnt -nvo SOURCE /.snapshots | tail -1)
    [[ -b $dev ]] || return 1
    mkdir -p /run/ribbit-btrfs
    mountpoint -q /run/ribbit-btrfs || mount -t btrfs -o subvolid=5 "$dev" /run/ribbit-btrfs
}

_rollback_do() {  # <id> <arrancada desde una instantánea: 1|0>
    local id=$1 viejo dentro
    _rollback_abrir || ribbit_paso_die "No se encontró el disco de las instantáneas. No se hizo nada."
    [[ -d /run/ribbit-btrfs/@ ]] || _rollback_fuera "Este disco no tiene el subvolumen «@» de AnuraOS. No se hizo nada."
    [[ -d /run/ribbit-btrfs/@snapshots/$id/snapshot/usr ]] || _rollback_fuera "No existe la instantánea $id. No se hizo nada."
    viejo=/run/ribbit-btrfs/@anterior-$(date +%Y%m%d-%H%M%S)
    # de un intento cortado a medias: se aparta, no se borra
    [[ ! -e /run/ribbit-btrfs/@nuevo ]] || mv -T /run/ribbit-btrfs/@nuevo "$viejo-cortado" ||
        _rollback_fuera "Quedó un intento anterior a medias. No se hizo nada."

    # el sistema de ahora queda en la lista, para poder deshacer
    if (($2 == 0)); then
        snapper -c root create -c number --userdata important=yes -d "Antes de volver atrás" ||
            _rollback_fuera "No se pudo guardar el sistema actual. No se hizo nada."
    fi
    btrfs subvolume snapshot "/run/ribbit-btrfs/@snapshots/$id/snapshot" /run/ribbit-btrfs/@nuevo >&2 ||
        _rollback_fuera "No se pudo copiar la instantánea $id. No se hizo nada."
    # la instantánea de pacman se toma con pacman trabajando: su candado quedaría puesto
    rm -f /run/ribbit-btrfs/@nuevo/var/lib/pacman/db.lck
    # GRUB carga sus módulos del disco y tienen que ser los de la versión instalada en la partición EFI
    if [[ -d /run/ribbit-btrfs/@/boot/grub/x86_64-efi ]]; then
        mkdir -p /run/ribbit-btrfs/@nuevo/boot/grub/x86_64-efi
        cp -a /run/ribbit-btrfs/@/boot/grub/x86_64-efi/. /run/ribbit-btrfs/@nuevo/boot/grub/x86_64-efi/ || {
            btrfs subvolume delete /run/ribbit-btrfs/@nuevo >&2
            _rollback_fuera "No se pudo preparar el arranque. No se hizo nada."
        }
    fi
    # de una sola vez: si se corta la luz, «@» es uno o el otro, nunca ninguno
    if ! mv --exchange -T /run/ribbit-btrfs/@nuevo /run/ribbit-btrfs/@; then
        btrfs subvolume delete /run/ribbit-btrfs/@nuevo >&2
        _rollback_fuera "No se pudo cambiar el sistema. Todo quedó como estaba."
    fi
    mv -T /run/ribbit-btrfs/@nuevo "$viejo" || true         # aquí @nuevo ya es el sistema de antes
    btrfs subvolume set-default 5 /run/ribbit-btrfs >&2 || true      # «snapper rollback» lo cambiaba
    dentro=$(btrfs subvolume list -o "$viejo" | sed 's/.* path //')
    [[ -z $dentro ]] || ribbit_aviso "Estos datos quedaron en ${viejo##*/}: $(tr '\n' ' ' <<<"$dentro")"
    btrfs filesystem sync /run/ribbit-btrfs >&2 || true
    _rollback_cerrar
}

# Borra los sistemas que quedaron de lado hace más de 14 días (lo llama ribbit clean)
ribbit_rollback_limpiar() {
    local d f limite
    limite=$(date -d '14 days ago' +%Y%m%d)
    _rollback_abrir || return 0
    for d in /run/ribbit-btrfs/@anterior-[0-9]*; do
        [[ -d $d ]] || continue
        f=${d##*/@anterior-}
        [[ ${f%%-*} < $limite ]] || continue
        # recién vuelto atrás y sin reiniciar: es el sistema en marcha
        findmnt -rno SOURCE | grep -qF "[/${d##*/}" && continue
        # las carpetas propias que quedaron vacías dentro impedían borrarlo para siempre
        while IFS= read -r f; do rmdir "/run/ribbit-btrfs/$f" 2>/dev/null; done < <(btrfs subvolume list -o "$d" | sed 's/.* path //' | sort -r)
        btrfs subvolume delete "$d" >/dev/null || ribbit_aviso "No se pudo borrar ${d##*/}."
    done
    _rollback_cerrar
}

# ribbit snapshots [--tsv]: «id<TAB>fecha<TAB>tipo<TAB>descripcion», sin la 0 (el sistema en marcha).
cmd_snapshots() {
    local tsv=0
    if ribbit_sin_btrfs && ! ribbit_is_live; then
        [[ ${1:-} == --tsv ]] && return 0
        ribbit_die "Este disco no usa Btrfs: no hay puntos de restauración."
    fi
    case ${1:-} in
        '') ;;
        --tsv) tsv=1 ;;
        crear)
            # «importante»: la limpieza automática guarda aparte las 10 últimas, no las cuenta con las de pacman
            snapper -c root create -c number --userdata important=yes -d "${2:-Punto manual}" ||
                ribbit_die "snapper no pudo crear la instantánea."
            ribbit_say ok "Punto creado."
            return 0 ;;
        *) ribbit_say err "Uso: ribbit snapshots [--tsv | crear [<nombre>]]"; exit 2 ;;
    esac
    local lista dentro
    # arrancado desde una instantánea snapper no puede listar (la raíz es un overlay): solo cabe quedarse en ella
    dentro=$(_rollback_booted_snapshot)
    if [[ -n $dentro ]]; then
        if ((tsv)); then printf '%s\t\tsingle\tEl punto que estás usando ahora\n' "$dentro"
        else ribbit_say info "Arrancaste desde la instantánea $dentro. Para quedarte en ella: ribbit rollback"; fi
        return 0
    fi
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

_rollback_fin() { if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$1"; else ribbit_say ok "$1"; fi; }

cmd_rollback() {
    local id='' a todo=("$@")
    for a; do if [[ $a == --progreso ]]; then RIBBIT_PROGRESO=1; else id=$a; fi; done
    if [[ -n $id && ! $id =~ ^[1-9][0-9]*$ ]]; then
        ribbit_say err "El id de la instantánea debe ser un número: ribbit rollback [<id>]"
        exit 2
    fi
    ribbit_need_root "${todo[@]}"

    local arrancada
    arrancada=$(_rollback_booted_snapshot)
    [[ -z $id && -n $arrancada ]] && id=$arrancada

    ((RIBBIT_PROGRESO)) && [[ -z $id ]] && ribbit_paso_die "Falta el número del punto."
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

    ribbit_paso arranque "Volviendo a la instantánea $id"
    _rollback_do "$id" $((${#arrancada} > 0))
    _rollback_fin "Listo. Reinicia para volver a la instantánea $id."
}
