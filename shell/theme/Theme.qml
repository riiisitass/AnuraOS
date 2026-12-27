pragma Singleton
import QtQuick

// AnuraOS v2 · Tonal Translúcido: planos tonales sin bordes sobre cristal esmerilado real.
// Único lugar con colores literales. Cambia `Theme.isDark` en caliente.
QtObject {
    id: root

    property bool isDark: true
    property bool flat: false              // sin transparencia; lo pone Prefs.solid
    property bool highContrast: false      // Personalizar › Accesibilidad

    // ── Acentos ─────────────────────────────────────────────
    // Acento principal: Azul Zafiro por defecto; el selector de fondos puede cambiarlo
    // por otro de la paleta aprobada (accents) o por el del fondo actual.
    readonly property var accents: ["#3B82F6", "#06B6D4", "#10B981", "#F59E0B", "#EF4444", "#94A3B8"]
    property color accentPurple: "#3B82F6"
    readonly property color accentCyan:   "#60A5FA"

    // ── Superficies «Tonal Translúcido» ─────────────────────
    // Escalones tonales semitransparentes afuera (con el blur real de Hyprland detrás) y planos
    // tonales limpios adentro. Sin bordes de 1 px internos, sin biseles ni filos de luz.
    // color medio del fondo de pantalla (lo calcula Wallpaper): el vidrio toma un 6 % de él y deja de
    // verse gris sobre fondos cálidos o fríos
    property color wallTint: isDark ? "#0F131B" : "#DCE9F8"
    readonly property real wallMix: 0.10
    function _tint(r, g, b, a) {
        return Qt.rgba(r * (1 - wallMix) + wallTint.r * wallMix, g * (1 - wallMix) + wallTint.g * wallMix, b * (1 - wallMix) + wallTint.b * wallMix, a)
    }
    // mezcla de dos colores (ratio = cuánto de «accent» entra sobre «base»), opaca
    function _mix(base, accent, ratio) {
        const b = Qt.color(base), a = Qt.color(accent)
        return Qt.rgba(b.r + (a.r - b.r) * ratio, b.g + (a.g - b.g) * ratio, b.b + (a.b - b.b) * ratio, 1)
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

    // Densidad del cristal (Personalizar › Estilos): Sutil, Equilibrado, Sólido
    property real glassOpacity: 0

    // modo oscuro sobre una foto clara propia: el blur del fondo aclaraba las islas y el texto blanco
    // perdía contraste; se espesan lo justo para seguir siendo vidrio oscuro
    readonly property real smokeBoost: isDark && wallLuma > 0.56 ? 0.16 : 0
    function _cap(a) { return Math.min(1, a) }

    // Escalón 1 · islas de la barra, dock y lateral de las ventanas del shell
    readonly property color surfaceLowest: isDark
        ? _tint(15/255, 19/255, 27/255, _cap(0.68 + smokeBoost + glassOpacity))
        : _tint(234/255, 242/255, 252/255, _cap(0.72 + glassOpacity))
    // Escalón 2 · centro de control, menús, lanzador, popovers, widgets, OSD
    readonly property color surfaceBase: isDark
        ? _tint(23/255, 28/255, 38/255, _cap(0.76 + glassOpacity))
        : _tint(244/255, 249/255, 255/255, _cap(0.76 + glassOpacity))
    // área de trabajo de Personalizar y Anura Store: algo más densa que el lateral, para leer cómodo
    readonly property color windowContent: isDark
        ? _tint(19/255, 24/255, 34/255, _cap(0.88 + glassOpacity * 0.5))
        : _tint(244/255, 248/255, 254/255, _cap(0.86 + glassOpacity * 0.5))
    // planos interiores: tarjetas más claras en modo claro para dar volumen sobre el vidrio translúcido
    readonly property color surfaceHigh: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.12 : 0.08) : Qt.rgba(1, 1, 1, 0.72)
    // hover suave sobre filas, botones y tarjetas
    readonly property color surfaceHighest: isDark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.88)
    // PopupWindow sin blur del compositor (menú del dock, de la papelera, de la barra)
    readonly property color menuSmoke: isDark ? Qt.rgba(23/255, 28/255, 38/255, 0.94) : Qt.rgba(244/255, 248/255, 254/255, 0.98)

    // ── Contenedores activos pastel-tonales (siguen al acento elegido) ──
    readonly property color tonalContainer: isDark ? _mix("#1E2636", accentPurple, 0.30) : _mix("#FFFFFF", accentPurple, 0.34)
    readonly property color tonalContainerHover: isDark ? _mix("#1E2636", accentPurple, 0.40) : _mix("#FFFFFF", accentPurple, 0.42)
    // (no se llama «onTonalContainer»: junto a la propiedad tonalContainer, QML lo leía vacío y pintaba negro)
    readonly property color inkOnTonal: isDark ? "#E6F0FF" : _mix("#0F172A", accentPurple, 0.22)
    // acento plano para los pocos llamados a la acción (Siguiente, Instalar): cobalto con alto contraste en claro
    readonly property color accentSolid: isDark ? accentPurple : Qt.darker(accentPurple, 1.18)

    // ── Bordes ──
    // ninguno adentro; afuera, solo de día un halo casi imperceptible para que un panel blanco no se
    // pierda contra la zona blanca del fondo
    readonly property color glassOuterBorder: highContrast ? (isDark ? Qt.rgba(1, 1, 1, 0.38) : inkA(0.42)) : isDark ? "transparent" : inkA(0.07)
    readonly property color smokeBorder: glassOuterBorder
    // filo de los paneles que se abren encima: de noche, un panel oscuro sobre una ventana oscura no se distinguía. Sin
    // transparencia (Modo Ligero, Modo Juego) no hay blur ni sombra que ayuden, y se marca más
    readonly property color panelBorder: highContrast ? glassOuterBorder : isDark ? Qt.rgba(1, 1, 1, flat ? 0.16 : 0.10) : inkA(flat ? 0.18 : 0.07)
    readonly property color menuBorder: panelBorder
    readonly property color glassBevel: "transparent"
    readonly property real glassSpecular: 0
    readonly property color innerBorder: highContrast ? (isDark ? Qt.rgba(1, 1, 1, 0.38) : inkA(0.42)) : "transparent"
    readonly property color borderSpecular: "transparent"
    // solo separadores de lista donde de verdad hacen falta
    readonly property color dividerColor: isDark ? Qt.rgba(1, 1, 1, highContrast ? 0.28 : 0.04) : inkA(highContrast ? 0.28 : 0.04)
    // rayita que separa grupos dentro de una cápsula (barra, dock, captura): se tiene que ver sin marcar borde
    readonly property color separator: isDark ? Qt.rgba(1, 1, 1, 0.16) : inkA(0.14)

    // ── Nombres anteriores (compatibilidad) ──
    readonly property color glassSmoke: surfaceLowest
    readonly property color glassBase: surfaceBase
    readonly property color glassElevated: surfaceBase
    readonly property color menuGlass: surfaceBase
    readonly property color windowSidebar: surfaceLowest
    readonly property color cardFill: surfaceHigh

    // ── Texto (alto contraste según modo) ───────────────────
    readonly property color textPrimary: isDark
        ? Qt.rgba(1, 1, 1, highContrast ? 1 : 0.95)
        : inkA(highContrast ? 1 : 0.96)
    readonly property color textSecondary: isDark
        ? Qt.rgba(1, 1, 1, highContrast ? 0.86 : 0.60)
        : inkA(highContrast ? 0.88 : 0.62)

    // ── Semánticos ──────────────────────────────────────────
    readonly property color success: "#10B981"
    readonly property color errorInk: isDark ? "#FF8A8A" : "#B42318"     // para texto: el rojo puro cansa y se lee poco
    readonly property color warning: "#F59E0B"
    readonly property color warningInk: isDark ? "#F59E0B" : "#8A5200"     // para texto: el ámbar no se lee sobre fondo claro
    readonly property color error:   "#EF4444"
    // relleno rojo con texto blanco encima (detener, borrar, contraseña incorrecta): «error» es para texto e íconos
    readonly property color errorFill: "#B3261E"
    readonly property color textMono: isDark ? "#B2F2D9" : "#0F5C43"   // código; en claro, verde oscuro (el pálido no se leía)

    // ── Velos y sombras ─────────────────────────────────────
    // color de la pantalla antes de que haya fondo: el mismo del arranque, para que no parpadee
    readonly property color bootBlack: "#0B0B10"
    readonly property color bootBase: isDark ? "#0B1220" : "#CFE0F5"
    // sombra azulada bajo texto suelto sobre la foto (reloj, nombre en el bloqueo)
    readonly property color photoShadow: "#0A1830"
    // velo que tapa el escritorio detrás de una pregunta (contraseña, bóveda)
    readonly property color modalVeil: isDark ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(15/255, 23/255, 42/255, 0.34)
    // penumbra detrás de un panel centrado: de día también oscurece; con un velo blanco la tarjeta blanca no se veía
    readonly property color scrim: isDark ? Qt.alpha(surfaceBase, 0.38) : Qt.rgba(15/255, 23/255, 42/255, 0.24)
    // hueco dentro de un panel (campos, miniaturas): negro translúcido de noche, tarjeta clara de día
    function sunken(a) { return isDark ? Qt.rgba(0, 0, 0, a) : surfaceHigh }

    // ── Radios ──────────────────────────────────────────────
    readonly property int radiusXs:   10
    readonly property int radiusSm:   14
    readonly property int radiusMd:   16
    readonly property int radiusLg:   22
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
    readonly property color hoverTint: surfaceHighest
    readonly property color pressTint: isDark ? Qt.rgba(1, 1, 1, 0.18) : inkA(0.13)
}
