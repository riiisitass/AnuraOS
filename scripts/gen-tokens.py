#!/usr/bin/env python3
"""Genera Theme.qml, Motion.qml, anura-tokens.css, hypr/colors.conf,
config/Kvantum/Anura/Anura.kvconfig, config/kitty/{dark,light}-theme.auto.conf
y system/calamares/branding/anura-glass/stylesheet.qss desde assets/tokens/tokens.json.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TOKENS_FILE = ROOT / "assets" / "tokens" / "tokens.json"


def hex_rgb_tuple(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def hex_no_hash(h: str) -> str:
    return h.lstrip("#").lower()


def write_text(rel: str, content: str) -> None:
    p = ROOT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(content, encoding="utf-8", newline="\n")
    print(f"OK {rel}")


def gen_theme_qml(t: dict) -> str:
    d, l = t["themes"]["dark"], t["themes"]["light"]
    dr, dg, db = hex_rgb_tuple(d["surfaceGlassHex"])
    lr, lg, lb = hex_rgb_tuple(l["surfaceGlassHex"])
    accents = json.dumps(t["accents"])
    sc = t["typography"]["scalePx"]
    sp = t["spacingPx"]
    rad = t["radiusPx"]
    ch = t["chrome"]
    return f"""// GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
pragma Singleton
import QtQuick

