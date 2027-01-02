# AnuraOS v2.1 · Tokens de diseño (fuente única)

Única fuente de verdad: **`assets/tokens/tokens.json`**.
Generar todas las salidas con: `python scripts/gen-tokens.py`.
Validar contraste WCAG AA y consistencia con: `python scripts/check-tokens.py`.

Salidas generadas (no editar a mano):
- `shell/theme/Theme.qml` y `shell/theme/Motion.qml` (Quickshell / QML)
- `assets/tokens/anura-tokens.css` (web interna: `companion.html`)
- `hypr/colors.conf` (hyprlock)
- `config/Kvantum/Anura/Anura.kvconfig` (Qt6 / Kvantum translúcido)
- `config/kitty/{dark,light}-theme.auto.conf` (terminal)
- `system/calamares/branding/anura-glass/stylesheet.qss` (instalador)

Reglas:
- **Radios estrictos:** ventanas `14px` · cards/paneles `16px` · controles `10px` · pills `999px`.
- **Vidrio uniforme:** `.62` oscuro / `.72` claro + blur real (`hypr/glass.lua`, `popups = true`) + canto interior `1px`.
- **Chrome único:** barra de título de `44px`, título centrado `Inter 13px SemiBold (600)`, botones `− □ ×` de `28px`.
- **Tipografía:** `Inter` / `JetBrains Mono`, escala `12/13/14/16/20/28/40`, pesos `400/500/600`, `tabular-nums` en métricas.
- **Accesibilidad:** targets `>= 40px`, contraste AA `>= 4.5:1`, foco visible, `Prefs.calm` / `prefers-reduced-motion`.
- **Motion:** `160ms` (controles) · `180ms` (flyouts/menús/launcher) · `220ms` (ventanas/tabs) · `320ms` (lenta), `cubic-bezier(.2,.8,.2,1)`.
