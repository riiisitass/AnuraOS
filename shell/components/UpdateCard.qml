import QtQuick
import "../theme"
import "../services"

// Tarjeta de actualizaciones: el disco animado, qué está pasando y el botón que toca (Tienda y Personalizar).
Rectangle {
    id: card
    property bool shown: true
    property bool openStore: false       // al encontrar, ofrece además ver la lista en la Tienda
    readonly property string st: Updates.state
    readonly property bool working: st === "downloading" || st === "installing"
    readonly property int n: Updates.list.length
    height: 176; radius: Theme.radiusLg; color: Theme.cardFill
    UpdateOrb {
        id: orb
        x: Theme.space4; anchors.verticalCenter: parent.verticalCenter
        state_: card.st; count: card.n; progress: StoreTask.progress; shown: card.shown
    }
    Column {
        id: texts
        anchors { left: orb.right; leftMargin: Theme.space3; right: parent.right; rightMargin: Theme.space6; verticalCenter: parent.verticalCenter }
        spacing: Theme.space2
        Txt {
            width: parent.width; font.pixelSize: Theme.bodySize + 8; font.weight: Font.Bold; elide: Text.ElideRight
            text: ({ idle: "Actualizaciones", searching: "Buscando actualizaciones…", none: "Todo está al día", error: "No se pudo buscar",
                     found: card.n === 1 ? "Hay 1 actualización" : "Hay " + card.n + " actualizaciones",
                     downloading: "Actualizando · " + Math.round(StoreTask.progress * 100) + " %", installing: "Instalando · " + Math.round(StoreTask.progress * 100) + " %",
                     done: "Sistema actualizado" })[card.st]
        }
        Txt {
            width: parent.width; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 2
            text: ({ idle: "Sistema y apps, de una sola vez", searching: "Preguntando a los repositorios y a Flathub", none: "No hay nada nuevo por instalar",
                     error: "Revisa tu conexión a internet y vuelve a intentarlo", found: "Se guarda un punto para volver atrás antes de empezar",
                     downloading: StoreTask.phase.replace(/…$/, "") + ". Puedes seguir usando el equipo", installing: "No apagues el equipo hasta que termine",
                     done: "Si cambió el kernel, se usará al reiniciar" })[card.st]
        }
        Row {
            spacing: Theme.space2
            topPadding: Theme.space2
            GlassButton {
                visible: !card.working && card.st !== "searching"
                onCard: true; primary: card.st === "found" || card.st === "idle"
                themeIcon: card.st === "found" ? "folder-download-symbolic" : "view-refresh-symbolic"
                text: card.st === "found" ? "Actualizar todo" : card.st === "idle" ? "Buscar actualizaciones" : "Buscar de nuevo"
                onClicked: card.st === "found" ? Updates.updateAll() : Updates.check(true)
            }
            GlassButton { visible: card.st === "found" && !card.openStore; onCard: true; text: "Buscar de nuevo"; onClicked: Updates.check(true) }
            GlassButton { visible: card.st === "found" && card.openStore; onCard: true; text: "Ver la lista"; onClicked: Overlays.appRequested("store", "actualizaciones") }
            GlassButton { visible: card.working && StoreTask.cancelable; onCard: true; text: "Cancelar"; onClicked: StoreTask.cancel() }
        }
        // el texto entra suave en cada cambio de estado
        Connections { target: card; function onStChanged() { textIn.restart() } }
        NumberAnimation { id: textIn; target: texts; property: "opacity"; from: 0; to: 1; duration: Motion.ambient; easing.type: Motion.ambientEasing }
    }
}
