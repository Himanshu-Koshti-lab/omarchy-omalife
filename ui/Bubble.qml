import QtQuick
import qs.Commons as Commons

// The speech bubble. A remark is just text; a call ("ask") adds the stretch
// to do, if any, and Done / Later / Skip. Colors follow the Omarchy theme.
Item {
    id: bubble

    property var service: null
    property var talk: null
    property bool tailRight: true
    property bool tailDown: true

    readonly property color bg: Commons.Color.popups.background
    readonly property color fg: Commons.Color.popups.text
    readonly property color accent: Commons.Color.accent
    readonly property color edge: talk && talk.ask ? accent : Qt.alpha(fg, 0.35)
    readonly property string font: Commons.Style.font.family
    readonly property int tail: 8

    implicitHeight: box.height + tail
    height: implicitHeight

    // pop in
    scale: visible ? 1 : 0.85
    opacity: visible ? 1 : 0
    transformOrigin: tailRight ? (tailDown ? Item.BottomRight : Item.TopRight) : (tailDown ? Item.BottomLeft : Item.TopLeft)
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

    Rectangle {
        id: box
        y: bubble.tailDown ? 0 : bubble.tail
        width: bubble.width
        height: col.implicitHeight + 20
        color: bubble.bg
        border.width: bubble.talk && bubble.talk.ask ? 2 : 1
        border.color: bubble.edge

        Column {
            id: col
            x: 12
            y: 10
            width: box.width - 24
            spacing: 6

            Text { textFormat: Text.PlainText;
                width: parent.width
                text: bubble.talk ? bubble.talk.text : ""
                color: bubble.fg
                font.family: bubble.font
                font.pixelSize: Commons.Style.font.body + 1
                font.bold: !!bubble.talk && bubble.talk.ask
                wrapMode: Text.WordWrap
            }
            Text { textFormat: Text.PlainText;
                width: parent.width
                visible: text !== ""
                text: bubble.talk ? (bubble.talk.sub || "") : ""
                color: Qt.alpha(bubble.fg, 0.75)
                font.family: bubble.font
                font.pixelSize: Commons.Style.font.bodySmall
                wrapMode: Text.WordWrap
            }
            Row {
                visible: !!bubble.talk && bubble.talk.ask
                spacing: 6
                topPadding: 2
                Btn { label: bubble.service ? "✓ " + bubble.service.t("done") : "Done"; primary: true; onClicked: bubble.service.answer("done") }
                Btn { label: bubble.service ? bubble.service.t("later") : "Later"; onClicked: bubble.service.answer("later") }
                Btn { label: bubble.service ? bubble.service.t("skip") : "Skip"; quiet: true; onClicked: bubble.service.answer("skip") }
            }
        }
    }

    // tail toward the buddy
    Canvas {
        id: tailShape
        width: bubble.tail * 2
        height: bubble.tail + 2
        x: bubble.tailRight ? bubble.width - width - 18 : 18
        y: bubble.tailDown ? box.height - 1 : 0
        onPaint: {
            var c = getContext("2d")
            c.reset()
            c.fillStyle = bubble.bg
            c.strokeStyle = bubble.edge
            c.lineWidth = bubble.talk && bubble.talk.ask ? 2 : 1
            c.beginPath()
            if (bubble.tailDown) { c.moveTo(0, 0); c.lineTo(width / 2, height - 1); c.lineTo(width, 0) }
            else { c.moveTo(0, height); c.lineTo(width / 2, 1); c.lineTo(width, height) }
            c.fill()
            c.stroke()
            // hide the box border where the tail joins
            c.fillRect(c.lineWidth, bubble.tailDown ? 0 : height - 2, width - 2 * c.lineWidth, 2)
        }
        Connections {
            target: bubble
            function onEdgeChanged() { tailShape.requestPaint() }
            function onBgChanged() { tailShape.requestPaint() }
            function onTailDownChanged() { tailShape.requestPaint() }
        }
    }

    component Btn: Rectangle {
        id: btn
        property string label: ""
        property bool primary: false
        property bool quiet: false
        signal clicked()
        implicitWidth: t.implicitWidth + 20
        implicitHeight: 26
        color: primary ? (m.containsMouse ? Qt.lighter(bubble.accent, 1.15) : bubble.accent)
                       : (m.containsMouse ? Qt.alpha(bubble.fg, 0.12) : Qt.alpha(bubble.fg, 0.05))
        border.width: primary ? 0 : 1
        border.color: Qt.alpha(bubble.fg, quiet ? 0.12 : 0.25)
        Text { textFormat: Text.PlainText;
            id: t
            anchors.centerIn: parent
            text: btn.label
            color: btn.primary ? bubble.bg : Qt.alpha(bubble.fg, btn.quiet ? 0.6 : 0.95)
            font.family: bubble.font
            font.pixelSize: Commons.Style.font.bodySmall
            font.bold: btn.primary
        }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }
}
