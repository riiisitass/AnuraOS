#!/bin/sh
# Instala el tema de GRUB Liquid Glass: copia el tema, genera las fuentes Inter
# en .pf2, lo activa en /etc/default/grub y regenera grub.cfg. Requiere root.
set -e
src=$(cd "$(dirname "$0")" && pwd)
dst=/boot/grub/themes/ranitax-glass
inter=/usr/share/fonts/inter/InterVariable.ttf
[ -f "$inter" ] || inter=$(fc-match -f '%{file}' Inter)
mkdir -p "$dst"
cp -r "$src"/fondo.png "$src"/logo.png "$src"/*_*.png "$src"/icons "$src"/theme.txt "$dst"/
# GRUB nombra cada fuente «familia estilo tamaño»: Inter Regular 16, Inter Bold 26…
for s in 13 14 16; do grub-mkfont -s $s -n Inter -o "$dst/inter-$s.pf2" "$inter" 2>/dev/null; done
for s in 16 26; do grub-mkfont -s $s -b -n Inter -o "$dst/inter-bold-$s.pf2" "$inter" 2>/dev/null; done
if grep -q '^GRUB_THEME=' /etc/default/grub; then
    sed -i "s|^GRUB_THEME=.*|GRUB_THEME=\"$dst/theme.txt\"|" /etc/default/grub
else
    echo "GRUB_THEME=\"$dst/theme.txt\"" >> /etc/default/grub
fi
sed -i 's|^#\?GRUB_GFXMODE=.*|GRUB_GFXMODE=auto|' /etc/default/grub
grub-mkconfig -o /boot/grub/grub.cfg
