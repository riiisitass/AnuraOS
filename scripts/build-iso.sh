#!/usr/bin/env bash
# RanitaxOS v2: construye la ISO con mkarchiso a partir de iso/profile.
# Uso (dentro de WSL, como builder):  [FAST=1] bash scripts/build-iso.sh
#
# 1. Arma el paquete ranitax-glass (iso/ranitax-glass) con el shell, Hyprland, configs y temas de este repo.
# 2. Crea [ranitax] para la v2 en /srv/ranitax-v2-repo: copia del [ranitax] de la v1 (drivers, ajustes,
#    instalador, ribbit…) sin el escritorio viejo, más ranitax-glass, firmado con la misma llave.
# 3. mkarchiso sobre una copia del perfil; la ISO queda en out/ (reemplaza a la anterior), con .sha256 y .sig.
set -euo pipefail

cd "$(dirname "$0")/.."

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }
die() { printf '\e[1;31mError:\e[0m %s\n' "$*" >&2; exit 1; }

TEST=${TEST:-0}
KIND="release"; ((TEST)) && KIND="test"
WORK=${RANITAX_WORK:-/srv/ranitax-v2-iso/$KIND}
V1REPO=/srv/ranitax-repo
REPO=/srv/ranitax-v2-repo
TREPO=/srv/ranitax-testing-repo
RDIR="$HOME/.ranitax"

