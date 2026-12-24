import QtQuick
import "../theme"

// Deslizador tonal: pista en plano tonal + relleno en acento plano + perilla blanca, sin bordes.
// `value` 0..1; emite moved(v) al arrastrar o hacer clic.
Item {
    id: root

    property real value: 0
    property bool enabled_: true
    property string label: ""        // qué ajusta, para el lector de pantalla
    signal moved(real v)

    implicitHeight: 28
    implicitWidth: 200

    readonly property real _v: Math.max(0, Math.min(1, value))

    // con Tab llega el foco; las flechas lo mueven de a 5 %
    activeFocusOnTab: true
    readonly property bool keyArea: true
    readonly property int minimumValue: 0
    readonly property int maximumValue: 1
    readonly property real stepSize: 0.05
    function nudge(d) { root.moved(Math.max(0, Math.min(1, root._v + d))) }
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.focusable: true
    Accessible.focused: activeFocus
    Accessible.onIncreaseAction: nudge(stepSize)
    Accessible.onDecreaseAction: nudge(-stepSize)
    Keys.onRightPressed: nudge(stepSize)
    Keys.onLeftPressed: nudge(-stepSize)
    Rectangle {
        anchors { fill: parent; margins: -3 }
        radius: height / 2; color: "transparent"
        border.width: 2; border.color: Qt.alpha(Theme.accentSolid, 0.8)
        visible: root.activeFocus
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        // pista expresiva: engrosa al pasar el puntero o arrastrar
        height: drag.pressed || hh.hovered ? 10 : 6
        radius: height / 2
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        color: Theme.surfaceHigh

        Rectangle {
            width: Math.max(height, track.width * root._v)
            height: parent.height
            radius: height / 2
            opacity: root.enabled_ ? 1 : 0.4
            color: Theme.accentSolid
        }
    }
    Rectangle {
        id: knob
        // al arrastrar la perilla se vuelve una barra vertical (forma según el estado)
        width: drag.pressed ? 6 : 16; height: drag.pressed ? 24 : 16; radius: width / 2
        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        Behavior on height { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - width) * root._v
        // burbuja con el porcentaje mientras se arrastra
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top; anchors.bottomMargin: Theme.space2
            width: 40; height: 22; radius: 11
            color: Theme.menuSmoke
            opacity: drag.pressed ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
            Txt {
                anchors.fill: parent
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: Math.round(root._v * 100) + "%"
                font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                elide: Text.ElideRight
            }
        }
        color: "white"
        border.width: Theme.isDark ? 0 : 1; border.color: Qt.alpha(Theme.textPrimary, 0.28)   // en claro se perdía sobre la tarjeta blanca
        scale: drag.pressed || hh.hovered ? 1.15 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } }
    }

    MouseArea {
        id: drag
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(mx) { root.moved(Math.max(0, Math.min(1, mx / width))) }
        onPressed: m => { armed = true; set(m.x) }
        onPositionChanged: m => { if (pressed) set(m.x) }
        // la rueda solo lo mueve después de un clic, y hasta que el puntero sale: al bajar por una página, pasar
        // por encima cambiaba el valor y cortaba el desplazamiento
        property bool armed: false
        hoverEnabled: true
        onExited: armed = false
        onWheel: w => {
            if (!armed) { w.accepted = false; return }
            root.moved(Math.max(0, Math.min(1, root._v + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }
    HoverHandler { id: hh }
}
