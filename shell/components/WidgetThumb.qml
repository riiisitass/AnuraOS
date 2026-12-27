import QtQuick
import "../theme"
import "../services"

// Miniatura de un widget para elegirlo: la misma en la galería y en Personalizar › Widgets.
// Enseña lo de verdad cuando lo hay (tu nota, tus tareas, el mes, lo que suena); si no, un ejemplo.
Item {
    id: th
    required property string kind
    implicitWidth: body.implicitWidth; implicitHeight: body.implicitHeight
    Loader {
        id: body
        anchors.centerIn: parent
        asynchronous: true
        sourceComponent: ({ clock: clock, weather: weather, music: music, perf: perf, calendar: calendar, notes: notes, pomodoro: pomodoro, tasks: tasks,
                            battery: battery, games: games, photo: photo, ribbit: ribbit })[th.kind] ?? null
    }
    component Line: Rectangle { height: 4; radius: 2; color: Theme.textSecondary; opacity: 0.55 }

    Component { id: clock; Column {
        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Clock.time; font.pixelSize: 28; font.weight: Font.DemiBold }
        Txt { anchors.horizontalCenter: parent.horizontalCenter; width: implicitWidth; text: Clock.date; color: Theme.textSecondary; font.pixelSize: 11 } } }
    Component { id: weather; Column { spacing: 6
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 6
            Icon { anchors.verticalCenter: parent.verticalCenter; themeName: Weather.icon; size: 26 }
            Txt { anchors.verticalCenter: parent.verticalCenter; width: implicitWidth; text: Weather.temp || "19°"; font.pixelSize: 24; font.weight: Font.DemiBold } }
        Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 7
            Repeater { model: [10, 14, 18, 15, 9]; Rectangle { required property int modelData; anchors.bottom: parent.bottom; width: 8; height: modelData; radius: 4; color: Theme.accentPurple; opacity: 0.35 + modelData / 40 } } } } }
    Component { id: music; Row { spacing: 9
        Rectangle { width: 44; height: 44; radius: 9; color: Theme.accentSolid; clip: true
            Icon { anchors.centerIn: parent; themeName: "audio-x-generic-symbolic"; size: 20; tinted: true; color: "white" }
            Image { anchors.fill: parent; source: Media.art; asynchronous: true; sourceSize.width: 96; fillMode: Image.PreserveAspectCrop } }
        Column { anchors.verticalCenter: parent.verticalCenter; spacing: 5; width: 84
            Txt { width: parent.width; text: Media.active ? Media.title : "Tu canción"; font.pixelSize: 11; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Rectangle { width: parent.width; height: 4; radius: 2; color: Theme.pressTint
                Rectangle { width: parent.width * (Media.active ? Media.progress : 0.4); height: 4; radius: 2; color: Theme.accentPurple } }
            Row { anchors.horizontalCenter: parent.horizontalCenter; spacing: 8
                Repeater { model: ["media-skip-backward-symbolic", Media.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic", "media-skip-forward-symbolic"]
                    Icon { required property string modelData; themeName: modelData; size: 11 } } } } } }
    Component { id: perf; Column { spacing: 7
        Repeater { model: [["CPU", SystemStatus.cpu || 0.3, Theme.accentPurple], ["RAM", SystemStatus.ram || 0.45, Theme.accentCyan], ["Disco", SystemStatus.diskTotalGb > 0 ? SystemStatus.diskUsedGb / SystemStatus.diskTotalGb : 0.6, Theme.success]]
            Row { required property var modelData; spacing: 6
                Txt { anchors.verticalCenter: parent.verticalCenter; width: 32; text: parent.modelData[0]; font.pixelSize: 10; color: Theme.textSecondary }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 88; height: 6; radius: 3; color: Theme.pressTint
                    Rectangle { width: Math.max(6, parent.width * Math.min(1, parent.parent.modelData[1])); height: 6; radius: 3; color: parent.parent.modelData[2] } } } } } }
    Component { id: calendar; Grid {
        columns: 7; columnSpacing: 5; rowSpacing: 4
        readonly property int today: Clock.now.getDate()
        readonly property int first: (new Date(Clock.now.getFullYear(), Clock.now.getMonth(), 1).getDay() + 6) % 7      // semana desde el lunes
        readonly property int count: new Date(Clock.now.getFullYear(), Clock.now.getMonth() + 1, 0).getDate()
        Repeater { model: parent.first + parent.count
            Rectangle { required property int index
                readonly property int day: index - parent.first + 1
                width: 9; height: 9; radius: 3
                color: day === parent.today ? Theme.accentPurple : Theme.textSecondary
                opacity: day < 1 ? 0 : day === parent.today ? 1 : day < parent.today ? 0.28 : 0.55 } } } }
    Component { id: notes; Item { implicitWidth: 124; implicitHeight: 58
        readonly property string body: Desk.notes.trim()
        Txt { visible: parent.body !== ""; anchors.fill: parent; text: parent.body; font.pixelSize: 10; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        Column { visible: parent.body === ""; anchors.centerIn: parent; spacing: 7; Repeater { model: [112, 94, 70]; Line { required property int modelData; width: modelData } } } } }
    Component { id: pomodoro; RingMeter { size: 62; line: 5; value: 0.7; tint: Theme.accentPurple
        Txt { anchors.centerIn: parent; width: implicitWidth; text: Desk.opt("pomodoro", "focus", 25); font.pixelSize: 18; font.weight: Font.DemiBold } } }
    Component { id: tasks; Column { spacing: 6
        readonly property var some: Desk.tasks.slice(0, 3)
        Repeater { model: 3
            Row { id: tk; required property int index; readonly property var t: parent.some[index] ?? null; spacing: 7
                readonly property bool done: t ? t.done : index === 0
                visible: t !== null || parent.some.length === 0
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 4; color: tk.done ? Theme.accentSolid : "transparent"; border.width: tk.done ? 0 : 1; border.color: Theme.textSecondary
                    Icon { visible: tk.done; anchors.centerIn: parent; themeName: "object-select-symbolic"; size: 8; tinted: true; color: "white" } }
                Item { anchors.verticalCenter: parent.verticalCenter; width: 100; height: 13
                    Txt { visible: tk.t !== null; anchors.verticalCenter: parent.verticalCenter; width: parent.width; text: tk.t?.text ?? ""; font.pixelSize: 10; font.strikeout: tk.done; color: tk.done ? Theme.textSecondary : Theme.textPrimary; elide: Text.ElideRight }
                    Line { visible: tk.t === null; anchors.verticalCenter: parent.verticalCenter; width: [84, 98, 66][tk.index] } } } } } }
    Component { id: battery; Row { spacing: 10
        Repeater { model: [["computer-laptop-symbolic", SystemStatus.hasBattery ? SystemStatus.battery : 0.8], ["audio-headphones-symbolic", 0.55], ["input-mouse-symbolic", 0.35]]
            RingMeter { id: rm; required property var modelData; size: 40; line: 4; value: modelData[1]; tint: Theme.success; Icon { anchors.centerIn: parent; themeName: rm.modelData[0]; size: 15 } } } } }
    Component { id: games; Row { spacing: 6; Repeater { model: [Theme.accentPurple, Theme.success, Theme.warning]
        Rectangle { required property color modelData; width: 38; height: 54; radius: 7; color: Qt.alpha(modelData, 0.75)
            Icon { anchors.centerIn: parent; themeName: "applications-games-symbolic"; size: 17; tinted: true; color: "white" } } } } }
    Component { id: photo; Rectangle { width: 92; height: 66; radius: 9; color: "white"; rotation: -3
        Image { anchors { fill: parent; margins: 4 } asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize.width: 200; source: Paths.url(Wallpaper.assetsDir + "/horizonte-dia.jpg") } } }
    Component { id: ribbit; RibbitOrb { size: 58; still: true; reactive: false } }
}
