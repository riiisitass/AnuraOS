# shellcheck shell=bash
# ribbit ia estado [--tsv] | recomendar [--tsv] | instalar [--progreso] | quitar
# Asistente con IA local: el motor (Ollama) se instala solo si se pide, según la gráfica. Los modelos
# los baja cada usuario con anura-ia (en su carpeta), así la ISO no crece ni hace falta root para ellos.

# Variantes de Ollama en [extra]: la que corresponde a la gráfica.
IA_PAQUETES=(ollama ollama-cuda ollama-vulkan ollama-rocm)

# Memoria total en GiB (entero, redondeado hacia abajo).
_ia_ram_gb() {
    awk '/^MemTotal:/ { printf "%d", $2 / 1048576 }' "$RIBBIT_ROOT/proc/meminfo" 2>/dev/null || echo 0
}

# Fabricante de la gráfica más capaz: nvidia > amd > intel > ninguna.
_ia_gpu() {
    local d v hay=""
    for d in "$RIBBIT_ROOT"/sys/bus/pci/devices/*; do
        [[ -r $d/vendor && -r $d/class && $(<"$d/class") == 0x03* ]] || continue
        v=$(<"$d/vendor")
        case $v in
            0x10de) echo nvidia; return ;;
            0x1002) hay=amd ;;
            0x8086) [[ -z $hay ]] && hay=intel ;;
        esac
    done
    echo "${hay:-ninguna}"
}

# Memoria de video dedicada en GiB (0 si no se sabe o es integrada).
_ia_vram_gb() {
    local gpu=$1 f mb=0
    if [[ $gpu == nvidia ]] && command -v nvidia-smi >/dev/null; then
        mb=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -dc 0-9)
        echo $(( ${mb:-0} / 1024 ))
        return
    fi
    for f in "$RIBBIT_ROOT"/sys/class/drm/card*/device/mem_info_vram_total; do
        [[ -r $f ]] || continue
        local b
        b=$(<"$f")
        # las integradas reservan poca: solo cuenta desde 2 GiB
        (( b >= 2147483648 )) && { echo $(( b / 1073741824 )); return; }
    done
    echo 0
}

# Paquete de Ollama para esta gráfica.
# En la sesión en vivo siempre el de procesador: ollama-cuda arrastra cuda (~6 GB), que ahí iría a la memoria.
_ia_paquete() {
    ribbit_is_live && { echo ollama; return; }
    case $1 in
        nvidia) echo ollama-cuda ;;
        amd | intel) echo ollama-vulkan ;;
        *) echo ollama ;;
    esac
}

# Modelo según el equipo (familia Qwen2.5, licencia Apache-2.0, buen español):
#   < 4 GiB de RAM: ninguno (no alcanza)  ·  4–5: 0.5b  ·  6–15: 1.5b  ·  16 o más (o 6 GiB de VRAM): 7b
# El 0.5b se equivoca seguido (en las pruebas propuso «sudo halt» para bloquear la pantalla): solo
# donde no cabe otro, y la interfaz avisa que hay que revisar los comandos.
# Salida: modelo<TAB>tamaño aproximado en GB<TAB>motivo
_ia_recomendar() {
    local ram=$1 vram=$2
    if (( ram < 4 )); then
        printf 'ninguno\t0\tCon %s GB de memoria el asistente iría muy lento: mejor no instalarlo.\n' "$ram"
    # el 7b ocupa casi 5 GB: si no cabe entero en la gráfica, corre en el procesador y tarda demasiado
    elif (( vram >= 6 )) && ! ribbit_is_live; then
        printf 'qwen2.5:7b\t4.7\tTu equipo da para el modelo grande: respuestas más completas.\n'
    elif (( ram >= 6 )) && ribbit_is_live; then
        printf 'qwen2.5:1.5b\t1.0\tSesión en vivo: el modelo se guarda en la memoria, así que va el liviano. Instalado, tu equipo da para más.\n'
    elif (( ram >= 6 )); then
        printf 'qwen2.5:1.5b\t1.0\tEquilibrado para %s GB de memoria: rápido y útil.\n' "$ram"
    else
        printf 'qwen2.5:0.5b\t0.4\tEl más liviano: con %s GB de memoria es el que corre bien, pero se equivoca más.\n' "$ram"
    fi
}

