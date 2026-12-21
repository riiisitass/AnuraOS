#!/usr/bin/env bash
# AnuraOS: crea (una sola vez) la llave GPG que firma el repositorio [anura] y la deja lista para usar.
# Uso (dentro de WSL, como builder):  bash scripts/gpg-key.sh
# Es idempotente: si la llave ya existe, solo vuelve a exportar lo público y comprueba la copia de seguridad.
#
# Deja:
#   ~/.anura/gnupg           llavero privado (solo en WSL, nunca en git)
#   ~/.anura/passphrase      contraseña aleatoria (modo 600)
#   keys/FINGERPRINT           huella (en git)
#   pkgs/anura-keyring/      anura.gpg, anura-trusted, anura-revoked y sumas del PKGBUILD
#   %USERPROFILE%\Desktop\AnuraOS-backup\anura-private-<fecha>.gpg   copia de la privada (cifrada)
#   y la llave importada y firmada localmente en el llavero de pacman de WSL.
set -euo pipefail

cd "$(dirname "$0")/.."

UID_STR='AnuraOS Packaging <packaging@anuraos.invalid>'
RDIR="$HOME/.anura"
export GNUPGHOME="$RDIR/gnupg"
PASSFILE="$RDIR/passphrase"
KDIR=pkgs/anura-keyring

msg() { printf '\e[1;32m==>\e[0m %s\n' "$*"; }

umask 077
mkdir -p "$GNUPGHOME"
chmod 700 "$RDIR" "$GNUPGHOME"

# Permite que repo-add firme sin preguntar (la contraseña se precarga en el agente con gpg-preset-passphrase).
if ! grep -qs '^allow-preset-passphrase' "$GNUPGHOME/gpg-agent.conf"; then
    echo 'allow-preset-passphrase' >> "$GNUPGHOME/gpg-agent.conf"
    gpgconf --kill gpg-agent
fi

if ! gpg --batch --list-secret-keys "$UID_STR" &>/dev/null; then
    msg "Creando la llave de firma (ed25519)"
    if [[ ! -s $PASSFILE ]]; then
        # 40 caracteres aleatorios; no se muestran por pantalla.
        pass=$(head -c 1024 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9')
        printf '%s' "${pass:0:40}" > "$PASSFILE"
        unset pass
    fi
    chmod 600 "$PASSFILE"
    gpg --batch --pinentry-mode loopback --passphrase-file "$PASSFILE" \
        --quick-generate-key "$UID_STR" ed25519 sign 0
fi

FPR=$(gpg --batch --with-colons --list-secret-keys "$UID_STR" | awk -F: '/^fpr:/{print $10; exit}')
[[ -n $FPR ]] || { echo "No se encontró la huella de la llave." >&2; exit 1; }

umask 022
msg "Huella: $FPR"
mkdir -p keys "$KDIR"
echo "$FPR" > keys/FINGERPRINT
gpg --batch --armor --export "$FPR" > "$KDIR/anura.gpg"
echo "$FPR:4:" > "$KDIR/anura-trusted"
[[ -f $KDIR/anura-revoked ]] || : > "$KDIR/anura-revoked"
if [[ -f $KDIR/PKGBUILD ]]; then
    (cd "$KDIR" && updpkgsums >/dev/null 2>&1)
fi

msg "Copia de seguridad de la llave privada (fuera de git y de WSL)"
WINPROFILE=$(wslpath "$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')")
BACKUP="$WINPROFILE/Desktop/AnuraOS-backup"
mkdir -p "$BACKUP"
if ! compgen -G "$BACKUP/anura-private-*.gpg" >/dev/null; then
    # La exportación sigue cifrada con la misma contraseña.
    gpg --batch --pinentry-mode loopback --passphrase-file "$PASSFILE" \
        --armor --export-secret-keys "$FPR" > "$BACKUP/anura-private-$(date +%F).gpg"
fi

msg "Llavero de pacman de WSL (para verificar y para los chroots de construcción)"
sudo pacman-key --add "$KDIR/anura.gpg" >/dev/null
sudo pacman-key --lsign-key "$FPR" >/dev/null

msg "Listo. La contraseña está en $PASSFILE: guárdala también fuera del PC."
