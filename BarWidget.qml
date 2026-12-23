import QtQuick
import QtQuick.Window
import Quickshell
import qs.Ui as Ui
import qs.Commons as Commons
import "core"

// The buddy's face in the bar, with the streak. Click opens the panel,
// middle-click shows or hides the buddy. While a break is asked for, the face
// waves and the icon takes the active color.
Ui.BarWidget {
    id: root
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight

    Ui.WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: " "
        labelVisible: false
        active: Bridge.pending !== ""
        fixedWidth: root.vertical ? -1 : face.width + (streakText.visible ? streakText.implicitWidth + 6 : 0) + 14
        fixedHeight: root.vertical ? Commons.Style.bar.iconSlot : -1
        tooltipText: Bridge.tooltip || "OmaLife"
        onPressed: function (b) {
            if (b === Qt.MiddleButton) Bridge.actionRequested("toggle")
            else if (b === Qt.RightButton && Bridge.pending !== "") Bridge.actionRequested("done")
            else Bridge.panelRequested()
        }

        Row {
            anchors.centerIn: parent
            spacing: 6
            scale: button.pressScale
            Item {
                id: face
                readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1
                // whole device pixels per art pixel, about the size of a bar icon
                readonly property real u: Math.max(1, Math.round((Commons.Style.bar.iconCanvas + 4) / 38 * 2 * dpr) / 2) / dpr
                width: Math.round(38 * u)
                height: Math.round(38 * u)
                anchors.verticalCenter: parent.verticalCenter
                opacity: Bridge.shown ? 1 : 0.5
                Image {
                    anchors.fill: parent
                    source: Bridge.iconSource
                    smooth: true
                    mipmap: true
                    SequentialAnimation on y {
                        running: Bridge.pending !== ""
                        loops: Animation.Infinite
                        NumberAnimation { to: -2; duration: 260 }
                        NumberAnimation { to: 0; duration: 260 }
                        onStopped: parent.y = 0
                    }
                }
            }
            Text { textFormat: Text.PlainText;
                id: streakText
                visible: Bridge.streak > 0 && !root.vertical
                anchors.verticalCenter: parent.verticalCenter
                text: Bridge.streak
                color: button.foreground
                font.family: button.fontFamily
                font.pixelSize: Commons.Style.font.body
            }
        }
    }
}
