import QtQuick
import "../theme"
import "../services"

// El teclado con las letras del idioma elegido. Las que cambian frente al inglés van con el color de acento, y las
// que aprietas se encienden (por su lugar físico: así se ve también si una tecla no responde).
Item {
    id: kb
    property string layout: "latam"
    property string superAlt: ""
    property var down: ({})             // código de la tecla → apretada
    readonly property bool known: rowsOf[layout] !== undefined
    readonly property var rowsOf: ({
        latam: ["|1234567890'¿", "QWERTYUIOP´+", "ASDFGHJKLÑ{}", "<ZXCVBNM,.-"],
        es:    ["º1234567890'¡", "QWERTYUIOP`+", "ASDFGHJKLÑ´Ç", "<ZXCVBNM,.-"],
        us:    ["`1234567890-=", "QWERTYUIOP[]", "ASDFGHJKL;'\\", " ZXCVBNM,./"]
    })
    readonly property var codes: [[49, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21], [24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35],
                                  [38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 51], [94, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61]]
    property string superName: "Windows"
    readonly property string win: superName
    // para elegir una tecla tocándola: las ocupadas llevan un punto y dicen quién las usa
    property bool pickable: false
    property bool plain: false          // sin marcar las teclas propias del idioma
    property var busy: ({})             // nombre de la tecla → qué hace ya
    property string hovered: ""
    signal picked(string name)
    readonly property var named: ({ 22: "Retroceso", 23: "Tab", 36: "Enter", 65: "Espacio", 37: "Ctrl", 105: "Ctrl", 50: "Mayús", 62: "Mayús", 64: "Alt", 133: "Super" })
    function nameOf(code, text) { return named[code] ?? (/^[A-ZÑ0-9,.+-]$/.test(text) ? text : "") }
    // qué teclas se encienden para una combinación escrita con sus nombres
    function codesOf(names) {
        const d = {}
        for (const row of keys) for (const k of row) if (nameOf(k[0], k[1]) !== "" && k[0] !== 105 && k[0] !== 62 && names.includes(nameOf(k[0], k[1]))) d[k[0]] = true
        return d
    }
    // [código, texto, ancho en teclas]
    readonly property var keys: {
        const r = rowsOf[layout] ?? rowsOf.us, letters = i => r[i].split("").map((c, k) => [codes[i][k], c, 1, c !== rowsOf.us[i][k]])
        return [
            letters(0).concat([[22, "Borrar", 2]]),
            [[23, "Tab", 1.5]].concat(letters(1), [[36, "Entrar", 1.5]]),
            [[66, superAlt === "caps" ? win : "Bloq Mayús", 1.75, superAlt === "caps"]].concat(letters(2), [[36, "", 1.25]]),
            [[50, "Mayús", 1.25]].concat(letters(3), [[62, "Mayús", 2.75]]),
            [[37, "Ctrl", 1.5], [133, win, 1.5, superAlt !== ""], [64, "Alt", 1.25], [65, "", 5.75], [108, "Alt Gr", 1.25], [135, superAlt === "menu" ? win : "Menú", 1.5, superAlt === "menu"], [105, "Ctrl", 2.25]]
        ]
    }
    readonly property real u: width / 15
    height: u * 0.86 * 5
    function press(code) { const d = Object.assign({}, down); d[code] = true; down = d }
    function release(code) { const d = Object.assign({}, down); delete d[code]; down = d }
    Column {
        Repeater {
            model: kb.keys
            Row {
                required property var modelData
                Repeater {
                    model: parent.modelData
                    Item {
                        id: k
                        required property var modelData
                        readonly property bool on: kb.down[modelData[0]] === true
                        readonly property string name: kb.pickable ? kb.nameOf(modelData[0], modelData[1]) : ""
                        readonly property bool taken: name !== "" && kb.busy[name] !== undefined
                        width: kb.u * modelData[2]; height: kb.u * 0.86
                        Rectangle {
                            anchors.fill: parent; anchors.margins: 2; radius: 7
                            opacity: kb.pickable && k.name === "" ? 0.4 : 1
                            border.width: kH.hovered && k.name !== "" ? 1 : 0; border.color: Theme.accentSolid
                            color: k.on ? Theme.accentSolid : k.modelData[3] && !kb.pickable && !kb.plain ? Qt.alpha(Theme.accentPurple, 0.26) : Qt.alpha(Theme.textPrimary, 0.07)
                            scale: k.on && !Prefs.calm ? 0.94 : 1
                            Behavior on scale { NumberAnimation { duration: Motion.press } }
                            Txt { anchors.centerIn: parent; width: parent.width - 4; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: k.modelData[1]
                                  color: k.on ? "white" : Theme.textPrimary; font.weight: k.modelData[3] ? Font.DemiBold : Font.Medium
                                  font.pixelSize: k.modelData[1].length > 1 ? Theme.labelSize - 1 : Theme.bodySize }
                            Rectangle { visible: k.taken && !k.on; anchors { right: parent.right; top: parent.top; margins: 4 } width: 5; height: 5; radius: 2.5; color: Theme.warning }
                            HoverHandler { id: kH; enabled: kb.pickable; cursorShape: k.name !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                                           onHoveredChanged: if (hovered) kb.hovered = k.name; else if (kb.hovered === k.name) kb.hovered = "" }
                            TapHandler { enabled: kb.pickable && k.name !== ""; onTapped: kb.picked(k.name) }
                        }
                    }
                }
            }
        }
    }
}
