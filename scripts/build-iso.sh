#!/usr/bin/env bash
# AnuraOS v2: construye la ISO con mkarchiso a partir de iso/profile.
# Uso (dentro de WSL, como builder):  [FAST=1] bash scripts/build-iso.sh
#
# 1. Arma el paquete anura-glass (iso/anura-glass) con el shell, Hyprland, configs y temas de este repo.
# 2. Crea [anura] en /srv/anura-repo: los paquetes de pkgs/ (scripts/build-repo.sh los deja en /srv/anura-pkgs:
#    ajustes, instalador, llavero, hyprbars y los de AUR) más anura-glass y ribbit, firmado con la misma llave.
# 3. mkarchiso sobre una copia del perfil; la ISO queda en out/ (reemplaza a la anterior), con .sha256 y .sig.
set -euo pipefail

cd "$(dirname "$0")/.."

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }
die() { printf '\e[1;31mError:\e[0m %s\n' "$*" >&2; exit 1; }

TEST=${TEST:-0}
KIND="release"; ((TEST)) && KIND="test"
WORK=${ANURA_WORK:-/srv/anura-iso/$KIND}
PKGREPO=/srv/anura-pkgs
REPO=/srv/anura-repo
TREPO=/srv/anura-testing-repo
RDIR="$HOME/.anura"

