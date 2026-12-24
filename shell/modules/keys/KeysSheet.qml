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
        const q = filter.trim().toLowerCase()
        return !q || it.t.toLowerCase().includes(q) || it.k.some(k => k.toLowerCase() === q || k.toLowerCase().includes(q))
    }
    // con los cambios de Personalizar › Atajos: antes seguía mostrando la combinación de fábrica
    readonly property var columns: factory.map(c => ({ title: c.title, items: c.items.map(x => ({ k: Shortcuts.shown(x.k), t: x.t })).filter(x => x.k) }))
    readonly property var factory: [
        { title: "SISTEMA", items: [
            { k: ["Super"], t: "Abrir lanzador" },
            { k: ["Super", "E"], t: "Archivos" },
            { k: ["Ctrl", "Alt", "T"], t: "Terminal" },
            { k: ["Super", "V"], t: "Historial del portapapeles" },
            { k: ["Super", "I"], t: "Personalizar" },
            { k: ["Ctrl", "Mayús", "Esc"], t: "Administrador de tareas" },
            { k: ["Super", "L"], t: "Bloquear pantalla" },
            { k: ["Super", "Esc"], t: "Menú de sesión" }
        ] },
        { title: "VENTANAS", items: [
            { k: ["Alt", "Tab"], t: "Cambiar de ventana" },
            { k: ["Super", "Tab"], t: "Ver todas las ventanas" },
            { k: ["Super", "←  →"], t: "Acoplar a media pantalla" },
            { k: ["Super", "↑"], t: "Maximizar o restaurar" },
            { k: ["Super", "↓"], t: "Minimizar" },
            { k: ["Super", "D"], t: "Mostrar el escritorio" },
            { k: ["Super", "H"], t: "Ver las minimizadas" },
            { k: ["Super", "C"], t: "Centrar ventana" },
            { k: ["Super", "Z"], t: "Zonas de acople" },
            { k: ["Super", "Q"], t: "Cerrar ventana" },
            { k: ["Super", "F"], t: "Pantalla completa" }
        ] },
        { title: "HERRAMIENTAS", items: [
            { k: ["Super", "A"], t: "Ribbit AI" },
            { k: ["Impr Pant"], t: "Captura inteligente" },
            { k: ["Super", "Mayús", "S"], t: "Recortar la pantalla" },
            { k: ["Alt", "Impr Pant"], t: "Capturar la ventana" },
            { k: ["Alt", "F10"], t: "Guardar los últimos 30 s" },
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
        height: Math.min(head.height + body.spacing + cols.implicitHeight + 48 * 2, win.height - win.topZone - win.bottomZone - Theme.space4 * 2)
        anchors.centerIn: parent
        opacity: win.shown ? 1 : 0
        property real s: win.shown ? 1 : 0.95
        scale: s
        Behavior on opacity { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on s { SpringAnimation { mass: Motion.springMass; spring: Motion.qtSpring; damping: Motion.qtDamping; epsilon: Motion.qtEpsilon } }

        // buscador a la derecha del título
        Rectangle {
            z: 2
            anchors { right: parent.right; rightMargin: 48; top: parent.top; topMargin: 48 }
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
            x: 48; y: 48
            width: card.width - 96
            spacing: Theme.space6

            Column {
                id: head
                width: parent.width
                Txt { width: parent.width; text: "Atajos de teclado"; font.pixelSize: Theme.titleSize + 8; font.weight: Font.DemiBold }
                Txt { width: parent.width; text: "Super + /  ·  o escribe «atajos» en el lanzador"; color: Theme.textSecondary }
            }

            Flickable {
                width: parent.width
                height: Math.min(cols.implicitHeight, card.height - 96 - head.height - body.spacing)
                implicitHeight: cols.implicitHeight
                contentHeight: cols.implicitHeight
                interactive: contentHeight > height + 1
                clip: interactive
                boundsBehavior: Flickable.StopAtBounds
            Row {
                id: cols
                width: parent.width
                spacing: Theme.space6
                Repeater {
                    model: win.columns
                    Column {
                        id: colm
                        required property var modelData
                        width: (body.width - Theme.space6 * 2) / 3
                        spacing: Theme.space4
                        Txt { visible: colm.modelData.items.some(x => win.hit(x)); width: parent.width; text: colm.modelData.title; color: Theme.accentPurple; font.pixelSize: Theme.labelSize; font.weight: Font.Bold; font.letterSpacing: 0.6 }
                        Repeater {
                            model: colm.modelData.items
                            Column {
                                id: it
                                required property var modelData
                                visible: win.hit(modelData)
                                width: colm.width
                                spacing: Theme.space2
                                Row {
                                    spacing: Theme.space2
                                    Repeater {
                                        model: it.modelData.k
                                        Row {
                                            id: kr
                                            required property string modelData
                                            required property int index
                                            spacing: Theme.space2
                                            Txt { anchors.verticalCenter: parent.verticalCenter; visible: kr.index > 0; width: implicitWidth; text: "+"; color: Theme.textSecondary }
                                            Rectangle {
                                                width: Math.max(36, kt.implicitWidth + Theme.space4 * 2)
                                                height: 32; radius: Theme.radiusXs
                                                color: (Theme.isDark ? Qt.rgba(0, 0, 0, 0.3) : Theme.surfaceHigh)
                                                border.width: 1; border.color: Theme.borderSpecular
                                                Txt { id: kt; anchors.centerIn: parent; width: implicitWidth; text: kr.modelData; font.family: Theme.fontMono; font.pixelSize: Theme.monoSize }
                                            }
                                        }
                                    }
                                }
                                Txt { width: parent.width; text: it.modelData.t; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
                            }
                        }
                    }
                }
            }
            }
        }
    }
}
