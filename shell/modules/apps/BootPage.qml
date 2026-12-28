import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../theme"
import "../../components"
import "../../services"

// Personalizar › Arranque: el menú que sale al encender (GRUB) y la terminal de texto (Ctrl+Alt+F3).
// Se elige viendo la vista previa y se aplica de una vez: lo escribe «ribbit arranque», con contraseña.
Column {
    id: page
    spacing: Theme.space3

    property bool live: false           // sesión en vivo: no hay arranque que cambiar
    property bool ready: false
    property var saved: ({ fondo: "original", acento: "#3B82F6", espera: "5", tty: "anura", letra: "normal" })
    property var pick: saved
    readonly property var changes: Object.keys(saved).filter(k => String(pick[k]).toUpperCase() !== String(saved[k]).toUpperCase())
    readonly property bool busy: StoreTask.busyId === "tarea:aspecto-arranque" || StoreTask.isQueued("tarea:aspecto-arranque")
    readonly property bool factory: saved.fondo === "original" && saved.acento.toUpperCase() === "#3B82F6" && saved.tty === "anura" && saved.letra === "normal" && (!saved.espera_fabrica || saved.espera === saved.espera_fabrica)
    function choose(k, v) { const p = Object.assign({}, pick); p[k] = v; pick = p }
    Component.onCompleted: reader.running = true
    // al elegir la espera, la muestra cuenta de verdad: así se siente cuánto es
    property int secsLeft: -1
    Timer { id: count; interval: 1000; repeat: true; onTriggered: if (page.secsLeft > 0) page.secsLeft--; else { stop(); page.secsLeft = -1 } }

    Process {
        id: reader
        command: ["sh", "-c", "[ -d /run/archiso ] && echo live=1; ribbit arranque"]
        stdout: StdioCollector { onStreamFinished: {
            const o = Object.assign({}, page.saved)
            for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1) }
            page.live = o.live === "1"; delete o.live
            // si se canceló la contraseña o algo falló, no cambió nada: lo elegido sigue ahí para reintentar
            const same = page.ready && JSON.stringify(o) === JSON.stringify(page.saved)
            if (!same) { page.saved = o; page.pick = o }
            page.ready = true
        } }
    }
    Connections { target: StoreTask; function onBusyIdChanged() { if (!page.busy && page.ready) reader.running = true } }

    // ── fondos del menú ──
    readonly property string walls: Wallpaper.assetsDir.replace(/\/[^/]+\/\.\.\//, "/")
    readonly property var scenes: {
        const own = Wallpaper.source
        const l = [{ v: "original", t: "Original" }, { v: walls + "/lago-noche.jpg", t: "Lago" }, { v: walls + "/ondas-noche.jpg", t: "Ondas" }, { v: walls + "/horizonte-noche.jpg", t: "Horizonte" }]
        const base = Wallpaper.baseName(own)
        if (!["lago-noche", "ondas-noche", "horizonte-noche"].includes(base)) l.push({ v: own, t: "Tu fondo" })
        if (pick.fondo !== "original" && !l.some(s => s.v === pick.fondo)) l.push({ v: pick.fondo, t: "Actual" })
        return l
    }
    function art(v) { return v === "original" ? Qt.resolvedUrl("../../assets/arranque-fondo.jpg") : Paths.url(v) }

    readonly property var palettes: [
        { v: "anura", t: "Anura", bg: "#0E1118", fg: "#D4D4DC", hi: "#60A5FA", ok: "#4ADE80" },
        { v: "ambar", t: "Ámbar", bg: "#140D02", fg: "#FFB84D", hi: "#FFCB80", ok: "#D9901A" },
        { v: "fosforo", t: "Fósforo", bg: "#04120A", fg: "#5CF08C", hi: "#8CFFD8", ok: "#3CE07A" },
        { v: "clasico", t: "Clásica", bg: "#000000", fg: "#AAAAAA", hi: "#5555FF", ok: "#00AA00" }
    ]
    readonly property var pal: palettes.find(p => p.v === pick.tty) ?? palettes[0]

    component Head: Txt { width: parent.width; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold; topPadding: Theme.space2 }
    component Photo: ClippingRectangle {
        property alias source: im.source
        color: "transparent"
        Image { id: im; anchors.fill: parent; sourceSize.width: 960; fillMode: Image.PreserveAspectCrop; asynchronous: true }
    }

    Item {
        width: parent.width; height: head.implicitHeight
        Column {
            id: head
            width: parent.width - acts.width - Theme.space4; spacing: 4
            Txt { width: parent.width; text: "Arranque"; font.pixelSize: 30; font.weight: Font.Bold }
            Txt { width: parent.width; text: page.changes.length && !page.live ? "Se requiere tu contraseña para aplicar los cambios. El menú se mostrará en el próximo inicio." : "Configura el menú de inicio del equipo y la terminal de texto."; color: Theme.textSecondary }
        }
        // arriba y no al final: se ve siempre junto a la vista previa
        Row {
            id: acts
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.space2
            visible: !page.live
            GlassButton { visible: page.changes.length > 0 && !page.busy; text: "Descartar"; onClicked: page.pick = page.saved }
            GlassButton { visible: page.changes.length === 0 && !page.factory && !page.busy; text: "Restablecer valores predeterminados"; onClicked: StoreTask.styleBoot(["restaurar"]) }
            GlassButton {
                primary: true; enabled: page.changes.length > 0 && !page.busy; opacity: enabled || page.busy ? 1 : 0.45
                text: page.busy ? "Aplicando…" : "Aplicar"
                onClicked: StoreTask.styleBoot(page.changes.map(k => k + "=" + page.pick[k]))
            }
        }
    }
    Rectangle {
        visible: page.live
        width: parent.width; height: 48; radius: Theme.radiusMd; color: Theme.cardFill
        Icon { id: li; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; themeName: "dialog-information-symbolic"; size: 18 }
        Txt { anchors { left: li.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
              text: "Estas opciones estarán disponibles después de instalar AnuraOS." }
    }

    // ════ Menú de arranque ════
    Head { text: "Menú de arranque" }
    Row {
        width: parent.width; spacing: Theme.space6
        Rectangle {
            id: menu
            width: Math.round(parent.width * 0.46); height: Math.round(width * 9 / 16)
            radius: Theme.radiusMd; color: "#0B0B10"
            readonly property real k: width / 1920
            Photo { anchors.fill: parent; radius: parent.radius; source: page.art(page.pick.fondo) }
            // el mismo velo que lleva la imagen en el menú de verdad
            Rectangle { anchors.fill: parent; radius: parent.radius; color: "#0B0B10"; opacity: page.pick.fondo === "original" ? 0 : 0.58; Behavior on opacity { NumberAnimation { duration: Motion.ambient } } }
            Image { x: (parent.width - width) / 2; y: parent.height * 0.07; width: 148 * menu.k; height: width; source: Qt.resolvedUrl("../../assets/arranque-logo.png"); sourceSize: Qt.size(148, 148); smooth: true; mipmap: true }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.07 + 150 * menu.k; width: implicitWidth; text: "AnuraOS"; color: "#F5F5F7"; font.pixelSize: Math.max(8, 32 * menu.k); font.weight: Font.Bold }
            Rectangle {
                x: (parent.width - width) / 2; y: parent.height * 0.31; width: 660 * menu.k; height: 340 * menu.k; radius: 24 * menu.k; color: Qt.rgba(21 / 255, 21 / 255, 29 / 255, 0.88)
                Column {
                    x: 22 * menu.k; y: x; width: parent.width - x * 2; spacing: 12 * menu.k
                    Repeater {
                        model: ["AnuraOS Linux", "Opciones avanzadas", "Windows"]
                        Rectangle {
                            required property string modelData
                            required property int index
                            width: parent.width; height: 62 * menu.k; radius: 16 * menu.k
                            color: index ? "#1E1E28" : Qt.tint("#1E1E28", Qt.alpha(page.pick.acento, 0.3))
                            border.width: index ? 0 : Math.max(1, 2 * menu.k); border.color: page.pick.acento
                            Behavior on border.color { ColorAnimation { duration: Motion.fast } }
                            Txt { x: 24 * menu.k; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x * 2; text: modelData; color: index ? "#E4E4EA" : "white"; font.pixelSize: Math.max(7, 20 * menu.k); font.weight: index ? Font.Normal : Font.Bold }
                        }
                    }
                }
            }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.31 + 366 * menu.k; width: implicitWidth; text: page.secsLeft === 0 ? "Iniciando AnuraOS…" : "Iniciando en " + (page.secsLeft > 0 ? page.secsLeft : page.pick.espera) + " s…"; color: page.pick.acento; font.pixelSize: Math.max(7, 19 * menu.k) }
            Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: 1; border.color: Theme.innerBorder }
        }
        Column {
            width: parent.width - menu.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.space4
            Txt { text: "Fondo"; color: Theme.textSecondary }
            Grid {
                id: sceneGrid
                width: parent.width; columns: page.scenes.length === 4 || width >= 560 ? page.scenes.length : 3; spacing: Theme.space2
                Repeater {
                    model: page.scenes
                    Column {
                        id: sc
                        required property var modelData
                        readonly property bool on: page.pick.fondo === modelData.v
                        width: (sceneGrid.width - Theme.space2 * (sceneGrid.columns - 1)) / sceneGrid.columns; spacing: 4
                        Rectangle {
                            width: parent.width; height: Math.round(width * 9 / 16); radius: Theme.radiusXs + 4; color: Theme.surfaceHigh
                            Photo { anchors.fill: parent; radius: parent.radius; source: page.art(sc.modelData.v) }
                            Rectangle { anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: sc.on ? 3 : 1; border.color: sc.on ? Theme.accentPurple : Theme.innerBorder }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.choose("fondo", sc.modelData.v) }
                            KeyArea { name: "Fondo " + sc.modelData.t; role: Accessible.RadioButton; checked: sc.on; onActivated: page.choose("fondo", sc.modelData.v) }
                        }
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: sc.modelData.t; font.pixelSize: Theme.labelSize + 1; color: sc.on ? Theme.textPrimary : Theme.textSecondary; font.weight: sc.on ? Font.DemiBold : Font.Normal }
                    }
                }
            }
            Txt { text: "Color"; color: Theme.textSecondary }
            Row {
                spacing: Theme.space3
                Repeater {
                    model: ["#3B82F6", "#22D3EE", "#10B981", "#F59E0B", "#EF4444", "#A78BFA"]
                    Rectangle {
                        id: dot
                        required property string modelData
                        required property int index
                        readonly property bool on: page.pick.acento.toUpperCase() === modelData
                        width: 32; height: 32; radius: 16; color: modelData
                        border.width: on ? 3 : 0; border.color: Theme.textPrimary
                        Icon { anchors.centerIn: parent; visible: dot.on; themeName: "object-select-symbolic"; size: 14; color: "white"; tinted: true }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.choose("acento", dot.modelData) }
                        KeyArea { radius: 16; name: "Color " + ["zafiro", "cian", "verde", "ámbar", "rojo", "violeta"][dot.index]; role: Accessible.RadioButton; checked: dot.on; onActivated: page.choose("acento", dot.modelData) }
                    }
                }
            }
            Txt { text: "Tiempo de espera antes de iniciar"; color: Theme.textSecondary }
            Row {
                spacing: Theme.space2
                Repeater {
                    model: ["2", "5", "10", "30"]
                    GlassButton { required property string modelData; text: modelData + " s"; horizontalPadding: Theme.space3; accent: page.pick.espera === modelData; onClicked: { page.choose("espera", modelData); page.secsLeft = Number(modelData); count.restart() } }
                }
            }
        }
    }

    // ════ Terminal de texto ════
    Head { text: "Terminal de texto" }
    Row {
        width: parent.width; spacing: Theme.space6
        Rectangle {
            id: tty
            width: menu.width; height: 190; radius: Theme.radiusMd; color: page.pal.bg; clip: true
            border.width: 1; border.color: Theme.innerBorder
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            readonly property int px: page.pick.letra === "grande" ? 19 : page.pick.letra === "mediana" ? 14 : 11
            component Mono: Text { font.family: "JetBrains Mono"; font.pixelSize: tty.px; color: page.pal.fg; renderType: Text.NativeRendering }
            Column {
                x: Theme.space4; y: Theme.space4; spacing: tty.px * 0.45
                Row { Mono { text: "AnuraOS"; color: page.pal.hi; font.bold: true } Mono { text: " · terminal de texto" } }
                Mono { text: "anuraos login: ana" }
                Mono { text: "Contraseña:" }
                Row { Mono { text: "ana@anuraos"; color: page.pal.ok } Mono { text: " ~ $ " } Rectangle { width: tty.px * 0.6; height: tty.px * 1.15; color: page.pal.fg } }
            }
        }
        Column {
            width: parent.width - tty.width - parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.space3
            Txt { text: "Colores"; color: Theme.textSecondary }
            Row {
                id: pals
                width: parent.width; spacing: Theme.space2
                Repeater {
                    model: page.palettes
                    Column {
                        id: pl
                        required property var modelData
                        readonly property bool on: page.pick.tty === modelData.v
                        width: (pals.width - pals.spacing * 3) / 4; spacing: 4
                        Rectangle {
                            width: parent.width; height: 52; radius: Theme.radiusXs + 4; color: pl.modelData.bg
                            border.width: pl.on ? 3 : 1; border.color: pl.on ? Theme.accentPurple : Theme.innerBorder
                            Row {
                                anchors.centerIn: parent
                                Text { text: "ana"; color: pl.modelData.ok; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                                Text { text: " ~ $"; color: pl.modelData.fg; font.family: "JetBrains Mono"; font.pixelSize: 13 }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.choose("tty", pl.modelData.v) }
                            KeyArea { name: "Colores " + pl.modelData.t; role: Accessible.RadioButton; checked: pl.on; onActivated: page.choose("tty", pl.modelData.v) }
                        }
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pl.modelData.t; font.pixelSize: Theme.labelSize + 1; color: pl.on ? Theme.textPrimary : Theme.textSecondary; font.weight: pl.on ? Font.DemiBold : Font.Normal }
                    }
                }
            }
            Txt { text: "Tamaño de la letra"; color: Theme.textSecondary }
            Row {
                spacing: Theme.space2
                Repeater {
                    model: [["normal", "Normal"], ["mediana", "Mediana"], ["grande", "Grande"]]
                    GlassButton { required property var modelData; text: modelData[1]; accent: page.pick.letra === modelData[0]; onClicked: page.choose("letra", modelData[0]) }
                }
            }
            Txt { width: parent.width; wrapMode: Text.WordWrap; maximumLineCount: 2; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
                  text: "Se abre con Ctrl + Alt + F3 si el escritorio no responde." }
        }
    }

    Item { width: 1; height: Theme.space4 }
}
