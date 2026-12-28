import QtQuick
import "../theme"
import "../services"

// Fusión Anura: el fondo del usuario pasado por shaders/fusion_anura.frag. Quien lo usa anima
// boot, unlock, pulse y look; el agua solo corre (uTime) con `breathing`, el agua activa, fuera de
// llvmpipe y del Modo Juego. Sin el .qsb compilado (o si falla), `ok` es false y quien lo usa
// vuelve a su animación de siempre.
Item {
    id: root

    property string source: Wallpaper.source
    property real boot: 1
    property real unlock: 0
    property real pulse: 0
    property real look: 1
    property real dim: 0
    property real reveal: 0
    property point origin: Qt.point(0.5, 0.5)
    property point mouse: Qt.point(0, 0)
    property bool breathing: false       // agua en movimiento (solo mientras se mira el bloqueo)
    readonly property bool ok: fx.status !== ShaderEffect.Error && wall.status === Image.Ready

    Image {
        id: wall
        anchors.fill: parent
        visible: false
        source: root.source ? Paths.url(root.source) : ""
        // con 8 % de más: el bloqueo la muestra con un leve acercamiento
        sourceSize.width: Math.min(3840, Math.ceil((root.width > 0 ? root.width : 1920) * Screen.devicePixelRatio * 1.08))
        mipmap: true
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: wall.status === Image.Ready
        fragmentShader: Qt.resolvedUrl("../shaders/fusion_anura.frag.qsb")
        property variant source: wall
        property size uRes: Qt.size(width, height)
        // el shader recibe la foto entera, sin el recorte de fillMode: en pantallas que no son 16:9 salía estirada
        readonly property real ar: wall.implicitHeight > 0 && height > 0 ? wall.implicitWidth / wall.implicitHeight / (width / height) : 1
        property size uFit: Qt.size(ar > 1 ? 1 / ar : 1, ar < 1 ? ar : 1)
        property real uTime: 0
        property real uBoot: root.boot
        property real uUnlock: root.unlock
        property real uPulse: root.pulse
        property real uDark: Theme.isDark ? 1 : 0
        property real uWater: Fusion.water ? 1 : 0
        property real uLowPower: Fusion.lowPower ? 1 : 0
        property real uLook: root.look
        property real uDim: root.dim
        property real uReveal: root.reveal
        property vector3d uTint: Fusion.tint
        property point uOrigin: root.origin
        property point uMouse: root.mouse
        NumberAnimation on uTime {
            running: root.breathing && Fusion.water && !Fusion.lowPower && root.visible && !SystemStatus.gameMode && !SystemStatus.covered
            from: 0; to: 600; duration: 600000; loops: Animation.Infinite
        }
    }
}