[[ $WORK == /* && $WORK != / ]] || die "ANURA_WORK debe ser una ruta absoluta: $WORK"
[[ -f $PKGREPO/anura.db.tar.gz ]] || die "Faltan los paquetes de pkgs/ en $PKGREPO: ejecuta antes scripts/build-repo.sh"
if ((TEST)); then
    [[ -f $TREPO/anura-testing.db.tar.gz ]] || die "Falta [anura-testing]: ejecuta antes scripts/build-repo.sh --testing"
fi

# Borra una carpeta de trabajo de mkarchiso sin cruzar nunca a otro sistema de archivos. Un build interrumpido
# deja /dev, /proc y /sys montados dentro (pacstrap): un rm -rf normal entra en ellos y borra nodos del /dev real.
clean_dir() {  # <carpeta>
    local d=$1 m
    [[ -e $d ]] || return 0
    while read -r m; do
        sudo umount -- "$m" 2>/dev/null || sudo umount -l -- "$m"
    done < <(findmnt -rn -o TARGET | grep -F -- "$d/" | sort -r)
    if grep -qF -- "$d/" <<<"$(findmnt -rn -o TARGET)"; then      # sin tubería: con pipefail, grep -q la corta y parecía desmontado
        die "Siguen montados sistemas de archivos dentro de $d; desmóntalos antes de construir."
    fi
    sudo rm -rf --one-file-system -- "$d"
}

# Inserta un bloque de repositorio justo antes de [core].
add_repo() {  # <pacman.conf> <nombre> <servidor>
    local tmp
    tmp=$(mktemp)
    awk -v n="$2" -v s="$3" '/^\[core\]$/ && !done { print "[" n "]"; print "SigLevel = Required"; print "Server = " s; print ""; done=1 } { print }' "$1" > "$tmp"
    mv "$tmp" "$1"
}


# ── 1. Paquete anura-glass ──
FPR=$(<keys/FINGERPRINT)
export GNUPGHOME="$RDIR/gnupg"
sudo install -d -o "$USER" -g "$USER" "$WORK"
PKGD=$WORK/pkg
rm -rf -- "$PKGD"; mkdir -p "$PKGD"
cp iso/anura-glass/PKGBUILD "$PKGD/"
R=$PKGD/root
msg "Armando anura-glass"
install -d "$R/usr/share/anura-glass" "$R/usr/bin" "$R/etc/skel/.config"
cp -r shell assets "$R/usr/share/anura-glass/"
# shaders del shell (Fusión Anura): Qt 6 carga el .qsb compilado, no el GLSL (paquete qt6-shadertools)
QSB=/usr/lib/qt6/bin/qsb
[[ -x $QSB ]] || die "Falta qsb para compilar los shaders del shell: sudo pacman -S qt6-shadertools"
for f in shell/shaders/*.frag; do
    "$QSB" --qt6 -o "$R/usr/share/anura-glass/$f.qsb" "$f" || die "No compila el shader $f"
done
git describe --always --dirty > "$R/usr/share/anura-glass/version"
install -d "$R/usr/share/anura-glass/bash"
cp config/bash/* "$R/usr/share/anura-glass/bash/"
install -Dm644 config/zsh/zshrc "$R/usr/share/anura-glass/zsh/.zshrc"
install -Dm644 config/zsh/_ribbit "$R/usr/share/anura-glass/zsh/functions/_ribbit"
cp -r hypr "$R/etc/skel/.config/hypr"
install -Dm644 config/kitty/kitty.conf "$R/etc/skel/.config/kitty/kitty.conf"
# paletas clara y oscura: el shell las enlaza en ~/.config/kitty (services/GtkSync.qml)
install -Dm644 -t "$R/usr/share/anura-glass/kitty/" config/kitty/*.auto.conf
# clic derecho de Archivos: terminal aquí, fondo de pantalla, comprimir, extraer y SHA-256
install -Dm644 config/thunar/uca.xml "$R/etc/skel/.config/Thunar/uca.xml"
install -d "$R/usr/share/anura-glass/fastfetch"; cp config/fastfetch/* "$R/usr/share/anura-glass/fastfetch/"
install -Dm644 config/fastfetch/config.jsonc "$R/etc/skel/.config/fastfetch/config.jsonc"
# configs de apps (tema Kvantum y qt6ct, MangoHud, Heroic, Lutris y apps por defecto)
for c in Kvantum qt6ct MangoHud heroic lutris mimeapps.list; do cp -r "config/$c" "$R/etc/skel/.config/"; done
# sumas de todas las versiones de estos archivos en el historial: anura-config sabe así cuáles no editó el usuario
git rev-list --objects HEAD -- hypr config | awk 'NF > 1 { print $1 }' | git cat-file --batch-check='%(objecttype) %(objectname)' \
    | awk '$1 == "blob" { print $2 }' | sort -u | while read -r b; do git cat-file blob "$b" | sha256sum | cut -d' ' -f1; done \
    | sort -u > "$R/usr/share/anura-glass/config-base.sha256"
[[ $(wc -l < "$R/usr/share/anura-glass/config-base.sha256") -gt 50 ]] || die "Faltan versiones anteriores en config-base.sha256 (¿clon sin historial?)"
install -Dm644 config/librewolf/anura.js "$R/usr/lib/librewolf/defaults/pref/anura.js"
install -Dm644 config/librewolf/librewolf.overrides.cfg "$R/etc/skel/.config/librewolf/librewolf/librewolf.overrides.cfg"
install -Dm644 config/autostart/anura-steam-dgpu.desktop "$R/etc/xdg/autostart/anura-steam-dgpu.desktop"
# identidad del sistema (os-release) y logo
install -Dm644 iso/anura-glass/os/os-release "$R/usr/share/anura-glass/os-release"
install -Dm644 iso/anura-glass/os/anura-os-release.hook "$R/usr/share/libalpm/hooks/anura-os-release.hook"
install -Dm755 iso/anura-glass/os/anura-os-release "$R/usr/share/libalpm/scripts/anura-os-release"
install -Dm644 assets/branding/anura-logo-display.svg "$R/usr/share/pixmaps/anura-logo.svg"
cp scripts/anura-hypr-launch scripts/desktop/* "$R/usr/bin/"
install -Dm644 /dev/stdin "$R/usr/share/wayland-sessions/anura.desktop" <<'DESK'
[Desktop Entry]
Name=AnuraOS
Comment=Escritorio Liquid Glass de AnuraOS v2 (Hyprland)
Exec=/usr/bin/anura-hypr-launch
Type=Application
DesktopNames=Hyprland
DESK
# «consola-anura» y no «anura-consola»: SDDM ordena las sesiones por archivo y en el primer arranque
# elige la primera; con «anura-consola» (el «-» va antes que el «.») entraba al Modo Consola
install -Dm644 /dev/stdin "$R/usr/share/wayland-sessions/consola-anura.desktop" <<'DESK'
[Desktop Entry]
Name=Modo Consola (Steam)
Comment=Steam en pantalla grande dentro de gamescope, para jugar con mando
Exec=/usr/bin/anura-consola
Type=Application
DesktopNames=gamescope
DESK
install -d "$R/usr/share/sddm/themes" "$R/usr/share/plymouth/themes" "$R/usr/share/grub/themes" "$R/usr/share/calamares/branding"
cp -r system/sddm/anura-glass "$R/usr/share/sddm/themes/"
cp -r system/plymouth/anura-glass "$R/usr/share/plymouth/themes/"
install -d "$R/usr/share/grub/themes/anura-glass"
cp -r system/grub/anura-glass/{fondo.png,logo.png,icons,theme.txt} system/grub/anura-glass/*_*.png "$R/usr/share/grub/themes/anura-glass/"
install -Dm755 system/grub/01_anura-silencio "$R/etc/grub.d/01_anura-silencio"
install -Dm644 system/grub/anura-grub-silencio.hook "$R/usr/share/libalpm/hooks/anura-grub-silencio.hook"
install -Dm755 system/grub/anura-grub-silencio "$R/usr/share/libalpm/scripts/anura-grub-silencio"
cp -r system/calamares/branding/anura-glass "$R/usr/share/calamares/branding/"
# cursor por defecto del usuario (el del sistema es de default-cursors y apunta a Adwaita):
# las apps XWayland y las que no leen XCURSOR_THEME también usan Bibata
# íconos squircle unificados (propios y retematizados de terceros). PNG en hicolor y enlaces XDG en
# /usr/local/share/icons/ (prioridad sobre /usr/share/icons/, sin conflictos de archivos con pacman).
install -Dm644 -t "$R/usr/share/icons/hicolor/256x256/apps" iso/anura-glass/icons/*.png
link_icon() {
    local dst=$1; shift
    local src="/usr/share/icons/hicolor/256x256/apps/$dst.png"
    for name in "$@"; do
        for dir in hicolor/256x256/apps WhiteSur/apps/scalable WhiteSur-dark/apps/scalable WhiteSur-light/apps/scalable; do
            install -d "$R/usr/local/share/icons/$dir"
            ln -sf "$src" "$R/usr/local/share/icons/$dir/$name.png"
        done
    done
}
link_icon anura-personalizar anura-personalizar preferences-system
link_icon anura-clips anura-clips
link_icon anura-notas anura-notas org.gnome.TextEditor gnome-text-editor
link_icon anura-heroic heroic com.heroicgameslauncher.hgl heroic-games-launcher heroic-games-launcher-bin
link_icon anura-lutris lutris net.lutris.Lutris
link_icon anura-rog rog-control-center asus_notif_daemon
link_icon anura-sober sober sober_services org.vinegarhq.Sober
link_icon anura-video celluloid io.github.celluloid_player.Celluloid io.github.celluloid_player.celluloid mpv io.mpv.Mpv
link_icon anura-vlc vlc org.videolan.VLC
link_icon anura-music rhythmbox org.gnome.Rhythmbox3 elisa org.kde.elisa strawberry org.strawberrymusicplayer.strawberry
link_icon anura-spotify spotify com.spotify.Client spotify-launcher
link_icon anura-obs obs obs-studio com.obsproject.Studio
link_icon anura-bottles bottles com.usebottles.bottles
link_icon anura-prism prismlauncher org.prismlauncher.PrismLauncher
link_icon anura-proton protonplus com.vysp3r.ProtonPlus net.davidotek.pupgui2 goverlay io.github.benjamimgois.goverlay
link_icon anura-btrfs btrfs-assistant
link_icon anura-displays nwg-displays
link_icon anura-satty satty com.gabm.satty
link_icon anura-localsend localsend org.localsend.localsend_app
link_icon anura-monitor missioncenter mission-center io.missioncenter.MissionCenter io.missioncenter.missioncenter
link_icon anura-audio pavucontrol org.pulseaudio.pavucontrol easyeffects com.github.wwmm.easyeffects
link_icon anura-network nm-connection-editor
link_icon anura-disks baobab org.gnome.baobab gnome-disk-utility org.gnome.DiskUtility gparted
link_icon anura-archive file-roller org.gnome.FileRoller org.gnome.fileroller
link_icon anura-flatseal flatseal com.github.tchx84.Flatseal
link_icon anura-printer system-config-printer cups
install -Dm644 /dev/stdin "$R/etc/skel/.local/share/applications/thunar.desktop" <<'THU'
[Desktop Entry]
Type=Application
Name=Archivos
GenericName=Administrador de archivos
Comment=Explora tus carpetas y archivos
Exec=thunar %U
Icon=anura-archivos
Terminal=false
StartupNotify=true
Categories=System;Utility;Core;GTK;FileTools;FileManager;
MimeType=inode/directory;
Keywords=carpetas;archivos;explorador;thunar;
THU
# doble clic en un .AppImage (config/mimeapps.list lo asocia a este acceso)
install -Dm644 /dev/stdin "$R/usr/share/applications/anura-appimage.desktop" <<'APP'
[Desktop Entry]
Type=Application
Name=Abrir AppImage
Exec=anura-appimage %f
Icon=application-x-executable
Terminal=false
NoDisplay=true
MimeType=application/vnd.appimage;application/x-iso9660-appimage;
APP
# doble clic en un .flatpakref y en una fuente: sin esto no los abría ningún programa
install -Dm644 /dev/stdin "$R/usr/share/applications/anura-flatpakref.desktop" <<'REF'
[Desktop Entry]
Type=Application
Name=Instalar app de Flatpak
Exec=anura-integrar flatpak %f
Icon=system-software-install
Terminal=false
NoDisplay=true
MimeType=application/vnd.flatpak.ref;
REF
install -Dm644 /dev/stdin "$R/usr/share/applications/anura-fuente.desktop" <<'FUE'
[Desktop Entry]
Type=Application
Name=Instalar fuente
Exec=anura-integrar fuente %F
Icon=font-x-generic
Terminal=false
NoDisplay=true
MimeType=font/ttf;font/otf;font/collection;
FUE
# el ajuste avanzado de pantallas se llama «Displays Settings» y no trae español
install -Dm644 /dev/stdin "$R/etc/skel/.local/share/applications/nwg-displays.desktop" <<'PAN'
[Desktop Entry]
Type=Application
Name=Pantallas (avanzado)
Comment=Posición, resolución y escala de cada monitor
Exec=nwg-displays
Icon=nwg-displays
Terminal=false
Categories=Settings;HardwareSettings;
Keywords=pantalla;monitor;resolucion;escala;
PAN
# doble clic en un programa de Windows: antes de Wine, ofrece la app equivalente (anura-exe)
install -Dm644 /dev/stdin "$R/usr/share/applications/anura-exe.desktop" <<'EXE'
[Desktop Entry]
Type=Application
Name=Abrir programa de Windows
Exec=anura-exe %f
Icon=application-x-executable
Terminal=false
NoDisplay=true
MimeType=application/vnd.microsoft.portable-executable;application/x-ms-dos-executable;application/x-msdownload;application/x-msi;application/x-dosexec;
EXE
# doble clic en un .deb: antes de la caja de Ubuntu, ofrece la app de la Tienda (anura-deb)
install -Dm644 /dev/stdin "$R/usr/share/applications/anura-deb.desktop" <<'DEB'
[Desktop Entry]
Type=Application
Name=Instalar paquete de Ubuntu
Exec=anura-deb %f
Icon=system-software-install
Terminal=false
NoDisplay=true
MimeType=application/vnd.debian.binary-package;
DEB
# config/mimeapps.list solo llega a los usuarios nuevos: sin esto, a los de antes se les abría como un .zip
install -Dm644 /dev/stdin "$R/usr/share/applications/hyprland-mimeapps.list" <<'MIM'
[Default Applications]
application/vnd.debian.binary-package=anura-deb.desktop
MIM
# Kitty como «Terminal» con el ícono propio (el del dock), no «kitty» con el gato
install -Dm644 /dev/stdin "$R/etc/skel/.local/share/applications/kitty.desktop" <<'KIT'
[Desktop Entry]
Type=Application
Name=Terminal
GenericName=Terminal
Comment=Escribe órdenes en la consola
TryExec=kitty
Exec=kitty
Icon=anura-terminal
Terminal=false
StartupWMClass=kitty
Categories=System;TerminalEmulator;
Keywords=terminal;consola;kitty;shell;comandos;
KIT
install -Dm644 /dev/stdin "$R/etc/skel/.icons/default/index.theme" <<'CUR'
[Icon Theme]
Inherits=Bibata-Modern-Classic
CUR
install -Dm644 system/etc/sddm.conf.d/anura-sddm.conf "$R/etc/sddm.conf.d/10-anura-glass.conf"
for f in sysctl.d/90-anura-rendimiento.conf modules-load.d/anura-bbr.conf tmpfiles.d/anura-memoria.conf tmpfiles.d/anura-inicio.conf systemd/journald.conf.d/20-anura-tamano.conf \
         modprobe.d/anura-sin-pitido.conf systemd/coredump.conf.d/20-anura.conf udisks2/mount_options.conf pipewire/pipewire.conf.d/20-anura-frecuencias.conf; do
    install -Dm644 "system/etc/$f" "$R/etc/$f"
done
install -Dm644 system/etc/wireplumber/wireplumber.conf.d/51-anura-sin-suspender.conf "$R/etc/wireplumber/wireplumber.conf.d/51-anura-sin-suspender.conf"
install -Dm644 system/etc/xdg/satty/config.toml "$R/etc/xdg/satty/config.toml"
install -Dm644 system/usr/share/user-tmpfiles.d/anura-cache.conf "$R/usr/share/user-tmpfiles.d/anura-cache.conf"
# tamaños de fábrica de apps GTK (el hook de glib2 recompila los esquemas al instalar el paquete)
install -Dm644 system/usr/share/glib-2.0/schemas/zz_anuraos.gschema.override "$R/usr/share/glib-2.0/schemas/zz_anuraos.gschema.override"
install -Dm644 system/etc/pipewire/pipewire-pulse.conf.d/30-anura-remuestreo.conf "$R/etc/pipewire/pipewire-pulse.conf.d/30-anura-remuestreo.conf"
# lectura anticipada por tipo de disco, límite de carga de la batería, thermald solo en Intel,
# descargas de actualizaciones en segundo plano y video por hardware en LibreWolf y apps Electron
(cd system && find usr/lib/udev usr/lib/systemd usr/lib/librewolf -type f) | while read -r f; do install -Dm644 "system/$f" "$R/$f"; done
install -Dm755 iso/anura-glass/descargas "$R/usr/lib/anura-glass/descargas"
install -d "$R/etc/systemd/system/timers.target.wants" && ln -sf /usr/lib/systemd/system/anura-descargas.timer "$R/etc/systemd/system/timers.target.wants/anura-descargas.timer"
install -Dm644 config/electron/electron-flags.conf "$R/etc/skel/.config/electron-flags.conf"
install -d "$R/etc/systemd/user/timers.target.wants" && ln -sf /usr/lib/systemd/user/systemd-tmpfiles-clean.timer "$R/etc/systemd/user/timers.target.wants/systemd-tmpfiles-clean.timer"
# carpetas de juegos sin copia en escritura en btrfs (anura-settings)
install -d "$R/etc/systemd/user/default.target.wants" && ln -sf /usr/lib/systemd/user/anura-juegos-nocow.path "$R/etc/systemd/user/default.target.wants/anura-juegos-nocow.path"
install -Dm644 iso/anura-glass/anura-glass.hook "$R/usr/share/libalpm/hooks/anura-glass.hook"
install -Dm755 iso/anura-glass/ajustes "$R/usr/lib/anura-glass/ajustes"
install -Dm755 iso/anura-glass/inicio-sesion "$R/usr/lib/anura-glass/inicio-sesion"
find "$R" -name '*.sh' -path '*/grub/*' -delete
# en Windows git deja CRLF en algunos archivos de texto: fuera
find "$R" -type f \( -name '*.qml' -o -name '*.lua' -o -name '*.conf' -o -path '*/usr/bin/*' -o -name '*.desktop' \) -exec sed -i 's/\r$//' {} +
(cd "$PKGD" && PACKAGER="Anura <anura@anuraos.invalid>" makepkg -fd --nocheck >/dev/null)
PKG=$(ls "$PKGD"/anura-glass-*.pkg.tar.zst)

# ribbit (scripts/ribbit) con anura-dgpu-run y el ayudante de Steam de scripts/gpu.
msg "Armando ribbit"
RBD=$WORK/ribbit
rm -rf -- "$RBD"; cp -r scripts/ribbit "$RBD"
cp scripts/gpu/anura-dgpu-run scripts/gpu/ribbit-steam-dgpu.py "$RBD/"
find "$RBD" -type f -exec sed -i 's/\r$//' {} +
(cd "$RBD" && PACKAGER="Anura <anura@anuraos.invalid>" makepkg -fd --nocheck >/dev/null)
RPKG=$(ls "$RBD"/ribbit-*.pkg.tar.zst)

# ── 2. Repositorio [anura] de la v2 ──
msg "Repositorio de la v2 en $REPO"
# Recompilar da otro archivo aunque nada cambie, y con el mismo número de versión ya no coincide con el publicado:
# pacman lo rechaza como dañado. Si el contenido es igual se usa el que ya estaba; si cambió, hay que subir pkgrel.
reusar() {  # <paquete recién hecho> → escribe el que se debe usar
    local nuevo=$1 viejo d; viejo=$REPO/$(basename "$1")
    [[ -f $viejo ]] || { echo "$nuevo"; return; }
    d=$(mktemp -d "$WORK/comparar.XXXXXX"); mkdir "$d/a" "$d/b"
    bsdtar -xf "$viejo" -C "$d/a"; bsdtar -xf "$nuevo" -C "$d/b"
    sed -i '/^builddate/d' "$d/a/.PKGINFO" "$d/b/.PKGINFO"
    if diff -rq --no-dereference -x .BUILDINFO -x .MTREE "$d/a" "$d/b" >/dev/null; then
        cp "$viejo" "$d/"; echo "$d/$(basename "$viejo")"
    else
        printf '\e[1;33mAviso:\e[0m %s cambió sin subir pkgrel: no lo publiques con ese número.\n' "$(basename "$1")" >&2
        echo "$nuevo"
    fi
}
PKG=$(reusar "$PKG"); RPKG=$(reusar "$RPKG")
sudo rm -rf -- "$REPO"; sudo install -d -o "$USER" -g "$USER" "$REPO"
# Solo los que su base de datos registra: si quedan versiones viejas en la carpeta,
# repo-add las sumaría en orden alfabético y una vieja (2.9) taparía a la nueva (2.10).
tar -xzOf "$PKGREPO/anura.db.tar.gz" --wildcards '*/desc' | awk '/^%FILENAME%$/{getline; print}' |
while read -r f; do
    cp "$PKGREPO/$f" "$PKGREPO/$f.sig" "$REPO/"
done
cp "$PKG" "$RPKG" "$REPO/"
for k in "$PKG" "$RPKG"; do
    gpg --batch --yes --pinentry-mode loopback --passphrase-file "$RDIR/passphrase" -u "$FPR" --detach-sign "$REPO/$(basename "$k")"
done
KEYGRIP=$(gpg --batch --with-colons --with-keygrip --list-secret-keys "$FPR" | awk -F: '/^grp:/{print $10; exit}')
gpg-connect-agent /bye >/dev/null
/usr/lib/gnupg/gpg-preset-passphrase --preset "$KEYGRIP" < "$RDIR/passphrase"
repo-add --sign --key "$FPR" "$REPO/anura.db.tar.gz" "$REPO"/*.pkg.tar.zst >/dev/null
rm -rf -- "$WORK"/comparar.*
# out/repo = el [anura] completo (con anura-glass y ribbit), con archivos reales en vez de enlaces:
# es lo que se sube a la release «repo» de GitHub. build-repo.sh deja ahí solo pkgs/ y quedaba desfasado.
mkdir -p out; rm -rf out/repo && cp -rL "$REPO" out/repo

msg "Preparando el perfil ($KIND) en $WORK"
if [[ $WORK == /srv/* ]]; then sudo install -d -o "$USER" -g "$USER" "$(dirname "$WORK")"; fi
clean_dir "$WORK/work"
clean_dir "$WORK/iso"
if [[ ${ANURA_CLEAN_ONLY:-0} == 1 ]]; then
    msg "Carpeta de trabajo limpia: $WORK"
    exit 0
fi
rm -rf -- "$WORK/profile"
mkdir -p "$WORK/profile"
cp -r iso/profile/. "$WORK/profile/"
P=$WORK/profile

while read -r path arrow dest; do
    [[ -z $path || $path == \#* ]] && continue
    [[ $arrow == '->' && -n $dest ]] || die "symlinks.txt: línea inválida: $path $arrow $dest"
    mkdir -p "$(dirname "$P/airootfs/$path")"
    ln -sfn "$dest" "$P/airootfs/$path"
done < iso/profile/symlinks.txt

mkdir -p "$P/airootfs/opt/anura"
cp -rL "$REPO" "$P/airootfs/opt/anura/repo"

# segunda ISO del mismo día: ANURA_ISO_REV=1 → 2026.12.26.1, para no repetir el nombre de una ya publicada
if [[ -n ${ANURA_ISO_REV:-} ]]; then
    [[ $ANURA_ISO_REV =~ ^[0-9]+$ ]] || die "ANURA_ISO_REV tiene que ser un número."
    sed -i "s/^iso_version=\"\(.*\)\"$/iso_version=\"\1.$ANURA_ISO_REV\"/" "$P/profiledef.sh"
fi
if ((TEST)); then
    echo anura-testkit >> "$P/packages.x86_64"
    add_repo "$P/pacman.conf" anura-testing "file://$TREPO"
    add_repo "$P/airootfs/etc/pacman.conf" anura-testing "file:///opt/anura/repo-testing"
    cp -rL "$TREPO" "$P/airootfs/opt/anura/repo-testing"
    sed -i 's/^iso_version="\(.*\)"$/iso_version="\1-test"/' "$P/profiledef.sh"
fi
if [[ ${FAST:-0} == 1 ]]; then
    sed -i "s/'-Xcompression-level' '[0-9]\\+'/'-Xcompression-level' '3'/" "$P/profiledef.sh"
fi

# Quita de las copias de los repositorios los paquetes que el live instala (pacman resuelve las dependencias).
dbtmp=$(mktemp -d)
sudo pacman --config "$P/pacman.conf" --dbpath "$dbtmp" -Sy >/dev/null
mapfile -t pkgs < <(grep -Ev '^\s*(#|$)' "$P/packages.x86_64")
mapfile -t live < <(sudo pacman --config "$P/pacman.conf" --dbpath "$dbtmp" -Sp --noconfirm --print-format '%n' "${pkgs[@]}")
clean_dir "$dbtmp"
((${#live[@]} > 100)) || die "pacman no resolvió la lista de paquetes del live"
declare -A en_live=()
for n in "${live[@]}"; do en_live[$n]=1; done
for f in "$P"/airootfs/opt/anura/repo*/*.pkg.tar.zst; do
    n=$(basename "$f"); n=${n%-*-*-*.pkg.tar.zst}
    if [[ -n ${en_live[$n]:-} ]]; then rm -f -- "$f" "$f.sig"; fi
done
msg "Repositorio del live: $(find "$P/airootfs/opt/anura" -name '*.pkg.tar.zst' | wc -l) paquetes no instalados (de $(find "$REPO" -name '*.pkg.tar.zst' | wc -l))"

if [[ ${ANURA_PREPARE_ONLY:-0} == 1 ]]; then
    msg "Perfil preparado: $P"
    exit 0
fi

# Los paquetes propios se recompilan con la misma versión al cambiar su carpeta: una copia vieja en la caché de
# pacman del anfitrión tiene otra suma y pacstrap la da por corrupta. Se borran para que bajen del repositorio.
sudo find /var/cache/pacman/pkg -maxdepth 1 -type f \( -name 'anura-*' -o -name 'ribbit-*' \) -delete
msg "Construyendo la ISO con mkarchiso (tarda)"
sudo mkarchiso -v -r -w "$WORK/work" -o "$WORK/iso" "$P"
iso=$(find "$WORK/iso" -maxdepth 1 -name "anuraos-*-x86_64.iso" | sort | tail -1)
[[ -f $iso ]] || die "mkarchiso no dejó ninguna ISO en $WORK/iso"

msg "Suma sha256 y firma"
# siempre en out/ del repo, sin copias en otra parte: la nueva reemplaza a la anterior del mismo tipo
# (ISO, .sha256 y .sig); las -test solo reemplazan a las -test
ISO_OUT=${ANURA_ISO_OUT:-$PWD/out}
mkdir -p "$ISO_OUT"
if ((TEST)); then
    rm -f "$ISO_OUT"/anuraos-*-test-x86_64.iso*
else
    find "$ISO_OUT" -maxdepth 1 -name 'anuraos-*-x86_64.iso*' ! -name '*-test-*' -delete
fi
name=$(basename "$iso")
sudo mv "$iso" "$ISO_OUT/$name"
sudo chown "$USER:$USER" "$ISO_OUT/$name" 2>/dev/null || true
clean_dir "$WORK/iso"
(cd "$ISO_OUT" && sha256sum "$name" > "$name.sha256")
GNUPGHOME="$RDIR/gnupg" gpg --batch --yes --pinentry-mode loopback --passphrase-file "$RDIR/passphrase" \
    -u "$FPR" --detach-sign -o "$ISO_OUT/$name.sig" "$ISO_OUT/$name"
msg "ISO lista: $ISO_OUT/$name ($(du -h "$ISO_OUT/$name" | cut -f1))"
