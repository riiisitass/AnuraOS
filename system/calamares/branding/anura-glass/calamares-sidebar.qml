// AnuraOS v2 · lateral del instalador (Figma Frame 18): ícono, nombre y
// versión, «Paso N de M» con porcentaje y barra, lista numerada de pasos
// (el actual en vidrio con borde) y pie «Asistente de instalación».
import QtQuick
import io.calamares.core
import io.calamares.ui

Rectangle {
    id: root
    // Calamares fija el ancho del lateral (≈190 px): todo se mide sobre width
    implicitWidth: 240
    implicitHeight: 820
    color: "#101620"

    readonly property color accent: "#3B82F6"
    readonly property color text1: "#F3F6FC"
    readonly property color text2: "#9BA8BE"
    readonly property color line: "#1AFFFFFF"
    readonly property int total: Math.max(1, steps.count)
    readonly property int cur: Math.max(0, ViewManager.currentStepIndex)

    Rectangle { anchors { top: parent.top; bottom: parent.bottom; right: parent.right } width: 1; color: root.line }

    // cabecera
    Row {
        x: 16; y: 22; spacing: 10
        Rectangle {
            width: 40; height: 40; radius: 11
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#2563EB" } GradientStop { position: 1; color: "#38BDF8" } }
            Image { anchors.centerIn: parent; width: 26; height: 26; source: "logo-blanco.png"; fillMode: Image.PreserveAspectFit; smooth: true }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Text { text: "AnuraOS"; color: root.text1; font.pixelSize: 16; font.weight: Font.Bold; font.family: "Inter" }
            Rectangle {
                width: vt.implicitWidth + 18; height: 22; radius: 11
                color: "#1E3256"
                Text { id: vt; anchors.centerIn: parent; text: "Versión 2.0"; color: "#93C5FD"; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" }
            }
        }
    }

    // progreso
    Item {
        x: 16; y: 88; width: parent.width - 32; height: 28
        Text { text: "Paso " + (root.cur + 1) + " de " + root.total; color: root.text2; font.pixelSize: 12; font.family: "Inter" }
        Text { anchors.right: parent.right; text: Math.round((root.cur + 1) / root.total * 100) + "%"; color: "#60A5FA"; font.pixelSize: 13; font.weight: Font.DemiBold; font.family: "Inter" }
        Rectangle {
            anchors.bottom: parent.bottom; width: parent.width; height: 4; radius: 2; color: "#1FFFFFFF"
            Rectangle {
                width: parent.width * (root.cur + 1) / root.total; height: parent.height; radius: 2
                gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#2563EB" } GradientStop { position: 1; color: "#38BDF8" } }
                Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            }
        }
    }

    // pasos
    ListView {
        id: steps
        x: 8; y: 132; width: parent.width - 16; height: parent.height - y - 80
        model: ViewManager
        interactive: false
        spacing: 4
        delegate: Rectangle {
            required property int index
            required property string display
            readonly property bool on: index === root.cur
            readonly property bool done: index < root.cur
            width: steps.width; height: 40; radius: 10
            color: on ? "#1F3B82F6" : "transparent"
            border.width: on ? 1 : 0; border.color: "#1FFFFFFF"
            Rectangle {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: 20; height: 20; radius: 10
                color: parent.on ? root.accent : parent.done ? "#3D3B82F6" : "transparent"
                border.width: parent.on ? 0 : 1; border.color: parent.done ? root.accent : "#40FFFFFF"
                Text { anchors.centerIn: parent; text: parent.parent.done ? "✓" : (parent.parent.index + 1); color: parent.parent.on || parent.parent.done ? "white" : root.text2; font.pixelSize: 11; font.weight: Font.DemiBold; font.family: "Inter" }
            }
            Text {
                x: 36; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 42; elide: Text.ElideRight
                text: display; font.family: "Inter"; font.pixelSize: 13
                color: parent.on ? root.text1 : parent.done ? "#C8C8D0" : root.text2
                font.weight: parent.on ? Font.DemiBold : Font.Normal
            }
        }
    }

    // pie
    Rectangle { x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 48; width: parent.width - 32; height: 1; color: root.line }
    Text { x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; text: "Asistente de instalación"; color: root.text2; font.pixelSize: 12; font.family: "Inter" }
}
