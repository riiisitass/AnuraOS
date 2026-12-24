#!/usr/bin/env bash
# AnuraOS: compila los paquetes de pkgs/ en un chroot limpio, los firma y arma el repositorio [anura].
# Uso (dentro de WSL, como builder):  bash scripts/build-repo.sh [--testing]
#
# Orden: pkgs/aur/* → repo-add → pkgs/anura-* y pkgs/ribbit (resuelven contra [anura] ya poblado).
# Con --testing, además pkgs/testing/* en el repositorio aparte [anura-testing].
# Solo recompila un paquete si cambió su versión o el contenido de su carpeta (estado en out/.built-state).
#
# El repositorio de trabajo vive en ext4 (/srv/anura-pkgs, /srv/anura-testing-repo) y al final se copia
# a out/repo y out/repo-testing.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT=$PWD

TESTING=0
[[ ${1:-} == --testing ]] && TESTING=1

RDIR="$HOME/.anura"
export GNUPGHOME="$RDIR/gnupg"
PASSFILE="$RDIR/passphrase"
CHROOT="$RDIR/chroot"
REPO=/srv/anura-pkgs
TREPO=/srv/anura-testing-repo
STATE="$ROOT/out/.built-state"
CONF="$ROOT/scripts/chroot-pacman.conf"

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }
die() { printf '\e[1;31mError:\e[0m %s\n' "$*" >&2; exit 1; }

[[ -s $PASSFILE && -f keys/FINGERPRINT ]] || die "Falta la llave de firma: ejecuta antes scripts/gpg-key.sh"
FPR=$(<keys/FINGERPRINT)
export GPGKEY=$FPR

# Precarga la contraseña en gpg-agent para que repo-add firme sin preguntar.
KEYGRIP=$(gpg --batch --with-colons --with-keygrip --list-secret-keys "$FPR" | awk -F: '/^grp:/{print $10; exit}')
gpg-connect-agent /bye >/dev/null
/usr/lib/gnupg/gpg-preset-passphrase --preset "$KEYGRIP" < "$PASSFILE"

sign() { gpg --batch --yes --pinentry-mode loopback --passphrase-file "$PASSFILE" -u "$FPR" --detach-sign "$1"; }

# Base de datos vacía y firmada si aún no existe (pacman -Sy necesita encontrarla).
init_repo() {  # <dir> <nombre>
    sudo install -d -o "$USER" -g "$USER" "$1"
    if [[ ! -f $1/$2.db.tar.gz ]]; then
        repo-add --sign --key "$FPR" "$1/$2.db.tar.gz" >/dev/null
    fi
}

init_repo "$REPO" anura
((TESTING)) && init_repo "$TREPO" anura-testing

mkdir -p "$ROOT/out"
touch "$STATE"

if [[ ! -d $CHROOT/root ]]; then
    msg "Creando el chroot limpio de construcción"
    mkdir -p "$CHROOT"
    sudo mkarchroot -C "$CONF" "$CHROOT/root" base-devel
fi
# chroot-pacman.conf incluye la lista de espejos de CachyOS: se copia la del sistema WSL.
sudo install -m644 /etc/pacman.d/cachyos-mirrorlist "$CHROOT/root/etc/pacman.d/cachyos-mirrorlist"
# y la configuración se repone siempre: un chroot antiguo seguía apuntando a un repositorio que ya no existe.
sudo install -m644 "$CONF" "$CHROOT/root/etc/pacman.conf"

