# RanitaxOS v2

Escritorio Liquid Glass para RanitaxOS: Quickshell (Qt 6 / QML) sobre Hyprland.

| Carpeta | Contenido |
|---|---|
| `shell/` | Shell en Quickshell: `theme/`, `components/`, `services/` y `modules/` (barra, dock, fondo, lanzador, popovers, Ribbit AI) |
| `hypr/` | Hyprland en Lua (>= 0.55): `hyprland.lua`, `animations.lua`, `glass.lua`, `keybinds.lua`; hypridle e hyprlock en hyprlang |
| `scripts/` | `ribbit/` (CLI y `lib/`), `gpu/` (GPU híbrida), `desktop/` (capturas, portapapeles, luz nocturna…) |
| `system/` | Archivos de `/etc` (NVIDIA, zram, red, scx, ufw, logind, SDDM…) y temas del sistema: `sddm/`, `plymouth/`, `grub/`, `calamares/` |
| `config/` | Kitty, fastfetch y el prompt de bash (Frame 17) |
| `assets/` | `wallpapers/` (Dunas día y noche, Cristal, Charca; los de v1 en `v1/`), `branding/` (logo horizontal, rana morada y blanca, plymouth), `icons/` |

Diseño: Figma «37 · Hoja de Design Tokens».

## ISO

```sh
# en WSL, como builder (necesita el [ranitax] de la v1 en /srv/ranitax-repo)
FAST=1 bash scripts/build-iso.sh     # → out/ranitaxos-v2-<fecha>-x86_64.iso (+ .sha256 y .sig)
```

`iso/profile` es el perfil de archiso; `iso/ranitax-glass` el paquete que lleva el shell, Hyprland, las configs y
los temas, y reemplaza al escritorio de la v1 (ranitax-desktop, ranitax-interfaz, ranitax-hyprbars, ranitax-sddm-theme).

## Probar

```sh
ln -s "$PWD/hypr"/* ~/.config/hypr/
mkdir -p ~/.config/ranitax && ln -s "$PWD/shell" ~/.config/ranitax/shell
Hyprland --verify-config --config ~/.config/hypr/hyprland.lua
qs -p ~/.config/ranitax/shell/shell.qml
```

## Atajos por IPC

```sh
qs -p ~/RanitaxOS-v2/shell/shell.qml ipc call overlay toggle launcher   # launcher, volume, network, notifications, power, ribbit-capsule, ribbit-panel
qs -p ~/RanitaxOS-v2/shell/shell.qml ipc call ribbit ask "¿Cómo actualizo el sistema?"
qs -p ~/RanitaxOS-v2/shell/shell.qml ipc call theme toggle
```

## Pendiente de adaptar

Siguen llamando a la interfaz vieja (rofi, waybar, swaync o `qs -c ranitax`):
`scripts/desktop/ranitax-{appimage,clipboard,keys,power-menu}`, `scripts/ribbit/lib/{hw,theme}.sh`.
`ribbit-steam-dgpu.py` se movió a `scripts/gpu/`: `lib/steam.sh` y `lib/doctor.sh` lo buscan en `$RIBBIT_LIB`.

El branding del instalador está en `system/calamares/branding/ranitax-glass`; la ISO arma el resto.