# Espacio que ocupa instalar cada variante (MB), con la descarga en la caché de pacman: ollama-cuda arrastra
# cuda (~6 GB instalado).
_ia_necesita_mb() {
    case $1 in
        ollama-cuda) echo 9000 ;;
        ollama-vulkan) echo 400 ;;
        *) echo 300 ;;
    esac
}

# MB libres en la raíz. En el live es el overlay en memoria (cow_spacesize): llenarlo deja al sistema sin
# memoria ni espacio y NetworkManager ya no puede guardar ni activar conexiones.
# En el live ese overlay comparte la memoria con los programas: cuenta también lo que de verdad queda libre
# (MemAvailable), menos 2 GB para el escritorio y el modelo cargado.
_ia_libre_mb() {
    local disco mem
    disco=${RIBBIT_IA_LIBRE_MB:-$(df -Pm "$RIBBIT_ROOT/" 2>/dev/null | awk 'NR == 2 { print $4 }')}
    if ribbit_is_live; then
        mem=$(awk '/^MemAvailable:/ { printf "%d", $2 / 1024 - 2048 }' "$RIBBIT_ROOT/proc/meminfo" 2>/dev/null)
        if [[ $mem =~ ^-?[0-9]+$ ]] && { [[ ! $disco =~ ^[0-9]+$ ]] || ((mem < disco)); }; then
            disco=$(( mem < 0 ? 0 : mem ))
        fi
    fi
    echo "$disco"
}

# Variante de Ollama instalada (vacío si ninguna).
_ia_instalado() {
    local p
    for p in "${IA_PAQUETES[@]}"; do
        pacman -Q "$p" &>/dev/null && { echo "$p"; return; }
    done
}