[[ $WORK == /* && $WORK != / ]] || die "RANITAX_WORK debe ser una ruta absoluta: $WORK"
[[ -f $V1REPO/ranitax.db.tar.gz ]] || die "Falta el [ranitax] de la v1 en $V1REPO (scripts/build-repo.sh del repo RanitaxOS)"
if ((TEST)); then
    [[ -f $TREPO/ranitax-testing.db.tar.gz ]] || die "Falta [ranitax-testing]: ejecuta antes scripts/build-repo.sh --testing"
fi

# Borra una carpeta de trabajo de mkarchiso sin cruzar nunca a otro sistema de archivos. Un build interrumpido
# deja /dev, /proc y /sys montados dentro (pacstrap): un rm -rf normal entra en ellos y borra nodos del /dev real.
clean_dir() {  # <carpeta>
    local d=$1 m
    [[ -e $d ]] || return 0
    while read -r m; do
        sudo umount -- "$m" 2>/dev/null || sudo umount -l -- "$m"
    done < <(findmnt -rn -o TARGET | grep -F -- "$d/" | sort -r)
    if findmnt -rn -o TARGET | grep -qF -- "$d/"; then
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


# ── 1. Paquete ranitax-glass ──
FPR=$(<keys/FINGERPRINT)
export GNUPGHOME="$RDIR/gnupg"
sudo install -d -o "$USER" -g "$USER" "$WORK"
PKGD=$WORK/pkg
rm -rf -- "$PKGD"; mkdir -p "$PKGD"
cp iso/ranitax-glass/PKGBUILD "$PKGD/"
R=$PKGD/root
msg "Armando ranitax-glass"
install -d "$R/usr/share/ranitax-glass" "$R/usr/bin" "$R/etc/skel/.config"
cp -r shell assets "$R/usr/share/ranitax-glass/"
git describe --always --dirty > "$R/usr/share/ranitax-glass/version"
install -d "$R/usr/share/ranitax-glass/bash"
cp config/bash/* "$R/usr/share/ranitax-glass/bash/"
cp -r hypr "$R/etc/skel/.config/hypr"
install -Dm644 config/kitty/kitty.conf "$R/etc/skel/.config/kitty/kitty.conf"
# clic derecho de Archivos: terminal aquí, fondo de pantalla, comprimir, extraer y SHA-256
install -Dm644 config/thunar/uca.xml "$R/etc/skel/.config/Thunar/uca.xml"
install -d "$R/etc/skel/.config/fastfetch"; cp config/fastfetch/* "$R/etc/skel/.config/fastfetch/"
# configs de apps de la v1 que no son de la interfaz
V1SKEL=${RANITAX_V1:-../RanitaxOS}/pkgs/ranitax-desktop/root/etc/skel/.config
for c in Kvantum MangoHud heroic lutris mimeapps.list; do [[ -e $V1SKEL/$c ]] && cp -r "$V1SKEL/$c" "$R/etc/skel/.config/"; done
V1ROOT=${RANITAX_V1:-../RanitaxOS}/pkgs/ranitax-desktop/root
for f in usr/lib/librewolf/defaults/pref/ranitax.js etc/xdg/autostart/ranitax-steam-dgpu.desktop; do
    [[ -f $V1ROOT/$f ]] && install -Dm644 "$V1ROOT/$f" "$R/$f"
done
cp scripts/ranitax-anr scripts/ranitax-hypr-launch scripts/desktop/* "$R/usr/bin/"
install -Dm644 /dev/stdin "$R/usr/share/wayland-sessions/ranitax.desktop" <<'DESK'
[Desktop Entry]
Name=AnuraOS
Comment=Escritorio Liquid Glass de AnuraOS v2 (Hyprland)
Exec=/usr/bin/ranitax-hypr-launch
Type=Application
DesktopNames=Hyprland
DESK
install -d "$R/usr/share/sddm/themes" "$R/usr/share/plymouth/themes" "$R/usr/share/grub/themes" "$R/usr/share/calamares/branding"
cp -r system/sddm/ranitax-glass "$R/usr/share/sddm/themes/"
rm -f "$R/usr/share/sddm/themes/ranitax-glass/fondo.jpg"
cp -r system/plymouth/ranitax-glass "$R/usr/share/plymouth/themes/"
install -d "$R/usr/share/grub/themes/ranitax-glass"
cp -r system/grub/ranitax-glass/{fondo.png,logo.png,icons,theme.txt} system/grub/ranitax-glass/*_*.png "$R/usr/share/grub/themes/ranitax-glass/"
cp -r system/calamares/branding/ranitax-glass "$R/usr/share/calamares/branding/"
# cursor por defecto del usuario (el del sistema es de default-cursors y apunta a Adwaita):
# las apps XWayland y las que no leen XCURSOR_THEME también usan Bibata
# íconos propios (Archivos, Ranitax Store, Instalar RanitaxOS) y Thunar con el de Archivos
install -Dm644 -t "$R/usr/share/icons/hicolor/scalable/apps" iso/ranitax-glass/icons/*.svg
install -Dm644 /dev/stdin "$R/etc/skel/.local/share/applications/thunar.desktop" <<'THU'
[Desktop Entry]
Type=Application
Name=Archivos
GenericName=Administrador de archivos
Comment=Explora tus carpetas y archivos
Exec=thunar %U
Icon=ranitax-archivos
Terminal=false
StartupNotify=true
Categories=System;Utility;Core;GTK;FileTools;FileManager;
MimeType=inode/directory;
Keywords=carpetas;archivos;explorador;thunar;
THU
install -Dm644 /dev/stdin "$R/etc/skel/.icons/default/index.theme" <<'CUR'
[Icon Theme]
Inherits=Bibata-Modern-Classic
CUR
install -Dm644 system/etc/sddm.conf.d/ranitax-sddm.conf "$R/etc/sddm.conf.d/10-ranitax-glass.conf"
for f in sysctl.d/90-ranitax-rendimiento.conf modules-load.d/ranitax-bbr.conf tmpfiles.d/ranitax-memoria.conf systemd/journald.conf.d/20-ranitax-tamano.conf \
         modprobe.d/ranitax-sin-pitido.conf systemd/coredump.conf.d/20-ranitax.conf udisks2/mount_options.conf pipewire/pipewire.conf.d/20-ranitax-frecuencias.conf; do
    install -Dm644 "system/etc/$f" "$R/etc/$f"
done
install -Dm644 system/etc/wireplumber/wireplumber.conf.d/51-ranitax-sin-suspender.conf "$R/etc/wireplumber/wireplumber.conf.d/51-ranitax-sin-suspender.conf"
install -Dm644 system/usr/share/user-tmpfiles.d/ranitax-cache.conf "$R/usr/share/user-tmpfiles.d/ranitax-cache.conf"
# tamaños de fábrica de apps GTK (el hook de glib2 recompila los esquemas al instalar el paquete)
install -Dm644 system/usr/share/glib-2.0/schemas/zz_anuraos.gschema.override "$R/usr/share/glib-2.0/schemas/zz_anuraos.gschema.override"
install -Dm644 system/etc/pipewire/pipewire-pulse.conf.d/30-ranitax-remuestreo.conf "$R/etc/pipewire/pipewire-pulse.conf.d/30-ranitax-remuestreo.conf"
# lectura anticipada por tipo de disco, límite de carga de la batería, thermald solo en Intel,
# descargas de actualizaciones en segundo plano y video por hardware en LibreWolf y apps Electron
(cd system && find usr/lib/udev usr/lib/systemd usr/lib/librewolf -type f) | while read -r f; do install -Dm644 "system/$f" "$R/$f"; done
install -Dm755 iso/ranitax-glass/descargas "$R/usr/lib/ranitax-glass/descargas"
install -d "$R/etc/systemd/system/timers.target.wants" && ln -sf /usr/lib/systemd/system/ranitax-descargas.timer "$R/etc/systemd/system/timers.target.wants/ranitax-descargas.timer"
install -Dm644 config/electron/electron-flags.conf "$R/etc/skel/.config/electron-flags.conf"
install -d "$R/etc/systemd/user/timers.target.wants" && ln -sf /usr/lib/systemd/user/systemd-tmpfiles-clean.timer "$R/etc/systemd/user/timers.target.wants/systemd-tmpfiles-clean.timer"
install -Dm644 iso/ranitax-glass/ranitax-glass.hook "$R/usr/share/libalpm/hooks/ranitax-glass.hook"
install -Dm755 iso/ranitax-glass/ajustes "$R/usr/lib/ranitax-glass/ajustes"
find "$R" -name '*.sh' -path '*/grub/*' -delete
# en Windows git deja CRLF en algunos archivos de texto: fuera
find "$R" -type f \( -name '*.qml' -o -name '*.lua' -o -name '*.conf' -o -path '*/usr/bin/*' -o -name '*.desktop' \) -exec sed -i 's/\r$//' {} +
(cd "$PKGD" && PACKAGER="Ranitax <ranitax@ranitaxos.invalid>" makepkg -fd --nocheck >/dev/null)
PKG=$(ls "$PKGD"/ranitax-glass-*.pkg.tar.zst)

# ribbit con el código de la v2 encima del paquete de la v1 (que trae ranitax-dgpu-run y el ayudante de Steam).
# pkgrel alto para que gane al de /srv/ranitax-repo.
msg "Armando ribbit"
RBD=$WORK/ribbit
rm -rf -- "$RBD"; cp -r "${RANITAX_V1:-../RanitaxOS}/pkgs/ribbit" "$RBD"
cp -r scripts/ribbit/. "$RBD/"
find "$RBD" -type f -exec sed -i 's/\r$//' {} +
sed -i 's/^pkgrel=.*/pkgrel=100/' "$RBD/PKGBUILD"
(cd "$RBD" && PACKAGER="Ranitax <ranitax@ranitaxos.invalid>" makepkg -fd --nocheck >/dev/null)
RPKG=$(ls "$RBD"/ribbit-*.pkg.tar.zst)

# ── 2. Repositorio [ranitax] de la v2 ──
msg "Repositorio de la v2 en $REPO"
sudo rm -rf -- "$REPO"; sudo install -d -o "$USER" -g "$USER" "$REPO"
for f in "$V1REPO"/*.pkg.tar.zst; do
    case $(basename "$f") in ranitax-desktop-*|ranitax-interfaz-*|ranitax-sddm-theme-*|ribbit-[0-9]*) continue ;; esac
    cp "$f" "$f.sig" "$REPO/"
done
cp "$PKG" "$RPKG" "$REPO/"
for k in "$PKG" "$RPKG"; do
    gpg --batch --yes --pinentry-mode loopback --passphrase-file "$RDIR/passphrase" -u "$FPR" --detach-sign "$REPO/$(basename "$k")"
done
KEYGRIP=$(gpg --batch --with-colons --with-keygrip --list-secret-keys "$FPR" | awk -F: '/^grp:/{print $10; exit}')
gpg-connect-agent /bye >/dev/null
/usr/lib/gnupg/gpg-preset-passphrase --preset "$KEYGRIP" < "$RDIR/passphrase"
repo-add --sign --key "$FPR" "$REPO/ranitax.db.tar.gz" "$REPO"/*.pkg.tar.zst >/dev/null

msg "Preparando el perfil ($KIND) en $WORK"
if [[ $WORK == /srv/* ]]; then sudo install -d -o "$USER" -g "$USER" "$(dirname "$WORK")"; fi
clean_dir "$WORK/work"
clean_dir "$WORK/iso"
if [[ ${RANITAX_CLEAN_ONLY:-0} == 1 ]]; then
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

mkdir -p "$P/airootfs/opt/ranitax"
cp -rL "$REPO" "$P/airootfs/opt/ranitax/repo"

if ((TEST)); then
    echo ranitax-testkit >> "$P/packages.x86_64"
    add_repo "$P/pacman.conf" ranitax-testing "file://$TREPO"
    add_repo "$P/airootfs/etc/pacman.conf" ranitax-testing "file:///opt/ranitax/repo-testing"
    cp -rL "$TREPO" "$P/airootfs/opt/ranitax/repo-testing"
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
for f in "$P"/airootfs/opt/ranitax/repo*/*.pkg.tar.zst; do
    n=$(basename "$f"); n=${n%-*-*-*.pkg.tar.zst}
    if [[ -n ${en_live[$n]:-} ]]; then rm -f -- "$f" "$f.sig"; fi
done
msg "Repositorio del live: $(find "$P/airootfs/opt/ranitax" -name '*.pkg.tar.zst' | wc -l) paquetes no instalados (de $(find "$REPO" -name '*.pkg.tar.zst' | wc -l))"

if [[ ${RANITAX_PREPARE_ONLY:-0} == 1 ]]; then
    msg "Perfil preparado: $P"
    exit 0
fi

# Los paquetes propios se recompilan con la misma versión al cambiar su carpeta: una copia vieja en la caché de
# pacman del anfitrión tiene otra suma y pacstrap la da por corrupta. Se borran para que bajen del repositorio.
sudo find /var/cache/pacman/pkg -maxdepth 1 -type f \( -name 'ranitax-*' -o -name 'ribbit-*' \) -delete
msg "Construyendo la ISO con mkarchiso (tarda)"
sudo mkarchiso -v -r -w "$WORK/work" -o "$WORK/iso" "$P"
iso=$(find "$WORK/iso" -maxdepth 1 -name "ranitaxos-v2-*-x86_64.iso" | sort | tail -1)
[[ -f $iso ]] || die "mkarchiso no dejó ninguna ISO en $WORK/iso"

msg "Suma sha256 y firma"
# siempre en out/ del repo, sin copias en otra parte: la nueva reemplaza a la anterior del mismo tipo
# (ISO, .sha256 y .sig); las -test solo reemplazan a las -test
ISO_OUT=${RANITAX_ISO_OUT:-$PWD/out}
mkdir -p "$ISO_OUT"
if ((TEST)); then
    rm -f "$ISO_OUT"/ranitaxos-v2-*-test-x86_64.iso*
else
    find "$ISO_OUT" -maxdepth 1 -name 'ranitaxos-v2-*-x86_64.iso*' ! -name '*-test-*' -delete
fi
name=$(basename "$iso")
sudo mv "$iso" "$ISO_OUT/$name"
sudo chown "$USER:$USER" "$ISO_OUT/$name" 2>/dev/null || true
clean_dir "$WORK/iso"
(cd "$ISO_OUT" && sha256sum "$name" > "$name.sha256")
GNUPGHOME="$RDIR/gnupg" gpg --batch --yes --pinentry-mode loopback --passphrase-file "$RDIR/passphrase" \
    -u "$FPR" --detach-sign -o "$ISO_OUT/$name.sig" "$ISO_OUT/$name"
msg "ISO lista: $ISO_OUT/$name ($(du -h "$ISO_OUT/$name" | cut -f1))"
