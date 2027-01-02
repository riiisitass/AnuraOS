// GENERADO desde assets/tokens/tokens.json por scripts/gen-tokens.py — NO editar a mano.
pragma Singleton
import QtQuick

QtObject {
    id: root

    property bool isDark: true
    property bool flat: false              // sin transparencia; lo pone Prefs.solid
    property bool highContrast: false      // Personalizar › Accesibilidad

    // ── Acentos ─────────────────────────────────────────────
    readonly property var accents: ["#3B82F6", "#06B6D4", "#10B981", "#F59E0B", "#EF4444", "#94A3B8"]
    property color accentPurple: isDark ? "#3B82F6" : "#2563EB"
    readonly property color accentCyan: "#60A5FA"

    // ── Tokens canónicos (v2.1) ─────────────────────────────
    readonly property color bg: isDark ? "#0D121A" : "#EEF4FB"
    readonly property color bgElev: isDark ? "#151C28" : "#FFFFFF"
    readonly property color text: isDark ? "#F3F6FC" : "#11151E"
    readonly property color textMuted: isDark ? "#9BA8BE" : "#4A566B"
    readonly property color border: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.36 : 0.10) : inkA(highContrast ? 0.38 : 0.10)
    readonly property color accent: accentPurple
    readonly property color accentHover: isDark ? Qt.lighter(accentPurple, 1.14) : Qt.darker(accentPurple, 1.14)
    readonly property color ok: isDark ? "#10B981" : "#059669"
    readonly property color warn: isDark ? "#F59E0B" : "#B45309"
    readonly property color danger: isDark ? "#EF4444" : "#DC2626"
    readonly property real glassAlpha: flat ? 1.0 : (isDark ? 0.62 : 0.72)
    readonly property color glassInnerEdge: flat ? "transparent" : (isDark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.72))

    // ── Superficies «Tonal Translúcido» ─────────────────────
    property color wallTint: isDark ? "#0D121A" : "#EEF4FB"
    readonly property real wallMix: 0.08
    function _tint(r, g, b, a) {
        return Qt.rgba(r * (1 - wallMix) + wallTint.r * wallMix, g * (1 - wallMix) + wallTint.g * wallMix, b * (1 - wallMix) + wallTint.b * wallMix, a)
    }
    function _mix(base, acc, ratio) {
        const b = Qt.color(base), a = Qt.color(acc)
        return Qt.rgba(b.r + (a.r - b.r) * ratio, b.g + (a.g - b.g) * ratio, b.b + (a.b - b.b) * ratio, 1)
    }
    property real wallLuma: isDark ? 0.15 : 0.85
    property real wallZoneLuma: wallLuma
    readonly property bool wallIsLight: wallZoneLuma > 0.56
    readonly property color deskText: wallIsLight ? ink : "#FFFFFF"
    readonly property color deskTextShadow: wallIsLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.58)
    readonly property int deskTextWeight: wallIsLight ? Font.DemiBold : Font.Medium
    readonly property color deskHover: wallIsLight ? Qt.rgba(17/255, 21/255, 30/255, 0.07) : Qt.rgba(1, 1, 1, 0.10)
    readonly property color deskEdge: wallIsLight ? Qt.rgba(17/255, 21/255, 30/255, 0.16) : Qt.rgba(1, 1, 1, 0.30)

    readonly property color ink: "#11151E"
    function inkA(a) { return Qt.rgba(17/255, 21/255, 30/255, a) }

    property real glassOpacity: 0
    readonly property real smokeBoost: isDark && wallLuma > 0.56 ? 0.18 : 0
    function _cap(a) { return flat ? 1.0 : Math.max(0.45, Math.min(1.0, a)) }

    // Vidrio unificado (.62 oscuro / .72 claro)
    readonly property color surfaceGlass: isDark
        ? _tint(18/255, 24/255, 35/255, _cap(0.62 + smokeBoost + glassOpacity))
        : _tint(244/255, 248/255, 254/255, _cap(0.72 + glassOpacity))
    readonly property color surfaceLowest: surfaceGlass
    readonly property color surfaceBase: isDark
        ? _tint(18/255, 24/255, 35/255, _cap(0.68 + smokeBoost + glassOpacity))
        : _tint(244/255, 248/255, 254/255, _cap(0.76 + glassOpacity))
    readonly property color windowContent: isDark
        ? _tint(18/255, 24/255, 35/255, _cap(0.84 + glassOpacity * 0.5))
        : _tint(244/255, 248/255, 254/255, _cap(0.86 + glassOpacity * 0.5))
    readonly property color surfaceHigh: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.14 : 0.08) : Qt.rgba(1, 1, 1, 0.74)
    readonly property color surfaceHighest: isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.90)
    // Menús sin blur de respaldo (Modo Ligero / Juego)
    readonly property color menuSmoke: isDark ? Qt.rgba(18/255, 24/255, 35/255, 0.96) : Qt.rgba(244/255, 248/255, 254/255, 0.98)

    // ── Contenedores activos tonales ────────────────────────
    readonly property color tonalContainer: isDark ? _mix("#1E2636", accentPurple, 0.30) : _mix("#FFFFFF", accentPurple, 0.24)
    readonly property color tonalContainerHover: isDark ? _mix("#1E2636", accentPurple, 0.42) : _mix("#FFFFFF", accentPurple, 0.34)
    readonly property color inkOnTonal: isDark ? "#E6F0FF" : _mix("#0F172A", accentPurple, 0.22)
    readonly property color accentSolid: isDark ? "#2563EB" : Qt.darker(accentPurple, 1.22)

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
        ? _tint(18/255, 24/255, 35/255, _cap(0.72 + smokeBoost + glassOpacity))
        : _tint(244/255, 248/255, 254/255, _cap(0.8 + glassOpacity))
    readonly property color windowSidebar: surfaceGlass
    readonly property color cardFill: surfaceHigh

    // ── Texto (WCAG AA en ambos modos) ──────────────────────
    readonly property color textPrimary: isDark
        ? (highContrast ? "#FFFFFF" : "#F3F6FC")
        : (highContrast ? "#000000" : "#11151E")
    readonly property color textSecondary: isDark
        ? (highContrast ? "#D5DFEE" : "#9BA8BE")
        : (highContrast ? "#2B3445" : "#4A566B")

    // ── Semánticos ──────────────────────────────────────────
    readonly property color success: isDark ? "#10B981" : "#059669"
    readonly property color errorInk: isDark ? "#FF8A8A" : "#B91C1C"
    readonly property color warning: isDark ? "#F59E0B" : "#B45309"
    readonly property color warningInk: isDark ? "#FBBF24" : "#92400E"
    readonly property color error: isDark ? "#EF4444" : "#DC2626"
    readonly property color errorFill: isDark ? "#B3261E" : "#B91C1C"
    readonly property color textMono: isDark ? "#B2F2D9" : "#0F5C43"

    // ── Velos y sombras ─────────────────────────────────────
    readonly property color bootBlack: "#0B0B10"
    readonly property color bootBase: isDark ? "#0D121A" : "#EEF4FB"
    readonly property color photoShadow: "#0A1830"
    readonly property color modalVeil: isDark ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(15/255, 23/255, 42/255, 0.34)
    readonly property color scrim: isDark ? Qt.alpha(bg, 0.42) : Qt.rgba(15/255, 23/255, 42/255, 0.24)
    function sunken(a) { return isDark ? Qt.rgba(0, 0, 0, a) : surfaceHigh }

    // ── Radios (estrictos: ventanas 14 · cards/paneles 16 · controles 10 · pills 999) ──
    readonly property int radiusWindow:  14
    readonly property int radiusCard:    16
    readonly property int radiusPanel:   16
    readonly property int radiusControl: 10
    readonly property int radiusXs:      10
    readonly property int radiusSm:      10
    readonly property int radiusMd:      14
    readonly property int radiusLg:      16
    readonly property int radiusXl:      16
    readonly property int radiusFull:    999

    // ── Tipografía (escala 12/13/14/16/20/28/40) ──
    readonly property string fontUi:        "Inter"
    readonly property string fontMono:      "JetBrains Mono"
    readonly property string fontSerif:     "Noto Serif"
    readonly property string fontRounded:   "Nunito"
    readonly property string fontGeometric: "Comfortaa"
    readonly property string fontHand:      "Fantasque Sans Mono"
    readonly property int typeXs:    12
    readonly property int typeSm:    13
    readonly property int typeMd:    14
    readonly property int typeLg:    16
    readonly property int typeXl:    20
    readonly property int type2xl:   28
    readonly property int type3xl:   40
    readonly property int titleSize: 20
    readonly property int bodySize:  13
    readonly property int labelSize: 12
    readonly property int monoSize:  12

    // ── Tamaños de Ribbit ───────────────────────────────────
    readonly property int orbIsland:  28
    readonly property int orbCapsule: 44
    readonly property int orbPanel:   48

    // ── Espaciado (base 4px) ────────────────────────────────
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space5: 20
    readonly property int space6: 24
    readonly property int space8: 32

    // ── Chrome de ventana y barra superior ──────────────────
    readonly property int titlebarHeight:   44
    readonly property int titlebarTextSize: 13
    readonly property int windowButtonSize: 28
    readonly property int barHeight:        44
    readonly property int barMargin:        12
    readonly property int iconSize:         18
    readonly property int hitSize:          40

    // ── Dock ────────────────────────────────────────────────
    readonly property int dockHeight:   60
    readonly property int dockTile:     44
    readonly property int dockGlyph:    24
    readonly property real dockHoverScale: 1.18
    readonly property int dockHoverLift:   4

    // Estados de interacción sobre vidrio
    readonly property color hoverTint: surfaceHighest
    readonly property color pressTint: isDark ? Qt.rgba(1, 1, 1, 0.18) : inkA(0.13)
}