QtObject {{
    id: root

    property bool isDark: true
    property bool flat: false              // sin transparencia; lo pone Prefs.solid
    property bool highContrast: false      // Personalizar › Accesibilidad

    // ── Acentos ─────────────────────────────────────────────
    readonly property var accents: {accents}
    property color accentPurple: isDark ? "{d['accent']}" : "{l['accent']}"
    readonly property color accentCyan: "{d['accentHover']}"

    // ── Tokens canónicos (v2.1) ─────────────────────────────
    readonly property color bg: isDark ? "{d['bg']}" : "{l['bg']}"
    readonly property color bgElev: isDark ? "{d['bgElev']}" : "{l['bgElev']}"
    readonly property color text: isDark ? "{d['text']}" : "{l['text']}"
    readonly property color textMuted: isDark ? "{d['textMuted']}" : "{l['textMuted']}"
    readonly property color border: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.36 : 0.10) : inkA(highContrast ? 0.38 : 0.10)
    readonly property color accent: accentPurple
    readonly property color accentHover: isDark ? Qt.lighter(accentPurple, 1.14) : Qt.darker(accentPurple, 1.14)
    readonly property color ok: isDark ? "{d['ok']}" : "{l['ok']}"
    readonly property color warn: isDark ? "{d['warn']}" : "{l['warn']}"
    readonly property color danger: isDark ? "{d['danger']}" : "{l['danger']}"
    readonly property real glassAlpha: flat ? 1.0 : (isDark ? {d['glassAlpha']} : {l['glassAlpha']})
    readonly property color glassInnerEdge: flat ? "transparent" : (isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.72))

    // ── Superficies «Tonal Translúcido» ─────────────────────
    property color wallTint: isDark ? "{d['bg']}" : "{l['bg']}"
    readonly property real wallMix: 0.08
    function _tint(r, g, b, a) {{
        return Qt.rgba(r * (1 - wallMix) + wallTint.r * wallMix, g * (1 - wallMix) + wallTint.g * wallMix, b * (1 - wallMix) + wallTint.b * wallMix, a)
    }}
    function _mix(base, acc, ratio) {{
        const b = Qt.color(base), a = Qt.color(acc)
        return Qt.rgba(b.r + (a.r - b.r) * ratio, b.g + (a.g - b.g) * ratio, b.b + (a.b - b.b) * ratio, 1)
    }}
    property real wallLuma: isDark ? 0.15 : 0.85
    property real wallZoneLuma: wallLuma
    readonly property bool wallIsLight: wallZoneLuma > 0.56
    readonly property color deskText: wallIsLight ? ink : "#FFFFFF"
    readonly property color deskTextShadow: wallIsLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.58)
    readonly property int deskTextWeight: wallIsLight ? Font.DemiBold : Font.Medium
    readonly property color deskHover: wallIsLight ? Qt.rgba(17/255, 21/255, 30/255, 0.07) : Qt.rgba(1, 1, 1, 0.10)
    readonly property color deskEdge: wallIsLight ? Qt.rgba(17/255, 21/255, 30/255, 0.16) : Qt.rgba(1, 1, 1, 0.30)

    readonly property color ink: "{l['text']}"
    function inkA(a) {{ return Qt.rgba(17/255, 21/255, 30/255, a) }}

    property real glassOpacity: 0
    readonly property real smokeBoost: isDark && wallLuma > 0.56 ? 0.18 : 0
    function _cap(a) {{ return flat ? 1.0 : Math.max(0.45, Math.min(1.0, a)) }}

    // Vidrio unificado (.62 oscuro / .72 claro)
    readonly property color surfaceGlass: isDark
        ? _tint({dr}/255, {dg}/255, {db}/255, _cap({d['glassAlpha']} + smokeBoost + glassOpacity))
        : _tint({lr}/255, {lg}/255, {lb}/255, _cap({l['glassAlpha']} + glassOpacity))
    readonly property color surfaceLowest: surfaceGlass
    readonly property color surfaceBase: isDark
        ? _tint({dr}/255, {dg}/255, {db}/255, _cap({d['glassAlphaElevated']} + smokeBoost + glassOpacity))
        : _tint({lr}/255, {lg}/255, {lb}/255, _cap({l['glassAlphaElevated']} + glassOpacity))
    readonly property color windowContent: isDark
        ? _tint({dr}/255, {dg}/255, {db}/255, _cap(0.84 + glassOpacity * 0.5))
        : _tint({lr}/255, {lg}/255, {lb}/255, _cap(0.86 + glassOpacity * 0.5))
    readonly property color surfaceHigh: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.14 : 0.08) : Qt.rgba(1, 1, 1, 0.74)
    readonly property color surfaceHighest: isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.90)
    // Menús sin blur de respaldo (Modo Ligero / Juego)
    readonly property color menuSmoke: isDark ? Qt.rgba({dr}/255, {dg}/255, {db}/255, 0.96) : Qt.rgba({lr}/255, {lg}/255, {lb}/255, 0.98)

    // ── Contenedores activos tonales ────────────────────────
    readonly property color tonalContainer: isDark ? _mix("#1E2636", accentPurple, 0.30) : _mix("#FFFFFF", accentPurple, 0.24)
    readonly property color tonalContainerHover: isDark ? _mix("#1E2636", accentPurple, 0.42) : _mix("#FFFFFF", accentPurple, 0.34)
    readonly property color inkOnTonal: isDark ? "#E6F0FF" : _mix("#0F172A", accentPurple, 0.22)
    readonly property color accentSolid: isDark ? "{d['accentSolid']}" : Qt.darker(accentPurple, 1.22)

    // ── Bordes y cantos de vidrio ───────────────────────────
    readonly property color glassOuterBorder: border
    readonly property color smokeBorder: border
    readonly property color panelBorder: border
    readonly property color menuBorder: border
    readonly property color glassBevel: glassInnerEdge
    readonly property real glassSpecular: flat ? 0 : 1
    readonly property color innerBorder: highContrast ? border : "transparent"
    readonly property color borderSpecular: flat ? border : glassInnerEdge
    readonly property color dividerColor: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.28 : 0.08) : inkA(highContrast ? 0.28 : 0.08)
    readonly property color separator: isDark ? Qt.rgba(1, 1, 1, 0.16) : inkA(0.14)

    // ── Nombres anteriores (compatibilidad) ─────────────────
    readonly property color glassSmoke: surfaceGlass
    readonly property color glassBase: surfaceGlass
    readonly property color glassElevated: surfaceBase
    readonly property color menuGlass: isDark
        ? _tint({dr}/255, {dg}/255, {db}/255, _cap({d['glassAlphaMenu']} + smokeBoost + glassOpacity))
        : _tint({lr}/255, {lg}/255, {lb}/255, _cap({l['glassAlphaMenu']} + glassOpacity))
    readonly property color windowSidebar: surfaceGlass
    readonly property color cardFill: surfaceHigh

    // ── Texto (WCAG AA en ambos modos) ──────────────────────
    readonly property color textPrimary: isDark
        ? (highContrast ? "#FFFFFF" : "{d['text']}")
        : (highContrast ? "#000000" : "{l['text']}")
    readonly property color textSecondary: isDark
        ? (highContrast ? "#D5DFEE" : "{d['textMuted']}")
        : (highContrast ? "#2B3445" : "{l['textMuted']}")

    // ── Semánticos ──────────────────────────────────────────
    readonly property color success: isDark ? "{d['ok']}" : "{l['ok']}"
    readonly property color errorInk: isDark ? "{d['dangerText']}" : "{l['dangerText']}"
    readonly property color warning: isDark ? "{d['warn']}" : "{l['warn']}"
    readonly property color warningInk: isDark ? "{d['warnText']}" : "{l['warnText']}"
    readonly property color error: isDark ? "{d['danger']}" : "{l['danger']}"
    readonly property color errorFill: isDark ? "{d['dangerFill']}" : "{l['dangerFill']}"
    readonly property color textMono: isDark ? "#B2F2D9" : "#0F5C43"

    // ── Velos y sombras ─────────────────────────────────────
    readonly property color bootBlack: "#0B0B10"
    readonly property color bootBase: isDark ? "{d['bg']}" : "{l['bg']}"
    readonly property color photoShadow: "#0A1830"
    readonly property color modalVeil: isDark ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(15/255, 23/255, 42/255, 0.34)
    readonly property color scrim: isDark ? Qt.alpha(bg, 0.42) : Qt.rgba(15/255, 23/255, 42/255, 0.24)
    function sunken(a) {{ return isDark ? Qt.rgba(0, 0, 0, a) : surfaceHigh }}

    // ── Radios (estrictos: ventanas 14 · cards/paneles 16 · controles 10 · pills 999) ──
    readonly property int radiusWindow:  {rad['window']}
    readonly property int radiusCard:    {rad['card']}
    readonly property int radiusPanel:   {rad['panel']}
    readonly property int radiusControl: {rad['control']}
    readonly property int radiusXs:      {rad['control']}
    readonly property int radiusSm:      {rad['control']}
    readonly property int radiusMd:      {rad['window']}
    readonly property int radiusLg:      {rad['card']}
    readonly property int radiusXl:      {rad['panel']}
    readonly property int radiusFull:    {rad['pill']}

    // ── Tipografía (escala {sc[0]}/{sc[1]}/{sc[2]}/{sc[3]}/{sc[4]}/{sc[5]}/{sc[6]}) ──
    readonly property string fontUi:        "{t['typography']['ui']}"
    readonly property string fontMono:      "{t['typography']['mono']}"
    readonly property string fontSerif:     "Noto Serif"
    readonly property string fontRounded:   "Nunito"
    readonly property string fontGeometric: "Comfortaa"
    readonly property string fontHand:      "Fantasque Sans Mono"
    readonly property int typeXs:    {sc[0]}
    readonly property int typeSm:    {sc[1]}
    readonly property int typeMd:    {sc[2]}
    readonly property int typeLg:    {sc[3]}
    readonly property int typeXl:    {sc[4]}
    readonly property int type2xl:   {sc[5]}
    readonly property int type3xl:   {sc[6]}
    readonly property int titleSize: {sc[4]}
    readonly property int bodySize:  {sc[1]}
    readonly property int labelSize: {sc[0]}
    readonly property int monoSize:  {sc[0]}

    // ── Tamaños de Ribbit ───────────────────────────────────
    readonly property int orbIsland:  28
    readonly property int orbCapsule: 44
    readonly property int orbPanel:   48

    // ── Espaciado (base 4px) ────────────────────────────────
    readonly property int space1: {sp['1']}
    readonly property int space2: {sp['2']}
    readonly property int space3: {sp['3']}
    readonly property int space4: {sp['4']}
    readonly property int space5: {sp['5']}
    readonly property int space6: {sp['6']}
    readonly property int space8: {sp['8']}

    // ── Chrome de ventana y barra superior ──────────────────
    readonly property int titlebarHeight:   {ch['titlebarHeight']}
    readonly property int titlebarTextSize: {ch['titlebarTextSize']}
    readonly property int windowButtonSize: {ch['windowButtonSize']}
    readonly property int barHeight:        {ch['barHeight']}
    readonly property int barMargin:        {ch['barMargin']}
    readonly property int iconSize:         {ch['iconSize']}
    readonly property int hitSize:          {ch['hitSize']}

    // ── Dock ────────────────────────────────────────────────
    readonly property int dockHeight:   {ch['dockHeight']}
    readonly property int dockTile:     {ch['dockTile']}
    readonly property int dockGlyph:    24
    readonly property real dockHoverScale: 1.18
    readonly property int dockHoverLift:   4

    // Estados de interacción sobre vidrio
    readonly property color hoverTint: surfaceHighest
    readonly property color pressTint: isDark ? Qt.rgba(1, 1, 1, 0.18) : inkA(0.13)
}}
"""


def gen_motion_qml(t: dict) -> str:
    m = t["motion"]
    e = m["easeStandard"]
    return f"""// GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
