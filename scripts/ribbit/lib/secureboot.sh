# shellcheck shell=bash
# ribbit secureboot [--tsv]: estado de Secure Boot y de las firmas de arranque (sin root).
#   --tsv: «estado<TAB>clave<TAB>texto» y luego «archivo<TAB>ruta<TAB>firmado|sin-firmar» por cada
#          archivo de la base de datos de sbctl. clave: sin-uefi|desactivado|modo-setup|activo-propio|activo-ajeno.
# ribbit secureboot activar [--progreso]: con el firmware en modo Setup, enrola las llaves de AnuraOS
#   junto a las de Microsoft (Windows y las ROM de las gráficas las necesitan) y vuelve a firmar el arranque.

_SB_GUID=8be4df61-93ca-11d2-aa0d-00e098032b8c

# Byte de datos de una variable EFI booleana (los 4 primeros son atributos).
_sb_var() {
    local f=$RIBBIT_ROOT/sys/firmware/efi/efivars/$1-$_SB_GUID
    [[ -r $f ]] || return 1
    od -An -tx1 -j4 -N1 "$f" 2>/dev/null | tr -d ' \n'
}

# Carpeta de sbctl (0.14 en adelante; antes, /usr/share/secureboot).
_sb_dir() {
    local d
    for d in "$RIBBIT_ROOT/var/lib/sbctl" "$RIBBIT_ROOT/usr/share/secureboot"; do
        [[ -d $d ]] && { echo "$d"; return 0; }
    done
    return 1
}

# Rutas registradas con «sbctl sign -s», una por línea.
_sb_registrados() {
    local d
    d=$(_sb_dir) || return 0
    [[ -r $d/files.json ]] || return 0
    python3 - "$d/files.json" <<'PY' 2>/dev/null
import json, sys
for clave, v in (json.load(open(sys.argv[1])) or {}).items():
    print((v or {}).get("output_file") or clave)
PY
}

# El PE lleva una firma Authenticode (tabla de certificados no vacía).
_sb_firmado() {
    local pe magic dir tam
    pe=$(od -An -tu4 -j60 -N4 "$1" 2>/dev/null | tr -d ' ')
    [[ $pe =~ ^[0-9]+$ ]] || return 1
    magic=$(od -An -tx2 -j$((pe + 24)) -N2 "$1" 2>/dev/null | tr -d ' ')
    case $magic in 020b) dir=144 ;; 010b) dir=128 ;; *) return 1 ;; esac
    tam=$(od -An -tu4 -j$((pe + 24 + dir + 4)) -N4 "$1" 2>/dev/null | tr -d ' ')
    [[ $tam =~ ^[0-9]+$ ]] && ((tam > 0))
}