NOMBRES=()      # paquetes con PKGBUILD en el repositorio (ver retirar_viejos)
build_dir() {  # <carpeta> <dir-repo> <nombre-repo>
    local dir=$1 repo=$2 name=$3 info ver hash key work pkg
    info=$(cd "$dir" && makepkg --printsrcinfo)
    mapfile -t -O "${#NOMBRES[@]}" NOMBRES < <(awk -F' = ' '/^pkgname/{print $2}' <<<"$info")
    ver=$(awk -F' = ' '/^\tepoch/{e=$2":"} /^\tpkgver/{v=$2} /^\tpkgrel/{r=$2} END{print e v "-" r}' <<<"$info")
    hash=$(cd "$dir" && find . -type f ! -name '*.pkg.tar.*' ! -path './src/*' ! -path './pkg/*' -print0 \
           | sort -z | xargs -0 sha256sum | sha256sum | cut -c1-16)
    key="$dir $ver $hash"
    if grep -qxF "$key" "$STATE"; then
        echo "   sin cambios: $dir ($ver)"
        return
    fi

    msg "Compilando $dir ($ver)"
    # [anura] al día dentro del chroot base (el repo se monta solo durante la actualización).
    sudo arch-nspawn "$CHROOT/root" --bind-ro="$REPO" pacman -Syu --noconfirm >/dev/null

    work=$(mktemp -d)
    cp -r "$dir"/. "$work/"
    # Las fuentes firmadas (validpgpkeys) se verifican con un llavero aparte, nunca con el de firma de [anura].
    (
        cd "$work"
        export GNUPGHOME="$RDIR/upstream-gnupg"
        install -d -m 700 "$GNUPGHOME"
        for k in keys/pgp/*.asc; do gpg --batch -q --import "$k"; done
        # Paquetes que solo copian archivos (sin build() ni makedepends): no hace falta instalar sus
        # dependencias de ejecución en el chroot (p. ej. linux-firmware para anura-settings).
        local extra=()
        if ! grep -q $'^\tmakedepends = ' <<<"$info" && ! grep -Eq '^build\(\)' PKGBUILD; then
            extra=(-- --nodeps)
        fi
        makechrootpkg -c -r "$CHROOT" -D "$REPO" "${extra[@]}"
    )

    for pkg in "$work"/*.pkg.tar.zst; do
        # Los paquetes de símbolos (-debug) no se publican en [anura].
        [[ $(basename "$pkg") == *-debug-*.pkg.tar.zst ]] && continue
        # namcap: los errores bloquean; los avisos se anotan (VENDORED.md o el commit).
        # Excepciones aceptadas y documentadas: una expresión regular por línea en <carpeta>/namcap-ignore.
        local nc errs
        nc=$(namcap "$pkg")
        printf '%s\n' "$nc" >> "$ROOT/out/namcap.log"
        errs=$(grep ' E: ' <<<"$nc" || true)
        if [[ -n $errs && -f $dir/namcap-ignore ]]; then
            errs=$(grep -v -E -f "$dir/namcap-ignore" <<<"$errs" || true)
        fi
        [[ -z $errs ]] || { printf '%s\n' "$errs" >&2; die "namcap con errores en $(basename "$pkg")"; }
        sign "$pkg"
        cp "$pkg" "$pkg.sig" "$repo/"
        repo-add --sign --verify --key "$FPR" -R "$repo/$name.db.tar.gz" "$repo/$(basename "$pkg")"
    done
    rm -rf "$work"

    grep -v "^$dir " "$STATE" > "$STATE.tmp" || true
    echo "$key" >> "$STATE.tmp"
    mv "$STATE.tmp" "$STATE"
}

# Quita de [anura] los paquetes cuyo PKGBUILD ya no está: si no, se seguían publicando para siempre.
retirar_viejos() {  # <dir-repo> <nombre-repo>
    local n f
    while read -r n; do
        [[ " ${NOMBRES[*]} " == *" $n "* ]] && continue
        msg "Retirando $n: ya no tiene PKGBUILD"
        repo-remove --sign --verify --key "$FPR" "$1/$2.db.tar.gz" "$n"
        for f in "$1/$n"-*.pkg.tar.zst; do
            [[ $(bsdtar -xOf "$f" .PKGINFO | sed -n 's/^pkgname = //p') == "$n" ]] && rm -f -- "$f" "$f.sig"
        done
    done < <(bsdtar -xOf "$1/$2.db.tar.gz" 2>/dev/null | awk '/^%NAME%$/{getline; print}')
}

shopt -s nullglob
for d in pkgs/aur/*/; do build_dir "${d%/}" "$REPO" anura; done
for d in pkgs/anura-*/; do
    [[ -f $d/PKGBUILD ]] && build_dir "${d%/}" "$REPO" anura
done
retirar_viejos "$REPO" anura
if ((TESTING)); then
    for d in pkgs/testing/*/; do build_dir "${d%/}" "$TREPO" anura-testing; done
fi

# Un plugin de Hyprland desfasado no carga (ventanas sin botones): no se deja publicar así.
msg "Comprobando anura-hyprbars contra el Hyprland de Arch"
bash scripts/check-hyprbars.sh "$REPO" || die "anura-hyprbars desfasado: no se copia a out/ (ver arriba)."

msg "Copiando el repositorio a out/"
rm -rf out/repo && cp -rL "$REPO" out/repo
if ((TESTING)); then
    rm -rf out/repo-testing && cp -rL "$TREPO" out/repo-testing
fi
msg "Repositorio listo: out/repo ($(find out/repo -name '*.pkg.tar.zst' | wc -l) paquetes; build-iso.sh le suma anura-glass y ribbit)"
