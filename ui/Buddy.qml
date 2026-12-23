import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons as Commons
import "../engine/Settings.js" as Settings
import "../engine/Words.js" as Words

// The buddy's own layer-shell window, pinned to a corner. Only the sprite and
// an open speech bubble take input (see `mask`); the rest of the surface is
// transparent and clicks straight through.
PanelWindow {
    id: win

    property var service: null
    readonly property var s: service ? service.settings : ({})
    readonly property var skin: service ? service.skin : null

    readonly property bool isRight: String(s.corner || "bottom-right").indexOf("right") >= 0
    readonly property bool isBottom: String(s.corner || "bottom-right").indexOf("bottom") >= 0

    // Hyprland's own scale (Qt may round it), so art pixels land on device pixels.
    readonly property var hyprMon: screen ? Hyprland.monitorFor(screen) : null
    readonly property real dpr: hyprMon && hyprMon.scale > 0 ? hyprMon.scale : (screen && screen.devicePixelRatio ? screen.devicePixelRatio : 1)
    readonly property real unit: Settings.unit(s.size, dpr)
    readonly property real spriteSize: (skin ? skin.size : 38) * unit
    readonly property bool animate: s.reducedMotion !== true && visible

    readonly property real bubbleWidth: 280
    readonly property real bubbleRoom: 190

    screen: service ? service.targetScreen : null
    visible: !!service && !(s.hideFullscreen === true && service.fullscreen)
    color: "transparent"
    WlrLayershell.namespace: "omalife"
    WlrLayershell.layer: s.layer === "bottom" ? WlrLayer.Bottom : WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusiveZone: 0
    anchors { bottom: isBottom; top: !isBottom; right: isRight; left: !isRight }
    margins {
        right: isRight ? Math.max(0, offX) : 0
        left: isRight ? 0 : Math.max(0, offX)
        bottom: isBottom ? Math.max(0, offY) : 0
        top: isBottom ? 0 : Math.max(0, offY)
    }
    implicitWidth: Math.ceil(Math.max(bubbleWidth + 8, spriteSize + 8))
    implicitHeight: Math.ceil(spriteSize + bubbleRoom)

    // offset from the corner; live while dragging
    property real dragDX: 0
    property real dragDY: 0
    readonly property real offX: (s.offset ? s.offset.x : 24) + dragDX
    readonly property real offY: (s.offset ? s.offset.y : 24) + dragDY

    mask: Region {
        regions: [spriteRegion, bubbleRegion]
    }
    property Region spriteRegion: Region { item: hit }
    property Region bubbleRegion: Region { item: bubble.visible ? bubble : null }

    // ------------------------------------------------------------ pose
    readonly property var pending: service ? service.pending : null
    readonly property int nudges: pending ? pending.nudges : 0
    property bool blinkOn: false
    property bool flip: false
    property int bob: 0

    readonly property bool asleep: !!service && (!service.present || service.quiet) && !pending
    readonly property string pose: {
        if (!service) return "idle"
        if (service.reaction) return service.reaction
        if (pending) return flip ? "call" : Words.frameFor(pending.habit, pending.tip)
        if (asleep) return "sleep"
        if (service.mood === "wilting") return "sad"
        if (service.mood === "tired") return blinkOn ? "blink" : (flip ? "sad" : "idle")
        return blinkOn ? "blink" : "idle"
    }
    // the walk and neck poses look alive mirrored back and forth
    readonly property bool mirrored: (pose === "walk" || pose === "neck") && mirrorOn
    property bool mirrorOn: false

    Timer {
        // blink now and then
        running: win.animate && !win.pending && !win.asleep
        repeat: true
        interval: 2600 + Math.floor(Math.random() * 3200)
        onTriggered: { win.blinkOn = true; unblink.restart(); interval = 2600 + Math.floor(Math.random() * 3200) }
    }
    Timer { id: unblink; interval: 150; onTriggered: win.blinkOn = false }
    Timer {
        // alternate poses: calling waves, a tired buddy droops now and then
        running: win.visible && (!!win.pending || (win.service && win.service.mood === "tired"))
        repeat: true
        interval: win.pending ? (win.nudges >= 2 ? 450 : win.nudges === 1 ? 650 : 900) : 2400
        onTriggered: win.flip = !win.flip
    }
    Timer {
        running: win.animate && (win.pose === "walk" || win.pose === "neck")
        repeat: true
        interval: win.pose === "walk" ? 420 : 1500
        onTriggered: win.mirrorOn = !win.mirrorOn
    }
    Timer {
        // breathing when calm, hopping when calling; whole art pixels only
        running: win.animate && !win.asleep && win.service && win.service.present
        repeat: true
        interval: win.pending ? 330 : 1100
        onTriggered: win.bob = win.bob ? 0 : 1
    }
    onPendingChanged: if (!pending) { flip = false; bob = 0 }

    // ------------------------------------------------------------ sprite
    Item {
        id: spriteBox
        width: win.spriteSize
        height: win.spriteSize
        x: win.isRight ? win.width - width : 0
        y: win.isBottom ? win.height - height : 0

        Image {
            id: sprite
            anchors.horizontalCenter: parent.horizontalCenter
            y: -win.bob * win.unit * (win.pending ? 2 : 1)
            width: win.spriteSize
            height: win.spriteSize
            source: win.service ? win.service.frameUrl(win.pose) : ""
            smooth: false
            mipmap: false
            cache: true
            mirror: win.mirrored
            opacity: win.service && win.service.paused && !win.pending ? 0.6 : 1
            transform: Rotation {
                id: shakeRot
                origin.x: sprite.width / 2
                origin.y: sprite.height
                angle: 0
            }
        }

        // nudges get more insistent: a little shake
        SequentialAnimation {
            id: shake
            running: false
            loops: 2
            NumberAnimation { target: shakeRot; property: "angle"; to: -6; duration: 70 }
            NumberAnimation { target: shakeRot; property: "angle"; to: 6; duration: 110 }
            NumberAnimation { target: shakeRot; property: "angle"; to: 0; duration: 70 }
        }
        Connections {
            target: win
            function onNudgesChanged() { if (win.nudges > 0 && win.animate) shake.restart() }
        }

        // Zz while the buddy sleeps
        Repeater {
            model: 3
            Text { textFormat: Text.PlainText;
                id: zee
                required property int index
                text: "z"
                color: win.skin && win.skin.tint ? win.skin.tint : Commons.Color.accent
                font.family: Commons.Style.font.family
                font.bold: true
                font.pixelSize: Math.round(win.unit * (4 + index * 1.5))
                x: (win.isRight ? spriteBox.width * 0.62 : spriteBox.width * 0.62) + index * win.unit * 3
                y: spriteBox.height * 0.35 - index * win.unit * 5 - zrise
                opacity: win.asleep && win.visible ? zfade : 0
                property real zrise: 0
                property real zfade: 0
                SequentialAnimation on zrise {
                    running: win.asleep && win.animate
                    loops: Animation.Infinite
                    PauseAnimation { duration: zee.index * 700 }
                    NumberAnimation { from: 0; to: win.unit * 6; duration: 2100 }
                }
                SequentialAnimation on zfade {
                    running: win.asleep && win.animate
                    loops: Animation.Infinite
                    PauseAnimation { duration: zee.index * 700 }
                    NumberAnimation { from: 0; to: 0.9; duration: 500 }
                    NumberAnimation { from: 0.9; to: 0; duration: 1600 }
                }
            }
        }

        // The pointer target: the sprite's square, slightly inset.
        Item {
            id: hit
            x: win.spriteSize * 0.12
            y: win.spriteSize * 0.12
            width: win.spriteSize * 0.76
            height: win.spriteSize * 0.86
            MouseArea {
                id: ma
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                property point start
                property bool moved: false
                QtObject { id: drag; property bool active: false }
                onPressed: function (e) {
                    start = mapToGlobal(e.x, e.y)
                    moved = false
                }
                onPositionChanged: function (e) {
                    if (!(pressedButtons & Qt.LeftButton)) return
                    var g = mapToGlobal(e.x, e.y)
                    var dx = g.x - start.x, dy = g.y - start.y
                    if (!moved && Math.abs(dx) + Math.abs(dy) < 6) return
                    moved = true
                    drag.active = true
                    win.dragDX = win.isRight ? -dx : dx
                    win.dragDY = win.isBottom ? -dy : dy
                }
                onReleased: function (e) {
                    if (drag.active) {
                        drag.active = false
                        var o = { x: Math.max(0, Math.round(win.offX)), y: Math.max(0, Math.round(win.offY)) }
                        win.dragDX = 0; win.dragDY = 0
                        win.service.setOffset(o)
                        return
                    }
                    if (e.button === Qt.RightButton) win.service.poke()
                    else if (win.pending) win.service.showPending()
                    else win.service.togglePanel()
                }
            }
        }
    }

    // ------------------------------------------------------------ bubble
    Bubble {
        id: bubble
        service: win.service
        talk: win.service ? win.service.talk : null
        visible: !!talk && win.visible
        width: win.bubbleWidth
        x: win.isRight ? Math.max(0, win.width - width - win.spriteSize * 0.25) : Math.min(win.spriteSize * 0.25, win.width - width)
        y: win.isBottom ? win.height - win.spriteSize - height - 6 : win.spriteSize + 6
        tailRight: win.isRight
        tailDown: win.isBottom
    }
}
