import QtQuick
import "../theme"
import "../services"

// Pila dibujada con Rectangles (nivel real, color semántico, rayo al cargar). Todo sale de `size`
// (el alto): el cuerpo, el relleno concéntrico y el borne crecen juntos, así se ve igual de fina en
// la barra que en la hora grande del bloqueo.
Item {
    id: root

    property real level: 1.0          // 0..1
    property bool charging: false
    property color color: Theme.textPrimary
    property real size: 12

    readonly property real lv: Math.max(0, Math.min(1, level))
    readonly property color _fill: charging ? Theme.success
                                 : lv <= 0.15 ? Theme.error
                                 : lv <= 0.30 ? Theme.warning
                                 : color
    readonly property real _line: Math.max(1.2, size / 8.5)
    readonly property real _gap: Math.max(1.4, size / 7)

    implicitHeight: size
    implicitWidth: Math.round(size * 2.05)

    Rectangle {
        id: shell
        width: parent.width - Math.round(root.size * 0.2)
        height: parent.height
        radius: height * 0.34
        color: Qt.alpha(root.color, 0.10)        // el hueco vacío se lee como cuerpo, no como agujero
        border.width: root._line
        border.color: Qt.alpha(root.color, 0.75)
        antialiasing: true

        Rectangle {
            id: fill
            x: root._line + root._gap * 0.5
            y: x
            height: parent.height - 2 * y
            readonly property real full: parent.width - 2 * x
            width: Math.max(height * 0.5, full * root.lv)
            radius: Math.max(1, shell.radius - y)    // concéntrico con el cuerpo
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(root._fill, 1.18) }
                GradientStop { position: 1; color: root._fill }
            }
            Behavior on width { enabled: !Prefs.calm; NumberAnimation { duration: Motion.ambient; easing.type: Motion.ambientEasing } }
        }
    }
    Rectangle {   // borne
        anchors { left: shell.right; leftMargin: Math.max(0.5, root.size * 0.05); verticalCenter: shell.verticalCenter }
        width: Math.max(1.5, root.size * 0.15); height: root.size * 0.38
        radius: width / 2
        color: Qt.alpha(root.color, 0.6)
        antialiasing: true
    }
    Icon {
        visible: root.charging
        anchors.centerIn: shell
        name: "bolt"
        size: Math.round(root.size * 0.85)
        strokeWidth: 2.4
        color: Qt.rgba(1, 1, 1, 0.95)
    }
}
