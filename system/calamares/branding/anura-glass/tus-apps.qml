// AnuraOS: paso «Tus apps» del instalador. Pestañas por tema, apps de Flathub para sumar desde el primer día
// y un interruptor para bajarlas durante la instalación o en la primera sesión.
// Deja en Global Storage lo que lee el job anuraapps (/usr/lib/calamares/modules/anuraapps):
//   anuraApps (ids separados por espacios), anuraAppNames (nombres separados por «;»), anuraAppsWhen (now | later | none)
import io.calamares.core 1.0

import QtQuick 2.15

Rectangle {
    id: root
    color: pal.fondo

    QtObject {
        id: pal
        readonly property color fondo: "#1C1C26"
        readonly property color tarjeta: "#24242F"
        readonly property color tarjetaAlta: "#2E2E3A"
        readonly property color linea: "#3A3A48"
        readonly property color texto: "#F2F2F5"
        readonly property color tenue: "#A0A0AB"
        readonly property color apagado: "#6B6B78"
        readonly property color acento: "#3B82F6"
        readonly property color acentoSuave: "#93C5FD"
        readonly property color acentoFondo: "#1E3256"
    }

    // ── catálogo ──
    // incluida: viene en AnuraOS y solo se muestra; unica: en ese tema se elige una como máximo
    readonly property var temas: [
        { clave: "web", titulo: "Internet", nota: "LibreWolf viene de serie. Puedes sumar otro navegador.", unica: false, apps: [
            { id: "io.gitlab.librewolf-community", nombre: "LibreWolf", info: "De serie en AnuraOS", incluida: true },
            { id: "org.mozilla.firefox", nombre: "Firefox", info: "Navegador de Mozilla" },
            { id: "com.google.Chrome", nombre: "Google Chrome", info: "Sincroniza con tu cuenta de Google" },
            { id: "com.brave.Browser", nombre: "Brave", info: "Con bloqueo de publicidad" },
            { id: "com.vivaldi.Vivaldi", nombre: "Vivaldi", info: "Pestañas y paneles a tu gusto" },
            { id: "org.chromium.Chromium", nombre: "Chromium", info: "Base libre de Chrome" } ] },
        { clave: "oficina", titulo: "Oficina", nota: "Para documentos, planillas y presentaciones. Abren archivos de Word, Excel y PowerPoint.", unica: true, apps: [
            { id: "org.libreoffice.LibreOffice", nombre: "LibreOffice", info: "Procesador, planillas y más" },
            { id: "org.onlyoffice.desktopeditors", nombre: "ONLYOFFICE", info: "Diseño parecido a Office" } ] },
        { clave: "juegos", titulo: "Juegos", nota: "Steam, Heroic y Lutris vienen de serie.", unica: false, apps: [
            { id: "com.valvesoftware.Steam", nombre: "Steam", info: "De serie en AnuraOS", incluida: true },
            { id: "com.heroicgameslauncher.hgl", nombre: "Heroic", info: "De serie en AnuraOS", incluida: true },
            { id: "net.lutris.Lutris", nombre: "Lutris", info: "De serie en AnuraOS", incluida: true },
            { id: "org.prismlauncher.PrismLauncher", nombre: "Prism Launcher", info: "Minecraft edición Java" },
            { id: "net.davidotek.pupgui2", nombre: "ProtonUp-Qt", info: "Gestiona versiones de Proton" } ] },
        { clave: "social", titulo: "Comunicación", nota: "Mensajes, llamadas y música.", unica: false, apps: [
            { id: "com.discordapp.Discord", nombre: "Discord", info: "Servidores y voz" },
            { id: "org.telegram.desktop", nombre: "Telegram", info: "Mensajes en la nube" },
            { id: "us.zoom.Zoom", nombre: "Zoom", info: "Reuniones en video" },
            { id: "com.spotify.Client", nombre: "Spotify", info: "Música y podcasts" } ] },
        { clave: "crear", titulo: "Creatividad", nota: "Graba tu pantalla, retoca imágenes y monta videos.", unica: false, apps: [
            { id: "com.obsproject.Studio", nombre: "OBS Studio", info: "Grabación y streaming" },
            { id: "org.gimp.GIMP", nombre: "GIMP", info: "Retoque de imágenes" },
            { id: "org.kde.kdenlive", nombre: "Kdenlive", info: "Montaje de video" },
            { id: "org.videolan.VLC", nombre: "VLC", info: "Reproductor multimedia" } ] },
        { clave: "retro", titulo: "Consolas", nota: "Emuladores. Los juegos y las BIOS los pones tú: no vienen incluidos.", unica: false, apps: [
            { id: "org.libretro.RetroArch", nombre: "RetroArch", info: "Muchas consolas en uno" },
            { id: "org.duckstation.DuckStation", nombre: "DuckStation", info: "PlayStation" },
            { id: "net.pcsx2.PCSX2", nombre: "PCSX2", info: "PlayStation 2" },
            { id: "org.ppsspp.PPSSPP", nombre: "PPSSPP", info: "PlayStation Portable" },
            { id: "org.DolphinEmu.dolphin-emu", nombre: "Dolphin", info: "GameCube y Wii" },
            { id: "net.kuribo64.melonDS", nombre: "melonDS", info: "Nintendo DS" } ] }
    ]

    property int temaActual: 0
    property var marcadas: ({})                       // id -> true
    readonly property var elegidas: {
        const lista = [];
        temas.forEach(t => t.apps.forEach(a => { if (!a.incluida && marcadas[a.id]) lista.push(a); }));
        return lista;
    }
    function cuantasEn(tema) { return tema.apps.filter(a => !a.incluida && marcadas[a.id]).length; }
    function alternar(tema, app) {
        if (app.incluida) return;
        const m = Object.assign({}, marcadas);
        const estaba = !!m[app.id];
        if (tema.unica) tema.apps.forEach(a => delete m[a.id]);
        if (estaba) delete m[app.id]; else m[app.id] = true;
        marcadas = m;
    }

    // ── conexión: se mira cada 6 s si Flathub responde (sin enviar datos; con tope de 5 s para no trabar) ──
    property bool conInternet: false
    property bool ahora: false                         // true: bajar durante la instalación
    property bool elegidoAMano: false
    property bool perdioConexion: false
    property var consulta: null
    function revisarConexion() {
        if (consulta) return;
        const x = new XMLHttpRequest();
        consulta = x;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || consulta !== x) return;
            consulta = null;
            tope.stop();
            marcarConexion(x.status > 0 && x.status < 500);
        };
        x.open("HEAD", "https://dl.flathub.org/repo/summary.idx");
        x.send();
        tope.restart();
    }
    function marcarConexion(hay) {
        const antes = conInternet;
        conInternet = hay;
        if (!hay && ahora) { ahora = false; perdioConexion = true; }
        // al volver internet se recupera lo que estaba; al encontrarlo la primera vez se propone «durante»
        else if (hay && !antes && (perdioConexion || !elegidoAMano)) { perdioConexion = false; ahora = true; }
    }
    Timer {
        id: tope
        interval: 5000
        onTriggered: { const x = root.consulta; root.consulta = null; if (x) x.abort(); root.marcarConexion(false); }
    }
    Timer { interval: 6000; repeat: true; triggeredOnStart: true; running: root.visible; onTriggered: root.revisarConexion() }

    function guardar() {
        Global.insert("anuraApps", elegidas.map(a => a.id).join(" "));
        Global.insert("anuraAppNames", elegidas.map(a => a.nombre).join(";"));
        Global.insert("anuraAppsWhen", elegidas.length === 0 ? "none" : (ahora ? "now" : "later"));
    }
    onElegidasChanged: guardar()
    onAhoraChanged: guardar()
    Component.onCompleted: guardar()

    // ── encabezado ──
    Column {
        id: cabeza
        x: 36; y: 28
        width: root.width - 72
        spacing: 6
        Text { text: "Tus apps"; color: pal.texto; font.pixelSize: 28; font.bold: true }
        Text {
            width: parent.width
            text: "Marca las que quieras tener al empezar. Son gratuitas y puedes quitarlas o sumar otras en Anura Store cuando quieras."
            color: pal.tenue; font.pixelSize: 14; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        }
    }

    // ── pestañas de temas ──
    Flow {
        id: pestanas
        anchors { left: cabeza.left; right: cabeza.right; top: cabeza.bottom; topMargin: 20 }
        spacing: 8
        Repeater {
            model: root.temas
            Rectangle {
                id: pes
                required property var modelData
                required property int index
                readonly property bool activa: root.temaActual === index
                readonly property int marcas: root.cuantasEn(modelData)
                width: pesFila.implicitWidth + 28; height: 36; radius: 18
                color: activa ? pal.acento : pesArea.containsMouse ? pal.tarjetaAlta : pal.tarjeta
                Row {
                    id: pesFila
                    anchors.centerIn: parent
                    spacing: 8
                    Text { anchors.verticalCenter: parent.verticalCenter; text: pes.modelData.titulo; font.pixelSize: 14; font.bold: true
                           color: pes.activa ? "white" : pal.texto }
                    Rectangle {
                        visible: pes.marcas > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20; height: 20; radius: 10
                        color: pes.activa ? "white" : pal.acento
                        Text { anchors.centerIn: parent; text: pes.marcas; font.pixelSize: 11; font.bold: true
                               color: pes.activa ? pal.acento : "white" }
                    }
                }
                MouseArea { id: pesArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.temaActual = pes.index }
            }
        }
    }

    // ── apps del tema elegido ──
    Flickable {
        id: zona
        anchors { left: cabeza.left; right: cabeza.right; top: pestanas.bottom; topMargin: 18; bottom: pie.top; bottomMargin: 12 }
        contentHeight: contenido.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: contenido
            width: zona.width
            spacing: 14
            readonly property var tema: root.temas[root.temaActual]
            Text {
                width: parent.width
                text: contenido.tema.nota + (contenido.tema.unica ? " Elige una." : "")
                color: pal.tenue; font.pixelSize: 13; wrapMode: Text.WordWrap
            }
            Flow {
                id: apps
                width: parent.width
                spacing: 12
                readonly property int porFila: Math.max(2, Math.floor((width + 12) / 250))
                readonly property real ancho: (width - 12 * (porFila - 1)) / porFila
                Repeater {
                    model: contenido.tema.apps
                    Rectangle {
                        id: app
                        required property var modelData
                        readonly property bool marcada: !!modelData.incluida || !!root.marcadas[modelData.id]
                        width: apps.ancho; height: 64; radius: 14
                        color: marcada && !modelData.incluida ? pal.acentoFondo : appArea.containsMouse && !modelData.incluida ? pal.tarjetaAlta : pal.tarjeta
                        border.width: 1
                        border.color: marcada && !modelData.incluida ? pal.acento : pal.linea
                        opacity: modelData.incluida ? 0.7 : 1
                        // casilla a la izquierda
                        Rectangle {
                            id: casilla
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 22; radius: 6
                            color: app.marcada ? (app.modelData.incluida ? pal.apagado : pal.acento) : "transparent"
                            border.width: app.marcada ? 0 : 2; border.color: pal.apagado
                            Text { anchors.centerIn: parent; visible: app.marcada; text: "✓"; color: "white"; font.pixelSize: 14; font.bold: true }
                        }
                        Column {
                            anchors { left: casilla.right; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            spacing: 3
                            Text { width: parent.width; text: app.modelData.nombre; color: pal.texto; font.pixelSize: 14; font.bold: true; elide: Text.ElideRight }
                            Text { width: parent.width; text: app.modelData.info; color: pal.tenue; font.pixelSize: 12; elide: Text.ElideRight }
                        }
                        MouseArea {
                            id: appArea
                            anchors.fill: parent; hoverEnabled: true
                            cursorShape: app.modelData.incluida ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: root.alternar(contenido.tema, app.modelData)
                        }
                    }
                }
            }
        }
    }

    // ── pie: resumen y cuándo descargarlas ──
    Rectangle {
        id: pie
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 76
        color: pal.tarjeta
        Rectangle { width: parent.width; height: 1; color: pal.linea }
        Column {
            anchors { left: parent.left; leftMargin: 36; right: cuando.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
            spacing: 3
            Text {
                width: parent.width
                text: root.elegidas.length === 0 ? "Ninguna app extra" : root.elegidas.length === 1 ? "1 app elegida" : root.elegidas.length + " apps elegidas"
                color: pal.texto; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: root.elegidas.length === 0 ? "Siempre puedes instalarlas después desde Anura Store."
                    : !root.conInternet ? "Sin internet: se descargarán al entrar por primera vez."
                    : root.ahora ? "Se descargan ahora; la instalación tardará unos minutos más."
                    : "Se descargan cuando entres por primera vez."
                color: pal.tenue; font.pixelSize: 12; elide: Text.ElideRight
            }
        }
        // interruptor «descargar ahora»
        Row {
            id: cuando
            anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
            spacing: 12
            visible: root.elegidas.length > 0
            opacity: root.conInternet ? 1 : 0.45
            Text { anchors.verticalCenter: parent.verticalCenter; text: "Descargar ahora"; color: pal.texto; font.pixelSize: 14 }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 46; height: 26; radius: 13
                color: root.ahora ? pal.acento : pal.linea
                Rectangle {
                    width: 20; height: 20; radius: 10; y: 3; color: "white"
                    x: root.ahora ? parent.width - width - 3 : 3
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    anchors.fill: parent; enabled: root.conInternet; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.elegidoAMano = true; root.perdioConexion = false; root.ahora = !root.ahora; }
                }
            }
        }
    }
}
