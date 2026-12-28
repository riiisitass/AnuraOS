// AnuraOS v2 (Tonal Translúcido): paso «Tus apps» del instalador. Tarjetas para elegir navegador, oficina, juegos, chat, creación y
// emuladores (todo de Flathub) y si se instalan durante la instalación o al primer inicio.
// Lo elegido va a Global Storage: anuraApps (ids separados por espacio), anuraAppNames (nombres separados
// por «;») y anuraAppsWhen (now | later | none). Lo lee el job anuraapps (/usr/lib/calamares/modules/anuraapps).
// Colores: paleta oficial de AnuraOS.
import io.calamares.core 1.0

import QtQuick 2.15

Rectangle {
    id: page
    color: "#1C1C26"

    // ----------------------------------------------------------- catálogo
    // single: solo se puede elegir una (o ninguna) en la sección; fixed: ya viene en AnuraOS
    readonly property var sections: [
        { t: "Navegador", h: "LibreWolf ya viene incluido. Agrega otro si lo prefieres.", single: false, apps: [
            { id: "io.gitlab.librewolf-community", n: "LibreWolf", d: "Ya incluido", fixed: true },
            { id: "com.google.Chrome", n: "Google Chrome", d: "El de Google" },
            { id: "org.mozilla.firefox", n: "Firefox", d: "El clásico de Mozilla" },
            { id: "com.brave.Browser", n: "Brave", d: "Bloquea anuncios" },
            { id: "com.vivaldi.Vivaldi", n: "Vivaldi", d: "Muy personalizable" },
            { id: "org.chromium.Chromium", n: "Chromium", d: "Chrome sin Google" } ] },
        { t: "Oficina", h: "Documentos, hojas de cálculo y presentaciones (abren archivos de Office).", single: true, apps: [
            { id: "org.libreoffice.LibreOffice", n: "LibreOffice", d: "La suite libre más completa" },
            { id: "org.onlyoffice.desktopeditors", n: "OnlyOffice", d: "Se ve como Microsoft Office" } ] },
        { t: "Juegos", h: "Steam, Heroic y Lutris ya vienen incluidos. Suma otros lanzadores.", single: false, apps: [
            { id: "com.valvesoftware.Steam", n: "Steam", d: "Ya incluido", fixed: true },
            { id: "com.heroicgameslauncher.hgl", n: "Heroic", d: "Ya incluido", fixed: true },
            { id: "net.lutris.Lutris", n: "Lutris", d: "Ya incluido", fixed: true },
            { id: "net.davidotek.pupgui2", n: "ProtonUp-Qt", d: "Más versiones de Proton" },
            { id: "org.prismlauncher.PrismLauncher", n: "Prism Launcher", d: "Minecraft (Java)" } ] },
        { t: "Chat y música", h: "Habla con tus amigos y escucha música.", single: false, apps: [
            { id: "com.discordapp.Discord", n: "Discord", d: "Chat con tus amigos" },
            { id: "org.telegram.desktop", n: "Telegram", d: "Mensajería" },
            { id: "com.spotify.Client", n: "Spotify", d: "Música" },
            { id: "us.zoom.Zoom", n: "Zoom", d: "Videollamadas" } ] },
        { t: "Crear", h: "Graba, edita fotos y videos.", single: false, apps: [
            { id: "com.obsproject.Studio", n: "OBS Studio", d: "Graba y transmite" },
            { id: "org.gimp.GIMP", n: "GIMP", d: "Edita fotos" },
            { id: "org.kde.kdenlive", n: "Kdenlive", d: "Edita videos" },
            { id: "org.videolan.VLC", n: "VLC", d: "Reproduce cualquier video" } ] },
        { t: "Emuladores", h: "Juega tus juegos de consola. Los juegos (ROMs) y BIOS no vienen incluidos.", single: false, apps: [
            { id: "org.DolphinEmu.dolphin-emu", n: "Dolphin", d: "Wii y GameCube" },
            { id: "net.pcsx2.PCSX2", n: "PCSX2", d: "PlayStation 2" },
            { id: "org.duckstation.DuckStation", n: "DuckStation", d: "PlayStation 1" },
            { id: "org.ppsspp.PPSSPP", n: "PPSSPP", d: "PSP" },
            { id: "net.kuribo64.melonDS", n: "melonDS", d: "Nintendo DS" },
            { id: "org.libretro.RetroArch", n: "RetroArch", d: "Todas las retro" } ] }
    ]

    property var chosen: ({})          // id -> true
    readonly property var picked: {
        const out = [];
        for (const s of sections) for (const a of s.apps) if (!a.fixed && chosen[a.id]) out.push(a);
        return out;
    }
    function toggle(sec, app) {
        if (app.fixed) return;
        const c = Object.assign({}, chosen);
        if (sec.single && !c[app.id]) for (const a of sec.apps) delete c[a.id];
        if (c[app.id]) delete c[app.id]; else c[app.id] = true;
        chosen = c;
    }

    // internet: se comprueba cada pocos segundos (por si se conectan ahora) contra Flathub, de donde se descargan.
    // Asíncrono y con tiempo máximo, para no congelar la ventana con internet lento. No se envía ningún dato.
    property bool online: false
    property string when: "later"
    // un corte pasajero no cambia lo elegido: al volver internet se recupera
    property bool dropped: false
    onOnlineChanged: if (!online && when === "now") { dropped = true; when = "later"; }
    property var probeXhr: null
    function probe() {
        if (probeXhr) return;
        const x = new XMLHttpRequest();
        probeXhr = x;
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE || page.probeXhr !== x) return;
            page.probeXhr = null;
            probeLimit.stop();
            const was = page.online;
            page.online = x.status > 0 && x.status < 500;
            if (page.online && !was && (page.dropped || !page.whenTouched)) { page.dropped = false; page.when = "now"; }
        };
        x.open("HEAD", "https://dl.flathub.org/repo/summary.idx");
        x.send();
        probeLimit.restart();
    }
    property bool whenTouched: false
    Timer {
        id: probeLimit
        interval: 5000
        onTriggered: {
            const x = page.probeXhr;
            page.probeXhr = null;
            page.online = false;
            if (x) x.abort();
        }
    }
    Timer {
        interval: 6000; repeat: true; triggeredOnStart: true; running: page.visible
        onTriggered: page.probe()
    }

    function save() {
        Global.insert("anuraApps", picked.map(a => a.id).join(" "));
        Global.insert("anuraAppNames", picked.map(a => a.n).join(";"));
        Global.insert("anuraAppsWhen", picked.length ? when : "none");
    }
    onPickedChanged: save()
    onWhenChanged: save()
    Component.onCompleted: save()

    // --------------------------------------------------------------- vista
    Flickable {
        id: flick
        anchors.fill: parent
        anchors.bottomMargin: 64
        contentHeight: col.height + 48
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            x: 36; y: 28
            width: flick.width - 72
            spacing: 24

            // encabezado
            Column {
                width: col.width
                spacing: 8
                Text {
                    width: col.width
                    text: "Tus apps"
                    color: "#F2F2F5"; font.pixelSize: 28; font.bold: true
                    elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                }
                Text {
                    width: col.width
                    text: "Elige lo que quieres tener listo desde el primer día. Todo es gratis y puedes cambiarlo después en Anura Store."
                    color: "#A0A0AB"; font.pixelSize: 14
                    wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                }
            }

            // ¿cuándo?
            Row {
                spacing: 12
                Repeater {
                    model: [
                        { v: "now", t: "Durante la instalación", h: page.online ? "Todo queda listo al terminar. Puede tardar varios minutos según tu internet." : "Necesita internet: conéctate para activarlo." },
                        { v: "later", t: "Al primer inicio", h: "La instalación es más rápida y se descargan al entrar." }
                    ]
                    Rectangle {
                        id: wc
                        required property var modelData
                        readonly property bool on: page.when === modelData.v
                        readonly property bool ok: modelData.v !== "now" || page.online
                        width: (col.width - 12) / 2; height: 80; radius: 16
                        color: on ? "#33333F" : "#24242F"
                        border.width: on ? 2 : 0
                        border.color: on ? "#3B82F6" : "#33333F"
                        opacity: ok ? 1 : 0.45
                        Rectangle {
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 24; height: 24; radius: 12
                            color: "transparent"; border.width: 2; border.color: wc.on ? "#3B82F6" : "#6B6B78"
                            Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: "#3B82F6"; visible: wc.on }
                        }
                        Column {
                            x: 52; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 68; spacing: 4
                            Text { width: parent.width; text: wc.modelData.t; color: "#F2F2F5"; font.pixelSize: 15; font.bold: true; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                            Text { width: parent.width; text: wc.modelData.h; color: "#A0A0AB"; font.pixelSize: 12; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: wc.ok; cursorShape: Qt.PointingHandCursor
                            onClicked: { page.whenTouched = true; page.dropped = false; page.when = wc.modelData.v; }
                        }
                    }
                }
            }

            // secciones
            Repeater {
                model: page.sections
                Column {
                    id: sec
                    required property var modelData
                    width: col.width
                    spacing: 12
                    Column {
                        width: col.width
                        spacing: 4
                        Row {
                            spacing: 8
                            Text { text: sec.modelData.t; color: "#F2F2F5"; font.pixelSize: 18; font.bold: true; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                            Rectangle {
                                visible: sec.modelData.single
                                anchors.verticalCenter: parent.verticalCenter
                                width: oneT.implicitWidth + 16; height: 20; radius: 10; color: "#33333F"
                                Text { id: oneT; anchors.centerIn: parent; text: "elige una"; color: "#93C5FD"; font.pixelSize: 11; font.bold: true; verticalAlignment: Text.AlignVCenter }
                            }
                        }
                        Text { width: col.width; text: sec.modelData.h; color: "#A0A0AB"; font.pixelSize: 12; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                    }
                    Grid {
                        id: grid
                        columns: Math.max(2, Math.floor((col.width + 12) / 240))
                        spacing: 12
                        Repeater {
                            model: sec.modelData.apps
                            Rectangle {
                                id: card
                                required property var modelData
                                readonly property bool on: modelData.fixed || !!page.chosen[modelData.id]
                                width: (col.width - 12 * (grid.columns - 1)) / grid.columns
                                height: 72; radius: 16
                                color: on ? "#33333F" : cArea.containsMouse ? "#33333F" : "#24242F"
                                border.width: on ? 2 : 0
                                border.color: on ? (modelData.fixed ? "#6B6B78" : "#3B82F6") : "#33333F"
                                // inicial de la app (sin íconos de terceros dentro del instalador)
                                Rectangle {
                                    x: 12; anchors.verticalCenter: parent.verticalCenter
                                    width: 44; height: 44; radius: 12
                                    color: card.on && !card.modelData.fixed ? "#1E3256" : "#1C1C26"
                                    Text { anchors.centerIn: parent; text: card.modelData.n.charAt(0); color: "#93C5FD"; font.pixelSize: 20; font.bold: true; verticalAlignment: Text.AlignVCenter }
                                }
                                Column {
                                    x: 68; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 68 - 40
                                    spacing: 2
                                    Text { width: parent.width; text: card.modelData.n; color: "#F2F2F5"; font.pixelSize: 14; font.bold: true; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                                    Text { width: parent.width; text: card.modelData.d; color: "#A0A0AB"; font.pixelSize: 11; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
                                }
                                // marca: círculo lleno = elegida
                                Rectangle {
                                    anchors.right: parent.right; anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22; height: 22; radius: 11
                                    color: card.on ? (card.modelData.fixed ? "#6B6B78" : "#3B82F6") : "transparent"
                                    border.width: card.on ? 0 : 2; border.color: "#6B6B78"
                                    Rectangle { anchors.centerIn: parent; visible: card.on; width: 8; height: 8; radius: 4; color: "#1C1C26" }
                                }
                                MouseArea {
                                    id: cArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: card.modelData.fixed ? Qt.ArrowCursor : Qt.PointingHandCursor
                                    onClicked: page.toggle(sec.modelData, card.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // resumen fijo abajo
    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 64
        color: "#24242F"
        Rectangle { width: parent.width; height: 1; color: "#33333F" }
        Row {
            x: 36; anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 18
                color: "#3B82F6"
                Text { anchors.centerIn: parent; text: page.picked.length; color: "#1C1C26"; font.pixelSize: 15; font.bold: true; verticalAlignment: Text.AlignVCenter }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: page.width - 140
                text: page.picked.length === 0 ? "Sin apps extra: puedes instalarlas después desde Anura Store."
                    : (page.picked.length === 1 ? "1 app" : page.picked.length + " apps") + " "
                      + (page.when === "now" ? "durante la instalación" : "al primer inicio")
                color: "#F2F2F5"; font.pixelSize: 13; font.bold: true
                elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
            }
        }
    }
}
