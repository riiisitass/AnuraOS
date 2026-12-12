pragma Singleton
import QtQuick

// RanitaxOS v2.0 · Liquid Glass (Figma «37 · Hoja de Design Tokens»).
// Único lugar con colores literales. Cambia `Theme.isDark` en caliente.
QtObject {
    id: root

    property bool isDark: true

    // ── Acentos ─────────────────────────────────────────────
    readonly property color accentPurple: "#8B5CF6"
    readonly property color accentCyan:   "#38BDF8"

    // ── Superficies Liquid Glass ────────────────────────────
    readonly property color glassBase: isDark
        ? Qt.rgba(18/255, 18/255, 28/255, 0.72)
        : Qt.rgba(245/255, 247/255, 252/255, 0.75)
    readonly property color glassElevated: isDark
        ? Qt.rgba(24/255, 24/255, 38/255, 0.80)
        : Qt.rgba(1, 1, 1, 0.85)
    readonly property color borderSpecular: isDark
        ? Qt.rgba(1, 1, 1, 0.14)
        : Qt.rgba(1, 1, 1, 0.65)

    // ── Texto (alto contraste según modo) ───────────────────
    readonly property color textPrimary: isDark
        ? Qt.rgba(1, 1, 1, 0.95)
        : Qt.rgba(14/255, 16/255, 28/255, 0.92)
    readonly property color textSecondary: isDark
        ? Qt.rgba(1, 1, 1, 0.60)
        : Qt.rgba(14/255, 16/255, 28/255, 0.60)

    // ── Semánticos ──────────────────────────────────────────
    readonly property color success: "#10B981"
    readonly property color warning: "#F59E0B"
    readonly property color error:   "#EF4444"

    // ── Radios ──────────────────────────────────────────────
    readonly property int radiusXs:   8
    readonly property int radiusMd:   14
    readonly property int radiusLg:   20
    readonly property int radiusFull: 999

    // ── Tipografía ──────────────────────────────────────────
    readonly property string fontUi:   "Inter"
    readonly property string fontMono: "JetBrains Mono"
    readonly property int titleSize: 22
    readonly property int bodySize:  13
    readonly property int labelSize: 11
    readonly property int monoSize:  12

    // ── Tamaños de Ribbit ───────────────────────────────────
    readonly property int orbIsland:  28
    readonly property int orbCapsule: 44
    readonly property int orbPanel:   48
}
