import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Primer contacto con Ribbit AI (Figma Frame 35): tarjeta modal sobre un velo oscuro.
// Se muestra sola una única vez; después queda la marca en
// ~/.local/state/anura/ribbit-welcome-seen. Para volver a verla:
//   qs -p … ipc call ribbit welcome
OverlayWindow {
    id: win
    name: "ribbit-welcome"

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura"

    function markSeen() {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && touch "$1/ribbit-welcome-seen"', "sh", stateDir])
    }
    function dismiss() { markSeen(); Overlays.close() }
    function tryRibbit() { markSeen(); Overlays.open("ribbit-capsule") }

    // Primer arranque: si no existe la marca, abrir tras un momento
    FileView {
        id: seen
        path: win.stateDir + "/ribbit-welcome-seen"
        printErrors: false
        onLoadFailed: firstRun.start()
    }
    Timer {
        id: firstRun
        interval: 1500
        onTriggered: if (Overlays.active === "") Overlays.open("ribbit-welcome")
    }

    // Velo
    Rectangle {
        anchors.fill: parent
        color: (Theme.isDark ? Qt.rgba(0, 0, 0, 0.32) : Qt.rgba(234 / 255, 239 / 255, 247 / 255, 0.55))
    }

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: 30
        width: 900
        height: 620
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.94
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        // Halo morado detrás del orbe: anillos concéntricos muy suaves
        Repeater {
            model: 4
            Rectangle {
                required property int index
                anchors.centerIn: orb
                width: 120 + index * 14; height: width; radius: width / 2
                color: Qt.alpha(Theme.accentPurple, 0.07 - index * 0.015)
            }
        }
        RibbitOrb {
            id: orb
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            size: 116
            // recibe bailando un momento y se queda contento
            state: hello.running ? "baila" : "feliz"
            Timer { id: hello; interval: 6500; running: false }
            Connections { target: win; function onShownChanged() { if (win.shown && !Prefs.lightMode) hello.restart() } }
        }

        Txt {
            id: title
            anchors.horizontalCenter: parent.horizontalCenter
            y: orb.y + orb.height + Theme.space6    // buen margen bajo el orbe
            width: parent.width - 80
            horizontalAlignment: Text.AlignHCenter
            text: "Hola, soy Ribbit"
            font.pixelSize: 30
            font.weight: Font.DemiBold
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            y: title.y + title.height + Theme.space3
            width: 660
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            text: "Tu asistente local en AnuraOS. Privado, rápido y siempre listo con Super + A."
            font.pixelSize: Theme.bodySize + 2
            color: Theme.textSecondary
        }

        // Tres tarjetas
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 248
            spacing: 24
            Repeater {
                model: [
                    { icon: "computer-symbolic",           title: "100 % Local",         body: "Corre directo en tu equipo sin enviar tus datos a la nube." },
                    { icon: "preferences-system-symbolic", title: "Control del sistema", body: "Cambia ajustes, lee tus archivos o háblale por el micrófono." },
                    { icon: "starred-symbolic",            title: "A tu estilo",         body: "Elige entre expresiones animadas o modo cristal abstracto." }
                ]
                Rectangle {
                    required property var modelData
                    width: 270; height: 190
                    radius: 18
                    color: Qt.alpha(Theme.glassBase, 0.75)
                    border.width: 1
                    border.color: Theme.borderSpecular

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 25
                        width: 46; height: 46; radius: 13
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Theme.accentPurple }
                            GradientStop { position: 1.0; color: Theme.accentPurple }
                        }
                        Icon { anchors.centerIn: parent; themeName: modelData.icon; size: 22 }
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 87
                        width: parent.width - Theme.space4 * 2
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.title
                        font.pixelSize: Theme.bodySize + 3
                        font.weight: Font.DemiBold
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 117
                        width: 226
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        text: modelData.body
                        color: Theme.textSecondary
                    }
                }
            }
        }

        // Pie: estado del modelo · Ahora no · Probar Ribbit →
        Rectangle {
            x: 38; y: 542
            height: 34
            width: pillRow.implicitWidth + 30
            radius: 17
            color: Theme.surfaceHigh
            border.width: 1
            border.color: Theme.borderSpecular
            Row {
                id: pillRow
                anchors.centerIn: parent
                spacing: 9
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 9; height: 9; radius: 4.5
                    color: Ribbit.online ? Theme.success : Theme.warning
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: implicitWidth
                    text: Ribbit.online ? "Modelo listo · " + Ribbit.modelLabel : "Ollama no está en marcha"
                    font.weight: Font.Medium
                }
            }
        }
        IslandButton {
            anchors { right: tryBtn.left; rightMargin: Theme.space4; verticalCenter: tryBtn.verticalCenter }
            onClicked: win.dismiss()
            Txt { text: "Ahora no"; width: implicitWidth; color: Theme.textSecondary; font.pixelSize: Theme.bodySize + 1 }
        }
        GlassButton {
            id: tryBtn
            x: parent.width - width - 40
            y: 538
            height: 50
            horizontalPadding: Theme.space6
            accent: true
            text: "Probar Ribbit →"
            onClicked: win.tryRibbit()
        }
    }

    // Esc o clic fuera también cuentan como «visto»
    onOpenChanged: if (!open) markSeen()
}