pragma Singleton
import QtQuick

// Duraciones y curva estándar de AnuraOS: una sola voz de movimiento.
// Respeta prefers-reduced-motion / Modo Ligero mediante `reduced` (lo enlaza Prefs.qml).
QtObject {{
    property bool reduced: false

    // Escala estándar (ms)
    readonly property int fast:    reduced ? 0 : {m['fastMs']}     // hover/press de controles
    readonly property int flyout:  reduced ? 0 : {m['flyoutMs']}   // flyouts, menús, launcher, tooltips
    readonly property int medium:  reduced ? 0 : {m['mediumMs']}   // ventanas, tabs y páginas
    readonly property int slow:    reduced ? 0 : {m['slowMs']}     // transiciones grandes

    readonly property var stdCurve: [{e[0]}, {e[1]}, {e[2]}, {e[3]}, 1.0, 1.0]
    readonly property int fastEasing: Easing.OutQuart
    readonly property int ambient: medium
    readonly property int ambientEasing: Easing.OutQuart

    // Escala extendida (compatibilidad)
    readonly property int shake:   reduced ? 0 : 55
    readonly property int nudge:   reduced ? 0 : 80
    readonly property int press:   reduced ? 0 : 110
    readonly property int release: medium
    readonly property int settle:  slow
    readonly property int enter:   slow
    readonly property int pulse:   700
    readonly property int reveal:  medium
    readonly property int spin:    1100
    readonly property int breath:  1600
    readonly property int drift:   2400
    readonly property int orbit:   11000
    readonly property int fusionBoot: 1300
    readonly property int fusionWave: 1250
    readonly property int setupIntro: 1500

    // Resortes amortiguados (sin rebote excesivo)
    readonly property real springMass:      1.0
    readonly property real springStiffness: 380
    readonly property real springDamping:   34
    readonly property real qtSpring:  Math.sqrt(springStiffness / springMass)
    readonly property real qtDamping: springDamping / (2 * Math.sqrt(springStiffness * springMass))
    readonly property real qtEpsilon: 0.005

    readonly property real snappySpring:  22.0
    readonly property real snappyDamping: 0.86
    readonly property real fluidSpring:   16.5
    readonly property real fluidDamping:  0.90
}}
"""


def gen_css(t: dict) -> str:
    d, l = t["themes"]["dark"], t["themes"]["light"]
    sc = t["typography"]["scalePx"]
    sp = t["spacingPx"]
    rad = t["radiusPx"]
    m = t["motion"]
    g = t["glass"]
    e = m["easeStandard"]
    ease = f"cubic-bezier({e[0]}, {e[1]}, {e[2]}, {e[3]})"

    def theme_vars(x: dict) -> str:
        return f"""  --bg: {x['bg']};
  --bg-elev: {x['bgElev']};
  --surface-glass: {x['surfaceGlassRgb']};
  --glass-alpha: {x['glassAlpha']};
  --glass-alpha-elev: {x['glassAlphaElevated']};
  --glass-alpha-menu: {x['glassAlphaMenu']};
  --glass-edge: {x['glassInnerEdge']};
  --surface-high: {x['surfaceHigh']};
  --surface-highest: {x['surfaceHighest']};
  --text: {x['text']};
  --text-muted: {x['textMuted']};
  --border: {x['border']};
  --divider: {x['divider']};
  --accent: {x['accent']};
  --accent-hover: {x['accentHover']};
  --accent-solid: {x['accentSolid']};
  --accent-2: {x['accentSecondary']};
  --ok: {x['okText']};
  --warn: {x['warnText']};
  --danger: {x['dangerText']};
  --danger-fill: {x['dangerFill']};
  --shadow-flyout: {x['shadowFlyout']};
  --shadow-window: {x['shadowWindow']};"""

    return f"""/* GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano. */

