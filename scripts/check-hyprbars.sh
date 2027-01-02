#!/usr/bin/env bash
# AnuraOS: comprueba que anura-hyprbars esté compilado contra el Hyprland (y sus bibliotecas) que hoy trae Arch.
# Un plugin de Hyprland solo carga en el binario exacto con el que se compiló: si Arch recompila hyprland (aunque
# sea la misma versión, p. ej. 0.57.2-1 → -3 por hyprgraphics 0.8), el plugin se rechaza y las ventanas quedan sin
# botones. Compara el .BUILDINFO del paquete con lo que instalaría hoy el chroot de construcción.
# Uso (dentro de WSL, como builder):  bash scripts/check-hyprbars.sh [dir-repo]   (por defecto /srv/anura-repo)
# Sale 0 si coincide, 1 si hay que recompilar anura-hyprbars y 2 si falta algo para comprobarlo.
# HYPRBARS_ACTUAL (tests): las versiones actuales, «nombre versión» por línea, en vez de preguntarle al chroot.
set -euo pipefail

DIR=${1:-/srv/anura-repo}
CHROOT=${CHROOT:-$HOME/.anura/chroot/root}
DEPS=(hyprland aquamarine hyprgraphics hyprutils hyprlang hyprcursor)

shopt -s nullglob
pkgs=("$DIR"/anura-hyprbars-*.pkg.tar.zst)
((${#pkgs[@]})) || { echo "No hay anura-hyprbars en $DIR." >&2; exit 2; }
pkg=$(printf '%s\n' "${pkgs[@]}" | sort -V | tail -1)
buildinfo=$(bsdtar -xOf "$pkg" .BUILDINFO) || { echo "No se pudo leer el .BUILDINFO de $pkg." >&2; exit 2; }

if [[ -n ${HYPRBARS_ACTUAL:-} ]]; then
    actual=$HYPRBARS_ACTUAL
else
    [[ -d $CHROOT ]] || { echo "Falta el chroot de construcción ($CHROOT): ejecuta scripts/build-repo.sh." >&2; exit 2; }
    sudo arch-nspawn "$CHROOT" pacman -Syy >/dev/null   # -Syy: baja siempre los índices, aunque el reloj se haya movido
    # Con el mismo paquete en varios repositorios, pacman usa el primero: se toma la primera aparición.
    actual=$(sudo arch-nspawn "$CHROOT" pacman -Si "${DEPS[@]}" 2>/dev/null |
             awk -F' *: ' '/^Name/{n=$2} /^Version/{if (!(n in s)) {s[n]=1; print n " " $2}}')
fi

distintos=0
for d in "${DEPS[@]}"; do
    compilado=$(sed -n "s/^installed = $d-\([^-]*-[^-]*\)-[^-]*\$/\1/p" <<<"$buildinfo" | head -1)
    hoy=$(awk -v n="$d" '$1 == n {print $2; exit}' <<<"$actual")
    [[ -n $compilado && -n $hoy ]] || continue
    if [[ $compilado != "$hoy" ]]; then
        echo "  $d: compilado con $compilado, Arch trae $hoy"
        distintos=1
    fi
done

if ((distintos)); then
    echo "anura-hyprbars ($(basename "$pkg")) no coincide con el Hyprland actual: sube pkgrel en" \
         "pkgs/anura-hyprbars/PKGBUILD (y _hypr/_commit si cambió la versión de hyprland) y vuelve a compilar." >&2
    exit 1
fi
echo "anura-hyprbars coincide con el Hyprland actual de Arch."
