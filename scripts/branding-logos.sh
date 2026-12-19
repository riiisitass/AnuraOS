#!/usr/bin/env bash
# branding-logos.sh: genera los PNG del símbolo de AnuraOS (5B «Salto asimétrico») a partir de
# assets/branding/anura-logo-{display,sm}.svg. Necesita rsvg-convert (librsvg).
#
#   scripts/branding-logos.sh
#
# Baldosas con el degradado firma (#6366F1 → #A855F7) para el arranque, GRUB y Calamares;
# símbolo suelto en blanco para los avatares de SDDM y Calamares, el ícono de GRUB y el bloqueo.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
cd "$repo"
command -v rsvg-convert >/dev/null || { echo "Falta rsvg-convert (paquete librsvg)" >&2; exit 1; }

# el contenido de cada SVG aprobado (el <g> con su traslado óptico), con la tinta pedida
glyph() {   # glyph <display|sm> <color>
    sed -n '/<g /,/<\/g>/p' "assets/branding/anura-logo-$1.svg" | sed "s/currentColor/$2/"
}

# una sola pieza del símbolo Display (mismo <g>, mismo traslado y viewBox: las tres encajan exactas)
#   ola-sup: la ola de arriba a la izquierda · ola-inf: la de abajo · gota: el círculo
part() {   # part <ola-sup|ola-inf|gota> <color>
    local sel
    case $1 in
        ola-sup) sel='/<path d="M 9\.2 36\.6/p' ;;
        ola-inf) sel='/<path d="M 52\.4 33\.4/p' ;;
        gota)    sel='/<circle /p' ;;
    esac
    { sed -n '/<g /p' assets/branding/anura-logo-display.svg
      sed -n "$sel" assets/branding/anura-logo-display.svg
      echo '  </g>'; } | sed "s/currentColor/$2/"
}

# render <salida.png> <tamaño> <cuerpo svg>
render() {
    printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %s %s" width="%s" height="%s">%s</svg>' \
        "$2" "$2" "$2" "$2" "$3" | rsvg-convert -w "$2" -h "$2" -o "$1"
    echo "  $1 ($2 px)"
}

defs='<defs>
  <linearGradient id="firma" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#6366F1"/><stop offset="1" stop-color="#A855F7"/></linearGradient>
  <filter id="brillo" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="18"/></filter>
  <filter id="sombra" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="3"/></filter>
  <filter id="sombra-chica" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="1.6"/></filter>
</defs>'

# tile <tamaño lienzo> <lado baldosa> <radio> <halo: brillo|sombra|nada> [vacia: sin símbolo]
tile() {
    local s=$1 t=$2 r=$3 halo=$4 o l k g
    if [ "${5:-}" = vacia ]; then g=""; else g=$(glyph display '#FFFFFF'); fi
    o=$(( (s - t) / 2 ))
    l=$(( t * 64 / 100 ))                 # el símbolo ocupa el 64 % de la baldosa
    k=$(awk "BEGIN{print $l/64}")
    local x=$(( (s - l) / 2 ))
    local fondo=""
    case $halo in
        brillo) fondo="<rect x=\"$o\" y=\"$o\" width=\"$t\" height=\"$t\" rx=\"$r\" fill=\"#7C5CF5\" opacity=\"0.55\" filter=\"url(#brillo)\"/>" ;;
        sombra) fondo="<rect x=\"$o\" y=\"$((o + 2))\" width=\"$t\" height=\"$t\" rx=\"$r\" fill=\"#000000\" opacity=\"0.35\" filter=\"url(#sombra)\"/>" ;;
    esac
    printf '%s%s<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="url(#firma)"/><rect x="%s.5" y="%s.5" width="%s" height="%s" rx="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.22"/><g transform="translate(%s %s) scale(%s)">%s</g>' \
        "$defs" "$fondo" "$o" "$o" "$t" "$t" "$r" "$o" "$o" "$((t - 1))" "$((t - 1))" "$r" "$x" "$x" "$k" "$g"
}

# suelto <tamaño lienzo> <lado símbolo> <display|sm> <con sombra: 0|1> [color]
suelto() {
    local s=$1 l=$2 v=$3 sh=$4 col=${5:-#FFFFFF} k x
    k=$(awk "BEGIN{print $l/64}")
    x=$(( (s - l) / 2 ))
    local sombra=""
    [ "$sh" = 1 ] && sombra="<g transform=\"translate($x $((x + 2))) scale($k)\" opacity=\"0.45\" filter=\"url(#sombra-chica)\">$(glyph "$v" '#000000')</g>"
    printf '%s%s<g transform="translate(%s %s) scale(%s)">%s</g>' "$defs" "$sombra" "$x" "$x" "$k" "$(glyph "$v" "$col")"
}

echo "» Baldosas"
render system/plymouth/ranitax-glass/logo.png 272 "$(tile 272 152 38 brillo)"
render system/grub/ranitax-glass/logo.png 148 "$(tile 148 132 32 sombra)"
render system/calamares/branding/ranitax-glass/logo.png 256 "$(tile 256 256 58 nada)"

echo "» Símbolo suelto"
render system/sddm/ranitax-glass/rana.png 128 "$(suelto 128 120 display 0)"
render system/calamares/branding/ranitax-glass/rana.png 128 "$(suelto 128 120 display 0)"
render system/grub/ranitax-glass/icons/ranitax.png 24 "$(suelto 24 24 sm 0)"
# bloqueo (hyprlock y la cortina del shell): de noche con sombra suave, de día sin halo
render shell/assets/anura-bloqueo-noche.png 128 "$(suelto 128 96 display 1)"
render shell/assets/anura-bloqueo-dia.png 128 "$(suelto 128 96 display 0 '#11151E')"

echo "» Piezas del símbolo (logo animado del shell y de Plymouth)"
for pz in ola-sup ola-inf gota; do
    for tinta in blanco:#FFFFFF tinta:#11151E; do
        f="shell/assets/anura-part-$pz-${tinta%%:*}.svg"
        { echo '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">'
          part "$pz" "${tinta#*:}"
          echo '</svg>'; } > "$f"
        echo "  $f"
    done
done
# Plymouth: la baldosa sin símbolo y cada pieza en blanco, en el mismo lienzo de 272 px que logo.png,
# para que el script las anime y terminen exactamente donde está el símbolo de la baldosa
render system/plymouth/ranitax-glass/logo-base.png 272 "$(tile 272 152 38 brillo vacia)"
for pz in ola-sup ola-inf gota; do
    l=$(( 152 * 64 / 100 )); k=$(awk "BEGIN{print $l/64}"); x=$(( (272 - l) / 2 ))
    render "system/plymouth/ranitax-glass/logo-$pz.png" 272 "<g transform=\"translate($x $x) scale($k)\">$(part "$pz" '#FFFFFF')</g>"
done
