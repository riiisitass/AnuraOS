import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// El archivo que Ribbit está leyendo, encima de la caja de texto: nombre, medidas, qué hacer con él y la × que lo quita.
Rectangle {
    id: root
    readonly property bool on: Doc.name !== "" && (Doc.reading || Doc.ready)
    readonly property bool idle: Doc.ready && !Ribbit.busy
    height: on ? (idle ? 88 : 48) : 0
    visible: height > 0
    opacity: on ? 1 : 0
    clip: true
    radius: Theme.radiusMd
    color: Theme.surfaceHigh
    border.width: 1; border.color: Theme.innerBorder
    Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    Behavior on opacity { NumberAnimation { duration: Motion.fast } }

    Icon {
        id: ic
        x: Theme.space3; y: 12; size: 24
        themeName: ({ pdf: "application-pdf", imagen: "image-x-generic", documento: "x-office-document" })[Doc.file ? Doc.file.tipo : ""] ?? "text-x-generic"
    }
    Column {
        anchors { left: ic.right; leftMargin: Theme.space2 + 2; right: quit.left; top: parent.top; topMargin: 7 }
        Txt { width: parent.width; text: Doc.file ? Doc.file.nombre : Doc.name; font.weight: Font.DemiBold; elide: Text.ElideMiddle; maximumLineCount: 1 }
        Txt { width: parent.width; text: Doc.reading ? "Leyendo…" : Doc.file ? Doc.file.detalle + (Doc.file.cortado ? " · solo el comienzo" : "") : ""; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight; maximumLineCount: 1 }
    }
    IslandButton {
        id: quit
        anchors { right: parent.right; rightMargin: 4; top: parent.top; topMargin: (48 - height) / 2 }
        label: "Quitar el archivo"
        onClicked: Doc.clear()
        Icon { name: "close"; size: 14 }
    }
    Row {
        id: acts
        visible: root.idle
        x: Theme.space3; y: 50; spacing: Theme.space1 + 2
        Repeater {
            model: ["Resumir", "Puntos clave", "Explicar"]
            GlassButton {
                required property string modelData
                height: 28; horizontalPadding: Theme.space3
                text: modelData
                onClicked: Ribbit.send(({ "Resumir": "Resume este archivo", "Puntos clave": "Dame los puntos clave", "Explicar": "Explica este archivo en palabras simples" })[modelData])
            }
        }
    }
}