cmd_ia() {
    local orden=${1:-estado}
    (($#)) && shift
    local tsv=0 progreso=0 a
    for a in "$@"; do
        case $a in
            --tsv) tsv=1 ;;
            --progreso) progreso=1 ;;
            *) ribbit_say err "Opción desconocida: $a"; exit 2 ;;
        esac
    done
    local ram gpu vram rec
    ram=$(_ia_ram_gb)
    gpu=$(_ia_gpu)
    vram=$(_ia_vram_gb "$gpu")
    rec=$(_ia_recomendar "$ram" "$vram")

    case $orden in
        recomendar)
            if ((tsv)); then printf 'modelo\t%s\n' "$rec"; else
                IFS=$'\t' read -r m t motivo <<<"$rec"
                ribbit_say info "Modelo recomendado: $m (~$t GB). $motivo"
            fi ;;
        estado)
            local inst
            inst=$(_ia_instalado)
            if ((tsv)); then
                printf 'campo\tmotor\t%s\n' "${inst:-}"
                printf 'campo\tpaquete\t%s\n' "$(_ia_paquete "$gpu")"
                printf 'campo\tram\t%s\n' "$ram"
                printf 'campo\tgpu\t%s\n' "$gpu"
                printf 'campo\tvram\t%s\n' "$vram"
                printf 'modelo\t%s\n' "$rec"
            else
                ribbit_say info "Motor: ${inst:-no instalado} · memoria: $ram GB · gráfica: $gpu (${vram} GB de video)"
                IFS=$'\t' read -r m t motivo <<<"$rec"
                ribbit_say info "Modelo recomendado: $m (~$t GB). $motivo"
            fi ;;
        instalar)
            local reexec=(instalar)
            ((progreso)) && reexec+=(--progreso)
            ribbit_need_root "${reexec[@]}"
            # shellcheck disable=SC2034  # la leen ribbit_paso y compañía (common.sh)
            RIBBIT_PROGRESO=$progreso
            local paquete inst
            paquete=$(_ia_paquete "$gpu")
            inst=$(_ia_instalado)
            if [[ $inst == "$paquete" ]]; then
                ((progreso)) && ribbit_tsv fin ok "El motor ya está instalado ($paquete)." || ribbit_say ok "El motor ya está instalado ($paquete)."
                return 0
            fi
            local libre necesita
            libre=$(_ia_libre_mb)
            necesita=$(_ia_necesita_mb "$paquete")
            # en el live todo se escribe en la memoria: se deja 1 GB más para que el sistema siga en pie
            ribbit_is_live && necesita=$((necesita + 1024))
            if [[ $libre =~ ^[0-9]+$ ]] && ((libre < necesita)); then
                if ribbit_is_live; then
                    ribbit_paso_die "Sesión en vivo: el motor ($paquete) necesita unos $((necesita / 1024 + 1)) GB y en la memoria quedan $((libre / 1024)) GB. Instala AnuraOS para usar el asistente."
                fi
                ribbit_paso_die "No hay espacio: el motor ($paquete) necesita unos $((necesita / 1024 + 1)) GB y quedan $((libre / 1024)) GB libres. Libera espacio con: ribbit clean"
            fi
            ribbit_soltar_pacman >&2 || ribbit_paso_die "Hay otra instalación en curso: espera a que termine."
            ribbit_paso red "Comprobando la conexión…"
            ribbit_has_network || ribbit_paso_die "Sin conexión a internet: hace falta para bajar el motor (una sola vez)."
            # otra variante instalada: se cambia (Ollama no admite dos a la vez). pacman escribe en stderr
            # para no ensuciar las líneas TSV de --progreso
            if [[ -n $inst ]]; then
                # primero se baja el nuevo: con internet cortado a la mitad, el equipo quedaba sin ninguno
                if ! ribbit_is_live; then
                    ribbit_paso bajar "Descargando $paquete…"
                    pacman -Sw --noconfirm "$paquete" >&2 || ribbit_paso_die "No se pudo descargar $paquete. El motor actual sigue instalado."
                fi
                ribbit_paso quitar "Quitando $inst…"
                pacman -Rns --noconfirm "$inst" >&2 || ribbit_paso_die "No se pudo quitar $inst."
            fi
            # el live no trae listas de paquetes (archiso las borra al armar la ISO): sin leerlas, pacman no
            # encuentra ollama. Ahí se leen antes; no se actualiza el resto porque todo iría a la memoria.
            if ribbit_is_live; then
                ribbit_paso listas "Leyendo la lista de paquetes…"
                timeout -k 10 "${RIBBIT_SYNC_TIMEOUT:-120}" pacman -Sy >&2 ||
                    ribbit_paso_die "No se pudo leer la lista de paquetes: revisa la conexión e inténtalo de nuevo."
            fi
            ribbit_paso instalar "Instalando $paquete…"
            if ! pacman -S --needed --noconfirm "$paquete" >&2; then
                ribbit_is_live && ribbit_paso_die "pacman no pudo instalar $paquete."
                # instalado con listas viejas (el paquete ya no está en los espejos): se pone al día todo junto,
                # nunca solo la lista (actualización parcial)
                ribbit_paso instalar "Poniendo al día el sistema e instalando $paquete…"
                ribbit_al_dia "$paquete" >&2 ||
                    ribbit_paso_die "pacman no pudo instalar $paquete. Prueba con: ribbit update"
            fi
            # sin servicio de sistema: anura-ia lo levanta como usuario solo mientras se usa
            systemctl disable --now ollama.service &>/dev/null || true
            if ((progreso)); then
                ribbit_tsv fin ok "Motor de IA instalado ($paquete)."
            else
                ribbit_say ok "Motor de IA instalado ($paquete). Los modelos se bajan desde el asistente."
            fi
            ;;
        quitar)
            ribbit_need_root quitar
            local inst
            inst=$(_ia_instalado)
            [[ -n $inst ]] || { ribbit_say ok "El motor de IA no está instalado."; return 0; }
            ribbit_soltar_pacman || ribbit_die "Hay otra instalación en curso: espera a que termine."
            pacman -Rns --noconfirm "$inst" || ribbit_die "No se pudo quitar $inst."
            ribbit_say ok "Motor de IA quitado. Los modelos de cada usuario quedan en ~/.ollama (bórralos desde el asistente)."
            ;;
        *)
            ribbit_say err "Uso: ribbit ia estado|recomendar [--tsv] | instalar | quitar"
            exit 2 ;;
    esac
}
