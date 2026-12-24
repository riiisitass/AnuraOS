import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
import "../../theme"
import "../../components"
import "../../services"

// Lo que se ve con la pantalla bloqueada: hora, música, avisos, batería y la contraseña.
// `auth` es quien comprueba la contraseña (LockScreen.qml). `preview`: sin contraseña, para Personalizar.
Item {
    id: root
    property var auth: null
    property bool preview: false
    property bool noPass: false            // sesión en vivo: no hay contraseña que pedir
    property var behind: null              // en la vista previa, el fondo lo dibuja la cortina
    property bool leaving: false           // contraseña correcta: las tarjetas se van antes de abrir
    // compacta sobre la contraseña | portada | letras
    property string music: "compacta"
    readonly property bool big: music !== "compacta" && Media.active
    Connections { target: Media; function onActiveChanged() { if (!Media.active) root.music = "compacta" } }
    readonly property bool albumOn: big && Prefs.lockAlbum && !!Media.art

    FusionSurface {
        id: surf
        anchors.fill: parent
        visible: !root.preview && ok
        source: root.preview ? "" : Wallpaper.source
        dim: Theme.isDark ? 0.1 : 0
        look: 0
        breathing: true
        NumberAnimation on look { running: !root.preview && !root.leaving; from: 0; to: 1; duration: Motion.pulse; easing.type: Easing.OutCubic }
    }
    // sin el shader: la imagen plana de siempre
    Image {
        anchors.fill: parent
        visible: !root.preview && !surf.ok
        source: visible && Wallpaper.source ? Paths.url(Wallpaper.source) : ""
        sourceSize.width: 1920; fillMode: Image.PreserveAspectCrop; asynchronous: false
        Rectangle { anchors.fill: parent; color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.1) : "transparent" }
    }
    // los colores del álbum en toda la pantalla al ampliar la carátula
    ArtHalo {
        anchors.fill: parent; radius: 0
        opacity: root.albumOn && !root.leaving ? 0.86 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.settle; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(1, 1, 1, 0.35) }
    }
    LockFace {
        id: face
        anchors.fill: parent
        fondo: root.preview ? root.behind : surf
        edit: root.preview && !root.noPass
        visible: opacity > 0
        // en pantallas bajas la tarjeta grande taparía la hora
        opacity: root.big && card.y < face.bottomEdge + 16 ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
    }
    HoverHandler {
        enabled: !root.preview && !Fusion.lowPower
        onPointChanged: surf.mouse = Qt.point(point.position.x / root.width * 2 - 1, point.position.y / root.height * 2 - 1)
    }

    // sombra suave para el texto suelto sobre el fondo
    component Soft: MultiEffect { shadowEnabled: true; shadowColor: Theme.photoShadow; shadowOpacity: 0.6; shadowBlur: 0.6; blurMax: 24; shadowVerticalOffset: 1 }
    component Glass: Rectangle {
        color: Theme.isDark ? Qt.rgba(0.04, 0.06, 0.1, 0.62) : Qt.rgba(1, 1, 1, 0.72)
        border.width: 1; border.color: Theme.innerBorder
        radius: Theme.radiusLg
    }
    readonly property var iconNames: ({ "media-skip-backward-symbolic": "Anterior", "media-skip-forward-symbolic": "Siguiente", "media-playback-pause-symbolic": "Pausar",
        "media-playback-start-symbolic": "Reproducir", "media-playlist-shuffle-symbolic": "Aleatorio", "media-playlist-repeat-symbolic": "Repetir" })
    component Round: Rectangle {
        id: rb
        property string icon
        property bool main: false
        property bool lit: false
        signal tapped()
        width: 34; height: width; radius: width / 2
        color: main ? (Theme.isDark ? Theme.textPrimary : Theme.accentSolid) : rh.hovered ? Theme.hoverTint : "transparent"
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Icon { anchors.centerIn: parent; themeName: rb.icon; size: rb.width * 0.5; tinted: rb.lit
               color: rb.main ? (Theme.isDark ? Theme.ink : "white") : rb.lit ? Theme.accentPurple : Theme.textPrimary }
        HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: rb.tapped() }
        KeyArea { enabled: !root.preview; name: root.iconNames[rb.icon] ?? ""; onActivated: rb.tapped() }
    }
    component Chip: Rectangle {
        id: chip
        property string text: ""
        property bool on: false
        signal tapped()
        width: ct.implicitWidth + 24; height: 28; radius: 14
        color: on ? Theme.tonalContainer : chh.hovered ? Theme.pressTint : Theme.hoverTint
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Txt { id: ct; anchors.centerIn: parent; width: implicitWidth; text: chip.text; font.pixelSize: Theme.labelSize; font.weight: Font.Medium; color: chip.on ? Theme.inkOnTonal : Theme.textPrimary }
        HoverHandler { id: chh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: chip.tapped() }
        KeyArea { enabled: !root.preview; name: chip.text; checked: chip.on; onActivated: chip.tapped() }
    }

    Item {
        id: ui
        anchors.fill: parent
        // con el foco en otro control (Tab), escribir vuelve a la contraseña sin perder la letra
        Keys.onPressed: e => {
            if (root.preview || pwIn.activeFocus || pwIn.readOnly || e.text < " " || e.text === "\x7f" || (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) return
            pwIn.forceActiveFocus(); pwIn.insert(pwIn.length, e.text); root.auth.edited(); e.accepted = true
        }
        opacity: root.leaving ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }

        // ── Esquina: temperatura y batería ──
        Row {
            id: corner
            anchors { right: parent.right; rightMargin: 40; top: parent.top; topMargin: 28 }
            spacing: Theme.space4
            layer.enabled: true
            layer.effect: Soft {}
            Row {
                visible: Weather.temp !== ""; spacing: 6
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: Weather.icon; size: 16; color: "white" }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Weather.temp; color: "white"; font.weight: Font.DemiBold }
            }
            Row {
                visible: SystemStatus.hasBattery; spacing: 6
                BatteryGlyph { anchors.verticalCenter: parent.verticalCenter; level: SystemStatus.battery; charging: SystemStatus.charging; color: "white" }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Math.round(SystemStatus.battery * 100) + " %"; color: "white"; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            }
        }

        // ── Avisos: los tres más nuevos y cuántos más hay ──
        Column {
            id: notes
            readonly property var all: Prefs.lockNotifs === "no" ? [] : Notifs.list.slice().reverse()
            visible: all.length > 0
            anchors { right: parent.right; rightMargin: 40; top: corner.bottom; topMargin: Theme.space6 }
            width: 380; spacing: Theme.space2
            Repeater {
                model: notes.all.slice(0, 3)
                Glass {
                    id: nt
                    required property var modelData
                    readonly property bool hidden: Prefs.lockNotifs !== "todo"
                    readonly property string pic: modelData.image || (modelData.appIcon ? Quickshell.iconPath(modelData.appIcon, true) : "")
                    width: notes.width; height: Math.max(64, nc.implicitHeight + Theme.space3 * 2)
                    Item {
                        id: ni
                        x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32
                        Image { id: np; anchors.fill: parent; source: nt.hidden && nt.modelData.image ? "" : nt.pic; sourceSize: Qt.size(64, 64); fillMode: Image.PreserveAspectFit; asynchronous: true }
                        Icon { visible: np.status !== Image.Ready; anchors.centerIn: parent; themeName: "notifications-symbolic"; size: 20 }
                    }
                    Column {
                        id: nc
                        anchors { left: ni.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Item {
                            width: parent.width; height: nw.implicitHeight
                            Txt { anchors { left: parent.left; right: nw.left; rightMargin: Theme.space2 } text: nt.hidden ? (nt.modelData.appName || "Aviso") : nt.modelData.summary; font.weight: Font.DemiBold; elide: Text.ElideRight }
                            // Clock.now: «hace N min» se actualiza con el reloj
                            Txt { id: nw; anchors.right: parent.right; width: implicitWidth; text: Clock.now ? Notifs.ago(nt.modelData) : ""; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
                        }
                        Txt { width: parent.width; text: nt.hidden ? "Desbloquea para ver el mensaje" : nt.modelData.body; visible: text !== ""; textFormat: Text.PlainText
                              color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                    }
                }
            }
            Glass {
                visible: notes.all.length > 3
                anchors.right: parent.right; width: mt.implicitWidth + 24; height: 28; radius: 14
                Txt { id: mt; anchors.centerIn: parent; width: implicitWidth; text: "+" + (notes.all.length - 3) + " más"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
            }
        }

        // ── Música ──
        Glass {
            id: card
            visible: Media.active
            anchors { horizontalCenter: parent.horizontalCenter; bottom: pill.top; bottomMargin: 52 }
            width: root.music === "letras" ? 760 : root.music === "portada" ? 372 : 380
            height: root.music === "compacta" ? 64 : root.music === "letras" ? 392 : 520
            radius: root.music === "compacta" ? 32 : Theme.radiusLg
            clip: true
            // un clic en la tarjeta es para la música: sin esto llegaba a la cortina y desbloqueaba
            MouseArea { anchors.fill: parent }
            Behavior on width { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }

            // compacta
            Item {
                anchors.fill: parent; visible: root.music === "compacta"
                RoundCover {
                    id: c1
                    x: 10; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: 22
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.music = "portada" }
                }
                Column {
                    anchors { left: c1.right; leftMargin: Theme.space3; right: r1.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                    Txt { width: parent.width; text: Media.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
                    Txt { width: parent.width; text: Media.artist; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; elide: Text.ElideRight }
                }
                Row {
                    id: r1
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Round { icon: "media-skip-backward-symbolic"; onTapped: Media.previous() }
                    Round { main: true; icon: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; onTapped: Media.toggle() }
                    Round { icon: "media-skip-forward-symbolic"; onTapped: Media.next() }
                }
            }

            // portada y letras comparten la columna izquierda
            Item {
                id: bigv
                anchors { fill: parent; margins: Theme.space6 }
                visible: root.big
                readonly property bool ly: root.music === "letras"
                Column {
                    id: left
                    width: bigv.ly ? 240 : bigv.width; spacing: Theme.space3
                    RoundCover {
                        width: bigv.ly ? 200 : parent.width; height: width; radius: Theme.radiusMd
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.music = "compacta" }
                    }
                    Column {
                        width: parent.width
                        Txt { width: parent.width; text: Media.title; font.pixelSize: Theme.bodySize + 3; font.weight: Font.Bold; elide: Text.ElideRight }
                        Txt { width: parent.width; text: Media.artist; color: Theme.textSecondary; elide: Text.ElideRight }
                    }
                    SeekBar { width: parent.width }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
                        Round { anchors.verticalCenter: parent.verticalCenter; visible: Media.player?.shuffleSupported ?? false; lit: Media.player?.shuffle ?? false; icon: "media-playlist-shuffle-symbolic"; onTapped: Media.toggleShuffle() }
                        Round { anchors.verticalCenter: parent.verticalCenter; icon: "media-skip-backward-symbolic"; onTapped: Media.previous() }
                        Round { main: true; width: 42; icon: Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"; onTapped: Media.toggle() }
                        Round { anchors.verticalCenter: parent.verticalCenter; icon: "media-skip-forward-symbolic"; onTapped: Media.next() }
                        Round { anchors.verticalCenter: parent.verticalCenter; visible: Media.player?.loopSupported ?? false; lit: (Media.player?.loopState ?? 0) !== MprisLoopState.None; icon: "media-playlist-repeat-symbolic"; onTapped: Media.cycleLoop() }
                    }
                    Row {
                        visible: !bigv.ly
                        anchors.horizontalCenter: parent.horizontalCenter; spacing: Theme.space2
                        Chip { text: "Letra"; onTapped: root.music = "letras" }
                        Chip { text: "Fondo de álbum"; on: Prefs.lockAlbum; onTapped: Prefs.set("lockAlbum", !Prefs.lockAlbum) }
                    }
                }
                // la letra al lado
                Loader {
                    active: bigv.visible && bigv.ly
                    anchors { left: left.right; leftMargin: Theme.space6; right: parent.right; top: parent.top; bottom: parent.bottom }
                    sourceComponent: Item {
                        Component.onCompleted: Media.lyricsUsers++
                        Component.onDestruction: Media.lyricsUsers--
                        LyricsList { id: lyr; anchors { fill: parent; bottomMargin: 40 } nowSize: 24; restSize: 18; spacing: Theme.space3 }
                        Txt { visible: lyr.count === 0; anchors.centerIn: parent; width: implicitWidth; color: Theme.textSecondary
                              text: Media.lyricsState === "buscando" ? "Buscando la letra…" : "No encontré la letra" }
                        Row { anchors { right: parent.right; bottom: parent.bottom } spacing: Theme.space2
                            Chip { text: "Portada"; onTapped: root.music = "portada" }
                            Chip { text: "Fondo de álbum"; on: Prefs.lockAlbum; onTapped: Prefs.set("lockAlbum", !Prefs.lockAlbum) } }
                    }
                }
            }
        }

        // ── Contraseña ──
        // quién eres; si hay algo que avisar (contraseña incorrecta, Bloq Mayús) toma su lugar en una cápsula
        Item {
            id: who
            readonly property string note: root.auth?.message || (root.auth?.caps ? "Bloq Mayús está activado" : "")
            anchors { horizontalCenter: parent.horizontalCenter; bottom: pill.top; bottomMargin: 12 }
            width: 400; height: 24
            Txt {
                visible: who.note === ""
                anchors.centerIn: parent; width: Math.min(implicitWidth, 400)
                text: Prefs.shownName
                color: "white"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold
                layer.enabled: visible
                layer.effect: Soft {}
            }
            Rectangle {
                visible: who.note !== ""
                anchors.centerIn: parent; width: nl.implicitWidth + 24; height: 26; radius: 13
                color: root.auth?.failed ? Theme.errorFill : Theme.menuSmoke
                Txt { id: nl; anchors.centerIn: parent; width: implicitWidth; text: who.note; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                      color: root.auth?.failed ? "white" : Theme.textPrimary }
            }
        }
        Glass {
            id: pill
            anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: nudge; bottom: parent.bottom; bottomMargin: 60 }
            property real nudge: 0
            visible: !root.noPass
            width: 460; height: 48; radius: 24
            border.color: root.auth?.failed ? Theme.error : pwIn.activeFocus ? Theme.accentPurple : Theme.innerBorder
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; themeName: "system-lock-screen-symbolic"; size: 16; color: Theme.textSecondary }
            TextInput {
                id: pwIn
                anchors { left: parent.left; leftMargin: 46; right: go.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                enabled: !root.preview
                focus: !root.preview
                readOnly: root.auth?.checking ?? false
                echoMode: TextInput.Password; passwordCharacter: "●"; passwordMaskDelay: 0
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                clip: true; maximumLength: 512
                activeFocusOnTab: true; Accessible.name: "Contraseña"; Accessible.passwordEdit: true
                color: Theme.textPrimary; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize; font.letterSpacing: text ? 3 : 0
                onTextEdited: root.auth.edited()
                onAccepted: root.auth.submit(text)
                Keys.onEscapePressed: text = ""
                Keys.onPressed: e => { if (e.key === Qt.Key_CapsLock) root.auth.checkCaps() }
                Component.onCompleted: if (!root.preview) forceActiveFocus()
                Txt { visible: pwIn.text === ""; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Escribe tu contraseña"; color: Theme.textSecondary }
            }
            Rectangle {
                id: go
                anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                width: 34; height: 34; radius: 17
                color: pwIn.text ? Theme.accentSolid : "transparent"
                Icon { anchors.centerIn: parent; themeName: root.auth?.checking ? "content-loading-symbolic" : "go-next-symbolic"; size: 15; tinted: pwIn.text !== ""; color: pwIn.text ? "white" : Theme.textSecondary }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !root.preview; onTapped: root.auth.submit(pwIn.text) }
                KeyArea { enabled: !root.preview; name: "Desbloquear"; onActivated: root.auth.submit(pwIn.text) }
            }
            SequentialAnimation {
                id: shake
                NumberAnimation { target: pill; property: "nudge"; to: -12; duration: Motion.shake }
                NumberAnimation { target: pill; property: "nudge"; to: 10; duration: Motion.nudge }
                NumberAnimation { target: pill; property: "nudge"; to: -6; duration: Motion.shake }
                NumberAnimation { target: pill; property: "nudge"; to: 0; duration: Motion.shake }
            }
            Connections { target: root.auth; ignoreUnknownSignals: true
                function onRejected() { pwIn.text = ""; shake.restart(); pwIn.forceActiveFocus() }
                function onAccepted() { pwIn.text = "" } }
        }
        // un clic en cualquier parte vacía devuelve el teclado a la contraseña
        TapHandler { enabled: !root.preview; onTapped: pwIn.forceActiveFocus() }
    }
}
