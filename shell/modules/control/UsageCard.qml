import QtQuick
import "../../theme"
import "../../components"
import "../../services"

// «En uso ahora»: quién usa el micrófono, la cámara o la pantalla, y la grabación en curso.
// Solo ocupa lugar cuando hay algo que mostrar.
Column {
    id: root
    spacing: Theme.space2
    readonly property bool any: Privacy.any || SystemStatus.recording
    visible: any
    property int secs: 0
    Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.visible && SystemStatus.recording
            onTriggered: root.secs = Math.max(0, Math.round((Date.now() - SystemStatus.recStart) / 1000)) }

    component UseRow: Rectangle {
        id: ur
        property string icon: ""
        property color tint: Theme.warning
        property string title: ""
        property string sub: ""
        property string action: ""
        property bool danger: false
        signal clicked()
        width: root.width; height: 52; radius: Theme.radiusMd
        color: Theme.surfaceHigh
        Rectangle {
            id: dot
            x: Theme.space3; anchors.verticalCenter: parent.verticalCenter; width: 32; height: 32; radius: 16; color: Qt.alpha(ur.tint, 0.2)
            Icon { anchors.centerIn: parent; themeName: ur.icon; size: 16; color: ur.tint; tinted: true }
        }
        Column {
            anchors { left: dot.right; leftMargin: Theme.space3; right: btn.visible ? btn.left : parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            Txt { width: parent.width; text: ur.title; font.weight: Font.DemiBold; elide: Text.ElideRight }
            Txt { width: parent.width; text: ur.sub; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; elide: Text.ElideRight; font.features: { "tnum": 1 } }
        }
        Rectangle {
            id: btn
            visible: ur.action !== ""
            anchors { right: parent.right; rightMargin: Theme.space3; verticalCenter: parent.verticalCenter }
            width: bt.implicitWidth + 28; height: 32; radius: 16
            color: ur.danger ? (bh.hovered ? Qt.darker(Theme.errorFill, 1.12) : Theme.errorFill) : bh.hovered ? Theme.surfaceHighest : Theme.hoverTint
            Behavior on color { ColorAnimation { duration: Motion.fast } }
            Txt { id: bt; anchors.centerIn: parent; width: implicitWidth; text: ur.action; color: ur.danger ? "white" : Theme.textPrimary; font.weight: Font.DemiBold; font.pixelSize: Theme.labelSize + 1 }
            HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: ur.clicked() }
        }
    }

    Txt { width: parent.width; text: "En uso ahora"; color: Theme.textSecondary; font.pixelSize: Theme.labelSize; font.weight: Font.DemiBold }
    UseRow {
        visible: SystemStatus.recording
        icon: "media-record-symbolic"; tint: Theme.error
        title: "Grabando la pantalla"; sub: Math.floor(root.secs / 60) + ":" + String(root.secs % 60).padStart(2, "0")
        action: "Detener"; danger: true
        onClicked: SystemStatus.toggleRecord()
    }
    UseRow {
        visible: Privacy.mic
        icon: SystemStatus.micMuted ? "microphone-disabled-symbolic" : "audio-input-microphone-symbolic"
        title: Privacy.micApps; sub: SystemStatus.micMuted ? "Micrófono silenciado: no te escucha" : "Está usando el micrófono"
        action: SystemStatus.micMuted ? "Activar" : "Silenciar"
        onClicked: SystemStatus.toggleMic()
    }
    UseRow { visible: Privacy.camera; icon: "camera-web-symbolic"; tint: Theme.success; title: Privacy.camApps; sub: "Está usando la cámara" }
    UseRow { visible: Privacy.screen; icon: "video-display-symbolic"; title: "Pantalla compartida"; sub: "Se detiene desde la app que la comparte" }
}
