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
    readonly property var temas: [
        { clave: "web", titulo: "Internet", nota: "LibreWolf viene de serie. Puedes sumar otro navegador.", unica: false, apps: [
            { id: "io.gitlab.librewolf-community", nombre: "LibreWolf", info: "Privado por defecto", incluida: true },
            { id: "org.mozilla.firefox", nombre: "Firefox", info: "Navegador de Mozilla" },
            { id: "com.google.Chrome", nombre: "Google Chrome", info: "Sincroniza con tu cuenta de Google" },
            { id: "com.brave.Browser", nombre: "Brave", info: "Con bloqueo de publicidad" },
            { id: "com.vivaldi.Vivaldi", nombre: "Vivaldi", info: "Pestañas y paneles a tu gusto" },
            { id: "org.chromium.Chromium", nombre: "Chromium", info: "Base libre de Chrome" } ] },
        { clave: "oficina", titulo: "Oficina", nota: "Para documentos, planillas y presentaciones. Abren archivos de Word, Excel y PowerPoint.", unica: true, apps: [
            { id: "org.libreoffice.LibreOffice", nombre: "LibreOffice", info: "Procesador, planillas y más" },
            { id: "org.onlyoffice.desktopeditors", nombre: "ONLYOFFICE", info: "Diseño parecido a Office" } ] },
        { clave: "juegos", titulo: "Juegos", nota: "Steam, Heroic y Lutris vienen de serie.", unica: false, apps: [
            { id: "com.valvesoftware.Steam", nombre: "Steam", info: "Tu biblioteca de Steam", incluida: true },
            { id: "com.heroicgameslauncher.hgl", nombre: "Heroic", info: "Epic, GOG y Amazon", incluida: true },
            { id: "net.lutris.Lutris", nombre: "Lutris", info: "Juegos de muchas tiendas", incluida: true },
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

    // ── conexión con Flathub (solo se pregunta si responde; no se envía ningún dato) ──
    property bool conInternet: false
    property bool ahora: false                         // true: bajar durante la instalación
    property bool elegidoAMano: false
    property bool perdioConexion: false
    property var consulta: null
    property Item opAhora: null
    property Item opDespues: null
    // ¿Hay internet? Un solo reloj de 1 s hace todo: lanza una consulta cada 8 s, la corta a los 4 s
    // y solo da la red por perdida tras dos fallos seguidos, para que un corte breve no cambie la elección.
    property int _seg: 0
    property int _inicioConsulta: -1
    property int _fallos: 0
    function _respuesta(bien) {
        consulta = null; _inicioConsulta = -1;
        _fallos = bien ? 0 : _fallos + 1;
        if (bien) marcarConexion(true);
        else if (_fallos >= 2 || !conInternet) marcarConexion(false);
    }
    function _consultar() {
        const x = new XMLHttpRequest();
        consulta = x; _inicioConsulta = _seg;
        x.onreadystatechange = () => {
            if (x.readyState === XMLHttpRequest.DONE && consulta === x) _respuesta(x.status > 0 && x.status < 500);
        };
        x.open("HEAD", "https://flathub.org/api/v2/stats");
        x.send();
    }
    function marcarConexion(hay) {
        const antes = conInternet;
        conInternet = hay;
        if (!hay && ahora) { ahora = false; perdioConexion = true; }
        // al volver internet se recupera lo que estaba; al encontrarlo la primera vez se propone «durante»
        else if (hay && !antes && (perdioConexion || !elegidoAMano)) { perdioConexion = false; ahora = true; }
    }
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true; running: root.visible
        onTriggered: {
            const s = root._seg++;
            if (root.consulta && s - root._inicioConsulta >= 4) { const x = root.consulta; root.consulta = null; x.abort(); root._respuesta(false); }
            else if (!root.consulta && s % 8 === 0) root._consultar();
        }
    }

    function guardar() {
        Global.insert("anuraApps", elegidas.map(a => a.id).join(" "));
        Global.insert("anuraAppNames", elegidas.map(a => a.nombre).join(";"));
        Global.insert("anuraAppsWhen", elegidas.length === 0 ? "none" : (ahora ? "now" : "later"));
    }
    onElegidasChanged: guardar()
    onAhoraChanged: guardar()
    Component.onCompleted: guardar()

    // ── vista: una tarjeta, como «Antes de empezar»; temas a la izquierda y apps en filas a la derecha ──
    // ícono de la app: el de Flathub (se baja al verlo; identifica la app, la marca es de su dueño).
    // Sin internet queda una ficha con la inicial
    component IconoApp: Item {
        id: ico
        property string appId: ""
        property string nombre: ""
        property int lado: 40
        width: lado; height: lado
        Rectangle {
            anchors.fill: parent; radius: Math.round(ico.lado * 0.26)
            visible: img.status !== Image.Ready
            color: pal.acentoFondo
            Text { anchors.centerIn: parent; text: ico.nombre.replace(/^Google /, "").charAt(0)
                   color: pal.acentoClaro; font.family: pal.letra; font.pixelSize: Math.round(ico.lado * 0.42); font.bold: true }
        }
        Image {
            id: img
            anchors.fill: parent
            source: ico.appId ? "https://dl.flathub.org/repo/appstream/x86_64/icons/128x128/" + ico.appId + ".png" : ""
            sourceSize: Qt.size(128, 128)
            asynchronous: true; cache: true; smooth: true; mipmap: true
            fillMode: Image.PreserveAspectFit
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: pal.medio } }
        }
    }

    component Interruptor: Rectangle {
        id: sw
        property bool on: false
        property bool activo: true
        signal cambiar()
        width: 40; height: 24; radius: 12
        opacity: activo ? 1 : 0.4
        color: on ? pal.acento : Qt.rgba(1, 1, 1, 0.14)
        Behavior on color { ColorAnimation { duration: pal.medio } }
        Rectangle {
            width: 18; height: 18; radius: 9; y: 3; color: "white"
            x: sw.on ? sw.width - width - 3 : 3
            Behavior on x { NumberAnimation { duration: pal.medio; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent; enabled: sw.activo; cursorShape: Qt.PointingHandCursor; onClicked: sw.cambiar() }
    }

    Rectangle {
        id: tarjeta
        anchors.fill: parent
        anchors.margins: 18
        radius: 16
        color: pal.tarjeta

        // encabezado
        Column {
            id: cabeza
            x: 28; y: 24
            width: parent.width - 56
            spacing: 8
            Text { text: "PASO OPCIONAL"; color: pal.acento; font.family: pal.letra; font.pixelSize: 13; font.bold: true }
            Text { text: "Tus apps"; color: pal.texto; font.family: pal.letra; font.pixelSize: 26; font.bold: true }
            Text {
                width: parent.width
                text: "Elige lo que quieras tener listo al entrar. Todo es gratis y puedes cambiarlo cuando quieras en Anura Store."
                color: pal.tenue; font.family: pal.letra; font.pixelSize: 15; wrapMode: Text.WordWrap
            }
        }

        // temas
        Column {
            id: lista
            anchors { left: parent.left; leftMargin: 14; top: cabeza.bottom; topMargin: 22 }
            width: 196
            spacing: 2
            Repeater {
                model: root.temas
                Rectangle {
                    id: tema
                    required property var modelData
                    required property int index
                    readonly property bool activo: root.temaActual === index
                    readonly property int cuenta: root.cuantasEn(modelData)
                    width: lista.width; height: 40; radius: 10
                    color: activo ? Qt.rgba(0.23, 0.51, 0.96, 0.12) : temaArea.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent"
                    border.width: activo ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.12)
                    Behavior on color { ColorAnimation { duration: pal.rapido } }
                    Text {
                        x: 14; anchors.verticalCenter: parent.verticalCenter
                        text: tema.modelData.titulo; font.family: pal.letra; font.pixelSize: 14
                        font.weight: tema.activo ? Font.DemiBold : Font.Normal
                        color: tema.activo ? pal.texto : pal.tenue
                    }
                    Text {
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        visible: tema.cuenta > 0
                        text: tema.cuenta; font.family: pal.letra; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: pal.acentoClaro
                    }
                    MouseArea { id: temaArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: root.temaActual = tema.index }
                }
            }
        }

        // apps del tema
        Flickable {
            id: zona
            anchors { left: lista.right; leftMargin: 20; right: parent.right; rightMargin: 24; top: lista.top; bottom: pie.top; bottomMargin: 12 }
            contentHeight: apps.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: apps
                width: zona.width
                spacing: 12
                readonly property var tema: root.temas[root.temaActual]
                Text {
                    width: parent.width
                    text: apps.tema.nota + (apps.tema.unica ? " Se puede elegir una." : "")
                    color: pal.tenue; font.family: pal.letra; font.pixelSize: 13; wrapMode: Text.WordWrap
                }
                // grupo de filas con separadores finos
                Rectangle {
                    width: parent.width
                    height: filas.height
                    radius: 12
                    color: Qt.rgba(1, 1, 1, 0.03)
                    border.width: 1; border.color: pal.borde
                    Column {
                        id: filas
                        width: parent.width
                        Repeater {
                            model: apps.tema.apps
                            Item {
                                id: fila
                                required property var modelData
                                required property int index
                                readonly property bool incluida: !!modelData.incluida
                                readonly property bool marcada: !incluida && !!root.marcadas[modelData.id]
                                width: filas.width; height: 64
                                Rectangle {
                                    anchors.fill: parent; anchors.margins: 1
                                    radius: 11
                                    color: filaArea.containsMouse && !fila.incluida ? Qt.rgba(1, 1, 1, 0.035) : "transparent"
                                    Behavior on color { ColorAnimation { duration: pal.rapido } }
                                }
                                Rectangle {
                                    visible: fila.index > 0
                                    x: 70; width: parent.width - 88; height: 1
                                    color: pal.borde
                                }
                                IconoApp {
                                    id: iconoFila
                                    x: 16; anchors.verticalCenter: parent.verticalCenter
                                    appId: fila.modelData.id; nombre: fila.modelData.nombre
                                    opacity: fila.incluida ? 0.7 : 1
                                }
                                Column {
                                    anchors { left: iconoFila.right; leftMargin: 14; right: control.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                    spacing: 3
                                    Text { width: parent.width; text: fila.modelData.nombre; color: pal.texto; font.family: pal.letra
                                           font.pixelSize: 15; font.weight: Font.DemiBold; elide: Text.ElideRight }
                                    Text { width: parent.width; text: fila.modelData.info; color: pal.tenue; font.family: pal.letra
                                           font.pixelSize: 13; elide: Text.ElideRight }
                                }
                                Item {
                                    id: control
                                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                                    width: fila.incluida ? incluidaT.implicitWidth : (apps.tema.unica ? 22 : 40); height: 24
                                    Text { id: incluidaT; visible: fila.incluida; anchors.verticalCenter: parent.verticalCenter
                                           text: "Incluida"; color: pal.apagado; font.family: pal.letra; font.pixelSize: 13 }
                                    // una sola: círculo de opción; varias: interruptor
                                    Rectangle {
                                        visible: !fila.incluida && apps.tema.unica
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 22; height: 22; radius: 11
                                        color: "transparent"; border.width: 2
                                        border.color: fila.marcada ? pal.acento : pal.apagado
                                        Behavior on border.color { ColorAnimation { duration: pal.rapido } }
                                        Rectangle { anchors.centerIn: parent; width: 10; height: 10; radius: 5; color: pal.acento
                                                    scale: fila.marcada ? 1 : 0
                                                    Behavior on scale { NumberAnimation { duration: pal.rapido; easing.type: Easing.OutCubic } } }
                                    }
                                    Interruptor {
                                        visible: !fila.incluida && !apps.tema.unica
                                        anchors.verticalCenter: parent.verticalCenter
                                        on: fila.marcada
                                        onCambiar: root.alternar(apps.tema, fila.modelData)
                                    }
                                }
                                MouseArea {
                                    id: filaArea
                                    anchors.fill: parent; hoverEnabled: true; z: -1
                                    cursorShape: fila.incluida ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: root.alternar(apps.tema, fila.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // pie: resumen y cuándo descargarlas
        Item {
            id: pie
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 72
            Rectangle { x: 20; width: parent.width - 40; height: 1; color: pal.borde }
            Row {
                id: minis
                anchors { left: parent.left; leftMargin: 28; verticalCenter: parent.verticalCenter }
                spacing: 6
                visible: root.elegidas.length > 0
                Repeater {
                    model: root.elegidas.slice(0, 6)
                    IconoApp { required property var modelData; appId: modelData.id; nombre: modelData.nombre; lado: 28 }
                }
            }
            Column {
                anchors { left: minis.visible ? minis.right : parent.left; leftMargin: minis.visible ? 14 : 28
                          right: cuando.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 3
                Text {
                    width: parent.width
                    text: root.elegidas.length === 0 ? "Sin apps extra"
                        : root.elegidas.map(a => a.nombre).join(", ")
                    color: pal.texto; font.family: pal.letra; font.pixelSize: 14; font.weight: Font.DemiBold; elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: root.elegidas.length === 0 ? "Puedes instalarlas después desde Anura Store."
                        : !root.conInternet ? "Sin internet: se descargarán la primera vez que entres."
                        : root.ahora ? "Quedan listas al terminar; la instalación tarda unos minutos más."
                        : "La instalación es más rápida; se descargan la primera vez que entres."
                    color: pal.tenue; font.family: pal.letra; font.pixelSize: 13; elide: Text.ElideRight
                }
            }
            // cuándo descargarlas: ahora (quedan listas, la instalación tarda más) o después (instala más rápido)
            Rectangle {
                id: cuando
                anchors { right: parent.right; rightMargin: 28; verticalCenter: parent.verticalCenter }
                visible: root.elegidas.length > 0
                width: opciones.width + 8; height: 40; radius: 12
                color: Qt.rgba(1, 1, 1, 0.05); border.width: 1; border.color: pal.borde
                // marca deslizante bajo la opción elegida
                Rectangle {
                    y: 4; height: 32; radius: 9
                    readonly property Item sel: root.ahora ? root.opAhora : root.opDespues
                    visible: sel !== null
                    width: sel ? sel.width : 0
                    x: 4 + (sel ? sel.x : 0)
                    color: pal.acento
                    Behavior on x { NumberAnimation { duration: pal.medio; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: pal.medio; easing.type: Easing.OutCubic } }
                }
                Row {
                    id: opciones
                    x: 4; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: [{ ahora: false, t: "Descargar después" }, { ahora: true, t: "Descargar ahora" }]
                        Item {
                            id: op
                            required property var modelData
                            readonly property bool elegida: root.ahora === modelData.ahora
                            readonly property bool posible: !modelData.ahora || root.conInternet
                            width: opT.implicitWidth + 32; height: 32
                            Component.onCompleted: if (modelData.ahora) opAhora = op; else opDespues = op
                            Text {
                                id: opT; anchors.centerIn: parent; text: op.modelData.t
                                font.family: pal.letra; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: op.elegida ? "white" : op.posible ? pal.tenue : pal.apagado
                                Behavior on color { ColorAnimation { duration: pal.rapido } }
                            }
                            MouseArea {
                                anchors.fill: parent; enabled: op.posible; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.elegidoAMano = true; root.perdioConexion = false; root.ahora = op.modelData.ahora; }
                            }
                        }
                    }
                }
            }
        }
    }
}