:root {{
  color-scheme: dark light;
  --font-ui: "{t['typography']['ui']}", system-ui, -apple-system, "Segoe UI", sans-serif;
  --font-mono: "{t['typography']['mono']}", ui-monospace, monospace;
  --text-12: {sc[0]}px;
  --text-13: {sc[1]}px;
  --text-14: {sc[2]}px;
  --text-16: {sc[3]}px;
  --text-20: {sc[4]}px;
  --text-28: {sc[5]}px;
  --text-40: {sc[6]}px;
  --space-1: {sp['1']}px;
  --space-2: {sp['2']}px;
  --space-3: {sp['3']}px;
  --space-4: {sp['4']}px;
  --space-5: {sp['5']}px;
  --space-6: {sp['6']}px;
  --space-8: {sp['8']}px;
  --radius-window: {rad['window']}px;
  --radius-card: {rad['card']}px;
  --radius-panel: {rad['panel']}px;
  --radius-control: {rad['control']}px;
  --radius-pill: {rad['pill']}px;
  --glass-blur: blur({g['blurPx']}px) saturate({g['saturatePct']}%);
  --dur-fast: {m['fastMs']}ms;
  --dur-flyout: {m['flyoutMs']}ms;
  --dur-med: {m['mediumMs']}ms;
  --dur-slow: {m['slowMs']}ms;
  --ease-std: {ease};
  --hit-min: {t['chrome']['hitSize']}px;
  --titlebar-h: {t['chrome']['titlebarHeight']}px;
{theme_vars(d)}
}}

