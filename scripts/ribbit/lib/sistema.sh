# shellcheck shell=bash
# ribbit dns / mitigaciones: ajustes del sistema que Personalizar cambia con pkexec.

# DNS de systemd-resolved (con caché propia). «auto» vuelve a los que entrega la red (router o DHCP).
_DNS_DIR=$RIBBIT_ROOT/etc/systemd/resolved.conf.d
_DNS_FILE=$_DNS_DIR/50-anura-dns.conf

_dns_servidores() {  # <nombre> → servidores con su nombre TLS (DNS sobre TLS oportunista: cae a normal si la red lo bloquea)
    case $1 in
        cloudflare) echo '1.1.1.1#cloudflare-dns.com 1.0.0.1#cloudflare-dns.com 2606:4700:4700::1111#cloudflare-dns.com 2606:4700:4700::1001#cloudflare-dns.com' ;;
        google) echo '8.8.8.8#dns.google 8.8.4.4#dns.google 2001:4860:4860::8888#dns.google 2001:4860:4860::8844#dns.google' ;;
        quad9) echo '9.9.9.9#dns.quad9.net 149.112.112.112#dns.quad9.net 2620:fe::fe#dns.quad9.net 2620:fe::9#dns.quad9.net' ;;
        # AdGuard: además bloquea anuncios y rastreadores en todo el sistema (apps y juegos incluidos)
        adguard) echo '94.140.14.14#dns.adguard-dns.com 94.140.15.15#dns.adguard-dns.com 2a10:50c0::ad1:ff#dns.adguard-dns.com 2a10:50c0::ad2:ff#dns.adguard-dns.com' ;;
        *) return 1 ;;
    esac
}

cmd_dns() {
    local modo=${1:-}
    if [[ -z $modo ]]; then
        if [[ -f $_DNS_FILE ]]; then sed -n 's/^# ribbit: //p' "$_DNS_FILE"; else echo auto; fi
        return
    fi
    if [[ $modo != auto ]] && ! _dns_servidores "$modo" >/dev/null; then
        ribbit_say err "Uso: ribbit dns [auto|cloudflare|google|quad9|adguard]"
        exit 2
    fi
    ribbit_need_root "$modo"
    if [[ $modo == auto ]]; then
        rm -f -- "$_DNS_FILE"
    else
        install -d "$_DNS_DIR"
        cat > "$_DNS_FILE" <<CONF
# ribbit: $modo
# Lo escribe AnuraOS (Personalizar › Modos). Para volver a los DNS de la red: ribbit dns auto
[Resolve]
DNS=$(_dns_servidores "$modo")
Domains=~.
DNSOverTLS=opportunistic
Cache=yes
CONF
    fi
    if [[ ${RIBBIT_NO_ROOT:-0} != 1 ]]; then
        systemctl restart systemd-resolved.service 2>/dev/null ||
            ribbit_die "Se guardó, pero el servicio de DNS no respondió: se aplicará al reiniciar el equipo."
    fi
    ribbit_say ok "DNS: $modo."
}

# Entrar sin escribir la contraseña. El instalador lo deja en /etc/sddm.conf, que manda sobre sddm.conf.d: se quita de
# ahí y queda en un archivo propio.
_AUTO_FILE=$RIBBIT_ROOT/etc/sddm.conf.d/20-anura-inicio.conf
cmd_autologin() {
    local modo=${1:-} viejo=$RIBBIT_ROOT/etc/sddm.conf u
    if [[ -z $modo ]]; then
        if grep -qsE '^User=.' "$viejo" "$_AUTO_FILE"; then echo on; else echo off; fi
        return
    fi
    [[ $modo == on || $modo == off ]] || { ribbit_say err "Uso: ribbit autologin [on|off]"; exit 2; }
    ribbit_is_live && ribbit_die "La sesión de prueba ya entra sola: se configura en el sistema instalado."
    ribbit_need_root "$modo"
    if [[ $modo == on ]]; then
        u=${SUDO_USER:-}; [[ -n ${PKEXEC_UID:-} ]] && u=$(id -un "$PKEXEC_UID" 2>/dev/null)
        [[ -n $u && $u != root ]] || ribbit_die "No se sabe para qué cuenta activarlo: ejecútalo con tu cuenta."
        install -d "${_AUTO_FILE%/*}" && printf '# Lo escribe AnuraOS (Personalizar › Bloqueo)\n[Autologin]\nUser=%s\nSession=anura\n' "$u" > "$_AUTO_FILE" ||
            ribbit_die "No se pudo guardar el cambio."
    else
        rm -f -- "$_AUTO_FILE"
    fi
    [[ -f $viejo ]] && sed -i '/^\[Autologin\]/,/^\[/{/^\(User\|Session\)=/d}' "$viejo"
    ribbit_say ok "Inicio de sesión automático: $modo."
}

# Mitigaciones de Spectre, Meltdown y compañía: apagarlas da 2-10 % más en CPU antiguas a cambio de
# seguridad. Solo para equipos de juego que no corren código ajeno; se aplica al reiniciar.
cmd_mitigaciones() {
    local modo=${1:-} g=$RIBBIT_ROOT/etc/default/grub
    if [[ -z $modo ]]; then
        # lo guardado para el próximo arranque: con /proc/cmdline, el cambio parecía perdido hasta reiniciar
        if grep -qE '^GRUB_CMDLINE_LINUX(_DEFAULT)?=.*mitigations=off' "$g" 2>/dev/null; then echo off; else echo on; fi
        return
    fi
    [[ $modo == on || $modo == off ]] || { ribbit_say err "Uso: ribbit mitigaciones [on|off]"; exit 2; }
    ribbit_is_live && ribbit_die "No disponible en la sesión en vivo: instala AnuraOS para usarlo."
    [[ -f $g ]] || ribbit_die "No encuentro $g."
    ribbit_need_root "$modo"
    local antes; antes=$(mktemp) || ribbit_die "No se pudo guardar una copia de $g."
    cp -- "$g" "$antes"
    sed -i -E 's/mitigations=off ?//g' "$g"
    if [[ $modo == off ]]; then
        sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=[\"'])/\\1mitigations=off /" "$g"
    fi
    if [[ ${RIBBIT_NO_ROOT:-0} != 1 ]]; then
        # si falla se deshace: el archivo cambiado se habría aplicado solo con la próxima actualización del kernel
        if ! ribbit_grub_mkconfig >/dev/null 2>&1; then
            cat -- "$antes" > "$g"; rm -f -- "$antes"
            ribbit_die "grub-mkconfig falló; el cambio no quedó aplicado."
        fi
    fi
    rm -f -- "$antes"
    if [[ $modo == off ]]; then ribbit_say ok "Rendimiento extremo listo: se aplica al reiniciar (protecciones del procesador apagadas)."
    else ribbit_say ok "Protecciones del procesador activas otra vez al reiniciar."; fi
}
