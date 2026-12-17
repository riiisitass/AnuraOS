import QtQuick
import Quickshell
import Quickshell.Io
import "../../theme"
import "../../components"
import "../../services"

// Asistente del primer inicio (Figma Frames 1–5): Bienvenida, Apariencia y
// perfil, Colores y fondo, Material y Sonidos. Lo elegido queda en
// ~/.local/state/ranitax-v2/setup.json; el color, el fondo y el modo se
// aplican al momento con Wallpaper/Theme. Para repetirlo: ipc call setup open
OverlayWindow {
    id: win
    name: "setup"
    fullScreen: true
    dismissable: false          // solo se cierra con sus botones (antes un clic en el fondo la quitaba)

    property int step: 0                       // 0 bienvenida · 1..4 pasos
    property int _prevStep: 0
    property int stepDir: 1
    onStepChanged: { stepDir = step >= _prevStep ? 1 : -1; _prevStep = step }
    property string layout: "ranitax"
    property string profile: "trabajo"
    property string material: "glass"
    property string sound: "original"

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/ranitax-v2"

    FileView {
        id: saved
        path: win.stateDir + "/setup.json"
        printErrors: false
        onLoaded: {
            try {
                const o = JSON.parse(text())
                win.layout = o.layout ?? win.layout; win.profile = o.profile ?? win.profile
                win.material = o.material ?? win.material; win.sound = o.sound ?? win.sound
            } catch (e) {}
        }
        onLoadFailed: first.start()
    }
    Timer { id: first; interval: 800; onTriggered: { win.step = 0; Overlays.open("setup") } }

    function finish() {
        const o = { layout, profile, material, sound, done: true }
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf %s "$2" > "$1/setup.json"', "sh", stateDir, JSON.stringify(o)])
        Overlays.close()
    }
    // muestra del tema de sonido (los mismos .wav que suenan con cada aviso)
    function preview(id) { Notifs.chime(id) }

    onKeyPressed: event => {
        if (event.key === Qt.Key_Escape) { if (step > 0) step--; event.accepted = true; return }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (step < 4) step++; else finish(); event.accepted = true }
    }

    // fondo desenfocado y oscurecido (no hay blur en QML: velo denso sobre el blur de Hyprland)
    Image { anchors.fill: parent; source: "file://" + Wallpaper.source; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; smooth: true }
    Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.glassBase, 0.7) }

    component Next: Rectangle {
        property string label: "Siguiente →"
        signal clicked()
        width: nl.implicitWidth + Theme.space6 * 2; height: 46; radius: 23
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.accentPurple }
            GradientStop { position: 1.0; color: Theme.accentCyan }
        }
        Txt { id: nl; anchors.centerIn: parent; width: implicitWidth; text: parent.label; color: "white"; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    // ── Bienvenida ──
    Column {
        id: hello
        visible: opacity > 0
        anchors.centerIn: parent
        anchors.verticalCenterOffset: win.step === 0 && shown ? 0 : (win.step > 0 ? -18 : 24)
        spacing: Theme.space6
        // entrada suave: sube y aparece, y se desvanece al pasar al Paso 1
        property bool shown: false
        opacity: win.step === 0 && shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        Behavior on anchors.verticalCenterOffset { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }
        Component.onCompleted: Qt.callLater(() => hello.shown = true)
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 200; height: 200
            // halo de color que respira detrás del logo
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: 120 + (index + 1) * 24; height: width; radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(index === 1 ? Theme.accentCyan : Theme.accentPurple, 0.35 - index * 0.1)
                    SequentialAnimation on scale {
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.96; to: 1.04; duration: 2400 + index * 400; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 1.04; to: 0.96; duration: 2400 + index * 400; easing.type: Easing.InOutSine }
                    }
                }
            }
            Rectangle {
                anchors.centerIn: parent; width: 120; height: 120; radius: 60
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha(Theme.accentPurple, 0.55) }
                    GradientStop { position: 1; color: Qt.alpha(Theme.accentCyan, 0.35) }
                }
                border.width: 1; border.color: Theme.borderSpecular
                Image { anchors.centerIn: parent; width: 72; height: 72; source: Qt.resolvedUrl("../../assets/rana-blanca.png"); sourceSize: Qt.size(144, 144) }
            }
        }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Te damos la bienvenida a RanitaxOS"; font.pixelSize: 44; font.weight: Font.Bold }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Un sistema rápido, personalizable y hecho a tu medida"; color: Theme.textSecondary; font.pixelSize: Theme.bodySize + 4 }
        // tres razones, en píldoras de vidrio
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space3
            Repeater {
                model: [["Liquid Glass", "applications-graphics-symbolic"], ["Listo para jugar", "input-gaming-symbolic"], ["Ribbit AI en tu equipo", "user-available-symbolic"]]
                Rectangle {
                    required property var modelData
                    width: pr.implicitWidth + Theme.space4 * 2; height: 36; radius: 18
                    color: Theme.hoverTint; border.width: 1; border.color: Theme.innerBorder
                    Row {
                        id: pr
                        anchors.centerIn: parent; spacing: Theme.space2
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: modelData[1]; size: 14; color: Theme.textPrimary }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: modelData[0]; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
                    }
                }
            }
        }
        Item { width: 1; height: Theme.space4 }
        Next { anchors.horizontalCenter: parent.horizontalCenter; label: "Empezar →"; onClicked: win.step = 1 }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth
            text: "Saltar configuración"; color: Theme.textSecondary
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.finish() }
        }
    }

    // ── Pasos ──
    Item {
        visible: opacity > 0
        opacity: win.step > 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        anchors.fill: parent
        anchors.margins: 120

        Column {
            id: head
            spacing: Theme.space2
            width: parent.width
            Txt { width: parent.width; text: "Paso " + win.step + " de 4"; color: Theme.textSecondary }
            Txt { width: parent.width; text: ["", "Elige la apariencia de tu escritorio", "Colores y fondo", "Material y rendimiento", "Sonidos del escritorio"][win.step]; font.pixelSize: 40; font.weight: Font.Bold }
            Txt {
                width: parent.width
                text: ["", "", "Elige un color de acento y un fondo. Puedes cambiarlos cuando quieras.", "Ajusta el nivel de transparencia y efectos según tu equipo.", "Toca ▶ para escuchar una muestra. Podrás cambiarlo cuando quieras desde Personalizar."][win.step]
                visible: text !== ""; color: Theme.textSecondary
            }
        }

        // tarjeta de opción reutilizable
        component Choice: Rectangle {
            id: ch
            property bool on: false
            property string title
            property string desc
            property bool recommended: false
            default property alias preview: pv.data
            signal picked()
            radius: Theme.radiusLg
            color: Theme.glassElevated
            border.width: on ? 2 : 1
            border.color: on ? Theme.accentPurple : Theme.innerBorder
            Item { id: pv; x: Theme.space3; y: Theme.space3; width: parent.width - Theme.space6; height: parent.height * 0.55 }
            Row {
                x: Theme.space4; y: pv.y + pv.height + Theme.space3
                spacing: Theme.space2
                Txt { width: implicitWidth; text: ch.title; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold }
                Rectangle {
                    visible: ch.recommended; anchors.verticalCenter: parent.verticalCenter
                    width: rl.implicitWidth + Theme.space4; height: 22; radius: 11; color: Theme.accentPurple
                    Txt { id: rl; anchors.centerIn: parent; width: implicitWidth; text: "Recomendado"; color: "white"; font.pixelSize: Theme.labelSize }
                }
            }
            Txt {
                x: Theme.space4; y: pv.y + pv.height + 44
                width: parent.width - Theme.space6
                text: ch.desc; color: Theme.textSecondary
                wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
            }
            Rectangle {
                visible: ch.on; x: parent.width - 14; y: -10
                width: 24; height: 24; radius: 12; color: Theme.accentPurple
                Icon { anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 12; color: "white" }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
        }

        component Pill: Rectangle {
            property bool on
            property string label
            signal clicked()
            width: pl.implicitWidth + Theme.space6 * 2; height: 40; radius: 20
            color: on ? Theme.accentPurple : Theme.hoverTint
            border.width: on ? 0 : 1; border.color: Theme.innerBorder
            Txt { id: pl; anchors.centerIn: parent; width: implicitWidth; text: parent.label; color: parent.on ? "white" : Theme.textPrimary; font.weight: Font.Medium }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
        }

        // Paso 1 · apariencia y perfil
        Column {
            visible: opacity > 0
            opacity: win.step === 1 ? 1 : 0
            x: win.step === 1 ? 0 : (1 > win.step ? 32 : -32)
            Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }
            y: head.height + Theme.space6 * 2
            width: parent.width
            spacing: Theme.space6
            Row {
                spacing: Theme.space6
                readonly property real cw: (parent.width - spacing * 3) / 4
                Repeater {
                    model: [["ranitax", "Ranitax", "Barra, isla y dock flotantes."], ["clasico", "Clásico", "Una barra inferior con inicio."],
                            ["lateral", "Lateral", "Barra vertical con apps y estado."], ["minimal", "Minimal", "Escritorio limpio, interfaz oculta."]]
                    Choice {
                        required property var modelData
                        width: parent.cw; height: 280
                        on: win.layout === modelData[0]; title: modelData[1]; desc: modelData[2]; recommended: modelData[0] === "ranitax"
                        onPicked: win.layout = modelData[0]
                        Rectangle {
                            anchors.fill: parent; radius: Theme.radiusMd; color: Qt.rgba(0, 0, 0, 0.25)
                            Rectangle { visible: modelData[0] === "ranitax"; x: 8; y: 8; width: parent.width - 16; height: 8; radius: 4; color: Theme.borderSpecular }
                            Rectangle { visible: modelData[0] === "ranitax"; anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: 40; height: 12; radius: 6; color: Theme.accentPurple }
                            Rectangle { visible: modelData[0] === "ranitax" || modelData[0] === "minimal"; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; width: modelData[0] === "minimal" ? 30 : parent.width * 0.4; height: modelData[0] === "minimal" ? 4 : 12; radius: 6; color: Theme.borderSpecular }
                            Rectangle { visible: modelData[0] === "clasico"; anchors.bottom: parent.bottom; width: parent.width; height: 12; color: Theme.borderSpecular }
                            Rectangle { visible: modelData[0] === "lateral"; x: 8; y: 8; width: 14; height: parent.height - 16; radius: 7; color: Theme.borderSpecular }
                        }
                    }
                }
            }
            Txt { width: parent.width; text: "Perfil de uso"; font.weight: Font.DemiBold }
            Row {
                spacing: Theme.space3
                Repeater {
                    model: [["trabajo", "Trabajo y estudio"], ["gaming", "Gaming"], ["completo", "Completo"]]
                    Pill { required property var modelData; on: win.profile === modelData[0]; label: modelData[1]; onClicked: win.profile = modelData[0] }
                }
            }
        }

        // Paso 2 · colores y fondo
        Column {
            visible: opacity > 0
            opacity: win.step === 2 ? 1 : 0
            x: win.step === 2 ? 0 : (2 > win.step ? 32 : -32)
            Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }
            y: head.height + Theme.space6 * 2
            width: parent.width
            spacing: Theme.space6
            Row {
                spacing: Theme.space4
                Repeater {
                    model: Theme.accents
                    Rectangle {
                        required property string modelData
                        readonly property bool on: Qt.colorEqual(Theme.accentPurple, modelData)
                        width: 44; height: 44; radius: 22; color: modelData
                        border.width: on ? 3 : 0; border.color: Theme.textPrimary
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.setAccent(modelData) }
                    }
                }
                Item { width: Theme.space6; height: 1 }
                Pill { label: "Oscuro"; on: Theme.isDark; onClicked: Theme.isDark = true }
                Pill { label: "Claro"; on: !Theme.isDark; onClicked: Theme.isDark = false }
            }
            Flow {
                width: parent.width
                spacing: Theme.space4
                Repeater {
                    model: Wallpaper.list.slice(0, 8)
                    Rectangle {
                        required property var modelData
                        readonly property bool on: Wallpaper.source === modelData.path
                        width: (parent.width - Theme.space4 * 3) / 4
                        // en pantallas bajas (VM 922 px) las dos filas no deben llegar al pie
                        height: Math.min(width * 0.56, (win.height - 560) / 2)
                        radius: Theme.radiusMd; color: "transparent"; clip: true
                        border.width: on ? 3 : 1; border.color: on ? Theme.accentPurple : Theme.innerBorder
                        Image { anchors.fill: parent; anchors.margins: parent.border.width; source: "file://" + modelData.path; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Wallpaper.set(modelData.path) }
                    }
                }
            }
        }

        // Paso 3 · material
        Row {
            visible: opacity > 0
            opacity: win.step === 3 ? 1 : 0
            x: win.step === 3 ? 0 : (3 > win.step ? 32 : -32)
            Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }
            y: head.height + Theme.space6 * 2
            spacing: Theme.space6
            readonly property real cw: (parent.width - spacing * 2) / 3
            Repeater {
                model: [["glass", "Liquid Glass", "Transparencia, desenfoque y bordes de cristal. Ideal para gráficas modernas.", 0.25],
                        ["translucido", "Translúcido", "Vidrio suave con desenfoque ligero. Equilibrio entre estética y fluidez.", 0.5],
                        ["solido", "Sólido", "Paneles opacos y nítidos, sin desenfoque. Máximo rendimiento y batería.", 0.92]]
                Choice {
                    required property var modelData
                    width: parent.cw; height: 340
                    on: win.material === modelData[0]; title: modelData[1]; desc: modelData[2]; recommended: modelData[0] === "glass"
                    onPicked: win.material = modelData[0]
                    Rectangle {
                        anchors.fill: parent; radius: Theme.radiusMd; clip: true; color: "transparent"
                        Image { anchors.fill: parent; source: "file://" + Wallpaper.source; sourceSize.width: 480; fillMode: Image.PreserveAspectCrop }
                        Rectangle {
                            anchors.centerIn: parent; width: parent.width * 0.6; height: parent.height * 0.6; radius: Theme.radiusMd
                            color: Qt.alpha(Theme.glassBase, modelData[3]); border.width: 1; border.color: Theme.borderSpecular
                            Rectangle { x: 12; y: 12; width: 40; height: 8; radius: 4; color: Theme.accentPurple }
                            Rectangle { x: 12; y: 30; width: parent.width - 24; height: 6; radius: 3; color: Theme.borderSpecular }
                            Rectangle { x: 12; y: 44; width: parent.width * 0.6; height: 6; radius: 3; color: Theme.borderSpecular }
                        }
                    }
                }
            }
        }

        // Paso 4 · sonidos
        Column {
            visible: opacity > 0
            opacity: win.step === 4 ? 1 : 0
            x: win.step === 4 ? 0 : (4 > win.step ? 32 : -32)
            Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
            Behavior on x { SpringAnimation { mass: Motion.springMass; spring: Motion.fluidSpring; damping: Motion.fluidDamping; epsilon: 0.2 } }
            y: head.height + Theme.space6 * 2
            width: parent.width
            spacing: Theme.space6
            Grid {
                columns: 4
                spacing: Theme.space6
                readonly property real cw: (parent.width - spacing * 3) / 4
                Repeater {
                    model: [["original", "Original", "Campanas de cristal suaves."], ["cristal", "Cristal", "Campanitas brillantes y claras."],
                            ["zen", "Zen", "Kalimba y madera, tranquilo y suave."], ["espacial", "Espacial", "Sintetizadores con eco ambiental."],
                            ["minimo", "Mínimo", "Toques cortos y sutiles."], ["burbujas", "Burbujas", "Burbujas de agua, ligero y divertido."],
                            ["piano", "Piano", "Notas de piano suaves."], ["synthwave", "Synthwave", "Ochentero y con energía."]]
                    Rectangle {
                        required property var modelData
                        readonly property bool on: win.sound === modelData[0]
                        width: parent.cw; height: 80; radius: Theme.radiusMd
                        color: Theme.glassElevated
                        border.width: on ? 2 : 1; border.color: on ? Theme.accentPurple : Theme.innerBorder
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.sound = modelData[0] }
                        Rectangle {
                            id: play
                            x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
                            width: 40; height: 40; radius: 20
                            color: parent.on ? Theme.accentPurple : Theme.pressTint
                            Txt { anchors.centerIn: parent; width: implicitWidth; text: "▶"; color: parent.parent.on ? "white" : Theme.textPrimary }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { win.sound = modelData[0]; win.preview(modelData[0]) } }
                        }
                        Column {
                            anchors { left: play.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
                            Txt { width: parent.width; text: modelData[1]; font.weight: Font.DemiBold; font.pixelSize: Theme.bodySize + 2; elide: Text.ElideRight }
                            Txt { width: parent.width; text: modelData[2]; color: Theme.textSecondary; elide: Text.ElideRight }
                        }
                    }
                }
            }
            Pill {
                anchors.horizontalCenter: parent.horizontalCenter
                label: "Prefiero sin sonidos"; on: win.sound === "ninguno"
                onClicked: win.sound = "ninguno"
            }
        }

        // pie
        Rectangle {
            anchors { left: parent.left; bottom: parent.bottom }
            width: bl.implicitWidth + Theme.space6 * 2; height: 46; radius: 23
            color: Theme.hoverTint; border.width: 1; border.color: Theme.innerBorder
            Txt { id: bl; anchors.centerIn: parent; width: implicitWidth; text: "← Atrás"; font.weight: Font.Medium }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.step-- }
        }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
            spacing: 6
            Repeater {
                model: 4
                Rectangle { required property int index; width: index + 1 === win.step ? 28 : 16; height: 4; radius: 2; color: index + 1 === win.step ? Theme.accentPurple : Theme.innerBorder; Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } } }
            }
        }
        Next {
            anchors { right: parent.right; bottom: parent.bottom }
            label: win.step < 4 ? "Siguiente →" : "Finalizar →"
            onClicked: win.step < 4 ? win.step++ : win.finish()
        }
    }
}