# El PK enrolado es el de sbctl: su dueño (GUID tras la cabecera de la lista de firmas, en orden mixto)
# coincide con /var/lib/sbctl/GUID.
_sb_pk_propio() {
    local d pk b guid
    d=$(_sb_dir) || return 1
    [[ -r $d/GUID ]] || return 1
    pk=$RIBBIT_ROOT/sys/firmware/efi/efivars/PK-$_SB_GUID
    [[ -r $pk ]] || return 1
    read -ra b < <(od -An -tx1 -j32 -N16 "$pk" 2>/dev/null | tr -s ' \n' ' ')
    ((${#b[@]} == 16)) || return 1
    guid="${b[3]}${b[2]}${b[1]}${b[0]}-${b[5]}${b[4]}-${b[7]}${b[6]}-${b[8]}${b[9]}-${b[10]}${b[11]}${b[12]}${b[13]}${b[14]}${b[15]}"
    [[ $guid == "$(tr -d ' \n' <"$d/GUID" | tr '[:upper:]' '[:lower:]')" ]]
}

# «clave<TAB>texto» del estado actual.
_sb_estado() {
    if [[ ! -d $RIBBIT_ROOT/sys/firmware/efi ]]; then
        ribbit_tsv sin-uefi "el equipo arrancó en modo BIOS: Secure Boot no aplica"
    elif [[ $(_sb_var SetupMode) == 01 ]]; then
        ribbit_tsv modo-setup "el firmware está en modo Setup: acepta las llaves de AnuraOS"
    elif [[ $(_sb_var SecureBoot) != 01 ]]; then
        if _sb_pk_propio; then
            ribbit_tsv desactivado "las llaves de AnuraOS ya están enroladas: falta activar Secure Boot en la BIOS"
        else
            ribbit_tsv desactivado "Secure Boot está apagado en la BIOS"
        fi
    elif _sb_pk_propio; then
        ribbit_tsv activo-propio "activo con las llaves de AnuraOS y las de Microsoft"
    else
        ribbit_tsv activo-ajeno "activo con llaves que no son de AnuraOS"
    fi
}

# «ruta<TAB>firmado|sin-firmar» de cada archivo registrado que se pueda leer.
_sb_archivos() {
    local f
    while IFS= read -r f; do
        [[ -n $f && -r $RIBBIT_ROOT$f ]] || continue
        if _sb_firmado "$RIBBIT_ROOT$f"; then ribbit_tsv "$f" firmado; else ribbit_tsv "$f" sin-firmar; fi
    done < <(_sb_registrados)
}

# Archivos que hay que firmar: GRUB en la ESP (y su respaldo en EFI/BOOT si es nuestro) y los kernels.
_sb_arranque() {
    local f efi=("$RIBBIT_ROOT"/boot/efi/EFI/AnuraOS/grubx64.efi)
    [[ -f $RIBBIT_ROOT/boot/efi/EFI/BOOT/anura-respaldo ]] && efi+=("$RIBBIT_ROOT"/boot/efi/EFI/BOOT/BOOTX64.EFI)
    for f in "${efi[@]}" "$RIBBIT_ROOT"/boot/vmlinuz-*; do
        [[ -f $f ]] && echo "${f#"$RIBBIT_ROOT"}"
    done
}

_sb_activar() {
    case ${1:-} in
        --progreso) RIBBIT_PROGRESO=1 ;;
        '') ;;
        *) ribbit_say err "Uso: ribbit secureboot activar [--progreso]"; exit 2 ;;
    esac
    local reexec=(activar)
    ((RIBBIT_PROGRESO)) && reexec+=(--progreso)
    ribbit_need_root "${reexec[@]}"

    local clave texto
    IFS=$'\t' read -r clave texto < <(_sb_estado)
    case $clave in
        modo-setup) ;;
        sin-uefi) ribbit_paso_die "El equipo arrancó en modo BIOS: Secure Boot no aplica." ;;
        activo-propio) ribbit_paso_die "Secure Boot ya está activo con las llaves de AnuraOS." ;;
        *) ribbit_paso_die "El firmware no está en modo Setup. Entra a la BIOS, borra las llaves de Secure Boot (Clear Secure Boot keys) y vuelve a intentarlo." ;;
    esac
    command -v sbctl >/dev/null || ribbit_paso_die "Falta sbctl (sudo pacman -S sbctl)."

    ribbit_paso llaves "Preparando las llaves de AnuraOS"
    if [[ ! -d $(_sb_dir)/keys ]]; then
        ribbit_run sbctl create-keys || ribbit_paso_die "sbctl no pudo crear las llaves."
    fi

    ribbit_paso enrolar "Enrolando las llaves (con las de Microsoft)"
    # El kernel marca como inmutables las variables de llaves que ya existen (algunas BIOS solo borran el PK).
    local v
    for v in "$RIBBIT_ROOT"/sys/firmware/efi/efivars/{PK,KEK,db,dbx}-*; do
        [[ -e $v ]] && chattr -i "$v" 2>/dev/null
    done
    ribbit_run sbctl enroll-keys -m || ribbit_paso_die "sbctl no pudo enrolar las llaves: el firmware no cambió."

    ribbit_paso firmar "Firmando GRUB y los kernels"
    local f
    while IFS= read -r f; do
        ribbit_run sbctl sign -s "$f" || ribbit_paso_die "No se pudo firmar $f."
    done < <(_sb_arranque)
    # un kernel desinstalado sigue anotado y hacía fallar la firma de todos
    while IFS= read -r f; do
        [[ -z $f || -e $RIBBIT_ROOT$f ]] || ribbit_run sbctl remove-file "$f" || true
    done < <(_sb_registrados)
    ribbit_run sbctl sign-all || ribbit_paso_die "sbctl no pudo firmar los archivos registrados."

    ribbit_paso verificar "Comprobando las firmas"
    local faltan
    faltan=$(_sb_archivos | awk -F'\t' '$2 != "firmado" {print $1}')
    [[ -z $faltan ]] || ribbit_paso_die "Quedaron archivos sin firmar: ${faltan//$'\n'/, }. No actives Secure Boot todavía."

    if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "Reinicia y activa Secure Boot en la BIOS"
    else ribbit_say ok "Listo. Reinicia y activa Secure Boot en la BIOS."; fi
}

cmd_secureboot() {
    case ${1:-} in
        activar) shift; _sb_activar "$@"; return ;;
        --tsv)
            (($# == 1)) || { ribbit_say err "Uso: ribbit secureboot [--tsv] | activar [--progreso]"; exit 2; }
            ribbit_tsv estado "$(_sb_estado)"
            _sb_archivos | while IFS= read -r l; do ribbit_tsv archivo "$l"; done
            return 0 ;;
        '') ;;
        *) ribbit_say err "Uso: ribbit secureboot [--tsv] | activar [--progreso]"; exit 2 ;;
    esac
    local clave texto ruta firma
    IFS=$'\t' read -r clave texto < <(_sb_estado)
    case $clave in
        activo-propio) ribbit_say ok "Secure Boot: $texto." ;;
        modo-setup) ribbit_say info "Secure Boot: $texto. Para enrolarlas: ribbit secureboot activar" ;;
        *) ribbit_say warn "Secure Boot: $texto." ;;
    esac
    while IFS=$'\t' read -r ruta firma; do
        if [[ $firma == firmado ]]; then ribbit_say ok "$ruta: firmado"; else ribbit_say warn "$ruta: sin firmar"; fi
    done < <(_sb_archivos)
}