@media (prefers-color-scheme: light) {{
  :root:not([data-theme="dark"]) {{
{theme_vars(l)}
  }}
}}

:root[data-theme="light"] {{
{theme_vars(l)}
}}

.anura-glass {{
  background: rgba(var(--surface-glass), var(--glass-alpha));
  backdrop-filter: var(--glass-blur);
  -webkit-backdrop-filter: var(--glass-blur);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-flyout), inset 0 1px 0 var(--glass-edge);
}}

.anura-num {{
  font-variant-numeric: tabular-nums;
}}

@media (prefers-reduced-motion: reduce) {{
  :root {{
    --dur-fast: 0ms;
    --dur-flyout: 0ms;
    --dur-med: 0ms;
    --dur-slow: 0ms;
  }}
}}
"""


def gen_hypr_colors(t: dict) -> str:
    d = t["themes"]["dark"]
    sg = hex_no_hash(d["surfaceGlassHex"])
    return f"""# GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
$blanco     = rgba({hex_no_hash(d['text'])}F2)
$texto2     = rgba({hex_no_hash(d['textMuted'])}CC)
$apagado    = rgba({hex_no_hash(d['textMuted'])}80)
$rana       = rgb({hex_no_hash(d['accent'])})
$azul       = rgb({hex_no_hash(d['accentHover'])})
$ambar      = rgb({hex_no_hash(d['warn'])})
$rojo       = rgb({hex_no_hash(d['danger'])})
$superficie = rgba({sg}B8)
$vidrio     = rgba({sg}9E)
$borde      = rgba(ffffff1F)
$humo       = rgba({sg}9E)
$bordehumo  = rgba(ffffff1F)
"""


def gen_kvantum(t: dict) -> str:
    d = t["themes"]["dark"]
    k = d["kvantum"]
    return f"""# GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
