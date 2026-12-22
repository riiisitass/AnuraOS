# AnuraOS

Distribución sobre Arch Linux y CachyOS con escritorio propio: Quickshell (Qt 6 / QML) sobre Hyprland.
Todo lo necesario para armar la ISO vive en este repositorio.

| Carpeta | Contenido |
|---|---|
| `shell/` | Shell en Quickshell: `theme/`, `components/`, `services/` y `modules/` (barra, dock, fondo, lanzador, popovers, Ribbit AI) |
| `hypr/` | Hyprland en Lua (>= 0.55): `hyprland.lua`, `animations.lua`, `glass.lua`, `keybinds.lua`; hypridle e hyprlock en hyprlang |
| `scripts/` | `ribbit/` (CLI y `lib/`), `gpu/` (GPU híbrida), `desktop/` (capturas, portapapeles, luz nocturna…) |
| `system/` | Archivos de `/etc` (NVIDIA, zram, red, scx, ufw, logind, SDDM…) y temas del sistema: `sddm/`, `plymouth/`, `grub/`, `calamares/` |
| `config/` | Kitty, fastfetch, prompt de bash y configs de apps (Kvantum, MangoHud, Heroic, Lutris, LibreWolf) |
| `pkgs/` | Paquetes del repositorio `[anura]`: `anura-settings`, `anura-installer`, `anura-keyring`, `anura-hyprbars`, los de `aur/` y los de prueba en `testing/` |
| `assets/` | `wallpapers/` (Ondas y Horizonte, de día y de noche), `branding/` (logo 5B en sus dos tamaños), `icons/` |

Diseño: Figma «37 · Hoja de Design Tokens».

## ISO

```sh
# en WSL, como builder (la llave de firma en ~/.anura: scripts/gpg-key.sh la crea)
bash scripts/build-repo.sh           # compila pkgs/ en un chroot limpio → /srv/anura-pkgs (solo lo que cambió)
FAST=1 bash scripts/build-iso.sh     # → out/anuraos-<fecha>-x86_64.iso (+ .sha256 y .sig)
```

`iso/profile` es el perfil de archiso; `iso/anura-glass` el paquete que lleva el shell, Hyprland, las configs,
los temas y la identidad del sistema (os-release). Los paquetes `anura-*` reemplazan a los `ranitax-*` de la v1.

## Probar

```sh
ln -s "$PWD/hypr"/* ~/.config/hypr/
mkdir -p ~/.config/anura && ln -s "$PWD/shell" ~/.config/anura/shell
Hyprland --verify-config --config ~/.config/hypr/hyprland.lua
qs -p ~/.config/anura/shell/shell.qml
```

## Atajos por IPC

```sh
qs -p ~/AnuraOS/shell/shell.qml ipc call overlay toggle launcher   # launcher, volume, network, notifications, power, ribbit-capsule, ribbit-panel
qs -p ~/AnuraOS/shell/shell.qml ipc call ribbit ask "¿Cómo actualizo el sistema?"
qs -p ~/AnuraOS/shell/shell.qml ipc call theme toggle
```

## Pendiente de adaptar

Siguen llamando a la interfaz vieja (rofi, waybar o swaync):
`scripts/desktop/anura-{appimage,clipboard,keys,power-menu}`, `scripts/ribbit/lib/{hw,theme}.sh`.
`ribbit-steam-dgpu.py` se movió a `scripts/gpu/`: `lib/steam.sh` y `lib/doctor.sh` lo buscan en `$RIBBIT_LIB`.

El branding del instalador está en `system/calamares/branding/anura-glass`; la ISO arma el resto.

## Licencia

El código propio de AnuraOS se publica bajo la GNU General Public License, versión 3 o posterior
(`GPL-3.0-or-later`). El texto completo está en [LICENSE](LICENSE).

Excepciones:

- `pkgs/anura-hyprbars` deriva de los plugins oficiales de Hyprland y conserva su licencia BSD de 3 cláusulas.
- Los programas de terceros, incluidos los que se empaquetan en `pkgs/aur/`, conservan la suya: la indica
  el campo `license` de cada `PKGBUILD`.
