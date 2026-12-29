# shellcheck shell=bash
# ribbit doctor [--tsv] [--completo]: una línea por comprobación; sale 1 si hay algún error.
# --tsv: «estado<TAB>nombre<TAB>detalle» con estado ok|warn|err (lo lee la página Salud del centro).
# --completo: incluye la prueba con prime-run, que despierta la NVIDIA.

_DOC_ROJOS=0
_DOC_TSV=0
_doc() {  # <ok|warn|err> <nombre> <detalle>
    [[ $1 == err ]] && _DOC_ROJOS=$((_DOC_ROJOS + 1))
    if ((_DOC_TSV)); then
        printf '%s\t%s\t%s\n' "$1" "$2" "${3//$'\t'/ }"
        return
    fi
    ribbit_marca "$1"
    printf ' %s: %s\n' "$2" "$3"
}

_doc_renderer() { "$@" glxinfo -B 2>/dev/null | awk -F': ' '/OpenGL renderer string/{print $2; exit}'; }

_doc_activo() {  # <unidad> <nombre>
    if systemctl is-active --quiet "$1"; then _doc ok "$2" "activo"; else _doc err "$2" "el servicio $1 no está activo (sudo systemctl enable --now $1)"; fi
}

cmd_doctor() {
    local completo=0 a dgpu='' r
    for a in "$@"; do
        case $a in
            --tsv) _DOC_TSV=1 ;;
            --completo) completo=1 ;;
            *) ribbit_say err "Uso: ribbit doctor [--tsv] [--completo]"; exit 2 ;;
        esac
    done
    dgpu=$(ribbit_dgpu) || dgpu=''

    # Escritorio en la gráfica integrada si hay dos (portátil híbrido); con una sola, cualquiera está bien.
    local d integrada=''
    for d in "$RIBBIT_ROOT"/sys/bus/pci/devices/*; do
        [[ $(cat "$d/class" 2>/dev/null) == 0x03* && $(cat "$d/vendor" 2>/dev/null) =~ ^0x(1002|8086)$ ]] && integrada=1
    done
    if ! command -v glxinfo >/dev/null; then
        _doc warn "GPU del escritorio" "falta glxinfo (paquete mesa-utils)"
    else
        r=$(_doc_renderer)
        if [[ -z $r ]]; then _doc warn "GPU del escritorio" "sin sesión gráfica: no se puede comprobar"
        elif [[ $r =~ llvmpipe|softpipe|SWR ]] && systemd-detect-virt -q 2>/dev/null; then
            _doc warn "GPU del escritorio" "no aplica (máquina virtual sin aceleración: dibuja la CPU)"
        elif [[ $r =~ llvmpipe|softpipe|SWR ]]; then
            _doc err "GPU del escritorio" "dibuja la CPU ($r): falló el driver de la tarjeta; prueba ribbit rollback o reinstala el driver"
        elif [[ $r == *NVIDIA* && -n $integrada ]] && compgen -G "$RIBBIT_ROOT/sys/class/power_supply/BAT*" >/dev/null; then
            _doc warn "GPU del escritorio" "$r (con la gráfica integrada gastaría menos batería)"
        else _doc ok "GPU del escritorio" "$r"
        fi
    fi

    # RTD3 antes que PRIME: la prueba con prime-run despierta la RTX.
    if [[ -z $dgpu ]]; then
        _doc warn "RTD3" "no aplica (no hay NVIDIA)"
    else
        local st=''
        [[ -r $dgpu/power/runtime_status ]] && st=$(<"$dgpu/power/runtime_status")
        if [[ $st == suspended ]]; then _doc ok "RTD3" "la NVIDIA está apagada mientras no se usa"
        else _doc warn "RTD3" "la NVIDIA ($(basename "$dgpu")) está «${st:-desconocido}»: algo la usa o RTD3 no funciona"
        fi
    fi

    if [[ -z $dgpu ]]; then
        _doc warn "Módulo NVIDIA" "no aplica (no hay NVIDIA)"
        _doc warn "GPU con PRIME" "no aplica (no hay NVIDIA)"
    else
        if [[ -r $RIBBIT_ROOT/proc/driver/nvidia/version ]]; then _doc ok "Módulo NVIDIA" "cargado"
        else _doc err "Módulo NVIDIA" "no está cargado (¿kernel y módulo de distinta versión? ejecuta ribbit update --drivers)"
        fi
        # La prueba con prime-run despierta la NVIDIA: solo con --completo.
        if ((!completo)); then
            true
        elif ! command -v prime-run >/dev/null || ! command -v glxinfo >/dev/null; then
            _doc err "GPU con PRIME" "falta prime-run (nvidia-prime) o glxinfo (mesa-utils)"
        else
            r=$(_doc_renderer prime-run)
            if [[ $r == *NVIDIA* ]]; then _doc ok "GPU con PRIME" "$r"
            else _doc err "GPU con PRIME" "prime-run no usa la NVIDIA (${r:-sin respuesta})"
            fi
        fi
    fi

    if [[ -e $RIBBIT_ROOT/dev/ntsync ]]; then _doc ok "ntsync" "disponible"
    else _doc err "ntsync" "falta /dev/ntsync (módulo ntsync sin cargar)"; fi

    if command -v gamemoded >/dev/null; then _doc ok "gamemode" "instalado"
    else _doc err "gamemode" "no está instalado (sudo pacman -S gamemode lib32-gamemode)"; fi

    # el servicio sigue «activo» aunque el planificador no haya podido entrar: manda lo que dice el kernel
    if [[ $(cat "$RIBBIT_ROOT/sys/kernel/sched_ext/state" 2>/dev/null) == enabled ]]; then
        _doc ok "Planificador de juegos" "$(cut -d_ -f1 "$RIBBIT_ROOT/sys/kernel/sched_ext/root/ops" 2>/dev/null) en marcha"
    elif [[ ! -d $RIBBIT_ROOT/sys/devices/system/cpu/cpu0/cache ]]; then
        _doc ok "Planificador de juegos" "se usa el del kernel (esta máquina virtual no informa la caché del procesador)"
    else _doc warn "Planificador de juegos" "no arrancó: se usa el del kernel (journalctl -b -u scx_loader)"; fi

    if grep -q '^/dev/zram' "$RIBBIT_ROOT/proc/swaps" 2>/dev/null; then _doc ok "zram + swap" "swap en zram activo"
    else _doc err "zram + swap" "no hay swap en zram (revisa /etc/systemd/zram-generator.conf)"; fi

    # Servicios caídos y arranque lento
    local caidos lentos
    caidos=$(systemctl --failed --no-legend --plain 2>/dev/null | awk '{print $1}' | paste -sd ' ')
    if [[ -z $caidos ]]; then _doc ok "Servicios" "ninguno falló"
    else _doc warn "Servicios" "fallaron: $caidos (systemctl status <nombre> para ver por qué)"; fi
    lentos=$(systemd-analyze blame --no-pager 2>/dev/null | awk '$1 ~ /^[0-9.]+s$/ && $1+0 >= 10 {print $2 " (" $1 ")"}' | head -3 | paste -sd ',' | sed 's/,/, /g')
    if [[ -n $lentos ]]; then _doc warn "Arranque" "servicios lentos: $lentos"
    else _doc ok "Arranque" "ningún servicio tarda 10 s o más"; fi

    # Cable de red: un cable dañado negocia 100 Mb/s en una tarjeta de 1 Gb/s o más
    local nic vel max
    for nic in "$RIBBIT_ROOT"/sys/class/net/*; do
        [[ -e $nic/device && ! -d $nic/wireless && $(cat "$nic/operstate" 2>/dev/null) == up ]] || continue
        vel=$(cat "$nic/speed" 2>/dev/null) || continue
        [[ $vel =~ ^[0-9]+$ ]] || continue
        max=$(ethtool "$(basename "$nic")" 2>/dev/null | grep -oE '[0-9]+base' | grep -oE '[0-9]+' | sort -n | tail -1)
        if ((vel < 1000)) && [[ -n $max ]] && ((max >= 1000)); then
            _doc warn "Cable de red" "$(basename "$nic") va a $vel Mb/s pudiendo $max: cambia el cable o el puerto"
        else _doc ok "Cable de red" "$(basename "$nic") a $vel Mb/s"; fi
    done

    # IPv6 a medias: el router reparte direcciones IPv6 pero no hay salida por ahí. Cada página primero
    # pregunta por IPv6, espera el tiempo de espera y recién después usa IPv4 (se nota como «tarda en cargar»)
    if ip -6 route show default 2>/dev/null | grep -q . && ip -6 addr show scope global 2>/dev/null | grep -q inet6; then
        # ping primero; si la red bloquea ICMP, una conexión HTTPS de verdad
        if ping -6 -c 1 -W 3 2606:4700:4700::1111 >/dev/null 2>&1 || curl -6 -so /dev/null --max-time 4 https://one.one.one.one; then
            _doc ok "IPv6" "conectado"
        else
            _doc warn "IPv6" "la red da IPv6 pero no sale a internet: las páginas pueden tardar en abrir (revisa el router o desactiva IPv6 en esa red)"
        fi
    fi

    # Resizable BAR (ReBAR / Smart Access Memory): sin él, la CPU ve la memoria de la gráfica por una
    # ventana de 256 MB y algunos juegos pierden 5-15 % de FPS. Se lee de sysfs, sin despertar la NVIDIA.
    local g bar mem nombre
    for g in "$RIBBIT_ROOT"/sys/bus/pci/devices/*; do
        [[ $(cat "$g/class" 2>/dev/null) == 0x03* ]] || continue
        case $(cat "$g/vendor" 2>/dev/null) in
            0x1002) nombre=Radeon; mem=$(cat "$g/mem_info_vram_total" 2>/dev/null || echo 0) ;;
            0x10de) nombre=NVIDIA; mem=$((8 * 1024 ** 3)) ;;  # toda NVIDIA de juegos tiene más de 256 MB
            *) continue ;;
        esac
        ((mem > 1024 ** 3)) || continue   # gráficas integradas: no aplica
        # BAR prefetchable más grande (bandera 0x2000 en el tercer campo de «resource»)
        bar=$(awk '{ s = strtonum($1); e = strtonum($2); f = strtonum($3); if (and(f, 0x2000) && e > s && e - s + 1 > m) m = e - s + 1 } END { printf "%d", m }' "$g/resource" 2>/dev/null)
        [[ $bar =~ ^[0-9]+$ ]] && ((bar > 0)) || continue
        if ((bar <= 256 * 1024 ** 2)); then
            _doc warn "Resizable BAR" "apagado en la $nombre: actívalo en la BIOS (Above 4G Decoding y Re-Size BAR / Smart Access Memory) para más FPS"
        else
            _doc ok "Resizable BAR" "activo en la $nombre ($((bar / 1024 ** 2)) MB visibles)"
        fi
    done

    # Audio sin cortes: PipeWire necesita prioridad de tiempo real (rtkit)
    if systemctl is-active --quiet rtkit-daemon.service || pgrep -x rtkit-daemon >/dev/null; then _doc ok "Audio en tiempo real" "rtkit en marcha"
    else _doc warn "Audio en tiempo real" "rtkit no corre: el audio puede crujir con carga (sudo pacman -S rtkit)"; fi

    # Salud de los discos (SMART): avisa antes de que un SSD o disco falle. Necesita root:
    # sin «sudo ribbit doctor» se salta en silencio. Discos virtuales sin SMART tampoco se muestran.
    if command -v smartctl >/dev/null && { [ "$(id -u)" = 0 ] || sudo -n true 2>/dev/null; }; then
        local d sm
        for d in $(lsblk -dno NAME,TYPE 2>/dev/null | awk '$2=="disk"{print $1}'); do
            sm=$(sudo -n smartctl -H "/dev/$d" 2>/dev/null)
            if grep -qE 'test result: PASSED|Health Status: OK' <<<"$sm"; then _doc ok "Salud de $d" "sin fallas (SMART)"
            elif grep -qE 'test result: FAILED' <<<"$sm"; then _doc err "Salud de $d" "el disco reporta fallas: respalda tus archivos cuanto antes"; fi
        done
    fi

    # Mouse con sondeo de 4000-8000 Hz: cada movimiento despierta al compositor miles de veces por
    # segundo y sube la CPU (en un portátil, también el consumo). Se lee el intervalo del endpoint USB
    # de las interfaces HID de mouse (clase 03, protocolo 02): 125 us = 8000 Hz, 250 us = 4000 Hz.
    local itf ep us hz nom
    for itf in "$RIBBIT_ROOT"/sys/bus/usb/devices/*:*; do
        [[ $(cat "$itf/bInterfaceClass" 2>/dev/null) == 03 && $(cat "$itf/bInterfaceProtocol" 2>/dev/null) == 02 ]] || continue
        for ep in "$itf"/ep_8*; do
            us=$(sed -nE 's/^([0-9]+)us$/\1/p; s/^([0-9]+)ms$/\1000/p' "$ep/interval" 2>/dev/null)
            [[ -n $us ]] && ((us > 0 && us < 500)) || continue
            hz=$((1000000 / us))
            nom=$(cat "${itf%:*}/product" 2>/dev/null)
            _doc warn "Mouse a $hz Hz" "${nom:+$nom: }sube la CPU del escritorio; en su programa o botón, 1000-2000 Hz alcanza"
            break
        done
    done

    # Suspensión: con s2idle algunos portátiles se calientan en la mochila
    local ms
    ms=$(grep -oE '\[[a-z0-9]+\]' "$RIBBIT_ROOT/sys/power/mem_sleep" 2>/dev/null | tr -d '[]')
    case $ms in
        deep) _doc ok "Suspensión" "profunda (S3): casi no gasta batería" ;;
        s2idle) _doc ok "Suspensión" "moderna (s2idle): si el portátil se calienta cerrado, revisa la BIOS" ;;
        '') ;;
        *) _doc ok "Suspensión" "$ms" ;;
    esac

    # en la sesión en vivo no hay instantánea que listar ni disco propio: esos dos no aplican
    if ribbit_is_live; then _doc warn "grub-btrfsd" "no aplica (sesión en vivo)"
    elif ribbit_sin_btrfs; then _doc ok "grub-btrfsd" "no aplica (disco sin Btrfs: no hay puntos de restauración)"
    else _doc_activo grub-btrfsd.service "grub-btrfsd"; fi

    local yo
    yo=$(id -un)
    if pgrep -u "$yo" -f gnome-keyring-daemon >/dev/null; then _doc ok "Keyring" "gnome-keyring en marcha"
    else _doc warn "Keyring" "gnome-keyring no está en marcha (¿sin sesión gráfica?)"; fi

    if pgrep -u "$yo" -f xdg-desktop-portal >/dev/null; then _doc ok "Portales" "xdg-desktop-portal en marcha"
    else _doc warn "Portales" "xdg-desktop-portal no está en marcha (¿sin sesión gráfica?)"; fi

    local libre
    libre=$(df -B1 --output=avail "$RIBBIT_ROOT/" 2>/dev/null | tail -1 | tr -d ' ')
    if ribbit_is_live; then _doc warn "Espacio libre" "no aplica (sesión en vivo: / vive en la RAM)"
    elif [[ $libre =~ ^[0-9]+$ ]] && ((libre >= 10 * 1024 ** 3)); then _doc ok "Espacio libre" "$((libre / 1024 ** 3)) GB en /"
    else _doc err "Espacio libre" "menos de 10 GB en / (prueba ribbit clean)"; fi

    if ribbit_is_live; then _doc warn "Entrada EFI" "no aplica (sesión en vivo: se crea al instalar)"
    elif [[ ! -d $RIBBIT_ROOT/sys/firmware/efi ]]; then
        _doc warn "Entrada EFI" "el equipo no arrancó en modo UEFI"
    elif grep -Eq '^Boot[0-9A-Fa-f]{4}\*? AnuraOS([[:space:]]|$)' <<<"$(efibootmgr 2>/dev/null)"; then
        _doc ok "Entrada EFI" "AnuraOS está en el firmware"
    else
        _doc err "Entrada EFI" "el firmware perdió la entrada de AnuraOS: usa «Reparar el arranque» o ribbit boot-repair"
    fi

    # Seguridad de arranque (informativo: nunca bloquea ni devuelve error).
    # shellcheck source=secureboot.sh
    source "$RIBBIT_LIB/secureboot.sh"
    local sb_clave sb_texto firmas sin_firmar
    IFS=$'\t' read -r sb_clave sb_texto < <(_sb_estado)
    case $sb_clave in
        activo-*) _doc ok "Secure Boot" "$sb_clave: $sb_texto" ;;
        *) _doc warn "Secure Boot" "$sb_clave: $sb_texto" ;;
    esac
    firmas=$(_sb_archivos)
    if [[ -n $firmas ]]; then
        sin_firmar=$(grep -c $'\tsin-firmar$' <<<"$firmas")
        if ((sin_firmar == 0)); then _doc ok "Firmas de arranque" "$(wc -l <<<"$firmas") archivo(s) firmados con sbctl"
        else _doc warn "Firmas de arranque" "$sin_firmar archivo(s) sin firmar (sudo sbctl sign-all)"; fi
    fi

    if [[ -e $RIBBIT_ROOT/dev/tpmrm0 || -d $RIBBIT_ROOT/sys/class/tpm/tpm0 ]]; then
        _doc ok "TPM 2.0" "disponible"
    else
        _doc warn "TPM 2.0" "no detectado (/dev/tpmrm0 ausente)"
    fi

    local vendor=''
    [[ -r $RIBBIT_ROOT/sys/class/dmi/id/sys_vendor ]] && vendor=$(<"$RIBBIT_ROOT/sys/class/dmi/id/sys_vendor")
    if [[ $vendor == *ASUS* ]] && command -v asusctl >/dev/null && compgen -G "$RIBBIT_ROOT/sys/class/power_supply/BAT*" >/dev/null; then _doc_activo asusd.service "ASUS (asusd)"
    else _doc warn "ASUS (asusd)" "no aplica (no es un portátil ASUS)"; fi

    # Ajustes de Personalizar (services/Prefs.qml)
    local cfg=${XDG_STATE_HOME:-$HOME/.local/state}/anura/prefs.json
    if [[ ! -f $cfg ]]; then
        _doc ok "Ajustes de interfaz" "sin personalizar (se usan los de fábrica)"
    elif ! python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$cfg" 2>/dev/null; then
        _doc err "Ajustes de interfaz" "prefs.json está dañado: se usan los ajustes de fábrica (hay copia en prefs.json.danado)"
    else
        _doc ok "Ajustes de interfaz" "guardados correctamente"
    fi

    # Botones de ventana (− □ ×): el plugin hyprbars solo carga en el Hyprland con el que se compiló.
    # Si Arch subió Hyprland antes que anura-hyprbars, ventanas.lua pide compilarlo en el equipo.
    local hv pv hx hb hl hp l
    hv=$(hyprctl version -j 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin).get("version",""))' 2>/dev/null)
    pv=$(cat "$RIBBIT_ROOT/usr/share/anura/hyprbars-hyprland" 2>/dev/null)
    if [[ -n $hv && -n $pv ]]; then
        hl=${ANURA_HYPR_LIBS:-} hp=''
        for l in aquamarine hyprutils hyprgraphics hyprcursor hyprlang; do
            hp+=-$(sed -nE "s/^$l ([0-9]+\.[0-9]+).*/\1/p" "$RIBBIT_ROOT/usr/share/anura/hyprbars-build" 2>/dev/null)
        done
        hp=${hp#-}; hl=${hl:-$hp}
        hx=$(printf %s "${hv}_$hl" | od -An -tx1 | tr -d ' \n')
        hb=${XDG_DATA_HOME:-$HOME/.local/share}/anura/hyprbars/$hx
        if [[ $hv == "$pv" && $hl == "$hp" ]]; then _doc ok "Botones de ventana" "hyprbars del paquete, para Hyprland $hv"
        elif [[ -f $hb/hyprbars.so ]]; then _doc ok "Botones de ventana" "hyprbars compilado en este equipo para Hyprland $hv"
        elif [[ -e $hb.fallo ]]; then _doc err "Botones de ventana" "no se pudo compilar hyprbars para Hyprland $hv: prueba «anura-hyprbars-local $hx» o actualiza el sistema"
        else _doc warn "Botones de ventana" "compilando hyprbars para Hyprland $hv (el paquete es para $pv)"; fi
    fi

    local steam=${RIBBIT_STEAM:-$HOME/.local/share/Steam}
    if [[ -z $dgpu ]]; then
        _doc warn "Steam" "no aplica (no hay NVIDIA)"
    elif [[ ! -d $steam/userdata ]]; then
        _doc ok "Steam" "sin juegos de Steam que revisar"
    else
        local faltan
        faltan=$(python3 "$(ribbit_dgpu_py)" "$steam" --check 2>/dev/null) || faltan='?'
        if [[ $faltan == 0 ]]; then _doc ok "Steam" "todos los juegos usan la NVIDIA"
        else _doc warn "Steam" "$faltan juego(s) sin la NVIDIA: cierra Steam y ejecuta ribbit steam dgpu"; fi
    fi

    # bibliotecas de Steam en un disco de Windows (NTFS): Proton falla con permisos y nombres
    local vdf=${RIBBIT_STEAM:-$HOME/.local/share/Steam}/steamapps/libraryfolders.vdf lib fs malas=()
    if [[ -f $vdf ]]; then
        while read -r lib; do
            [[ -d $lib ]] || continue
            fs=$(findmnt -n -o FSTYPE -T "$lib" 2>/dev/null)
            [[ $fs == ntfs* || $fs == fuseblk ]] && malas+=("$lib")
        done < <(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"/\1/p' "$vdf")
        if ((${#malas[@]})); then _doc warn "Biblioteca de Steam" "en disco de Windows (${malas[0]}): los juegos con Proton pueden fallar; muévela a un disco Linux"
        else _doc ok "Biblioteca de Steam" "en disco Linux"; fi
    fi

    ((_DOC_ROJOS == 0))
}
