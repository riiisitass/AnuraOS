// AnuraOS v2 · presentación mientras se instala: tarjetas Tonal Translúcido (planos tonales, sin bordes)
// que rotan cada 7 s con lo que trae el sistema.
import QtQuick
import calamares.slideshow 1.0

Presentation {
    id: presentation
    Timer { interval: 7000; running: presentation.activatedInCalamares; repeat: true; onTriggered: presentation.goToNextSlide() }
    // fondo propio: sin él, el área de la presentación salía blanca y las tarjetas (claras) no se leían
    Rectangle { anchors.fill: parent; z: -1; color: "#1C1C26" }

    component Card: Slide {
        property string title
        property string body
        property string glyph
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 720); height: 300; radius: 24
            color: "#1AFFFFFF"
            Column {
                anchors.centerIn: parent; width: parent.width - 96; spacing: 14
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 72; height: 72; radius: 20
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#2563EB" } GradientStop { position: 1; color: "#38BDF8" } }
                    Image { anchors.centerIn: parent; width: 46; height: 46; source: "logo-blanco.png"; fillMode: Image.PreserveAspectFit; visible: glyph === "" }
                    Text { anchors.centerIn: parent; visible: glyph !== ""; text: glyph; color: "white"; font.pixelSize: 30; font.family: "Inter" }
                }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: title; color: "#F2F2F5"; font.pixelSize: 26; font.weight: Font.Bold; font.family: "Inter"; wrapMode: Text.WordWrap }
                Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: body; color: "#A0A0AB"; font.pixelSize: 15; font.family: "Inter"; wrapMode: Text.WordWrap; maximumLineCount: 3 }
            }
        }
    }

    Card { title: "Tonal Translúcido"; body: "Islas, dock y paneles en planos de color sobre cristal real, que toman el tono de tu fondo y de tu acento."; glyph: "" }
    Card { title: "Ribbit AI, en tu equipo"; body: "Pregúntale lo que necesites con Super + A. Corre en local con Ollama: tus datos no salen de tu PC."; glyph: "✦" }
    Card { title: "Listo para jugar"; body: "Steam, Heroic, Lutris y el Modo Juego a un toque desde el Centro de Control."; glyph: "▶" }
    Card { title: "Anura Store"; body: "Instala apps de los repositorios y de Flathub desde un solo lugar."; glyph: "⬇" }
    Card { title: "Hecho a tu medida"; body: "Fondos, presets de la comunidad, widgets y sonidos desde Personalizar."; glyph: "◐" }
}
