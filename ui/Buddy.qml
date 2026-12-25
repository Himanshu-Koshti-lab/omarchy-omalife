import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons as Commons
import "../core"
import "../engine/Air.js" as Air
import "../engine/Ledges.js" as Ledges
import "../engine/Path.js" as Path
import "../engine/Settings.js" as Settings
import "../engine/Skin.js" as Skin
import "../engine/Words.js" as Words

// The buddy's own layer-shell window, pinned to a corner. Only the sprite and
// an open speech bubble take input (see `mask`); the rest of the surface is
// transparent and clicks straight through.
PanelWindow {
    id: win

    property var service: null
    readonly property var s: service ? service.settings : ({})
    readonly property var skin: service ? service.skin : null

    // Roaming: the window covers the screen and the sprite moves inside it.
    readonly property bool roam: s.roll === true
    readonly property bool cornerRight: String(s.corner || "bottom-right").indexOf("right") >= 0
    readonly property bool isRight: roam ? spriteBox.x + spriteSize / 2 > width / 2 : cornerRight
    readonly property bool isBottom: roam || String(s.corner || "bottom-right").indexOf("bottom") >= 0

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
    anchors { bottom: isBottom; top: roam || !isBottom; right: roam || isRight; left: roam || !isRight }
    margins {
        right: !roam && isRight ? Math.max(0, offX) : 0
        left: roam || isRight ? 0 : Math.max(0, offX)
        bottom: 0 // stands on the screen edge
        top: isBottom ? 0 : Math.max(0, offY)
    }
    implicitWidth: Math.ceil(Math.max(bubbleWidth + 8, spriteSize + 8))
    implicitHeight: Math.ceil(spriteSize + bubbleRoom)

    // offset from the corner; live while dragging (at the bottom only sideways)
    property real dragDX: 0
    property real dragDY: 0
    // kept on screen: an offset saved on a wider monitor (or another layout)
    // would otherwise push the buddy out of sight
    readonly property var screenSize: service ? service.logicalSize(screen) : ({ w: 4000, h: 4000 })
    readonly property real roomX: Math.max(0, screenSize.w - implicitWidth)
    readonly property real roomY: Math.max(0, screenSize.h - implicitHeight)
    readonly property real offX: Math.min(roomX, Math.max(0, (s.offset ? s.offset.x : 24) + dragDX))
    readonly property real offY: Math.min(roomY, Math.max(0, (s.offset ? s.offset.y : 24) + dragDY))

    mask: Region {
        regions: [spriteRegion, bubbleRegion]
    }
    property Region spriteRegion: Region {
        // spelled out: an item region does not follow its parent moving
        x: Math.floor(spriteBox.x + hit.x)
        y: Math.floor(spriteBox.y + hit.y)
        width: Math.ceil(hit.width)
        height: Math.ceil(hit.height)
    }
    property Region bubbleRegion: Region { item: bubble.visible ? bubble : null }

    // ------------------------------------------------------------ roaming
    // Rest a random while, then roll or walk somewhere else: along the bottom,
    // or up the left or right wall. Anything that needs the buddy still (a
    // question, a remark, the pointer, sleep) stops it where it is.
    property real path: -1             // place on the path (engine/Path.js); -1 = not placed yet
    property real turnFrom: 0          // where this roll began, so it starts upright
    property bool stepOn: false
    property bool goingRight: false    // along the path: the way it faces while walking
    readonly property real maxX: Math.max(0, width - spriteSize)
    readonly property real maxY: Math.max(0, height - spriteSize)
    readonly property real home: maxY + (cornerRight ? maxX : 0)
    // whole art pixels: crisp, and far fewer repaints
    readonly property var spot: held || airborne ? { x: airX, y: airY, angle: 0 }
        : perchId ? { x: perchWX + perchX, y: perchWY - spriteSize, angle: 0 }
        : Path.place(path < 0 ? home : Math.round(path / unit) * unit, maxX, maxY)
    readonly property bool canRoam: roam && animate && !!service && !service.talk && !pending && !asleep
        && !service.reaction && !service.paused && !service.panelOpen && !ma.containsMouse && !ma.pressed
    // A trip to another screen: walk to the "edge", go "out" of sight, "switch"
    // the window over, come "in" on the other side. "" = not on a trip.
    property string leg: ""
    property string tripTo: ""
    property string tripDir: ""
    property var tripWay: null
    property real outX: 0              // how far past the edge it is
    property real outY: 0
    readonly property real foot: 2 * unit
    readonly property bool rolling: rollAnim.running
    readonly property bool walking: walkAnim.running || outAnim.running || ledgeAnim.running
    readonly property bool rolls: !skin || skin.rolls !== false
    readonly property bool tumbling: rolling || airborne && thrown && rolls
    readonly property real turn: airborne ? airTurn : (path - turnFrom) / (spriteSize * 0.33) * 180 / Math.PI
    readonly property int rollFrames: skin && skin.roll ? skin.roll.length : 0
    // Standing still: a loop of its own, or the idle pose breathing and blinking.
    readonly property int restFrames: skin && skin.rest ? skin.rest.length : 0
    readonly property bool resting: (pose === "idle" || pose === "blink") && restFrames > 0
    property int restFrame: 0
    // Walk frames follow the ground covered, not a clock: planted feet stay put.
    readonly property int stepFrames: skin && skin.steps ? skin.steps.length : 0
    readonly property bool stepping: pose === "walk" && stepFrames > 0
    readonly property real along: (perchId ? perchX : path) + (tripWay ? outBy * spriteSize * Path.heading(tripWay) : 0)
    property int stepInPlace: 0
    readonly property int stepFrame: !stepping ? 0 : !walking ? stepInPlace
        : Skin.stepIndex(Math.round(along / unit) * (goingRight ? 1 : -1), skin.stride, stepFrames)

    function setOff() {
        if (!canRoam || maxX < 1 || maxY < 1 || airborne) return
        if (perchId) { roamLedge(); return }
        var from = path < 0 ? home : path
        var others = service.roamTargets()
        if (others.length && Math.random() < 0.2) {
            var pick = others[Math.floor(Math.random() * others.length)]
            tripTo = pick.name
            tripDir = pick.dir
            tripWay = Path.leave(pick.dir, from, maxX, maxY, foot, Math.random)
            leg = "edge"
            walk(from, tripWay.edge)
            return
        }
        if (ledges.length && Path.side(from, maxX, maxY) === "floor" && Math.random() < 0.35) {
            // walk up close, then jump
            var goal = ledges[Math.floor(Math.random() * ledges.length)]
            var span = goal.spans[Math.floor(Math.random() * goal.spans.length)]
            jumpTo = goal.id
            jumpX = Ledges.spotOn(span, spriteSize, Math.random) - spriteSize / 2 - goal.x
            var away = (60 + Math.random() * 140) * (Math.random() < 0.5 ? -1 : 1)
            leg = "jump"
            walk(from, maxY + Path.clamp(goal.x + jumpX + away, 0, maxX))
            return
        }
        stroll(from)
    }
    function stroll(from) {
        var go = Path.next(from, maxX, maxY, 2 * Math.PI * spriteSize * 0.33, Math.random)
        if (go.mode === "walk" || !rolls) { walk(from, go.to); return }
        turnFrom = from
        rollAnim.from = from
        rollAnim.to = go.to
        rollAnim.easing.type = Easing.InOutSine
        rollAnim.duration = Math.max(1, Math.abs(go.to - from) / 150 * 1000)
        rollAnim.start()
    }
    function walk(from, to) {
        goingRight = to > from
        walkAnim.from = from
        walkAnim.to = to
        walkAnim.easing.type = Easing.Linear
        walkAnim.duration = Math.max(1, Math.abs(to - from) / 70 * 1000)
        walkAnim.start()
    }
    function slide(from, to) {
        goingRight = Path.heading(tripWay) > 0
        outAnim.from = from
        outAnim.to = to
        outAnim.duration = spriteSize / 70 * 1000
        outAnim.start()
    }
    property real outBy: 0             // 0 = on screen, 1 = just out of sight, -1 = about to come in
    onOutByChanged: {
        outX = tripWay ? tripWay.dx * outBy * spriteSize : 0
        outY = tripWay ? tripWay.dy * outBy * spriteSize : 0
    }
    function arrive() {
        path = Path.enter(tripDir, tripWay.left, maxX, maxY, foot)
        leg = "in"
        if (!canRoam) { halt(); goToBed(); return }
        outBy = -1
        slide(-1, 0)
    }
    function halt() {
        rollAnim.stop()
        walkAnim.stop()
        outAnim.stop()
        ledgeAnim.stop()
        if (leg === "switch") return   // out of sight between screens: arrive() finishes it
        leg = ""
        outBy = 0
    }
    function goHome() { halt(); held = false; airborne = false; perchId = ""; path = -1 }

    // ---- on top of windows
    property var ledges: []            // window tops with room to stand on, see engine/Ledges.js
    property string perchId: ""        // the window it stands on; "" = none
    property real perchWX: 0           // that window's top left, followed as it moves
    property real perchWY: 0
    property real perchX: 0            // where on it, from its left edge
    property string jumpTo: ""
    property real jumpX: 0
    property double movedAt: 0         // when the window under it last moved
    property bool ledgeFast: false
    Clients { id: clients; onUpdated: win.follow() }
    function look() {
        if (s.climbWindows !== true || !hyprMon || !screen) { ledges = []; return }
        var ipc = hyprMon.lastIpcObject
        var room = ipc && ipc.reserved ? ipc.reserved : [0, screen.height - height, 0, 0]
        ledges = Ledges.find(clients.list, {
            x: screen.x + room[0], y: screen.y + room[1], width: width, height: height,
            workspace: hyprMon.activeWorkspace ? hyprMon.activeWorkspace.id : -1, monitor: hyprMon.id
        }, spriteSize)
    }
    function follow() {
        look()
        ledgeFast = Date.now() - movedAt < 1000
        if (!perchId) return
        var on = Ledges.byId(ledges, perchId)
        if (on && (on.x !== perchWX || on.y !== perchWY)) {
            perchWX = on.x
            perchWY = on.y
            movedAt = Date.now()
            ledgeFast = true
        }
        // closed, minimised, covered, or another workspace: nothing to stand on
        if (!Ledges.spanAt(on, perchWX + perchX + spriteSize / 2)) launch(0, 0, false, "")
    }
    // Hyprland does not announce a window being dragged, so ask, but only while it matters.
    Timer {
        running: win.roam && win.visible && win.s.climbWindows === true && (win.perchId !== "" || win.airborne || win.held || win.leg === "jump")
        repeat: true
        interval: win.ledgeFast ? 30 : win.asleep ? 500 : 150
        onTriggered: clients.refresh()
    }
    function roamLedge() {
        var on = Ledges.byId(ledges, perchId)
        var span = Ledges.spanAt(on, perchWX + perchX + spriteSize / 2)
        if (!span) { launch(0, 0, false, ""); return }
        var others = ledges.filter(function (l) { return l.id !== win.perchId })
        var dice = Math.random()
        if (dice < 0.3) {
            // down over the nearer end
            var x = perchWX + perchX + spriteSize / 2
            leg = x - span[0] < span[1] - x ? "offLeft" : "offRight"
            walkLedge((leg === "offLeft" ? span[0] : span[1]) - spriteSize / 2 - perchWX)
        } else if (dice < 0.5 && others.length) {
            var goal = others[Math.floor(Math.random() * others.length)]
            jumpTo = goal.id
            jumpX = Ledges.spotOn(goal.spans[0], spriteSize, Math.random) - spriteSize / 2 - goal.x
            jumpUp()
        } else walkLedge(Ledges.spotOn(span, spriteSize, Math.random) - spriteSize / 2 - perchWX)
    }
    function walkLedge(to) {
        goingRight = to > perchX
        ledgeAnim.from = perchX
        ledgeAnim.to = to
        ledgeAnim.duration = Math.max(1, Math.abs(to - perchX) / 70 * 1000)
        ledgeAnim.start()
    }
    function jumpUp() {
        leg = ""
        var goal = Ledges.byId(ledges, jumpTo)
        if (!goal || !Ledges.spanAt(goal, goal.x + jumpX + spriteSize / 2)) return   // moved away meanwhile
        var v = Air.jump(spot.x, spot.y, goal.x + jumpX, goal.y - spriteSize)
        launch(v.vx, v.vy, false, perchId)
    }
    NumberAnimation { id: ledgeAnim; target: win; property: "perchX"; easing.type: Easing.Linear
        onFinished: {
            var way = win.leg
            win.leg = ""
            if (way === "offLeft") win.launch(-90, 0, false, win.perchId)
            else if (way === "offRight") win.launch(90, 0, false, win.perchId)
        }
    }

    // ---- in the air: jumping, falling, thrown (engine/Air.js)
    property bool held: false          // in the pointer's hand
    property bool airborne: false
    property bool thrown: false        // tumbles, and rolls on after landing
    property real airX: 0
    property real airY: 0
    property real airVX: 0
    property real airVY: 0
    property real airTurn: 0
    property string airThrough: ""     // a window top to fall past
    function launch(vx, vy, tumble, through) {
        halt()
        var from = spot
        airX = Path.clamp(from.x, 0, maxX)
        airY = Path.clamp(from.y, 0, maxY)
        airVX = vx
        airVY = vy
        airTurn = 0
        thrown = tumble
        airThrough = through
        perchId = ""
        held = false
        if (animate) airborne = true
        else path = maxY + airX        // reduced motion, or hidden: just be there
    }
    FrameAnimation {
        running: win.airborne && win.visible
        onTriggered: {
            var m = Air.step({ x: win.airX, y: win.airY, vx: win.airVX, vy: win.airVY }, frameTime, win.maxX, win.maxY, win.spriteSize, win.ledges, win.airThrough)
            win.airTurn += (m.x - win.airX) / (win.spriteSize * 0.33) * 180 / Math.PI
            win.airX = m.x
            win.airY = m.y
            win.airVX = m.vx
            win.airVY = m.vy
            if (m.landed) win.land(m.landed)
        }
    }
    function land(where) {
        if (where !== "floor") {
            var on = Ledges.byId(ledges, where)
            perchWX = on.x
            perchWY = on.y
            perchX = airX - on.x
            perchId = where
            airborne = false
            return
        }
        path = maxY + airX
        airborne = false
        if (thrown && animate && Math.abs(airVX) > 60) {
            // roll (or slide) on until the speed is gone, ending on its feet
            var to = maxY + Path.clamp(airX + Air.slide(airVX), 0, maxX)
            var anim = rolls ? rollAnim : walkAnim
            turnFrom = to
            goingRight = to > path
            anim.from = path
            anim.to = to
            anim.easing.type = Easing.OutQuad
            anim.duration = Math.max(1, 2 * Math.abs(to - path) / Math.abs(airVX) * 1000)
            anim.start()
        }
    }
    // Let go of: it falls, flies, or stays on a wall it was gently put against.
    function release(vx, vy) {
        var wall = airX <= 12 || airX >= maxX - 12
        if (!animate) path = Path.nearest(airX, airY, maxX, maxY)
        else if (wall && Math.abs(vx) + Math.abs(vy) < 150 && airY < maxY - spriteSize / 2) path = airX <= 12 ? airY : 2 * maxY + maxX - airY
        else { launch(vx, vy, Math.abs(vx) > 200, ""); return }
        held = false
    }

    // ---- bed is on the floor (or a window), not on a wall
    function goToBed() {
        if (!asleep || !roam || path < 0 || perchId || airborne || held || leg !== "" || walking) return
        var at = Path.side(path, maxX, maxY)
        if (at === "floor") return
        var bed = maxY + (at === "left" ? Math.min(spriteSize, maxX) : Math.max(0, maxX - spriteSize))
        if (animate) walk(path, bed)
        else path = bed
    }
    // later, so whatever falling asleep interrupts has stopped first
    onAsleepChanged: if (asleep) Qt.callLater(goToBed)
    onCanRoamChanged: if (!canRoam) halt()
    onRoamChanged: goHome()
    // another screen or size: the old place means nothing there
    onMaxXChanged: goHome()
    onMaxYChanged: goHome()
    NumberAnimation { id: rollAnim; target: win; property: "path"; easing.type: Easing.InOutSine }
    NumberAnimation { id: walkAnim; target: win; property: "path"; easing.type: Easing.Linear
        onFinished: {
            if (win.leg === "edge") { win.leg = "out"; win.slide(0, 1) }
            else if (win.leg === "jump") win.jumpUp()
        }
    }
    NumberAnimation { id: outAnim; target: win; property: "outBy"; easing.type: Easing.Linear
        onFinished: {
            if (win.leg === "out") {
                win.leg = "switch"
                win.service.roamScreen = win.tripTo
                switchTimer.start()
            } else if (win.leg === "in") {
                win.leg = ""
                win.outBy = 0
                win.stroll(win.path)
            }
        }
    }
    // the window needs a moment to appear and take the other screen's size
    Timer { id: switchTimer; interval: 400; onTriggered: win.arrive() }
    Timer {
        id: restTimer
        running: win.canRoam && !win.rolling && !win.walking && win.leg === "" && !win.airborne && !win.held
        repeat: true
        interval: 3000
        onRunningChanged: if (!running) interval = Path.rest(Math.random)
        onTriggered: { if (win.s.climbWindows === true) clients.refresh(); thinkTimer.start() }
    }
    // a moment for Hyprland to say where the windows are
    Timer { id: thinkTimer; interval: 200; onTriggered: { win.look(); win.setOff() } }
    Timer {
        // footsteps of a skin with a single walk pose
        running: win.walking && !win.stepFrames
        repeat: true
        interval: 240
        onTriggered: win.stepOn = !win.stepOn
    }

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
        if (held) return "alert"
        if (airborne) return "cheer"
        if (walking) return "walk"
        if (asleep) return "sleep"
        if (service.mood === "wilting") return "sad"
        if (service.mood === "tired") return blinkOn ? "blink" : (flip ? "sad" : "idle")
        return blinkOn ? "blink" : "idle"
    }
    // the neck pose, and a single walk pose, look alive mirrored back and forth
    readonly property bool mirrored: stepping ? walking && goingRight : walking ? stepOn : (pose === "walk" || pose === "neck") && mirrorOn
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
        running: win.animate && !win.walking && !win.stepping && (win.pose === "walk" || win.pose === "neck")
        repeat: true
        interval: win.pose === "walk" ? 420 : 1500
        onTriggered: win.mirrorOn = !win.mirrorOn
    }
    Timer {
        running: win.animate && win.resting
        repeat: true
        interval: 200
        onTriggered: win.restFrame = (win.restFrame + 1) % win.restFrames
    }
    Timer {
        // asking for a walk: steps on the spot
        running: win.animate && !win.walking && win.stepping
        repeat: true
        // a little slower than walking off
        interval: win.stepping ? Math.round(1000 * win.unit * win.skin.stride / win.stepFrames / 45) : 800
        onTriggered: win.stepInPlace = (win.stepInPlace + 1) % win.stepFrames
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
        visible: win.leg !== "switch"
        x: win.roam ? win.spot.x + win.outX : win.cornerRight ? win.width - width : 0
        y: win.roam ? win.spot.y + win.outY : win.isBottom ? win.height - height : 0

        // turned so the feet are on the wall it is walking on
        Item {
            id: stand
            anchors.fill: parent
            rotation: win.roam ? win.spot.angle : 0
            Behavior on rotation { enabled: win.animate; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Image {
                id: sprite
                anchors.horizontalCenter: parent.horizontalCenter
                // calls hop up; breathing at the bottom sinks, so the feet never leave the edge
                // empty art rows under the feet go past the screen edge
                y: (win.isBottom ? (win.skin ? win.skin.ground : 0) * win.unit : 0)
                    + (win.tumbling || win.airborne || win.held || win.stepping || win.resting ? 0 : win.walking ? (win.stepOn ? -win.unit : 0)
                    : win.bob * win.unit * (win.pending ? -2 : win.isBottom ? 1 : -1))
                width: win.spriteSize
                height: win.spriteSize
                source: !win.service ? ""
                    : win.tumbling && win.rollFrames ? win.service.rollUrl(Skin.rollIndex(win.turn, win.rollFrames))
                    : win.stepping ? win.service.stepUrl(win.stepFrame)
                    : win.resting ? win.service.restUrl(win.restFrame)
                    : win.service.frameUrl(win.pose)
                // a skin without roll frames tumbles its normal pose
                rotation: win.tumbling && !win.rollFrames ? Math.round(win.turn / 45) * 45 : 0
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
                opacity: win.asleep && !win.walking && win.visible ? zfade : 0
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
                property real grabX: 0
                property real grabY: 0
                property var trail: []
                QtObject { id: drag; property bool active: false }
                onPressed: function (e) {
                    start = mapToGlobal(e.x, e.y)
                    moved = false
                    grabX = spriteBox.x
                    grabY = spriteBox.y
                }
                onPositionChanged: function (e) {
                    if (!(pressedButtons & Qt.LeftButton)) return
                    var g = mapToGlobal(e.x, e.y)
                    var dx = g.x - start.x, dy = g.y - start.y
                    if (!moved && Math.abs(dx) + Math.abs(dy) < 6) return
                    if (win.roam) {
                        if (!moved) {
                            // picked up, wherever it has got to since the press
                            grabX = spriteBox.x - dx
                            grabY = spriteBox.y - dy
                            trail = []
                            win.halt()
                            win.airborne = false
                            win.perchId = ""
                            win.held = true
                        }
                        moved = true
                        drag.active = true
                        win.airX = Path.clamp(grabX + dx, 0, win.maxX)
                        win.airY = Path.clamp(grabY + dy, 0, win.maxY)
                        trail = trail.slice(-15).concat([{ t: Date.now(), x: g.x, y: g.y }])
                        return
                    }
                    moved = true
                    drag.active = true
                    win.dragDX = win.isRight ? -dx : dx
                    win.dragDY = win.isBottom ? 0 : dy
                }
                onCanceled: { drag.active = false; if (win.held) win.release(0, 0) }
                onReleased: function (e) {
                    if (drag.active) {
                        drag.active = false
                        if (win.roam) {
                            if (!win.held) return
                            var v = Air.speed(trail, Date.now())
                            win.release(v.vx, v.vy)
                            return
                        }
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
        x: win.isRight ? Math.max(0, spriteBox.x + win.spriteSize * 0.75 - width)
            : Math.min(spriteBox.x + win.spriteSize * 0.25, win.width - width)
        // above the buddy, unless it is too far up a wall
        readonly property bool above: win.isBottom && (!win.roam || spriteBox.y >= height + 6)
        y: above ? spriteBox.y - height - 6 : spriteBox.y + win.spriteSize + 6
        tailRight: win.isRight
        tailDown: above
    }
}
