# RanitaxOS v2

Escritorio Liquid Glass para RanitaxOS: Quickshell (Qt 6 / QML) sobre Hyprland.

| Carpeta | Contenido |
|---|---|
| `shell/` | Shell en Quickshell: `theme/` (Theme, Motion), `components/` (GlassPanel, RibbitOrb), orbes de Ribbit en `assets/ribbit/` |
| `hypr/` | Hyprland en Lua (>= 0.55): `hyprland.lua`, `animations.lua`, `glass.lua`, `keybinds.lua`; hypridle e hyprlock en hyprlang |
| `scripts/` | `ribbit/` (CLI y `lib/`), `gpu/` (GPU híbrida), `desktop/` (capturas, portapapeles, luz nocturna…) |
| `system/` | Archivos de `/etc` (NVIDIA, zram, red, scx, ufw, logind…) |
| `assets/` | `wallpapers/` (Dunas y fondos), `branding/` (logo, plymouth, splash), `icons/` |

Diseño: Figma «37 · Hoja de Design Tokens».

## Probar

```sh
ln -s "$PWD/hypr"/* ~/.config/hypr/
mkdir -p ~/.config/ranitax && ln -s "$PWD/shell" ~/.config/ranitax/shell
Hyprland --verify-config --config ~/.config/hypr/hyprland.lua
qs -p ~/.config/ranitax/shell/shell.qml
```

## Pendiente de adaptar

Siguen llamando a la interfaz vieja (rofi, waybar, swaync o `qs -c ranitax`):
`scripts/desktop/ranitax-{appimage,clipboard,keys,power-menu}`, `scripts/ribbit/lib/{hw,theme}.sh`.
`ribbit-steam-dgpu.py` se movió a `scripts/gpu/`: `lib/steam.sh` y `lib/doctor.sh` lo buscan en `$RIBBIT_LIB`.

La ISO y el instalador (Calamares) quedan para una fase posterior.
