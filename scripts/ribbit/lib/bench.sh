# shellcheck shell=bash
# ribbit bench: prueba rápida (~15 s) del equipo, con un resumen para compartir

cmd_bench() {
    (($#)) && { ribbit_say err "ribbit bench no lleva argumentos."; exit 2; }
    local boot ram total disco_w disco_r gpu f
    boot=$(systemd-analyze 2>/dev/null | sed -n 's/.*= *\([0-9.]*min \)\?\([0-9.]*s\).*/\1\2/p' | head -1)
    read -r total ram < <(free -m | awk '/^Mem:/{print $2, $3}')
    f=$(mktemp -p "${XDG_CACHE_HOME:-$HOME/.cache}" ribbit-bench.XXXX)
    disco_w=$(LC_ALL=C dd if=/dev/zero of="$f" bs=1M count=256 oflag=direct conv=fsync 2>&1 | awk '/copied/{print $(NF-1), $NF}')
    disco_r=$(LC_ALL=C dd if="$f" of=/dev/null bs=1M iflag=direct 2>&1 | awk '/copied/{print $(NF-1), $NF}')
    rm -f "$f"
    gpu=$(vulkaninfo --summary 2>/dev/null | sed -n 's/^[[:space:]]*deviceName[[:space:]]*= *//p' | grep -v -i llvmpipe | head -1)
    [[ -z $gpu ]] && gpu="sin Vulkan por hardware (dibuja la CPU)"

    printf '\n  RanitaxOS · prueba rápida\n  ─────────────────────────────\n'
    printf '  Arranque       %s\n' "${boot:-—}"
    printf '  RAM en uso     %s de %s MB\n' "${ram:-?}" "${total:-?}"
    printf '  Disco escribe  %s\n' "${disco_w:-—}"
    printf '  Disco lee      %s\n' "${disco_r:-—}"
    printf '  Gráfica        %s\n' "$gpu"
    printf '  Kernel         %s\n\n' "$(uname -r)"
}
