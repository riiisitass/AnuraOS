import QtQuick
import Quickshell
import "../../theme"
import "../../components"
import "../../services"

// Personalizar › Desde Windows: buscar, elegir y copiar. El trabajo lo hace FromWindows (anura-traer).
Column {
    id: page
    readonly property var w: FromWindows
    readonly property var icons: ({
        documentos: "folder-documents-symbolic", imagenes: "folder-pictures-symbolic", musica: "folder-music-symbolic",
        videos: "folder-videos-symbolic", escritorio: "user-desktop-symbolic", descargas: "folder-download-symbolic" })
    spacing: Theme.space3
    Component.onCompleted: { w.watched = true; w.probe() }
    Component.onDestruction: { w.watched = false; w.close() }

    component PickRow: Rectangle {
        id: row
        property string icon
        property string title
        property string sub
        property bool on
        property bool usable: true
        signal toggled()
        width: parent.width; height: 60; radius: Theme.radiusMd
        color: on ? Theme.tonalContainer : Theme.cardFill; border.width: 1; border.color: on ? Qt.alpha(Theme.accentPurple, 0.45) : Theme.innerBorder
        Behavior on color { ColorAnimation { duration: Motion.fast } }
        opacity: usable ? 1 : 0.6
        MouseArea { anchors.fill: parent; enabled: row.usable; cursorShape: Qt.PointingHandCursor; onClicked: row.toggled() }
        Rectangle {
            id: ic
            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 10
            color: Qt.alpha(row.on ? Theme.accentPurple : Theme.textPrimary, row.on ? 0.3 : 0.08)
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Icon { anchors.centerIn: parent; themeName: row.icon; size: 18 }
        }
        Column {
            anchors { left: ic.right; leftMargin: Theme.space3; right: sw.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            spacing: 1
            Txt { width: parent.width; text: row.title; font.weight: Font.DemiBold }
            Txt { width: parent.width; text: row.sub; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1 }
        }
        Switch { id: sw; visible: row.usable; anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: parent.verticalCenter } checked: row.on; onToggled: row.toggled() }
    }
    component Head: Txt { width: parent.width; font.pixelSize: Theme.bodySize + 3; font.weight: Font.DemiBold; topPadding: Theme.space2 }

    Column {
        width: parent.width; spacing: 4
        Txt { width: parent.width; text: "Desde Windows"; font.pixelSize: 30; font.weight: Font.Bold }
        Txt { width: parent.width; text: "Transfiere tus carpetas, favoritos y juegos de Steam. La instalación de Windows no se modifica."; color: Theme.textSecondary }
    }
    Item { width: 1; height: Theme.space2 }

    // estado y acción principal
    Rectangle {
        width: parent.width; height: 96 + (bar.visible ? 14 : 0); radius: Theme.radiusMd
        color: Theme.glassElevated; border.width: 1; border.color: Theme.innerBorder
        Rectangle {
            id: badge
            x: Theme.space4 + 4; y: 20
            width: 56; height: 56; radius: 28
            readonly property color tone: page.w.phase === "done" && !page.w.result.cancelado ? Theme.success : Theme.isDark ? Qt.lighter(Theme.accentPurple, 1.3) : Theme.accentSolid
            color: Qt.alpha(tone, 0.18)
            Icon { anchors.centerIn: parent; size: 26; tinted: true; color: badge.tone; themeName: page.w.phase === "done" && !page.w.result.cancelado ? "object-select-symbolic" : "computer-symbolic" }
        }
        Column {
            anchors { left: badge.right; leftMargin: Theme.space4; right: act.left; rightMargin: Theme.space4; verticalCenter: badge.verticalCenter }
            spacing: 2
            Txt {
                width: parent.width; font.pixelSize: Theme.bodySize + 4; font.weight: Font.DemiBold
                text: page.w.phase === "scanning" ? "Analizando Windows…"
                    : page.w.phase === "ready" ? (page.w.some ? "Selecciona el contenido" : "No hay contenido para transferir")
                    : page.w.phase === "copying" ? (page.w.marks ? "Importando favoritos…" : "Copiando…")
                    : page.w.phase === "done" ? (page.w.result.cancelado ? "Copia detenida" : "Listo")
                    : page.w.locked ? "Windows está cifrado con BitLocker"
                    : page.w.present ? "Se detectó Windows en este equipo"
                    : page.w.probed ? "No se detectó Windows" : ""
            }
            Txt {
                width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 2
                text: page.w.phase === "scanning" ? (page.w.status ? "Midiendo " + page.w.status : "Se requiere tu contraseña para leer el disco")
                    : page.w.phase === "ready" ? (page.w.some ? page.w.human(page.w.size) + " por copiar · " + page.w.human(page.w.free) + " libres aquí" : "No se encontraron carpetas personales, favoritos ni juegos")
                    : page.w.phase === "copying" ? (page.w.marks ? "Se guardan en LibreWolf" : page.w.human(page.w.done) + " de " + page.w.human(page.w.total) + (page.w.status ? " · " + page.w.status : ""))
                    : page.w.phase === "done" ? page.w.summary(page.w.result)
                    : page.w.locked ? "En Windows, desactiva BitLocker (o «Cifrado de dispositivo») y vuelve a intentarlo"
                    : page.w.present ? "Busca tus archivos. Se solicitará tu contraseña una vez"
                    : page.w.probed ? "Si Windows está en otro disco, conéctalo y busca de nuevo" : ""
            }
        }
        Row {
            id: act
            anchors { right: parent.right; rightMargin: Theme.space4; verticalCenter: badge.verticalCenter }
            spacing: Theme.space2
            GlassButton { visible: page.w.busy && !page.w.marks; text: "Detener"; onClicked: page.w.cancel() }
            GlassButton { visible: page.w.phase === "idle" && page.w.present && !page.w.locked; primary: true; text: "Buscar mis archivos"; onClicked: page.w.scan() }
            GlassButton { visible: page.w.phase === "idle" && page.w.probed && (!page.w.present || page.w.locked); text: "Buscar de nuevo"; onClicked: page.w.probe() }
            GlassButton { visible: page.w.phase === "ready" && page.w.some; primary: true; text: "Transferir"; enabled: page.w.any; opacity: enabled ? 1 : 0.5; onClicked: page.w.copy() }
            GlassButton { visible: page.w.phase === "done"; text: "Abrir mis carpetas"; onClicked: Quickshell.execDetached(["xdg-open", Quickshell.env("HOME")]) }
            GlassButton { visible: page.w.phase === "done"; text: "Transferir más"; onClicked: page.w.again() }
        }
        Rectangle {
            id: bar
            visible: page.w.busy && !page.w.marks
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space4 }
            height: 6; radius: 3; color: Theme.hoverTint
            Rectangle { width: Math.max(6, parent.width * Math.min(1, page.w.total > 0 ? page.w.done / page.w.total : 0)); height: 6; radius: 3; color: Theme.accentSolid; Behavior on width { NumberAnimation { duration: Motion.fast } } }
        }
    }

    // antes de buscar: qué se puede traer
    Grid {
        visible: page.w.phase === "idle" && page.w.present && !page.w.locked
        width: parent.width; columns: 3; spacing: Theme.space3
        Repeater {
            model: [["folder-documents-symbolic", "Tus carpetas", "Documentos, imágenes, música, videos, escritorio y descargas"],
                    ["user-bookmarks-symbolic", "Favoritos", "Se agregan a la barra de marcadores de LibreWolf"],
                    ["applications-games-symbolic", "Juegos de Steam", "Se copian para evitar descargarlos de nuevo"]]
            Rectangle {
                id: what
                required property var modelData
                width: (parent.width - Theme.space3 * 2) / 3; height: 136; radius: Theme.radiusMd
                color: Theme.cardFill; border.width: 1; border.color: Theme.innerBorder
                Column {
                    x: Theme.space4; y: Theme.space4; width: parent.width - Theme.space4 * 2; spacing: 4
                    Icon { themeName: what.modelData[0]; size: 24; tinted: true; color: Theme.isDark ? Qt.lighter(Theme.accentPurple, 1.3) : Theme.accentSolid }
                    Item { width: 1; height: 4 }
                    Txt { width: parent.width; text: what.modelData[1]; font.weight: Font.DemiBold }
                    Txt { width: parent.width; text: what.modelData[2]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3 }
                }
            }
        }
    }
    // …y cómo es, paso a paso
    Head { visible: steps.visible; text: "Cómo funciona" }
    Rectangle {
        id: steps
        visible: page.w.phase === "idle" && page.w.present && !page.w.locked
        width: parent.width; height: 118; radius: Theme.radiusMd; color: Theme.cardFill
        Rectangle { x: parent.width / 6; y: 33; width: parent.width * 2 / 3; height: 2; color: Qt.alpha(Theme.textPrimary, 0.12) }
        Row {
            anchors.fill: parent
            Repeater {
                model: [["Busca", "El disco de Windows se lee sin modificarlo"], ["Elige", "Revisa el tamaño del contenido y selecciona lo que quieras transferir"], ["Trae", "Transferencia en curso. Puedes seguir usando el equipo"]]
                Item {
                    id: st
                    required property var modelData
                    required property int index
                    width: steps.width / 3; height: steps.height
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter; y: Theme.space4 + 2; width: 32; height: 32; radius: 16; color: Theme.accentSolid
                        Txt { anchors.centerIn: parent; width: implicitWidth; text: st.index + 1; color: "white"; font.weight: Font.Bold }
                    }
                    Column {
                        y: 58; x: Theme.space3; width: parent.width - Theme.space3 * 2
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: st.modelData[0]; font.weight: Font.DemiBold }
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: st.modelData[1]; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                    }
                }
            }
        }
    }
    // los programas no se copian: se buscan sus equivalentes
    Rectangle {
        visible: page.w.present && !page.w.locked && (page.w.phase === "idle" || page.w.phase === "done")
        width: parent.width; height: 64; radius: Theme.radiusMd; color: Theme.cardFill
        Icon { id: shopI; x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; themeName: "system-software-install-symbolic"; size: 22; tinted: true; color: Theme.isDark ? Qt.lighter(Theme.accentPurple, 1.3) : Theme.accentSolid }
        Column {
            anchors { left: shopI.right; leftMargin: Theme.space3; right: shopB.left; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: "Tus programas de Windows"; font.weight: Font.DemiBold }
            Txt { width: parent.width; elide: Text.ElideRight; text: "La Tienda busca los mismos programas o alternativas para AnuraOS"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize }
        }
        GlassButton { id: shopB; anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter } text: "Ver en la Tienda"; onClicked: Overlays.app("store", "desde-windows") }
    }
    // avisos: no cabe, LibreWolf abierto, contraseña cancelada…
    Rectangle {
        visible: page.w.notice !== ""
        width: parent.width; height: nt.implicitHeight + Theme.space3 * 2; radius: Theme.radiusMd
        color: Qt.alpha(Theme.warning, 0.12)
        Icon { x: Theme.space4; anchors.verticalCenter: parent.verticalCenter; themeName: "dialog-warning-symbolic"; size: 16; tinted: true; color: Theme.warning }
        Txt { id: nt; x: Theme.space4 + 16 + Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - Theme.space4; wrapMode: Text.WordWrap; maximumLineCount: 3; text: page.w.notice }
    }

    // lo que no salió como se esperaba, dicho completo
    Column {
        visible: page.w.phase === "done"
        width: parent.width; spacing: Theme.space2
        Repeater {
            model: {
                const r = page.w.result, l = []
                if (!r) return l
                if (r.juegos.length) l.push("Disponibles al abrir Steam: " + r.juegos.join(", ") + ". Es posible que Steam descargue archivos adicionales para Linux.")
                if (r.revisar.length) l.push("Transferencia incompleta: " + r.revisar.join(", ") + ". En Steam, selecciona «Instalar» para descargar los archivos que faltan.")
                if (r.renombrados) l.push(page.w.count(r.renombrados, "archivo tenía", "archivos tenían") + " el mismo nombre que un archivo existente. Se conservaron ambos, y el de Windows termina en «(de Windows)».")
                if (r.nube) l.push(page.w.count(r.nube, "archivo está", "archivos están") + " solo en OneDrive. Descárgalos desde onedrive.com.")
                if (r.fallos) l.push(page.w.count(r.fallos, "archivo no se pudo copiar", "archivos no se pudieron copiar") + ": " + r.ejemplos.join(", ") + (r.fallos > r.ejemplos.length ? "…" : ""))
                if (r.fav && r.fav.nuevos) l.push("Los favoritos están en la barra de marcadores de LibreWolf (Ctrl + Mayús + B para mostrarla).")
                if (r.fav && r.fav.ya) l.push("Se omitieron los favoritos que ya se habían transferido.")
                if (r.fav && r.fav.html) l.push("LibreWolf no pudo importarlos. Se guardaron en Documentos, en «" + r.fav.html + "». Impórtalos desde el gestor de marcadores.")
                if (r.fav && r.fav.fallo) l.push("No se pudieron guardar los favoritos.")
                return l
            }
            Txt { required property string modelData; width: page.width; text: modelData; color: Theme.textSecondary; wrapMode: Text.WordWrap; maximumLineCount: 4 }
        }
    }

    Rectangle {
        id: room
        visible: page.w.phase === "ready" && page.w.some
        readonly property real part: page.w.free > 0 ? page.w.size / page.w.free : 0
        width: parent.width; height: 58; radius: Theme.radiusMd; color: Theme.cardFill
        Txt { x: Theme.space4; y: 10; width: parent.width - Theme.space4 * 2; font.pixelSize: Theme.labelSize + 1
              color: room.part > 1 ? Theme.errorInk : Theme.textPrimary
              text: room.part > 1 ? "No cabe: faltan " + page.w.human(page.w.size - page.w.free) + ". Desmarca algo" : "Espacio disponible después de transferir: " + page.w.human(page.w.free - page.w.size) + " libres" }
        Rectangle {
            x: Theme.space4; y: 36; width: parent.width - Theme.space4 * 2; height: 8; radius: 4; color: Qt.alpha(Theme.textPrimary, 0.09)
            Rectangle { width: page.w.size > 0 ? Math.max(8, parent.width * Math.min(1, room.part)) : 0; height: 8; radius: 4; color: room.part > 1 ? Theme.error : Theme.accentSolid; Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Motion.fastEasing } } }
        }
    }
    Column {
        visible: page.w.phase === "ready" && page.w.some
        width: parent.width; spacing: Theme.space2
        // más de una cuenta en Windows: elegir de quién
        Flow {
            visible: page.w.users.length > 1
            width: parent.width; spacing: Theme.space2
            Repeater {
                model: page.w.users.map(u => u.n)
                GlassButton { required property string modelData; required property int index; text: modelData; themeIcon: "avatar-default-symbolic"; accent: page.w.user === index; onClicked: page.w.choose(index) }
            }
        }
        Head { visible: folders.count > 0; text: "Carpetas" }
        Grid {
          id: foldGrid
          width: parent.width; columns: width > 1000 ? 3 : width > 600 ? 2 : 1; spacing: Theme.space2
          Repeater {
            id: folders
            model: page.w.current ? page.w.current.carpetas : []
            PickRow {
                required property var modelData
                width: (foldGrid.width - foldGrid.spacing * (foldGrid.columns - 1)) / foldGrid.columns
                icon: page.icons[modelData.k]; title: modelData.t; usable: modelData.n > 0
                sub: (modelData.n ? page.w.count(modelData.n, "archivo", "archivos") + " · " + page.w.human(modelData.b) : "")
                     + (modelData.nube ? (modelData.n ? " · " : "") + modelData.nube + " en OneDrive" : "")
                on: !!page.w.picked[modelData.k]
                onToggled: page.w.toggle(modelData.k)
            }
          }
        }
        Head { visible: browsers.count > 0; text: "Favoritos del navegador" }
        Grid {
            id: browGrid
            width: parent.width; columns: width > 1000 ? 2 : 1; spacing: Theme.space2
            Repeater {
                id: browsers
                model: page.w.current ? page.w.current.navegadores : []
                PickRow {
                    required property var modelData
                    width: (browGrid.width - browGrid.spacing * (browGrid.columns - 1)) / browGrid.columns
                    icon: "user-bookmarks-symbolic"; title: modelData.t; sub: page.w.count(modelData.n, "favorito", "favoritos") + " · se guardan en LibreWolf"
                    on: !!page.w.picked[modelData.k]
                    onToggled: page.w.toggle(modelData.k)
                }
            }
        }
    }

    Column {
        visible: page.w.phase === "ready" && page.w.games.length > 0
        width: parent.width; spacing: Theme.space2
        Head { text: "Juegos de Steam" }
        Txt {
            width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 3
            text: page.w.steam ? "Se copian a tu biblioteca de Steam para evitar descargarlos de nuevo. Las partidas que no estén en la nube de Steam no se incluyen."
                               : "Para transferirlos, abre Steam e inicia sesión. Después, ciérralo y busca de nuevo."
        }
        Grid {
            id: gameGrid
            width: parent.width; columns: width > 1000 ? 2 : 1; spacing: Theme.space2
            Repeater {
                model: page.w.games
                PickRow {
                    required property var modelData
                    width: (gameGrid.width - gameGrid.spacing * (gameGrid.columns - 1)) / gameGrid.columns
                    icon: "applications-games-symbolic"; title: modelData.n; usable: page.w.steam && !modelData.aqui
                    sub: modelData.aqui ? "Ya está en este equipo" : page.w.human(modelData.b) + (modelData.titulo ? " · " + modelData.titulo : "")
                    on: !!page.w.picked["j" + modelData.id]
                    onToggled: page.w.toggle("j" + modelData.id)
                }
            }
        }
    }

    Txt {
        width: parent.width; color: Theme.textSecondary; font.pixelSize: Theme.labelSize + 1; wrapMode: Text.WordWrap; maximumLineCount: 4
        text: "Los archivos existentes no se sobrescriben. Las contraseñas guardadas no se pueden transferir porque Windows las cifra."
    }
}
