import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// Hoja de atajos de teclado (Figma Frame 30): tres columnas con las teclas
// en fuente mono dentro de cápsulas. Super + / la abre; Esc o clic fuera cierra.
OverlayWindow {
    id: win
    name: "keys"

    // texto del buscador: filtra por acción o por tecla
    property string filter: ""
    onShownChanged: if (shown) { filter = ""; fi.text = ""; fi.forceActiveFocus() }
    function hit(it) {
        const n = s => s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()      // «sesion» encuentra «sesión»
        const q = n(filter.trim())
        return !q || n(it.t).includes(q) || it.k.some(k => n(k).includes(q)) || n(it.k.join(" + ")).includes(q) || n(it.k.join("+")).includes(q)
    }
    // con los cambios de Personalizar › Atajos: antes seguía mostrando la combinación de fábrica
    readonly property var columns: factory.map(c => ({ title: c.title, items: c.items.map(x => ({ k: Shortcuts.shown(x.k), t: x.t })).filter(x => x.k) }))
        .map((c, i) => i === 2 && mine.length ? { title: c.title, items: c.items, more: mine } : c)
    // los que la persona agregó en Personalizar › Atajos
    readonly property var mine: Shortcuts.custom.filter(x => x.combo).map(x => ({ t: Shortcuts.cmdName(x.cmd), k: x.combo.split(" + ").map(k => Object.keys(Shortcuts.keyNames).find(n => Shortcuts.keyNames[n].toLowerCase() === k.toLowerCase()) ?? k) }))
    readonly property bool none: !columns.some(c => c.items.concat(c.more ?? []).some(x => hit(x)))
    readonly property var factory: [
        { title: "Sistema", items: [
            { k: ["Super"], t: "Abrir el menú Inicio" },
            { k: ["Super", "E"], t: "Archivos" },
            { k: ["Ctrl", "Alt", "T"], t: "Terminal" },
            { k: ["Super", "V"], t: "Historial del portapapeles" },
            { k: ["Super", "I"], t: "Personalizar" },
            { k: ["Ctrl", "Mayús", "Esc"], t: "Administrador de tareas" },
            { k: ["Super", "L"], t: "Bloquear pantalla" },
            { k: ["Super", "Esc"], t: "Menú de sesión" }
        ] },
        { title: "Ventanas", items: [
            { k: ["Alt", "Tab"], t: "Cambiar de ventana" },
            { k: ["Super", "Tab"], t: "Ver las ventanas abiertas" },
            { k: ["Super", "←  →"], t: "Ventana a media pantalla" },
            { k: ["Super", "↑"], t: "Maximizar o restaurar" },
            { k: ["Super", "↓"], t: "Minimizar" },
            { k: ["Super", "D"], t: "Mostrar el escritorio" },
            { k: ["Super", "H"], t: "Ver las minimizadas" },
            { k: ["Super", "C"], t: "Centrar ventana" },
            { k: ["Super", "Z"], t: "Acomodar la ventana" },
            { k: ["Super", "Q"], t: "Cerrar ventana" },
            { k: ["Super", "F"], t: "Pantalla completa" }
        ] },
        { title: "Herramientas", items: [
            { k: ["Super", "A"], t: "Ribbit AI" },
            { k: ["Impr Pant"], t: "Capturar la pantalla" },
            { k: ["Super", "Mayús", "S"], t: "Recortar la pantalla" },
            { k: ["Alt", "Impr Pant"], t: "Capturar la ventana" },
            { k: ["Alt", "F10"], t: "Guardar los últimos 30 s" },
            { k: ["Super", "+  −"], t: "Lupa: acercar o alejar" },
            { k: ["Super", "W"], t: "Cambiar fondo de pantalla" },
            { k: ["Super", "M"], t: "Música y widgets" },
            { k: ["Super", "/"], t: "Esta hoja de atajos" }
        ] }
    ]

    GlassPanel {
        id: card
        elevated: true
        blockInput: true
        radius: Theme.radiusLg + 4
        // en pantallas chicas la lista se desplaza: antes el título y el buscador quedaban fuera
        width: Math.min(1120, win.width - Theme.space6 * 2)
        height: Math.min(head.height + body.spacing + cols.tall + 32 * 2, win.height - win.topZone - win.bottomZone - Theme.space4 * 2)
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        // buscador a la derecha del título
        Rectangle {
            z: 2
            anchors { right: parent.right; rightMargin: 32; top: parent.top; topMargin: 32 }
            width: 260; height: 40; radius: 20
            color: Theme.surfaceHigh
            border.width: 1; border.color: fi.activeFocus ? Theme.accentPurple : Theme.borderSpecular
            Icon { id: fiIc; x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; themeName: "system-search-symbolic"; size: 16 }
            TextInput {
                id: fi
                anchors { left: fiIc.right; leftMargin: Theme.space2; right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter }
                color: Theme.textPrimary; font.pixelSize: Theme.bodySize; clip: true
                selectByMouse: true
                onTextChanged: win.filter = text
                Txt { anchors.fill: parent; visible: fi.text === ""; text: "Buscar un atajo"; color: Theme.textSecondary; verticalAlignment: Text.AlignVCenter }
            }
        }
        Column {
            id: body
            x: 32; y: 32
            width: card.width - 64
            spacing: Theme.space6

            Column {
                id: head
                width: parent.width
                Txt { width: parent.width; text: "Atajos de teclado"; font.pixelSize: Theme.titleSize + 8; font.weight: Font.DemiBold }
                Row {
                    spacing: Theme.space2
                    Txt { width: implicitWidth; text: "Ábrela cuando quieras con Super + /  ·"; color: Theme.textSecondary }
                    Txt { width: implicitWidth; text: "Cambiar atajos"; color: Theme.accentPurple; font.weight: Font.Medium
                          MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Overlays.app("personalizar", "atajos") }
                          KeyArea { name: "Cambiar atajos"; radius: Theme.radiusXs; onActivated: Overlays.app("personalizar", "atajos") } }
                }
            }

            Item {
                width: parent.width
                height: Math.min(cols.tall, card.height - 64 - head.height - body.spacing)
                Column {
                    anchors.centerIn: parent
                    visible: win.none; spacing: Theme.space1
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Ningún atajo con «" + win.filter.trim() + "»"; font.weight: Font.Medium }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: "Prueba con otra palabra o con una tecla"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                }
                Flickable {
                    id: flick
                    anchors.fill: parent
                    contentHeight: cols.implicitHeight
                    interactive: contentHeight > height + 1
                    clip: interactive
                    boundsBehavior: Flickable.StopAtBounds
                    Row {
                        id: cols
                        // el alto de la hoja completa: al buscar se vacían filas, pero la tarjeta no se encoge
                        property real tall: 0
                        onImplicitHeightChanged: if (win.filter.trim() === "" && implicitHeight > 0) tall = implicitHeight
                        width: parent.width
                        spacing: Theme.space4
                        Repeater {
                            model: win.columns
                            Column {
                                id: colm
                                required property var modelData
                                width: (cols.width - Theme.space4 * 2) / 3
                                spacing: Theme.space4
                                KeyGroup { title: colm.modelData.title; items: colm.modelData.items }
                                KeyGroup { title: "Los tuyos"; items: colm.modelData.more ?? [] }
                            }
                        }
                    }
                }
                ScrollThumb { flick: flick; anchors { right: parent.right; rightMargin: -14 } }
            }
        }
    }

    // un grupo: la acción a la izquierda y sus teclas a la derecha, en la misma línea
    component KeyGroup: Rectangle {
        id: grp
        property string title: ""
        property var items: []
        width: parent.width
        visible: items.some(x => win.hit(x))
        height: visible ? rows.implicitHeight + Theme.space3 * 2 : 0
        radius: Theme.radiusLg
        color: Theme.surfaceHigh
        border.width: 1; border.color: Theme.innerBorder
        Column {
            id: rows
            x: Theme.space4; y: Theme.space3
            width: parent.width - Theme.space4 * 2
            Txt { width: parent.width; height: 28; text: grp.title; color: Theme.accentPurple; font.weight: Font.DemiBold }
            Repeater {
                model: grp.items
                Item {
                    id: it
                    required property var modelData
                    visible: win.hit(modelData)
                    width: rows.width; height: 40
                    Txt { anchors { left: parent.left; right: caps.left; rightMargin: Theme.space2; verticalCenter: parent.verticalCenter }
                          text: it.modelData.t; elide: Text.ElideRight }
                    Row {
                        id: caps
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Theme.space1
                        Repeater {
                            model: it.modelData.k
                            Rectangle {
                                required property string modelData
                                width: Math.max(28, kt.implicitWidth + Theme.space2 * 2); height: 28; radius: Theme.radiusXs
                                color: Theme.isDark ? Theme.sunken(0.3) : Theme.pressTint
                                border.width: 1; border.color: Theme.borderSpecular
                                Txt { id: kt; anchors.centerIn: parent; width: implicitWidth; text: parent.modelData; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
                            }
                        }
                    }
                }
            }
        }
    }
}
