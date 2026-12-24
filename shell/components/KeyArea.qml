import QtQuick
import "../theme"

// Teclado y lector de pantalla para algo que ya se puede pulsar con el mouse. Va dentro de la pieza:
//
//   Rectangle { …; MouseArea { onClicked: abrir() } KeyArea { name: "Abrir"; onActivated: abrir() } }
//
// Se llega con Tab, se ve con un anillo del acento y se pulsa con Enter o Espacio. No recibe el foco con el
// clic, así que quien usa solo el mouse nunca ve el anillo.
Item {
    id: key
    readonly property bool keyArea: true      // la ventana la reconoce y baja la página hasta ella
    property string name: ""
    property int role: Accessible.Button
    property bool checkable: role === Accessible.CheckBox || role === Accessible.RadioButton || role === Accessible.PageTab
    property bool checked: false
    property real radius: parent?.radius ?? Theme.radiusSm
    property int gap: 3                       // aire entre la pieza y el anillo; 0 si llega al borde de una lista que recorta
    signal activated()

    anchors.fill: parent
    activeFocusOnTab: true
    Accessible.role: role
    Accessible.name: name
    Accessible.focusable: true
    Accessible.focused: activeFocus
    Accessible.checkable: checkable
    Accessible.checked: checked
    Accessible.onPressAction: key.activated()
    Accessible.onToggleAction: key.activated()

    function press(event) { if (!event.isAutoRepeat) key.activated() }
    Keys.onSpacePressed: event => press(event)
    Keys.onReturnPressed: event => press(event)
    Keys.onEnterPressed: event => press(event)

    Rectangle {
        anchors { fill: parent; margins: -key.gap }
        radius: Math.min(key.radius, key.height / 2) + key.gap
        color: "transparent"
        border.width: 2; border.color: Qt.alpha(Theme.accentSolid, 0.8)
        visible: key.activeFocus
    }
}
