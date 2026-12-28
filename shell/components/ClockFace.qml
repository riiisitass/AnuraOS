import QtQuick
import QtQuick.Effects
import "../theme"
import "../services"

// Esfera del reloj: la usan el widget del escritorio y la vista previa de Personalizar.
// Estilos: normal, clasico, fino, apilado, texto, analogico, puntos.
Column {
    id: face
    spacing: 2
    property bool h12: false
    property bool secs: false
    property bool showDate: true
    property bool showBar: true              // línea con lo que va del día
    property string tone: ""                 // color de los números (vacío = el del tema)
    property string edge: ""                 // borde de los números
    property bool glass: false               // números de cristal
    property real res: 1
    readonly property color inkOf: tone || Theme.textPrimary
    property bool showWeather: false
    property string fontFamily: Theme.fontUi
    // solo el reloj del escritorio pide segundos al servicio (la vista previa no)
    property bool live: true
    property bool plain: false
    Component.onCompleted: if (live) Clock.needSeconds = secs
    onSecsChanged: if (live) Clock.needSeconds = secs
    // estilo «Puntos» (inspirado en Nothing): dígitos de matriz 5×7, los puntos apagados se insinúan
    property string st: "normal"
    readonly property bool dots: st === "puntos"
    // «Grande»: fecha y hora como en el bloqueo, en blanco con sombra suave, para llevar sin tarjeta
    Item {
        visible: parent.st === "grande"
        width: parent.width; height: face.showDate ? 222 : 190
        // la foto que sigue al puntero al arrastrar no incluye las capas con efecto: ahí va sin sombra
        layer.enabled: visible && !face.plain
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Theme.photoShadow; shadowOpacity: 0.45; shadowBlur: 0.9; blurMax: 32; shadowVerticalOffset: 2 }
        Txt { id: bigDay; visible: face.showDate; anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Clock.longDate
              font.family: face.fontFamily; font.pixelSize: 26; font.weight: Font.DemiBold; color: Qt.rgba(1, 1, 1, 0.92) }
        GlassText { anchors.horizontalCenter: parent.horizontalCenter; y: face.showDate ? bigDay.height - 6 : -10; width: implicitWidth
              text: { const n = Clock.now, f = face.secs ? ":mm:ss" : ":mm"; return face.h12 ? (n.getHours() % 12 || 12) + Qt.formatTime(n, f) : Qt.formatTime(n, "HH" + f) }
              font.family: face.fontFamily; font.pixelSize: face.secs ? 128 : 160; font.weight: Font.Bold
              ink: face.tone || "white"; glass: face.glass; shadow: face.glass; edge: face.edge || "transparent"; plain: face.plain; res: face.res }
    }
    Txt { font.family: face.fontFamily; width: parent.width; visible: parent.st === "clasico" && face.showDate; text: Clock.longDate; color: Theme.textSecondary
          font.pixelSize: Theme.bodySize + 1; font.weight: Font.Medium; elide: Text.ElideRight }
    // «Texto»: la hora en palabras, como se dice
    Txt {
        visible: parent.st === "texto"
        font.family: face.fontFamily
        width: parent.width
        readonly property var hw: ["doce", "una", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez", "once"]
        readonly property var mw: ({ 5: "cinco", 10: "diez", 15: "cuarto", 20: "veinte", 25: "veinticinco", 30: "media" })
        text: {
            const n = Clock.now
            let m = Math.round(n.getMinutes() / 5) * 5, h = n.getHours() + (m === 60 ? 1 : 0)
            if (m === 60) m = 0
            const menos = m > 30
            const hh = (h + (menos ? 1 : 0)) % 12
            const art = hh === 1 ? "la " : "las "
            const tail = m === 0 ? " en punto" : menos ? " menos " + mw[60 - m] : " y " + mw[m]
            return art + "<b>" + hw[hh] + "</b>" + tail
        }
        textFormat: Text.StyledText
        wrapMode: Text.WordWrap; maximumLineCount: 3
        color: face.inkOf
        style: face.edge ? Text.Outline : Text.Normal; styleColor: face.edge || "transparent"
        font.pixelSize: 34; font.weight: Font.Normal; lineHeight: 0.95
    }
    // «Apilado»: horas sobre minutos, grandes y en bloque
    Column {
        visible: parent.st === "apilado"
        spacing: -14
        Repeater {
            model: [parent.parent.h12 ? String(Clock.now.getHours() % 12 || 12).padStart(2, "0") : Qt.formatTime(Clock.now, "HH"), Qt.formatTime(Clock.now, "mm")]
            Txt {
                required property string modelData
                required property int index
                width: implicitWidth
                text: modelData
                font.family: face.fontFamily
                font.pixelSize: 68; font.weight: Font.Black; font.features: { "tnum": 1 }
                color: face.tone || (index === 0 ? Theme.textPrimary : Theme.accentPurple)
                style: face.edge ? Text.Outline : Text.Normal; styleColor: face.edge || "transparent"
            }
        }
    }
    // «Analógico»: esfera con marcas y agujas (rectángulos girados, sin Shapes)
    Item {
        visible: parent.st === "analogico"
        width: 132; height: 132
        readonly property date t: Clock.now
        Rectangle { anchors.fill: parent; radius: width / 2; color: Theme.surfaceHigh; border.width: 1; border.color: Theme.innerBorder }
        Repeater {
            model: 12
            Item {
                required property int index
                anchors.fill: parent
                rotation: index * 30
                Rectangle { x: parent.width / 2 - width / 2; y: 6; width: index % 3 === 0 ? 3 : 2; height: index % 3 === 0 ? 10 : 6; radius: 1
                            color: index % 3 === 0 ? Theme.textPrimary : Theme.textSecondary }
            }
        }
        Item { anchors.fill: parent; rotation: (parent.t.getHours() % 12) * 30 + parent.t.getMinutes() / 2
            Rectangle { x: parent.width / 2 - 2.5; y: parent.height / 2 - 34; width: 5; height: 38; radius: 2.5; color: Theme.textPrimary } }
        Item { anchors.fill: parent; rotation: parent.t.getMinutes() * 6 + parent.t.getSeconds() / 10
            Rectangle { x: parent.width / 2 - 1.5; y: parent.height / 2 - 52; width: 3; height: 56; radius: 1.5; color: Theme.textPrimary } }
        Item { anchors.fill: parent; visible: parent.parent.secs; rotation: parent.t.getSeconds() * 6
            Rectangle { x: parent.width / 2 - 0.75; y: parent.height / 2 - 56; width: 1.5; height: 64; color: Theme.accentPurple } }
        Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 4.5; color: Theme.accentPurple }
    }
    Item { visible: parent.st === "analogico" || parent.st === "apilado"; width: 1; height: Theme.space2 }
    Row {
        visible: parent.dots
        spacing: 6
        readonly property string txt: (parent.h12 ? String(Clock.now.getHours() % 12 || 12).padStart(2, "0") : Qt.formatTime(Clock.now, "HH")) + Qt.formatTime(Clock.now, parent.secs ? ":mm:ss" : ":mm")
        readonly property real dot: parent.secs ? 5 : 7
        Repeater {
            model: parent.txt.split("")
            Grid {
                required property string modelData
                readonly property var rows: ({
                    "0": ["01110","10001","10011","10101","11001","10001","01110"], "1": ["00100","01100","00100","00100","00100","00100","01110"],
                    "2": ["01110","10001","00001","00010","00100","01000","11111"], "3": ["11110","00001","00001","01110","00001","00001","11110"],
                    "4": ["00010","00110","01010","10010","11111","00010","00010"], "5": ["11111","10000","11110","00001","00001","10001","01110"],
                    "6": ["00110","01000","10000","11110","10001","10001","01110"], "7": ["11111","00001","00010","00100","01000","01000","01000"],
                    "8": ["01110","10001","10001","01110","10001","10001","01110"], "9": ["01110","10001","10001","01111","00001","00010","01100"],
                    ":": ["0","0","1","0","1","0","0"] })[modelData] ?? ["0","0","0","0","0","0","0"]
                columns: rows[0].length
                spacing: 2
                Repeater {
                    model: parent.rows.join("").split("")
                    Rectangle {
                        required property string modelData
                        width: parent.parent.dot; height: width; radius: width / 2
                        color: modelData === "1" ? face.inkOf : Qt.alpha(face.inkOf, 0.08)
                    }
                }
            }
        }
    }
    Item { visible: parent.dots; width: 1; height: Theme.space2 }
    GlassText {
        visible: !["grande", "puntos", "apilado", "analogico", "texto"].includes(parent.st)
        text: { const n = Clock.now, f = parent.secs ? ":mm:ss" : ":mm"
                return parent.h12 ? (n.getHours() % 12 || 12) + Qt.formatTime(n, f) + (n.getHours() < 12 ? " a. m." : " p. m.") : Qt.formatTime(n, "HH" + f) }
        font.family: face.fontFamily
        font.pixelSize: (parent.secs || parent.h12 ? 52 : 64) + (parent.st === "fino" ? 8 : parent.st === "cristal" ? 12 : 0)
        font.weight: parent.st === "fino" ? Font.Thin : parent.st === "cristal" ? Font.Black : Font.DemiBold; font.features: { "tnum": 1 }
        ink: face.inkOf; edge: face.edge || "transparent"; plain: face.plain; res: face.res
        // «Cristal»: el interior deja ver el fondo y el canto recibe la luz desde arriba
        glass: parent.st === "cristal" || face.glass
        light: Theme.isDark ? "white" : face.inkOf
    }
    Txt { font.family: face.fontFamily; width: parent.width; visible: face.showDate && parent.st !== "clasico" && parent.st !== "grande"; text: Clock.longDate; font.pixelSize: Theme.bodySize + 3; font.weight: Font.Medium; elide: Text.ElideRight }
    Txt { font.family: face.fontFamily;
        width: parent.width
        visible: face.showWeather && parent.st !== "grande"
        text: Weather.temp !== "" ? Weather.temp + " · " + Weather.desc : ""
        color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1
        Component.onCompleted: Weather.refresh()
    }
    // cuánto va del día, en una línea fina
    Item {
        visible: face.showBar && parent.st !== "grande"
        width: parent.width; height: 3 + Theme.space2
        readonly property real p: (Clock.now.getHours() * 60 + Clock.now.getMinutes()) / 1440
        Rectangle { y: Theme.space2; width: parent.width; height: 3; radius: 1.5; color: Theme.surfaceHigh }
        Rectangle {
            y: Theme.space2; width: Math.max(3, parent.width * parent.p); height: 3; radius: 1.5
            gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.accentPurple } GradientStop { position: 1; color: Theme.accentPurple } }
        }
    }
}
