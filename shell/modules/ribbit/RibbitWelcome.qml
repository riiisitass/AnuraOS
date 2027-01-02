import QtQuick
import QtQuick.Effects
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Primer contacto con Ribbit: él te recibe, habla y deja probarlo ahí mismo. Sale sola al terminar la bienvenida
// (el temporizador bye de Setup.qml); después queda la marca en ~/.local/state/anura/ribbit-welcome-seen.
// Para volver a verla:  qs -p … ipc call ribbit welcome
//
// Los ejemplos son órdenes que Ribbit cumple aunque su motor de IA no esté instalado (Ribbit.localAction).
OverlayWindow {
    id: win
    name: "ribbit-welcome"
    fullScreen: true
    dismissable: false          // un clic perdido en el fondo no se lleva el saludo
    // sin el desenfoque en vivo de Hyprland: al animarse Ribbit, Hyprland volvía a difuminar solo la zona que
    // cambiaba y se veía un recorte con su forma. El fondo difuminado se dibuja aquí una sola vez.
    layerName: "anura-overlay-fijo"

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/anura"
    readonly property bool calm: Prefs.calm || SystemStatus.gameMode
    readonly property bool compact: height < 760 || width < 900

    function leave(next) {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && touch "$1/ribbit-welcome-seen"', "sh", stateDir])
        if (next) Overlays.open(next); else Overlays.close()
    }
    onKeyPressed: event => {
        if (event.key === Qt.Key_Escape) { leave(""); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { leave("ribbit-capsule"); event.accepted = true }
    }

    // ── Lo que dice: se escribe letra a letra mientras mueve la boca ──
    property string line: ""
    property int typed: 0
    property bool answered: false        // ya cumplió un ejemplo: el globo pasa del saludo a la respuesta
    readonly property bool talking: typed < line.length
    function say(t) { line = t; typed = calm ? t.length : 0 }
    Timer {
        interval: 26; repeat: true
        running: win.shown && win.talking && win.introT > 0.4
        onTriggered: win.typed = Math.min(win.line.length, win.typed + 1)
    }
    function attempt(order) { const r = Ribbit.localAction(order); if (r) { answered = true; say(r); orb.cheer() } }

    // ── Entrada: Ribbit sube de un salto, habla, y luego llegan los ejemplos y los botones ──
    property real introT: 0
    NumberAnimation { id: intro; target: win; property: "introT"; from: 0; to: 1; duration: Motion.setupIntro }
    function stagger(d) { const q = Math.max(0, Math.min(1, (introT * Motion.setupIntro - d) / 520)); return 1 - Math.pow(1 - q, 3) }
    onShownChanged: if (shown) {
        answered = false
        say("Vivo dentro de tu equipo, así que lo que conversamos se queda aquí. Abro apps, cambio ajustes, te recuerdo cosas y respondo dudas.\n¿Probamos?")
        if (calm) introT = 1; else intro.restart()
        orb.cheer()
    }

    // Fondo de pantalla difuminado una sola vez en una lámina chica que se agranda (mismo truco que ArtHalo)
    Item {
        id: wallSmall
        width: 320; height: 180
        visible: false
        Image {
            id: wallImg
            anchors.fill: parent
            source: win.shown && Wallpaper.source ? Paths.url(Wallpaper.source) : ""
            sourceSize: Qt.size(320, 180)
            fillMode: Image.PreserveAspectCrop; smooth: true; asynchronous: true
            visible: false
            onStatusChanged: if (status === Image.Ready) Qt.callLater(wallSheet.scheduleUpdate)
        }
        MultiEffect {
            anchors.fill: parent
            source: wallImg
            autoPaddingEnabled: false
            blurEnabled: true; blur: 1; blurMax: 32
        }
    }
    ShaderEffectSource {
        id: wallSheet
        anchors.fill: parent
        visible: wallImg.status === Image.Ready
        sourceItem: wallSmall
        sourceRect: Qt.rect(16, 9, 288, 162)      // sin el borde, que al difuminarse queda transparente
        textureSize: Qt.size(288, 162)
        live: false; smooth: true
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
    }

    // Velo: el escritorio queda detrás, en penumbra. Sin desenfoque (Modo Ligero) va más cerrado: lo de atrás distraía
    Rectangle {
        anchors.fill: parent
        readonly property real veil: Prefs.lightMode || !wallSheet.visible ? 0.94 : Theme.isDark ? 0.74 : 0.8   // sin lámina (fondo en video): más cerrado
        color: Theme.isDark ? Qt.rgba(12/255, 15/255, 24/255, veil) : Qt.rgba(236/255, 241/255, 248/255, veil)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
    }

    Column {
        id: scene
        anchors.centerIn: parent
        width: Math.min(600, win.width - Theme.space6 * 2)
        spacing: win.compact ? Theme.space4 : Theme.space6
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }

        RibbitOrb {
            id: orb
            anchors.horizontalCenter: parent.horizontalCenter
            size: win.compact ? 136 : 184
            interactive: true
            talking: win.talking && win.introT > 0.4
            property real look: 0                        // hacia el ejemplo que tiene el mouse encima
            gazeX: look; gazeY: win.aim >= 0 ? -0.7 : 0
            property bool cheering: false
            state: Ribbit.mood !== "" ? Ribbit.mood : cheering ? "feliz" : "quieto"
            function cheer() { cheering = false; cheering = true; calmDown.restart() }
            Timer { id: calmDown; interval: 4200; onTriggered: orb.cheering = false }
            opacity: win.stagger(0)
            transform: Translate { y: 120 * (1 - win.stagger(0)) }
        }

        // globo: reserva desde el principio el alto del texto entero, así nada salta mientras se escribe
        Rectangle {
            id: bubble
            width: parent.width
            // nunca más bajo que el saludo: si se encogía, los ejemplos se corrían debajo del mouse
            property real tall: 0
            height: Math.max(tall, words.height + Theme.space6 * 2)
            Binding { target: bubble; property: "tall"; value: words.height + Theme.space6 * 2; when: !win.answered; restoreMode: Binding.RestoreNone }
            radius: Theme.radiusLg
            color: Theme.surfaceHigh
            opacity: win.stagger(320)
            transformOrigin: Item.Top
            scale: 0.92 + 0.08 * win.stagger(320)
            Behavior on height { NumberAnimation { duration: Motion.release; easing.type: Motion.ambientEasing } }

            // la punta, hacia Ribbit: solo asoma la mitad de arriba para no oscurecer el globo
            Item {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.top }
                width: 28; height: 10; clip: true
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 3; width: 18; height: 18; radius: 3; rotation: 45; color: bubble.color }
            }
            Column {
                id: words
                x: Theme.space6; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Theme.space6 * 2
                spacing: Theme.space2
                readonly property int size: win.answered ? 20 : 16
                Txt { visible: !win.answered; width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Hola, soy Ribbit"; font.pixelSize: 28; font.weight: Font.Bold }
                Item {
                    width: parent.width; height: full.height
                    Txt { id: full; width: parent.width; text: win.line; opacity: 0; wrapMode: Text.WordWrap; elide: Text.ElideNone; maximumLineCount: 6; font.pixelSize: words.size; lineHeight: 1.3; horizontalAlignment: Text.AlignHCenter }
                    // el resto va transparente en su sitio: el texto centrado no se corre con cada letra
                    Txt {
                        width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone; maximumLineCount: 6; font.pixelSize: words.size; lineHeight: 1.3; horizontalAlignment: Text.AlignHCenter
                        color: win.answered ? Theme.textPrimary : Theme.textSecondary
                        textFormat: Text.StyledText
                        function safe(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\n/g, "<br>") }
                        text: safe(win.line.slice(0, win.typed)) + (win.talking ? "<font color=\"#00000000\">" + safe(win.line.slice(win.typed)) + "</font>" : "")
                    }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: win.typed = win.line.length }      // con prisa: lo dice de una vez
        }

        // ejemplos que se tocan: él los cumple y contesta en el globo
        Flow {
            id: tries
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property var list: [
                { say: Theme.isDark ? "Pon el modo claro" : "Pon el modo oscuro", icon: Theme.isDark ? "weather-clear-symbolic" : "weather-clear-night-symbolic" },
                { say: "Recuérdame en 10 minutos estirar", icon: "alarm-symbolic" },
                { say: "Ponte feliz", icon: "starred-symbolic" }
            ]
            // Flow no se centra solo: se le da el ancho justo cuando cabe en una línea
            readonly property real need: { let w = -spacing; for (let i = 0; i < chips.count; i++) w += (chips.itemAt(i)?.width ?? 0) + spacing; return w }
            width: Math.min(need, win.width - Theme.space6 * 2)
            spacing: Theme.space3
            Repeater {
                id: chips
                model: tries.list.length
                Rectangle {
                    id: chip
                    required property int index
                    readonly property var it: tries.list[index]
                    width: cr.implicitWidth + Theme.space4 * 2; height: 40; radius: 20
                    color: cm.pressed ? Theme.tonalContainerHover : cm.containsMouse ? Theme.tonalContainer : Theme.surfaceHigh
                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                    opacity: win.stagger(620 + index * 80)
                    transform: Translate { y: 14 * (1 - win.stagger(620 + chip.index * 80)) }
                    scale: cm.pressed ? 0.96 : 1
                    Behavior on scale { SpringAnimation { mass: Motion.springMass; spring: Motion.snappySpring; damping: Motion.snappyDamping; epsilon: Motion.qtEpsilon } }
                    Row {
                        id: cr
                        anchors.centerIn: parent; spacing: Theme.space2
                        Icon { anchors.verticalCenter: parent.verticalCenter; themeName: chip.it.icon; size: 16; color: cm.containsMouse ? Theme.inkOnTonal : Theme.textPrimary }
                        Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: chip.it.say; font.weight: Font.Medium; color: cm.containsMouse ? Theme.inkOnTonal : Theme.textPrimary }
                    }
                    MouseArea {
                        id: cm
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: {
                            if (containsMouse) { win.aim = chip.index; orb.look = (chip.x + chip.width / 2 - tries.width / 2) / Math.max(1, tries.width / 2) }
                            else if (win.aim === chip.index) { win.aim = -1; orb.look = 0 }
                        }
                        onClicked: win.attempt(chip.it.say)
                    }
                    KeyArea { name: chip.it.say; onActivated: win.attempt(chip.it.say) }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.space3
            opacity: win.stagger(940)
            transform: Translate { y: 14 * (1 - win.stagger(940)) }
            GlassButton { height: 48; horizontalPadding: Theme.space6; text: "Ahora no"; onClicked: win.leave("") }
            GlassButton { height: 48; horizontalPadding: Theme.space6; primary: true; text: "Hablar con Ribbit"; onClicked: win.leave("ribbit-capsule") }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth
            text: "Me encuentras siempre con Super + A"; color: Theme.textSecondary
            opacity: win.stagger(980)
        }
    }
    property int aim: -1                 // ejemplo bajo el mouse
}
