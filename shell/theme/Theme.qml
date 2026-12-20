pragma Singleton
import QtQuick

// AnuraOS v2 · Liquid Glass (Figma «37 · Hoja de Design Tokens»).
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
    // luminancia perceptual del fondo (0.2126 R + 0.7152 G + 0.0722 B), global y de la zona de arriba a la
    // izquierda (Papelera e íconos). La mide Wallpaper.measureTint(); mientras tanto se supone según el modo.
    property real wallLuma: isDark ? 0.15 : 0.85
    property real wallZoneLuma: wallLuma
    // fondo claro detrás de los íconos del escritorio: las etiquetas pasan a tinta oscura
    readonly property bool wallIsLight: wallZoneLuma > 0.56
    // etiquetas y estados del escritorio: dependen del fondo real, no del modo
    readonly property color deskText: wallIsLight ? ink : "#FFFFFF"
    readonly property color deskTextShadow: wallIsLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(0, 0, 0, 0.58)
    readonly property int deskTextWeight: wallIsLight ? Font.DemiBold : Font.Medium
    readonly property color deskHover: wallIsLight ? Qt.rgba(17/255, 21/255, 30/255, 0.07) : Qt.rgba(1, 1, 1, 0.10)
    readonly property color deskEdge: wallIsLight ? Qt.rgba(17/255, 21/255, 30/255, 0.16) : Qt.rgba(1, 1, 1, 0.30)

    // tinta de AnuraOS para el modo claro (#11151E)
    readonly property color ink: "#11151E"
    function inkA(a) { return Qt.rgba(17/255, 21/255, 30/255, a) }

    // Perfil de cristal (Personalizar › Estilos): Sutil +0.12, Liquid Glass 0, Intenso −0.14
    property real glassOpacity: 0

    // Nivel 1 · barra superior (3 islas), dock y widgets: cristal profundo y limpio, nunca gris lavado
    // modo oscuro sobre una foto clara propia: al 48 % el blur del fondo dejaba las islas gris medio y el
    // texto blanco sin contraste; se espesan lo justo para seguir siendo vidrio oscuro
    readonly property real smokeBoost: isDark && wallLuma > 0.56 ? 0.22 : 0
    readonly property color glassSmoke: isDark ? _tint(14/255, 18/255, 28/255, 0.48 + smokeBoost + glassOpacity) : _tint(1, 1, 1, 0.62 + glassOpacity)
    // borde exterior de 1 px del vidrio: blanco tenue de noche; de día, tinta muy suave que lo separa del fondo claro
    readonly property color smokeBorder: isDark ? Qt.rgba(1, 1, 1, 0.18) : inkA(0.12)
    readonly property color glassOuterBorder: isDark ? Qt.rgba(1, 1, 1, 0.18) : inkA(0.13)
    // bisel interior luminoso (1 px adentro) y filo especular superior: el canto de un vidrio pulido
    readonly property color glassBevel: isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.85)
    readonly property real glassSpecular: isDark ? 0.42 : 0.95
    // bordes sutiles interiores (controles, filas y pistas dentro de una tarjeta)
    readonly property color innerBorder: isDark ? Qt.rgba(1, 1, 1, 0.13) : inkA(0.12)
    readonly property color dividerColor: isDark ? Qt.rgba(1, 1, 1, 0.10) : inkA(0.09)

    // Nivel 2 · menús, centro de control, lanzador y popovers
    // con blur del compositor (capas ranitax-overlay): vidrio translúcido de verdad, el fondo se siente vivo
    readonly property color menuGlass: isDark ? _tint(15/255, 19/255, 30/255, 0.72 + glassOpacity) : _tint(252/255, 253/255, 1, 0.76 + glassOpacity)
    // PopupWindow sin blur (menú del dock, de la papelera, de la barra): esmerilado más denso pero limpio
    readonly property color menuSmoke: isDark ? Qt.rgba(18/255, 22/255, 34/255, 0.88) : Qt.rgba(250/255, 252/255, 1, 0.92)
    readonly property color menuBorder: isDark ? Qt.rgba(1, 1, 1, 0.16) : inkA(0.14)
    readonly property color glassBase: isDark
        ? _tint(15/255, 19/255, 30/255, 0.62 + glassOpacity)
        : _tint(252/255, 253/255, 1, 0.72 + glassOpacity)
    readonly property color glassElevated: isDark
        ? _tint(15/255, 19/255, 30/255, 0.72 + glassOpacity)
        : _tint(252/255, 253/255, 1, 0.78 + glassOpacity)

    // Nivel 3 · ventanas de apps (Personalizar, Anura Store): lateral translúcido + contenido más limpio
    readonly property color windowSidebar: isDark ? Qt.rgba(14/255, 18/255, 28/255, 0.56) : Qt.rgba(246/255, 248/255, 252/255, 0.66)
    readonly property color windowContent: isDark ? Qt.rgba(14/255, 17/255, 26/255, 0.80) : Qt.rgba(1, 1, 1, 0.86)
    // tarjetas dentro de una ventana o panel: un plano más arriba, sin gris sucio en modo claro
    readonly property color cardFill: isDark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.70)

    // canto de luz: de noche blanco; de día la tinta, porque el blanco sobre blanco desaparece
    readonly property color borderSpecular: isDark
        ? Qt.rgba(1, 1, 1, 0.32)
        : inkA(0.13)

    // ── Texto (alto contraste según modo) ───────────────────
    readonly property color textPrimary: isDark
        ? Qt.rgba(1, 1, 1, 0.95)
        : inkA(0.96)
    readonly property color textSecondary: isDark
        ? Qt.rgba(1, 1, 1, 0.60)
        : inkA(0.62)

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
    readonly property color hoverTint: isDark ? Qt.rgba(1, 1, 1, 0.08) : inkA(0.055)
    readonly property color pressTint: isDark ? Qt.rgba(1, 1, 1, 0.14) : inkA(0.10)
}
