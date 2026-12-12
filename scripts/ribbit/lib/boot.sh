# shellcheck shell=bash
# ribbit boot-repair: vuelve a poner RanitaxOS primero en el orden de arranque UEFI.

cmd_boot_repair() {
    (($#)) && { ribbit_say err "ribbit boot-repair no lleva argumentos."; exit 2; }
    [[ -d $RIBBIT_ROOT/sys/firmware/efi ]] || ribbit_die "El equipo no arrancó en modo UEFI: no hay orden de arranque que reparar."
    ribbit_need_root

    local salida num orden
    salida=$(efibootmgr) || ribbit_die "efibootmgr no pudo leer las entradas de arranque."
    num=$(sed -nE 's/^Boot([0-9A-Fa-f]{4})\*? RanitaxOS([[:space:]].*)?$/\1/p' <<<"$salida" | head -1)
    if [[ -z $num ]]; then
        ribbit_die "No hay ninguna entrada «RanitaxOS» en el firmware. Para arrancar RanitaxOS igualmente:
   pulsa F8 al encender el portátil (menú de arranque de ASUS) y elige el disco con RanitaxOS.
   Ya dentro, reinstala GRUB: sudo ranitax-grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=RanitaxOS"
    fi
    orden=$(awk '/^BootOrder:/{print $2; exit}' <<<"$salida")
    if [[ ${orden%%,*} == "$num" ]]; then
        ribbit_say ok "RanitaxOS ya es la primera opción de arranque."
        return 0
    fi
    local nuevo=$num e
    IFS=, read -ra resto <<<"$orden"
    for e in "${resto[@]}"; do [[ $e != "$num" ]] && nuevo+=",$e"; done
    efibootmgr -o "$nuevo" >/dev/null || ribbit_die "efibootmgr no pudo cambiar el orden."
    ribbit_say ok "RanitaxOS vuelve a ser la primera opción de arranque ($nuevo)."
}
