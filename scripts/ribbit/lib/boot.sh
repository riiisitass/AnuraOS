# shellcheck shell=bash
# ribbit boot-repair [--progreso]: vuelve a poner AnuraOS primero en el orden de arranque UEFI.

_boot_fin() { if ((RIBBIT_PROGRESO)); then ribbit_tsv fin ok "$1"; else ribbit_say ok "$1"; fi; }

cmd_boot_repair() {
    if [[ $# == 1 && $1 == --progreso ]]; then RIBBIT_PROGRESO=1
    elif (($#)); then ribbit_say err "Uso: ribbit boot-repair [--progreso]"; exit 2; fi
    [[ -d $RIBBIT_ROOT/sys/firmware/efi ]] || ribbit_paso_die "El equipo no arrancó en modo UEFI: no hay orden de arranque que reparar."
    ribbit_need_root "$@"

    local salida num orden
    salida=$(efibootmgr) || ribbit_paso_die "efibootmgr no pudo leer las entradas de arranque."
    num=$(sed -nE 's/^Boot([0-9A-Fa-f]{4})\*? AnuraOS([[:space:]].*)?$/\1/p' <<<"$salida" | head -1)
    if [[ -z $num ]]; then
        # Windows o la BIOS la borraron, pero GRUB sigue en el disco: se vuelve a crear (efibootmgr la deja primera)
        local esp=$RIBBIT_ROOT/boot/efi parte disco n
        if [[ -f $esp/EFI/AnuraOS/grubx64.efi ]]; then
            parte=$(findmnt -no SOURCE "$esp" | tail -1)
            disco=$(lsblk -dno PKNAME "$parte" 2>/dev/null); n=$(cat "/sys/class/block/${parte##*/}/partition" 2>/dev/null)
            if [[ -n $disco && -n $n ]] && efibootmgr -q -c -d "/dev/$disco" -p "$n" -L AnuraOS -l '\EFI\AnuraOS\grubx64.efi'; then
                _boot_fin "Se recuperó la entrada de AnuraOS y quedó primera en el arranque."
                return 0
            fi
        fi
        ((RIBBIT_PROGRESO)) && ribbit_paso_die "Tu equipo ya no tiene la entrada de AnuraOS. Escribe «ribbit boot-repair» en la terminal para ver cómo recuperarla."
        ribbit_die "No hay ninguna entrada «AnuraOS» en el firmware. Para arrancar AnuraOS igualmente:
   abre el menú de arranque al encender (F8, F11, F12 o Esc, según la marca) y elige el disco con AnuraOS.
   Ya dentro, reinstala GRUB: sudo anura-grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=AnuraOS"
    fi
    orden=$(awk '/^BootOrder:/{print $2; exit}' <<<"$salida")
    if [[ ${orden%%,*} == "$num" ]]; then
        _boot_fin "AnuraOS ya es la primera opción de arranque."
        return 0
    fi
    local nuevo=$num e
    IFS=, read -ra resto <<<"$orden"
    for e in "${resto[@]}"; do [[ $e != "$num" ]] && nuevo+=",$e"; done
    efibootmgr -o "$nuevo" >/dev/null || ribbit_paso_die "efibootmgr no pudo cambiar el orden."
    _boot_fin "AnuraOS vuelve a ser la primera opción de arranque."
}
