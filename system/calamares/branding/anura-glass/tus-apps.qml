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
        readonly property color borde: Qt.rgba(1, 1, 1, 0.08)
        readonly property color bordeAlto: Qt.rgba(1, 1, 1, 0.16)
        readonly property color texto: "#F2F2F5"
        readonly property color tenue: "#A0A0AB"
        readonly property color apagado: "#6B6B78"
        readonly property color acento: "#3B82F6"
        readonly property color acentoClaro: "#93C5FD"
        readonly property color acentoFin: "#38BDF8"
        readonly property color acentoFondo: "#1E3256"
        readonly property string letra: "Inter"
        readonly property int rapido: 160
        readonly property int medio: 220
    }

    // ── catálogo ──
    // incluida: viene en AnuraOS y solo se muestra; unica: en ese tema se elige una como máximo
    // etiqueta: texto corto opcional
    readonly property var temas: [
        { clave: "web", titulo: "Internet", nota: "LibreWolf viene de serie. Puedes sumar otro navegador.", unica: false, apps: [
            { id: "io.gitlab.librewolf-community", nombre: "LibreWolf", info: "Privado por defecto", incluida: true },
            { id: "org.mozilla.firefox", nombre: "Firefox", info: "Navegador de Mozilla" },
            { id: "com.google.Chrome", nombre: "Google Chrome", info: "Sincroniza con tu cuenta de Google" },
            { id: "com.brave.Browser", nombre: "Brave", info: "Con bloqueo de publicidad" },
            { id: "com.vivaldi.Vivaldi", nombre: "Vivaldi", info: "Pestañas y paneles a tu gusto" },
            { id: "org.chromium.Chromium", nombre: "Chromium", info: "Base libre de Chrome" } ] },
        { clave: "oficina", titulo: "Oficina", nota: "Para documentos, planillas y presentaciones. Abren archivos de Word, Excel y PowerPoint.", unica: true, apps: [
            { id: "org.libreoffice.LibreOffice", nombre: "LibreOffice", info: "Procesador, planillas y más", etiqueta: "Recomendada" },
            { id: "org.onlyoffice.desktopeditors", nombre: "ONLYOFFICE", info: "Diseño parecido a Office", etiqueta: "Estilo Office" } ] },
        { clave: "juegos", titulo: "Juegos", nota: "Steam, Heroic y Lutris vienen de serie.", unica: false, apps: [
            { id: "com.valvesoftware.Steam", nombre: "Steam", info: "Tu biblioteca de Steam", incluida: true },
            { id: "com.heroicgameslauncher.hgl", nombre: "Heroic", info: "Epic, GOG y Amazon", incluida: true },
            { id: "net.lutris.Lutris", nombre: "Lutris", info: "Juegos de muchas tiendas", incluida: true },
            { id: "org.prismlauncher.PrismLauncher", nombre: "Prism Launcher", info: "Minecraft edición Java" },
            { id: "net.davidotek.pupgui2", nombre: "ProtonUp-Qt", info: "Gestiona versiones de Proton" } ] },
        { clave: "social", titulo: "Comunicación", nota: "Mensajes, llamadas y música.", unica: false, apps: [
            { id: "com.discordapp.Discord", nombre: "Discord", info: "Servidores y voz", etiqueta: "Popular" },
            { id: "org.telegram.desktop", nombre: "Telegram", info: "Mensajes en la nube" },
            { id: "us.zoom.Zoom", nombre: "Zoom", info: "Reuniones en video" },
            { id: "com.spotify.Client", nombre: "Spotify", info: "Música y podcasts" } ] },
        { clave: "crear", titulo: "Creatividad", nota: "Graba tu pantalla, retoca imágenes y monta videos.", unica: false, apps: [
            { id: "com.obsproject.Studio", nombre: "OBS Studio", info: "Grabación y streaming" },
            { id: "org.gimp.GIMP", nombre: "GIMP", info: "Retoque de imágenes" },
            { id: "org.kde.kdenlive", nombre: "Kdenlive", info: "Montaje de video" },
            { id: "org.videolan.VLC", nombre: "VLC", info: "Reproductor multimedia" } ] },
        { clave: "retro", titulo: "Consolas", nota: "Emuladores. Los juegos y las BIOS los pones tú: no vienen incluidos.", unica: false, apps: [
            { id: "org.libretro.RetroArch", nombre: "RetroArch", info: "Muchas consolas en uno", etiqueta: "Todo en uno" },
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
    function inicial(nombre) { return nombre.replace(/^Google /, "").charAt(0).toUpperCase(); }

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

    // ── fondo con profundidad: un resplandor índigo muy suave arriba a la izquierda ──
    Canvas {
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const r = Math.max(width, height) * 0.85;
            const g = c.createRadialGradient(width * 0.12, -height * 0.05, 0, width * 0.12, -height * 0.05, r);
            g.addColorStop(0, "rgba(37, 99, 235, 0.13)");
            g.addColorStop(0.45, "rgba(56, 189, 248, 0.03)");
            g.addColorStop(1, "rgba(28, 28, 38, 0)");
            c.fillStyle = g;
            c.fillRect(0, 0, width, height);
        }
    }

    // ficha de una app: su inicial con la paleta de AnuraOS (sin logos de terceros);
    // elegida lleva el degradado firma, como el logo del instalador
    component Ficha: Rectangle {
        id: ficha
        property var app: ({ nombre: "" })
        property bool elegida: false
        property bool apagada: false
        property int lado: 48
        width: lado; height: lado; radius: Math.round(lado * 0.28)
        color: apagada ? pal.tarjetaAlta : pal.acentoFondo
        border.width: 1; border.color: elegida ? "transparent" : pal.borde
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            opacity: ficha.elegida ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: pal.medio } }
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: pal.acento } GradientStop { position: 1; color: pal.acentoFin } }
        }
        Text { anchors.centerIn: parent; text: root.inicial(ficha.app.nombre); font.family: pal.letra; font.weight: Font.Bold
               font.pixelSize: Math.round(ficha.lado * 0.42)
               color: ficha.elegida ? "white" : ficha.apagada ? pal.tenue : pal.acentoClaro }
    }

    // ── columna central de hasta 900 px ──
    Item {
        id: columna
        width: Math.min(900, root.width - 72)
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 40; bottom: pie.top }

        Column {
            id: cabeza
            width: parent.width
            spacing: 10
            Text { text: "Tus apps"; color: pal.texto; font.family: pal.letra; font.pixelSize: 34; font.bold: true; font.letterSpacing: -0.5 }
            Text {
                width: parent.width
                text: "Marca las que quieras tener al empezar. Son gratuitas y puedes quitarlas o sumar otras en Anura Store cuando quieras."
                font.family: pal.letra; color: pal.tenue; font.pixelSize: 15; lineHeight: 1.15; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
            }
        }

        // pestañas
        Flow {
            id: pestanas
            anchors { left: parent.left; right: parent.right; top: cabeza.bottom; topMargin: 26 }
            spacing: 8
            Repeater {
                model: root.temas
                Item {
                    id: pes
                    required property var modelData
                    required property int index
                    readonly property bool activa: root.temaActual === index
                    readonly property int marcas: root.cuantasEn(modelData)
                    width: pesFondo.width; height: 38
                    // resplandor de la activa
                    Rectangle {
                        anchors.fill: pesFondo; anchors.margins: -4; radius: height / 2
                        color: Qt.rgba(0.23, 0.51, 0.96, 0.22)
                        opacity: pes.activa ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: pal.medio } }
                    }
                    Rectangle {
                        id: pesFondo
                        width: pesFila.implicitWidth + 30; height: 38; radius: 19
                        color: pes.activa ? pal.acento : pesArea.containsMouse ? pal.tarjetaAlta : pal.tarjeta
                        border.width: pes.activa ? 0 : 1
                        border.color: pesArea.containsMouse ? pal.bordeAlto : pal.borde
                        Behavior on color { ColorAnimation { duration: pal.rapido } }
                        Row {
                            id: pesFila
                            anchors.centerIn: parent
                            spacing: 8
                            Text { anchors.verticalCenter: parent.verticalCenter; text: pes.modelData.titulo; font.family: pal.letra; font.pixelSize: 14; font.bold: true
                                   color: pes.activa ? "white" : pal.texto }
                            Rectangle {
                                visible: pes.marcas > 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(20, cuenta.implicitWidth + 10); height: 20; radius: 10
                                color: pes.activa ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0.23, 0.51, 0.96, 0.22)
                                border.width: 1; border.color: pes.activa ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(0.58, 0.77, 0.99, 0.35)
                                Text { id: cuenta; anchors.centerIn: parent; text: pes.marcas; font.family: pal.letra; font.pixelSize: 11; font.bold: true
                                       color: pes.activa ? "white" : pal.acentoClaro }
                            }
                        }
                    }
                    MouseArea { id: pesArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.temaActual = pes.index }
                }
            }
        }

        // apps del tema elegido
        Flickable {
            id: zona
            anchors { left: parent.left; right: parent.right; top: pestanas.bottom; topMargin: 22; bottom: parent.bottom; bottomMargin: 16 }
            contentHeight: contenido.height + 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: contenido
                x: 4; y: 4
                width: zona.width - 8
                spacing: 16
                readonly property var tema: root.temas[root.temaActual]
                Row {
                    width: parent.width
                    spacing: 10
                    Text {
                        width: Math.min(implicitWidth, parent.width - (soloUna.visible ? soloUna.width + 10 : 0))
                        anchors.verticalCenter: parent.verticalCenter
                        text: contenido.tema.nota
                        font.family: pal.letra; color: pal.tenue; font.pixelSize: 13; wrapMode: Text.WordWrap
                    }
                    Rectangle {
                        id: soloUna
                        visible: contenido.tema.unica
                        anchors.verticalCenter: parent.verticalCenter
                        width: soloUnaT.implicitWidth + 16; height: 22; radius: 11
                        color: Qt.rgba(0.23, 0.51, 0.96, 0.14); border.width: 1; border.color: Qt.rgba(0.58, 0.77, 0.99, 0.3)
                        Text { id: soloUnaT; anchors.centerIn: parent; text: "Elige una"; color: pal.acentoClaro; font.family: pal.letra; font.pixelSize: 11; font.bold: true }
                    }
                }
                Flow {
                    id: apps
                    width: parent.width
                    spacing: 12
                    readonly property int porFila: Math.max(2, Math.floor((width + 12) / 360))
                    readonly property real ancho: (width - 12 * (porFila - 1)) / porFila
                    Repeater {
                        model: contenido.tema.apps
                        Item {
                            id: app
                            required property var modelData
                            readonly property bool incluida: !!modelData.incluida
                            readonly property bool marcada: !incluida && !!root.marcadas[modelData.id]
                            readonly property bool encima: appArea.containsMouse && !incluida
                            width: apps.ancho; height: 84
                            scale: appArea.pressed && !incluida ? 0.985 : encima ? 1.012 : 1
                            Behavior on scale { NumberAnimation { duration: pal.rapido; easing.type: Easing.OutCubic } }
                            Rectangle {
                                anchors.fill: parent; radius: 16
                                color: app.encima ? pal.tarjetaAlta : pal.tarjeta
                                border.width: 1
                                border.color: app.marcada ? Qt.rgba(0.38, 0.62, 1, 0.75) : app.encima ? pal.bordeAlto : pal.borde
                                Behavior on color { ColorAnimation { duration: pal.rapido } }
                                Behavior on border.color { ColorAnimation { duration: pal.rapido } }
                                // degradado de la elegida
                                Rectangle {
                                    anchors.fill: parent; anchors.margins: 1; radius: 15
                                    opacity: app.marcada ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: pal.medio } }
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: Qt.rgba(0.23, 0.51, 0.96, 0.20) }
                                        GradientStop { position: 1; color: Qt.rgba(0.23, 0.51, 0.96, 0.05) }
                                    }
                                }
                            }
                            Ficha { id: fichaApp; app: app.modelData; elegida: app.marcada; apagada: app.incluida; x: 16; anchors.verticalCenter: parent.verticalCenter }
                            Column {
                                anchors { left: fichaApp.right; leftMargin: 14; right: marca.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                spacing: 4
                                Row {
                                    width: parent.width
                                    spacing: 8
                                    Text { id: nom; width: Math.min(implicitWidth, parent.width - (chip.visible ? chip.width + 8 : 0))
                                           text: app.modelData.nombre; color: pal.texto; font.family: pal.letra; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight }
                                    Rectangle {
                                        id: chip
                                        readonly property string rotulo: app.incluida ? "De serie" : (app.modelData.etiqueta || "")
                                        visible: rotulo !== ""
                                        anchors.verticalCenter: nom.verticalCenter
                                        width: chipT.implicitWidth + 12; height: 18; radius: 9
                                        color: app.incluida ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0.23, 0.51, 0.96, 0.16)
                                        Text { id: chipT; anchors.centerIn: parent; text: chip.rotulo; font.family: pal.letra; font.pixelSize: 10; font.bold: true
                                               color: app.incluida ? pal.tenue : pal.acentoClaro }
                                    }
                                }
                                Text { width: parent.width; text: app.modelData.info; color: pal.tenue; font.family: pal.letra; font.pixelSize: 12; elide: Text.ElideRight }
                            }
                            // marca: radio en los temas de una sola, check redondo en los demás
                            Rectangle {
                                id: marca
                                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                width: 22; height: 22; radius: 11
                                visible: !app.incluida
                                color: app.marcada && !contenido.tema.unica ? pal.acento : "transparent"
                                border.width: app.marcada && !contenido.tema.unica ? 0 : 2
                                border.color: app.marcada ? pal.acento : app.encima ? pal.tenue : pal.apagado
                                Behavior on border.color { ColorAnimation { duration: pal.rapido } }
                                Rectangle {
                                    anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: pal.acento
                                    visible: contenido.tema.unica
                                    scale: app.marcada ? 1 : 0
                                    Behavior on scale { NumberAnimation { duration: pal.rapido; easing.type: Easing.OutBack } }
                                }
                                Text {
                                    anchors.centerIn: parent; text: "✓"; color: "white"; font.pixelSize: 13; font.bold: true
                                    visible: !contenido.tema.unica
                                    scale: app.marcada ? 1 : 0
                                    Behavior on scale { NumberAnimation { duration: pal.rapido; easing.type: Easing.OutBack } }
                                }
                            }
                            MouseArea {
                                id: appArea
                                anchors.fill: parent; hoverEnabled: true
                                cursorShape: app.incluida ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: root.alternar(contenido.tema, app.modelData)
                            }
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
        height: 84
        color: pal.tarjeta
        Rectangle { width: parent.width; height: 1; color: pal.borde }
        Item {
            width: columna.width
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter
            // mini fichas de lo elegido (hasta 5 y un «+N»)
            Row {
                id: minis
                anchors.verticalCenter: parent.verticalCenter
                spacing: -8
                visible: root.elegidas.length > 0
                Repeater {
                    model: root.elegidas.slice(0, 5)
                    Rectangle {
                        required property var modelData
                        width: 34; height: 34; radius: 11; color: pal.tarjeta
                        Ficha { app: parent.modelData; elegida: true; lado: 30; anchors.centerIn: parent }
                    }
                }
                Rectangle {
                    visible: root.elegidas.length > 5
                    width: 34; height: 34; radius: 11; color: pal.tarjeta
                    Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 8; color: pal.tarjetaAlta; border.width: 1; border.color: pal.borde
                                Text { anchors.centerIn: parent; text: "+" + (root.elegidas.length - 5); color: pal.texto; font.family: pal.letra; font.pixelSize: 11; font.bold: true } }
                }
            }
            Column {
                anchors { left: minis.visible ? minis.right : parent.left; leftMargin: minis.visible ? 14 : 0
                          right: cuando.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 3
                Text {
                    width: parent.width
                    text: root.elegidas.length === 0 ? "Ninguna app extra" : root.elegidas.length === 1 ? "1 app elegida" : root.elegidas.length + " apps elegidas"
                    font.family: pal.letra; color: pal.texto; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: root.elegidas.length === 0 ? "Siempre puedes instalarlas después desde Anura Store."
                        : !root.conInternet ? "Sin internet: se descargarán al entrar por primera vez."
                        : root.ahora ? "Se descargan ahora; la instalación tardará unos minutos más."
                        : "Se descargan cuando entres por primera vez."
                    font.family: pal.letra; color: pal.tenue; font.pixelSize: 12; elide: Text.ElideRight
                }
            }
            // interruptor «Descargar ahora»
            Item {
                id: cuando
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: cuandoFila.implicitWidth; height: 30
                visible: root.elegidas.length > 0
                opacity: root.conInternet ? 1 : 0.45
                Row {
                    id: cuandoFila
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Descargar ahora"; color: pal.texto; font.family: pal.letra; font.pixelSize: 14 }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48; height: 28; radius: 14
                        color: root.ahora ? pal.acento : Qt.rgba(1, 1, 1, 0.12)
                        border.width: 1; border.color: root.ahora ? Qt.rgba(0.58, 0.77, 0.99, 0.5) : pal.borde
                        Behavior on color { ColorAnimation { duration: pal.medio } }
                        Rectangle {
                            width: 22; height: 22; radius: 11; y: 3; color: "white"
                            x: root.ahora ? parent.width - width - 3 : 3
                            Behavior on x { NumberAnimation { duration: pal.medio; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent; enabled: root.conInternet; cursorShape: Qt.PointingHandCursor
                    onClicked: { root.elegidoAMano = true; root.perdioConexion = false; root.ahora = !root.ahora; }
                }
            }
        }
    }
}
