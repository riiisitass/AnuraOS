pragma Singleton
import QtQuick

// RanitaxOS v2.0 · Liquid Glass (Figma «37 · Hoja de Design Tokens»).
// Único lugar con colores literales. Cambia `Theme.isDark` en caliente.
QtObject {
    id: root

    property bool isDark: true

    // ── Acentos ─────────────────────────────────────────────
    // Acento principal: morado por defecto; el selector de fondos puede cambiarlo
    // por otro de la paleta aprobada (accents) o por el del fondo actual.
    readonly property var accents: ["#8B5CF6", "#3B82F6", "#22D3EE", "#4ADE80", "#FB923C", "#9CA3AF"]
    property color accentPurple: "#8B5CF6"
    readonly property color accentCyan:   "#38BDF8"

    // ── Superficies Liquid Glass ────────────────────────────
    // color medio del fondo de pantalla (lo calcula Wallpaper): el vidrio toma un 7 % de él y deja de
    // verse gris sobre fondos cálidos o fríos
    property color wallTint: isDark ? "#0D0F1C" : "#F5F7FC"
    readonly property real wallMix: 0.07
    function _tint(r, g, b, a) {
        return Qt.rgba(r * (1 - wallMix) + wallTint.r * wallMix, g * (1 - wallMix) + wallTint.g * wallMix, b * (1 - wallMix) + wallTint.b * wallMix, a)
    }
    // Perfil de cristal (Personalizar › Estilos): Sutil +0.12, Liquid Glass 0, Intenso −0.14
    property real glassOpacity: 0
    // cristal ahumado (widgets, islas de la barra, dock): gris neutro y bajo, deja ver el blur
    readonly property color glassSmoke: isDark ? _tint(0.10, 0.11, 0.14, 0.26 + glassOpacity) : _tint(1, 1, 1, 0.40 + glassOpacity)
    readonly property color smokeBorder: isDark ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.62)
    // bordes sutiles interiores (controles, filas y pistas dentro de una tarjeta)
    readonly property color innerBorder: isDark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(14/255, 16/255, 28/255, 0.14)
    readonly property color dividerColor: isDark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(14/255, 16/255, 28/255, 0.10)
    // menús contextuales y emergentes sin blur: gris ahumado casi opaco (no azul marino)
    readonly property color menuSmoke: isDark ? Qt.rgba(0.13, 0.14, 0.18, 0.95) : Qt.rgba(0.97, 0.97, 0.99, 0.96)
    readonly property color glassBase: isDark
        ? _tint(13/255, 15/255, 28/255, 0.42 + glassOpacity)   // Figma: #0d0f1c6b
        : _tint(245/255, 247/255, 252/255, 0.75 + glassOpacity)
    readonly property color glassElevated: isDark
        ? _tint(13/255, 15/255, 28/255, 0.52 + glassOpacity)
        : _tint(1, 1, 1, 0.85 + glassOpacity)
    // el canto de luz blanco es lo que hace que el panel se lea como cristal (Figma: #ffffff8c)
    readonly property color borderSpecular: isDark
        ? Qt.rgba(1, 1, 1, 0.45)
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
    readonly property color textMono: "#B2F2D9"   // código en tarjetas oscuras

    // ── Radios ──────────────────────────────────────────────
    readonly property int radiusXs:   8
    readonly property int radiusSm:   10
    readonly property int radiusMd:   14
    readonly property int radiusLg:   20
    readonly property int radiusXl:   24
    readonly property int radiusFull: 999

    // ── Tipografía ──────────────────────────────────────────
    readonly property string fontUi:   "Inter"
    readonly property string fontMono: "JetBrains Mono"
    readonly property string fontSerif: "Noto Serif"
    readonly property string fontRounded: "Nunito"
    readonly property string fontGeometric: "Comfortaa"
    readonly property string fontHand: "Fantasque Sans Mono"
    readonly property int titleSize: 22
    readonly property int bodySize:  13
    readonly property int labelSize: 11
    readonly property int monoSize:  12

    // ── Tamaños de Ribbit ───────────────────────────────────
    readonly property int orbIsland:  28
    readonly property int orbCapsule: 44
    readonly property int orbPanel:   48

    // ── Espaciado (múltiplos de 4) ──────────────────────────
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space6: 24

    // ── Barra superior ──────────────────────────────────────
    readonly property int barHeight: 44     // islas: dentro de 36–46 px
    readonly property int barMargin: 12     // separación flotante del borde
    readonly property int iconSize:  18
    readonly property int hitSize:   36     // área clicable mínima

    // ── Dock ────────────────────────────────────────────────
    readonly property int dockHeight:   60     // píldora
    readonly property int dockTile:     44     // área clicable de cada ícono (36–46)
    readonly property int dockGlyph:    24
    readonly property real dockHoverScale: 1.18
    readonly property int dockHoverLift:   4

    // Estados de interacción sobre vidrio
    readonly property color hoverTint: isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color pressTint: isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)
}
