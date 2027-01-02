import QtQuick
import "../theme"

// Etiqueta/pill unificada (radio 999px) con tonos semánticos AA.
Rectangle {
    id: root
    property string text: ""
    property string tone: "neutral"   // neutral | accent | ok | warn | danger
    property string icon: ""

    readonly property color bgTone: ({
        accent: Theme.tonalContainer,
        ok: Qt.alpha(Theme.ok, Theme.isDark ? 0.18 : 0.14),
        warn: Qt.alpha(Theme.warn, Theme.isDark ? 0.18 : 0.14),
        danger: Qt.alpha(Theme.danger, Theme.isDark ? 0.18 : 0.12)
    })[tone] ?? Theme.surfaceHigh

    readonly property color fgTone: ({
        accent: Theme.inkOnTonal,
        ok: Theme.isDark ? "#34D399" : "#047857",
        warn: Theme.warningInk,
        danger: Theme.errorInk
    })[tone] ?? Theme.textMuted

    implicitWidth: row.implicitWidth + Theme.space3 * 2
    implicitHeight: 24
    radius: Theme.radiusFull
    color: bgTone

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.space1 + 2
        Icon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            themeName: root.icon
            size: 12
            color: root.fgTone
            tinted: true
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth
            text: root.text
            font.pixelSize: Theme.typeXs
            font.weight: Font.Medium
            color: root.fgTone
        }
    }
}
