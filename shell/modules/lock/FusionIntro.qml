import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// Fusión Anura al iniciar la sesión (una vez por sesión; shell.qml decide): desde el tono del arranque
// el símbolo de AnuraOS late una vez y se disuelve mientras el fondo del usuario emerge con zoom
// hacia el aspecto de bloqueo (1,3 s); enseguida la onda «Gota de Cristal» lo abre desde el centro y
// la barra y el dock entran detrás (1,25 s). Al terminar la ventana se destruye: el escritorio queda
// sin shader ni capas, solo con su fondo de siempre. No toma el teclado ni los clics.
PanelWindow {
    id: win
    WlrLayershell.namespace: "anura-intro"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region {}

    signal done()
    property real bootLin: 0
    property real lin: 0

    // tono del arranque mientras el fondo termina de cargar (unos cuadros): el escritorio no asoma antes de tiempo
    Rectangle {
        anchors.fill: parent
        visible: !play.running && !win.finished
        color: Theme.bootBase
    }
    property bool finished: false

    FusionSurface {
        id: surf
        anchors.fill: parent
        boot: Fusion.outCubic(win.bootLin)
        look: 1
        unlock: Fusion.outCubic(win.lin)
        pulse: Math.sin(Math.PI * win.lin)
        reveal: win.lin > 0 ? Math.min(1, win.lin * 8) : 0
    }

    // el símbolo del arranque, del mismo tamaño y en el mismo sitio que en Plymouth (148 px, 90 sobre el centro
    // a 1080p; anura-glass.script): late una vez y se disuelve mientras emerge el fondo
    AnuraLogoAnimated {
        readonly property real esc: Math.min(win.width, win.height) / 1080
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -90 * esc
        size: Math.round(148 * esc)
        playing: false
        opacity: surf.ok ? 1 - Math.max(0, Math.min(1, (win.bootLin - 0.25) / 0.5)) : 0
        scale: 1 + 0.06 * Math.sin(Math.PI * Math.min(1, win.bootLin / 0.45)) - 0.08 * Math.max(0, win.bootLin - 0.45)
        visible: opacity > 0
    }

    // empieza cuando el fondo está cargado; sin el shader compilado (o si falla) no hay intro
    Component.onCompleted: { Fusion.chrome = 0; if (surf.ok) play.start() }
    Connections { target: surf; function onOkChanged() { if (surf.ok && !play.running && !win.finished) play.start() } }
    Timer { interval: 1500; running: true; onTriggered: if (!play.running && !win.finished) win.finish() }
    function finish() { finished = true; Fusion.chrome = 1; done() }
    SequentialAnimation {
        id: play
        NumberAnimation { target: win; property: "bootLin"; from: 0; to: 1; duration: Motion.fusionBoot; easing.type: Easing.Linear }
        PauseAnimation { duration: Motion.press }
        NumberAnimation { target: win; property: "lin"; from: 0; to: 1; duration: Motion.fusionWave; easing.type: Easing.Linear }
        ScriptAction { script: win.finish() }
    }
    onLinChanged: if (lin > 0) Fusion.chrome = Fusion.outCubic((lin - 0.30) / 0.66)
}