[%General]
author=AnuraOS
comment=Tonal Translúcido · Zafiro
translucent_windows=true
blurring=true
popup_blurring=true
composite=true
reduce_window_opacity={k['reduceWindowOpacity']}
reduce_menu_opacity={k['reduceMenuOpacity']}

[GeneralColors]
window.color={k['window']}
base.color={k['base']}
alt.base.color={k['altBase']}
button.color={k['button']}
light.color={k['light']}
mid.light.color={k['midLight']}
dark.color={k['dark']}
mid.color={k['mid']}
highlight.color={d['accent']}
inactive.highlight.color={k['altBase']}
text.color={k['text']}
window.text.color={k['text']}
button.text.color={k['text']}
disabled.text.color={k['disabledText']}
tooltip.text.color={k['text']}
highlight.text.color=#FFFFFF
link.color={d['accentHover']}
link.visited.color={d['accent']}
progress.indicator.text.color=#FFFFFF
"""


def gen_kitty(t: dict, mode: str) -> str:
    x = t["themes"][mode]
    k = x["kitty"]
    ansi_lines = "\n".join(f"color{i:<2} {c}" for i, c in enumerate(k["ansi"]))
    label = "oscuro" if mode == "dark" else "claro"
    return f"""# GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
# AnuraOS · Kitty en modo {label}
foreground              {x['text']}
background              {x['bg']}
selection_foreground    #FFFFFF
selection_background    {k['selectionBg']}
cursor                  {x['accent']}
cursor_text_color       {k['cursorText']}
url_color               {x['accentHover']}
active_border_color     {x['accent']}
inactive_border_color   {k['inactiveBorder']}
active_tab_foreground   #FFFFFF
active_tab_background   {x['accentSolid']}
inactive_tab_foreground {k['inactiveTabFg']}
inactive_tab_background {k['inactiveTabBg']}

{ansi_lines}
"""


def gen_calamares_qss(t: dict) -> str:
    d = t["themes"]["dark"]
    rad = t["radiusPx"]
    return f"""/* GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
   AnuraOS · instalador Tonal Translúcido */

#mainApp, QWidget#mainApp, QStackedWidget, QDialog {{
    background-color: {d['bg']};
    color: {d['text']};
    font-family: "{t['typography']['ui']}";
    font-size: {t['typography']['scalePx'][2]}px;
}}

QScrollArea, QScrollArea > QWidget#qt_scrollarea_viewport, QScrollArea > QWidget > QWidget {{
    background: transparent;
    border: none;
}}
QRadioButton, QCheckBox {{ color: {d['text']}; spacing: 10px; }}
PartitionLabelsView, PartitionBarsView {{ background-color: transparent; color: {d['text']}; border: none; }}
BootInfoWidget, DeviceInfoWidget, QToolButton {{ background: transparent; border: none; }}
BootInfoWidget QLabel, DeviceInfoWidget QLabel {{ background: transparent; }}
QToolButton {{ color: {d['textMuted']}; padding: 4px 8px; }}
QToolButton:hover {{ color: {d['text']}; }}
QTabWidget::pane {{ border: none; }}
QWidget#summaryStep QLabel[autoFillBackground="true"] {{
    background-color: rgba(255, 255, 255, 0.05);
    border-radius: {rad['control']}px;
    color: {d['text']};
}}

QLabel {{
    color: {d['text']};
    padding: 2px 0px;
    qproperty-wordWrap: true;
}}
QLabel#welcomeLabel, QLabel#mainTitle {{
    font-size: {t['typography']['scalePx'][5]}px;
    font-weight: 600;
    padding: 8px 0px;
    qproperty-alignment: AlignCenter;
}}

QPushButton {{
    background-color: rgba(255, 255, 255, 0.08);
    color: {d['text']};
    border: 1px solid rgba(255, 255, 255, 0.12);
    border-radius: {rad['control']}px;
    padding: 8px 20px;
    min-height: 24px;
    min-width: 96px;
    font-weight: 500;
}}
QPushButton:hover {{ background-color: rgba(255, 255, 255, 0.14); }}
QPushButton:pressed {{ background-color: rgba(255, 255, 255, 0.18); }}
QPushButton:disabled {{ color: rgba(243, 246, 252, 0.35); background-color: rgba(255, 255, 255, 0.04); border-color: rgba(255, 255, 255, 0.08); }}

