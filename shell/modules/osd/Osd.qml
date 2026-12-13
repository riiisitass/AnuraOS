import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../theme"
import "../../components"
import "../../services"

// OSD (Figma Frame 22): píldora vertical al borde derecho para volumen y brillo.
// Barra con el gradiente firma, porcentaje arriba e ícono abajo; se oculta sola
// tras 1,8 s. No recibe clics ni teclado (mask vacía).
//   Volumen: reacciona solo a los cambios de PipeWire.
//   Brillo:  qs -p … ipc call osd brightness   (lo llaman los atajos tras brightnessctl)
PanelWindow {
    id: osd

    property string kind: "volume"          // "volume" | "brightness"
    property real value: 0
    property bool muted: false
    property bool showing: false
    property bool _ready: false             // ignora los valores del arranque

    function show(k, v, m) {
        kind = k; value = Math.max(0, Math.min(1, v)); muted = !!m
        showing = !OsdState.islandAvailable   // con la isla central visible, el OSD va en la isla
        OsdState.kind = k; OsdState.value = value; OsdState.muted = muted; OsdState.showing = true
        hideTimer.restart()
    }
    function showBrightness() { brightnessProc.running = true }

    WlrLayershell.namespace: "ranitax-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors.right: true
    margins.right: Theme.barMargin
    implicitWidth: 56 + Theme.space6
    implicitHeight: 220
    color: "transparent"
    visible: showing || pill.opacity > 0.01
    mask: Region {}

    Connections {
        target: SystemStatus
        function onVolumeChanged() { if (osd._ready) osd.show("volume", SystemStatus.volume, SystemStatus.muted) }
        function onMutedChanged() { if (osd._ready) osd.show("volume", SystemStatus.volume, SystemStatus.muted) }
    }
    Timer { interval: 2000; running: true; onTriggered: osd._ready = true }
    Timer { id: hideTimer; interval: 1800; onTriggered: { osd.showing = false; OsdState.showing = false } }

    // brightnessctl -m → "dispositivo,clase,actual,porcentaje%,máximo"
    Process {
        id: brightnessProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                if (f.length >= 4) osd.show("brightness", parseInt(f[3]) / 100, false)
            }
        }
    }

    GlassPanel {
        // cristal ahumado como el resto del escritorio
        tint: Prefs.blurIslands ? Qt.alpha(Theme.glassSmoke, Math.min(1, Theme.glassSmoke.a + 0.06)) : Theme.glassElevated
        borderColor: Theme.smokeBorder
        veil: Prefs.blurIslands
        id: pill
        elevated: true
        radius: Theme.radiusFull
        width: 52
        height: 200
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        opacity: osd.showing ? 1 : 0
        property real dx: osd.showing ? 0 : 16
        anchors.rightMargin: -dx
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on dx { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: 0.1 } }

        Txt {
            id: pct
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.space3
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: osd.muted ? "—" : Math.round(osd.value * 100) + "%"
            font.pixelSize: Theme.labelSize + 1
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }

        // Pista vertical
        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            y: pct.y + pct.height + Theme.space2
            width: 6
            height: icon.y - y - Theme.space3
            radius: 3
            color: Theme.hoverTint

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(width, parent.height * (osd.muted ? 0 : osd.value))
                radius: 3
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.accentCyan }
                    GradientStop { position: 1.0; color: Theme.accentPurple }
                }
                Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
            }
        }

        Icon {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - Theme.space3
            size: 18
            name: osd.kind === "brightness" ? ""
                : osd.muted || osd.value === 0 ? "volume-off" : osd.value < 0.5 ? "volume-low" : "volume"
            themeName: osd.kind === "brightness" ? "display-brightness-symbolic" : (themeNames[name] ?? "")
        }
    }
}
