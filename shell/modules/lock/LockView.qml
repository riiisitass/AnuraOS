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
    // entrada: la contraseña, quién eres y los avisos llegan uno tras otro, con la hora ya en su sitio
    property real inT: Prefs.calm ? 1 : 0
    NumberAnimation on inT { running: !Prefs.calm; from: 0; to: 1; duration: Motion.reveal }
    function part(i) { const q = Math.max(0, Math.min(1, (inT * Motion.reveal - i * 90) / 460)); return 1 - Math.pow(1 - q, 3) }
    // En reposo solo se ven el paisaje, la hora y los avisos. Mover el mouse, tocar o escribir trae la foto y la
    // contraseña (lo escrito dormida no se pierde: el campo siempre tiene el teclado). Sin usarla, vuelve a dormirse.
    property bool awake: false
    // el clima solo se pide si se eligió una ciudad: bloquear no debe averiguar dónde estás
    Component.onCompleted: if (Prefs.weatherCity !== "") Weather.refresh()
    property real wakeT: awake ? 1 : 0
    Behavior on wakeT { enabled: !Prefs.calm; NumberAnimation { duration: root.awake ? Motion.reveal : Motion.ambient } }
    function rise(i) { const q = Math.max(0, Math.min(1, (wakeT * Motion.reveal - i * 80) / 460)); return 1 - Math.pow(1 - q, 3) }
    function wake() { awake = true; doze.restart() }
    Timer { id: doze; interval: 25000; onTriggered: { if (pwIn.text === "" && !(root.auth?.checking ?? false) && !root.big) root.awake = false; else restart() } }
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
    // los colores del álbum en toda la pantalla al ampliar la carátula. Tapan del todo el paisaje: si no, se transparentaba
    ArtHalo {
        id: album
        anchors.fill: parent; radius: 0
        opacity: root.albumOn && !root.leaving ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.settle; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; color: Theme.isDark ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(1, 1, 1, 0.35) }
    }
    LockFace {
        id: face
        anchors.fill: parent
        fondo: root.preview ? root.behind : surf
        edit: root.preview && !root.noPass && root.awake
        awake: root.awake || root.leaving
        // sin esto las montañas y el personaje, que van delante de la hora, asomaban nítidos sobre esos colores
        veil: album.visible ? album.opacity : 0
        visible: opacity > 0
        // en pantallas bajas la tarjeta grande taparía la hora
        opacity: root.big && card.y < face.bottomEdge + 16 ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
    }
    HoverHandler {
        // el primer punto es donde ya estaba el puntero: despierta solo si de verdad se movió
        property point first: Qt.point(-1, -1)
        onPointChanged: {
            const at = point.position
            if (root.inT < 1 || first.x < 0) first = Qt.point(at.x, at.y)
            else if (Math.abs(at.x - first.x) + Math.abs(at.y - first.y) > 8) { root.wake(); first = Qt.point(at.x, at.y) }
            if (!root.preview && !Fusion.lowPower) surf.mouse = Qt.point(point.position.x / root.width * 2 - 1, point.position.y / root.height * 2 - 1)
        }
    }

    // sombra suave para el texto suelto sobre el fondo
    component Soft: MultiEffect { shadowEnabled: true; shadowColor: Theme.photoShadow; shadowOpacity: 0.6; shadowBlur: 0.6; blurMax: 24; shadowVerticalOffset: 1 }
    component Glass: Rectangle {
        color: Theme.surfaceGlass
        border.width: 1; border.color: Theme.panelBorder
        radius: Theme.radiusCard
        Rectangle {
            anchors.fill: parent; anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: "transparent"
            border.width: Theme.flat ? 0 : 1; border.color: Theme.glassInnerEdge
        }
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
            opacity: face.still ? root.part(2) : root.rise(2)
            layer.enabled: true
            layer.effect: Soft {}
            Row {
                visible: Weather.temp !== ""; spacing: 6
                Icon { anchors.verticalCenter: parent.verticalCenter; themeName: Weather.icon; size: 16; color: "white" }
                Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Weather.temp; color: "white"; font.weight: Font.DemiBold }
            }
            Row {
                visible: SystemStatus.hasBattery; spacing: 6
                BatteryGlyph { anchors.verticalCenter: parent.verticalCenter; size: 12; level: SystemStatus.battery; charging: SystemStatus.charging; color: "white" }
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
                    required property int index
                    opacity: root.part(2 + index); transform: Translate { x: 32 * (1 - root.part(2 + nt.index)) }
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
                opacity: root.part(5)
                anchors.right: parent.right; width: mt.implicitWidth + 24; height: 28; radius: 14
                Txt { id: mt; anchors.centerIn: parent; width: implicitWidth; text: "+" + (notes.all.length - 3) + " más"; font.pixelSize: Theme.labelSize; font.weight: Font.Medium }
            }
        }

        // ── Música ──
        Glass {
            id: card
            visible: Media.active
            opacity: root.part(2); transform: Translate { y: 60 * (1 - root.rise(0)) }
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
                width: 380; height: 64; anchors.horizontalCenter: parent.horizontalCenter
                opacity: root.music === "compacta" ? 1 : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                Item { id: c1; x: 10; width: 44; height: 44 }      // lugar de la carátula (cov)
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
                opacity: root.big ? 1 : 0; visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: root.big ? Motion.ambient : Motion.press } }
                readonly property bool ly: root.music === "letras"
                Column {
                    id: left
                    width: bigv.ly ? 240 : cov.full; spacing: Theme.space3
                    Item { width: bigv.ly ? 200 : cov.full; height: width }      // lugar de la carátula (cov)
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
                              text: Media.lyricsState === "buscando" ? "Buscando la letra…" : "Letra no disponible" }
                        Row { anchors { right: parent.right; bottom: parent.bottom } spacing: Theme.space2
                            Chip { text: "Portada"; onTapped: root.music = "portada" }
                            Chip { text: "Fondo de álbum"; on: Prefs.lockAlbum; onTapped: Prefs.set("lockAlbum", !Prefs.lockAlbum) } }
                    }
                }
            }
            // una sola carátula para las tres vistas: crece desde la pequeña en vez de cambiar de golpe. Se dibuja
            // siempre a tamaño completo y solo cambia la escala, así la imagen no se vuelve a cargar en cada cuadro
            RoundCover {
                id: cov
                readonly property int full: 372 - Theme.space6 * 2
                property real side: root.music === "compacta" ? 44 : root.music === "letras" ? 200 : full
                property real pad: root.music === "compacta" ? 10 : Theme.space6
                property real round: root.music === "compacta" ? 22 : Theme.radiusMd
                Behavior on side { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                Behavior on pad { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                Behavior on round { NumberAnimation { duration: Motion.ambient; easing.type: Easing.OutCubic } }
                x: pad; y: pad; width: full; height: full
                transformOrigin: Item.TopLeft; scale: side / full; radius: round / scale
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.music = root.big ? "compacta" : "portada" }
            }
        }

        // ── Contraseña ──
        // tu foto, en el mismo sitio que en el inicio de sesión. Con música cede el lugar a la tarjeta
        UserFace {
            size: 104; onPhoto: true
            anchors { horizontalCenter: parent.horizontalCenter; bottom: pill.top; bottomMargin: 48 }
            readonly property bool fits: !Media.active && y > face.bottomEdge + 16
            opacity: fits ? root.rise(2) : 0; visible: opacity > 0
            scale: 0.8 + 0.2 * root.rise(2)
            Behavior on opacity { enabled: root.wakeT === 1; NumberAnimation { duration: Motion.ambient } }
        }
        // quién eres; si hay algo que avisar (contraseña incorrecta, Bloq Mayús) toma su lugar en una cápsula
        Item {
            id: who
            readonly property string note: root.auth?.message || (root.auth?.caps ? "Bloq Mayús está activado" : "")
            anchors { horizontalCenter: parent.horizontalCenter; bottom: pill.top; bottomMargin: 12 }
            width: 400; height: 24
            opacity: root.rise(1); transform: Translate { y: 16 * (1 - root.rise(1)) }
            // el último aviso se queda escrito mientras se va
            property string last: ""
            property bool bad: false
            onNoteChanged: if (note) { last = note; bad = root.auth?.failed ?? false }
            property real noteT: note !== "" ? 1 : 0
            Behavior on noteT { NumberAnimation { duration: Motion.release; easing.type: Easing.OutCubic } }
            Txt {
                visible: who.noteT < 1
                opacity: 1 - who.noteT; transform: Translate { y: -8 * who.noteT }
                anchors.centerIn: parent; width: Math.min(implicitWidth, 400)
                text: Prefs.shownName
                color: "white"; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold
                layer.enabled: visible
                layer.effect: Soft {}
            }
            Rectangle {
                visible: who.noteT > 0
                opacity: who.noteT; transform: Translate { y: 8 * (1 - who.noteT) }
                anchors.centerIn: parent; width: nl.implicitWidth + 24; height: 26; radius: 13
                color: who.bad ? Theme.errorFill : Theme.menuSmoke
                Txt { id: nl; anchors.centerIn: parent; width: implicitWidth; text: who.last; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium
                      color: who.bad ? "white" : Theme.textPrimary }
            }
        }
        Glass {
            id: pill
            anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: nudge; bottom: parent.bottom; bottomMargin: 60 }
            property real nudge: 0
            visible: !root.noPass
            width: 460; height: 48; radius: 24
            opacity: root.rise(0); transform: Translate { y: 24 * (1 - root.rise(0)) }
            Behavior on border.color { ColorAnimation { duration: Motion.fast } }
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
                // los puntos y el cursor los dibuja `dots`, animados
                color: "transparent"; selectionColor: "transparent"; selectedTextColor: "transparent"; cursorDelegate: Item {}
                font.family: Theme.fontUi; font.pixelSize: Theme.bodySize; font.letterSpacing: 3
                onLengthChanged: dots.sync()
                onTextEdited: { root.auth.edited(); root.wake() }
                onAccepted: root.auth.submit(text)
                Keys.onEscapePressed: text = ""
                Keys.onPressed: e => { root.wake(); if (e.key === Qt.Key_CapsLock) root.auth.checkCaps() }
                Component.onCompleted: if (!root.preview) forceActiveFocus()
                Txt { visible: pwIn.text === ""; anchors.fill: parent; verticalAlignment: Text.AlignVCenter; text: "Escribe tu contraseña"; color: Theme.textSecondary }
            }
            Item {
                id: dots
                anchors { left: pwIn.left; right: pwIn.right; top: parent.top; bottom: parent.bottom }
                clip: true
                readonly property int step: 14
                function sync() { while (keys.count < pwIn.length) keys.append({ n: 0 }); if (keys.count > pwIn.length) keys.remove(pwIn.length, keys.count - pwIn.length) }
                ListModel { id: keys }
                Row {
                    id: drow
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.min(0, dots.width - 4 - (pwIn.cursorPosition + 1) * dots.step)
                    Repeater {
                        model: keys
                        Item {
                            id: dot
                            required property int index
                            width: dots.step; height: 16
                            Rectangle {
                                anchors.centerIn: parent; width: 8; height: 8; radius: 4
                                color: dot.index >= pwIn.selectionStart && dot.index < pwIn.selectionEnd ? Theme.accentPurple : Theme.textPrimary
                                opacity: root.auth?.checking ? 0.5 : 1
                                Behavior on opacity { NumberAnimation { duration: Motion.ambient } }
                                NumberAnimation on scale { from: 0.2; to: 1; duration: Motion.release; easing.type: Easing.OutBack }
                            }
                        }
                    }
                }
                Rectangle {
                    id: caret
                    property bool lit: true
                    visible: pwIn.activeFocus && !pwIn.readOnly && pwIn.length > 0 && lit
                    x: drow.x + pwIn.cursorPosition * dots.step + 1; anchors.verticalCenter: parent.verticalCenter
                    width: 2; height: 18; radius: 1; color: Theme.accentPurple
                    Timer { id: blink; interval: 530; repeat: true; running: pwIn.activeFocus && pwIn.length > 0; onTriggered: caret.lit = !caret.lit }
                    onXChanged: { lit = true; if (blink.running) blink.restart() }
                }
            }
            Rectangle {
                id: go
                anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                width: 34; height: 34; radius: 17
                color: pwIn.text ? Theme.accentSolid : Qt.alpha(Theme.accentSolid, 0)
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Icon { id: goIcon; anchors.centerIn: parent;
                    RotationAnimation on rotation { running: root.auth?.checking ?? false; loops: Animation.Infinite; from: 0; to: 360; duration: Motion.spin; onStopped: goIcon.rotation = 0 }
                    themeName: root.auth?.checking ? "content-loading-symbolic" : "go-next-symbolic"; size: 15; tinted: pwIn.text !== ""; color: pwIn.text ? "white" : Theme.textSecondary }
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
        TapHandler { enabled: !root.preview; onTapped: { root.wake(); pwIn.forceActiveFocus() } }
        Txt {
            visible: !root.preview && opacity > 0
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 60 }
            width: implicitWidth
            text: "Presiona una tecla para desbloquear"
            color: Qt.rgba(1, 1, 1, 0.8); font.weight: Font.Medium
            opacity: root.part(4) * (1 - Math.min(1, root.wakeT * 3))
            layer.enabled: visible
            layer.effect: Soft {}
        }
    }
}
