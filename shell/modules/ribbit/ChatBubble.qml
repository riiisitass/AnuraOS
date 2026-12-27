import QtQuick
import "../../theme"
import "../../components"
import "../../services"
import "../../services/Format.js" as Format
import "../../services/RibbitActions.js" as Actions

// Burbuja del chat de Ribbit. Usuario: morado translúcido a la derecha.
// Ribbit: vidrio oscuro a la izquierda; los bloques ```código``` salen en una
// tarjeta oscura en mono con «Copiar» y «Ejecutar en Terminal».
Item {
    id: root

    required property string role
    required property string text
    property string action: ""      // botones, separados por «|»: los de RibbitActions.js, y "voz" o "motor" para instalar lo que le falta
    property string file: ""        // el archivo del que se preguntaba
    property string at: ""          // hora en que se escribió (HH:mm)
    property real maxWidth: 300
    property bool last: true        // las frases de un toque solo acompañan al último mensaje
    transformOrigin: mine ? Item.Right : Item.Left
    readonly property bool mine: role === "user"
    readonly property var parts: mine ? [{ code: false, text: text }] : Ribbit.segments(text)

    width: parent ? parent.width : maxWidth
    height: bubble.height + (at !== "" ? stamp.height + 2 : 0)

    // botón sobre la tarjeta de código, que es oscura también de día
    component CodeButton: Rectangle {
        id: cb
        signal clicked()
        property string text: ""
        property string icon: ""
        width: cr.implicitWidth + Theme.space3 * 2; height: 28; radius: 14
        color: Qt.rgba(1, 1, 1, cbT.pressed ? 0.24 : cbH.hovered ? 0.18 : 0.1)
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Row {
            id: cr; anchors.centerIn: parent; spacing: Theme.space2
            Icon { visible: cb.icon !== ""; anchors.verticalCenter: parent.verticalCenter; themeName: cb.icon; size: 14; tinted: true; color: "#E6EDF7" }
            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: cb.text; color: "#E6EDF7"; font.pixelSize: Theme.labelSize + 1; font.weight: Font.Medium }
        }
        HoverHandler { id: cbH; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: cbT; onTapped: cb.clicked() }
        KeyArea { name: cb.text; radius: cb.radius; onActivated: cb.clicked() }
    }

    // copiar la respuesta entera: aparece junto a la hora al acercar el puntero
    HoverHandler { id: over }
    Txt {
        id: copyAll
        property bool done: false
        visible: !root.mine && root.at !== "" && opacity > 0
        opacity: over.hovered || done ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        anchors { left: stamp.right; leftMargin: Theme.space2; verticalCenter: stamp.verticalCenter }
        width: implicitWidth; text: done ? "Copiado" : "Copiar respuesta"
        color: Theme.isDark ? Theme.accentCyan : Theme.accentSolid; font.pixelSize: Theme.labelSize - 1; font.weight: Font.Medium
        Timer { id: copied; interval: 1600; onTriggered: copyAll.done = false }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { margin: 6; onTapped: { Ribbit.copy(root.text); copyAll.done = true; copied.restart() } }
    }

    // hora debajo de la burbuja, del mismo lado
    Txt {
        id: stamp
        visible: root.at !== ""
        anchors.top: bubble.bottom; anchors.topMargin: 2
        anchors.right: root.mine ? parent.right : undefined
        anchors.left: root.mine ? undefined : parent.left
        anchors.leftMargin: Theme.space1; anchors.rightMargin: Theme.space1
        width: Math.min(implicitWidth, root.maxWidth); elide: Text.ElideMiddle
        text: (root.mine ? "Tú" : "Ribbit") + " · " + root.at + (root.file ? " · " + root.file : "")
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize - 1
    }

    Rectangle {
        id: bubble
        anchors.right: root.mine ? parent.right : undefined
        anchors.left: root.mine ? undefined : parent.left
        width: Math.min(root.maxWidth, col.implicitW + Theme.space3 * 2)
        height: col.implicitHeight + Theme.space3 * 2
        radius: Theme.radiusMd
        color: root.mine ? Theme.tonalContainer : Theme.surfaceHigh
        border.width: 1
        border.color: "transparent"
        // la esquina del lado de quien habla va más cerrada
        bottomRightRadius: root.mine ? 6 : radius
        bottomLeftRadius: root.mine ? radius : 6

        Column {
            id: col
            x: Theme.space3; y: Theme.space3
            width: bubble.width - Theme.space3 * 2
            spacing: Theme.space2
            // Ancho natural del contenido (para burbujas cortas)
            property real implicitW: {
                let w = 0
                for (let i = 0; i < children.length; i++) w = Math.max(w, children[i].naturalW || 0)
                return w
            }

            Repeater {
                model: root.parts

                Loader {
                    id: part
                    required property var modelData
                    width: col.width
                    property real naturalW: modelData.code ? root.maxWidth : Math.min(root.maxWidth - Theme.space3 * 2, measure.advanceWidth * (/\*\*/.test(modelData.text) ? 1.08 : 1) + 6)
                    sourceComponent: modelData.code ? codeCard : prose

                    TextMetrics { id: measure; font.family: Theme.fontUi; font.pixelSize: Theme.bodySize + 1; text: root.mine ? part.modelData.text : Format.bare(part.modelData.text) }

                    Component {
                        id: prose
                        Txt {
                            text: root.mine ? part.modelData.text : Format.prose(part.modelData.text.replace(/(\d) %/g, "$1\u00a0%"))     // «15 %» no se parte
                            linkColor: Theme.accentPurple
                            onLinkActivated: l => { if (/^https?:\/\//.test(l)) Ribbit.openUrl(l) }
                            HoverHandler { enabled: parent.hoveredLink !== ""; cursorShape: Qt.PointingHandCursor }
                            wrapMode: Text.WordWrap
                            maximumLineCount: 400
                            elide: Text.ElideNone
                            textFormat: root.mine ? Text.PlainText : Text.MarkdownText
                            font.pixelSize: Theme.bodySize + 1
                            lineHeight: 1.15
                        }
                    }
                    Component {
                        id: codeCard
                        Rectangle {
                            height: code.implicitHeight + Theme.space3 * 2 + 36
                            radius: Theme.radiusXs + 2
                            color: Theme.isDark ? Qt.rgba(5/255, 5/255, 13/255, 0.75) : "#141B2B"
                            border.width: 1
                            border.color: Theme.borderSpecular

                            Txt {
                                id: code
                                x: Theme.space3; y: Theme.space3
                                width: parent.width - Theme.space3 * 2
                                text: Format.code(part.modelData.text, part.modelData.lang || "", { comment: "#7C8AA5", string: "#F2C78A", number: "#C4A7FF", word: "#7DB7FF", call: "#8BE0D0" })
                                textFormat: Text.RichText
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.monoSize
                                color: "#E6EDF7"
                                wrapMode: Text.WrapAnywhere
                                maximumLineCount: 200
                                elide: Text.ElideNone
                            }
                            Txt {
                                anchors { left: parent.left; leftMargin: Theme.space3; bottom: parent.bottom; bottomMargin: Theme.space3 + 1 }
                                visible: !run.visible; width: 90
                                text: Format.langName(part.modelData.lang || ""); color: "#7C8AA5"; font.pixelSize: Theme.labelSize
                            }
                            Row {
                                anchors { right: parent.right; rightMargin: Theme.space2; bottom: parent.bottom; bottomMargin: Theme.space2 }
                                spacing: Theme.space1
                                CodeButton { text: "Copiar"; icon: "edit-copy-symbolic"; onClicked: Ribbit.copy(part.modelData.text) }
                                CodeButton { id: run; visible: link || Format.runnable(part.modelData.lang || ""); readonly property bool link: /^\s*(https?:\/\/|www\.)\S+\s*$/.test(part.modelData.text)
                                              text: link ? "Abrir en el navegador" : "Ejecutar en Terminal"; icon: link ? "" : "utilities-terminal-symbolic"
                                              onClicked: link ? Ribbit.openUrl(part.modelData.text.trim().replace(/^www\./, "https://www.")) : Ribbit.runInKitty(part.modelData.text) }
                            }
                        }
                    }
                }
            }
            Repeater {
                model: root.mine ? [] : Actions.known(root.action).filter(a => !Actions.isPhrase(a))
                GlassButton {
                    required property string modelData
                    property real naturalW: Math.min(implicitWidth, root.maxWidth - Theme.space3 * 2)
                    width: naturalW; height: 32; enabled: modelData !== "revisar" || !Ribbit.busy
                    text: Actions.label(modelData)
                    onClicked: Ribbit.runAction(modelData)
                }
            }
            // frases de un toque: se envían como si las hubieras escrito
            Flow {
                id: chips
                readonly property var list: root.mine || !root.last ? [] : Actions.phrases(root.action)
                property real naturalW: list.length > 1 ? root.maxWidth - Theme.space3 * 2 : list.length ? chipRep.itemAt(0)?.width ?? 0 : 0
                visible: list.length > 0
                width: col.width; spacing: 6; topPadding: 2
                Repeater {
                    id: chipRep
                    model: chips.list
                    Rectangle {
                        id: chip
                        required property string modelData
                        width: Math.min(chR.implicitWidth + 22, root.maxWidth - Theme.space3 * 2); height: 30; radius: 15
                        opacity: Ribbit.busy ? 0.5 : 1
                        color: chT.pressed ? Theme.pressTint : chH.hovered ? Theme.tonalContainerHover : Theme.tonalContainer
                        Behavior on color { ColorAnimation { duration: Motion.fast } }
                        Row {
                            id: chR; anchors.centerIn: parent; spacing: 6
                            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: Actions.phraseIcon(chip.modelData); size: 14; tinted: true; color: Theme.inkOnTonal }
                            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: chip.modelData; color: Theme.inkOnTonal; font.pixelSize: Theme.labelSize + 1 }
                        }
                        HoverHandler { id: chH; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: chT; onTapped: if (!Ribbit.busy) Ribbit.send(chip.modelData) }
                        KeyArea { name: chip.modelData; radius: chip.radius; onActivated: if (!Ribbit.busy) Ribbit.send(chip.modelData) }
                    }
                }
            }
            GlassButton {
                visible: root.action.split("|").includes("motor") && !Ribbit.online
                property real naturalW: visible ? implicitWidth : 0
                height: 32; primary: true
                text: "Instalar el motor de Ribbit"
                onClicked: Ribbit.installEngine()
            }
            GlassButton {
                visible: root.action.split("|").includes("voz") && !Voice.canHear
                property real naturalW: visible ? implicitWidth : 0
                height: 32; primary: true
                enabled: !Voice.preparing
                text: Voice.preparing ? Voice.progressText : "Instalar"
                onClicked: Voice.prepare("base")
            }
        }
    }
}