QPushButton:default, QPushButton[default="true"], #view-button-next {{
    color: #FFFFFF;
    border: none;
    border-radius: 20px;
    background-color: {d['accentSolid']};
    font-weight: 600;
}}
QPushButton:default:hover, #view-button-next:hover {{
    background-color: {d['accent']};
}}
#view-button-next:disabled, QPushButton:default:disabled {{ color: rgba(255, 255, 255, 0.35); background-color: rgba(255, 255, 255, 0.06); }}

QComboBox, QLineEdit, QSpinBox, QPlainTextEdit, QTextEdit {{
    background-color: rgba(255, 255, 255, 0.06);
    color: {d['text']};
    border: 1px solid rgba(255, 255, 255, 0.12);
    border-radius: {rad['control']}px;
    padding: 8px 14px;
    min-height: 24px;
    selection-background-color: {d['accent']};
}}
QComboBox:focus, QLineEdit:focus {{ border-color: {d['accent']}; }}
QComboBox QAbstractItemView {{
    background-color: {d['bgElev']};
    color: {d['text']};
    border: 1px solid rgba(255, 255, 255, 0.12);
    border-radius: {rad['control']}px;
    selection-background-color: {d['accent']};
    padding: 6px;
}}

QListView, QTreeView, QTableView {{
    background-color: rgba(255, 255, 255, 0.04);
    alternate-background-color: rgba(255, 255, 255, 0.06);
    color: {d['text']};
    border: 1px solid rgba(255, 255, 255, 0.10);
    border-radius: {rad['card']}px;
    selection-background-color: rgba(59, 130, 246, 0.42);
    padding: 4px;
}}
QHeaderView::section {{ background-color: transparent; color: {d['textMuted']}; border: none; padding: 8px; }}

QCheckBox, QRadioButton {{ color: {d['text']}; spacing: 10px; padding: 4px 0px; }}
QCheckBox::indicator, QRadioButton::indicator {{ width: 18px; height: 18px; border-radius: 9px; border: 1px solid rgba(255, 255, 255, 0.32); background: transparent; }}
QCheckBox::indicator {{ border-radius: 6px; }}
QCheckBox::indicator:checked, QRadioButton::indicator:checked {{ background-color: {d['accent']}; border-color: {d['accent']}; }}

QProgressBar {{
    background-color: rgba(255, 255, 255, 0.08);
    border: none;
    border-radius: 3px;
    max-height: 6px;
    text-align: center;
    color: transparent;
}}
QProgressBar::chunk {{ border-radius: 3px; background-color: {d['accent']}; }}

QScrollBar:vertical {{ background: transparent; width: 10px; margin: 4px; }}
QScrollBar::handle:vertical {{ background: rgba(255, 255, 255, 0.18); border-radius: 3px; min-height: 30px; }}
QScrollBar::add-line, QScrollBar::sub-line {{ height: 0px; }}

QToolTip {{ background-color: {d['bgElev']}; color: {d['text']}; border: 1px solid rgba(255, 255, 255, 0.12); border-radius: {rad['control']}px; padding: 6px 10px; }}
"""


def main() -> None:
    t = json.loads(TOKENS_FILE.read_text(encoding="utf-8"))
    write_text("shell/theme/Theme.qml", gen_theme_qml(t))
    write_text("shell/theme/Motion.qml", gen_motion_qml(t))
    write_text("assets/tokens/anura-tokens.css", gen_css(t))
    write_text("hypr/colors.conf", gen_hypr_colors(t))
    write_text("config/Kvantum/Anura/Anura.kvconfig", gen_kvantum(t))
    write_text("config/kitty/dark-theme.auto.conf", gen_kitty(t, "dark"))
    write_text("config/kitty/light-theme.auto.conf", gen_kitty(t, "light"))
    write_text("system/calamares/branding/anura-glass/stylesheet.qss", gen_calamares_qss(t))


if __name__ == "__main__":
    main()
