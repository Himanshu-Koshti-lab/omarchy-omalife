import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons as Commons
import "../engine/Stats.js" as Stats
import "../engine/Words.js" as Words
import "../engine/Schedule.js" as Schedule

// The buddy's panel: today, the streak, your year in squares, settings.
// Opens next to the buddy, follows the Omarchy theme. Escape or a click
// outside closes it.
PanelWindow {
    id: panel

    property var service: null
    property bool showSettings: false
    readonly property var s: service ? service.settings : ({})
    function t(k, a, b) { return service ? service.t(k, a, b) : k }

    readonly property color bg: Commons.Color.popups.background
    readonly property color fg: Commons.Color.popups.text
    readonly property color accent: Commons.Color.accent
    readonly property color muted: Qt.alpha(fg, 0.6)
    readonly property string font: Commons.Style.font.family

    readonly property bool isRight: String(s.corner || "bottom-right").indexOf("right") >= 0
    readonly property bool isBottom: String(s.corner || "bottom-right").indexOf("bottom") >= 0 || s.roll === true
    readonly property real buddyRoom: s.enabled === true ? (service && service.skin ? service.skin.size : 38) * 2 + 16 : 0

    screen: service ? service.targetScreen : null
    visible: false
    color: "transparent"
    WlrLayershell.namespace: "omalife-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusiveZone: 0
    anchors { bottom: isBottom; top: !isBottom; right: isRight; left: !isRight }
    margins {
        right: isRight ? offX : 0
        left: isRight ? 0 : offX
        bottom: isBottom ? buddyRoom : 0
        top: isBottom ? 0 : Math.min(offY + buddyRoom, Math.max(0, screenSize.h - implicitHeight))
    }
    implicitWidth: 640
    // same bounds as the buddy, so the panel never opens off screen
    readonly property var screenSize: service ? service.logicalSize(screen) : ({ w: 4000, h: 4000 })
    readonly property real offX: Math.min(Math.max(0, screenSize.w - implicitWidth), Math.max(0, s.offset ? s.offset.x : 24))
    readonly property real offY: Math.max(0, s.offset ? s.offset.y : 24)
    implicitHeight: frame.height

    function open() { showSettings = false; visible = true; if (service) service.nowTick = Date.now() }
    function openSettings() { open(); showSettings = true }
    function close() { visible = false }
    function toggle() { if (visible) close(); else open() }

    HyprlandFocusGrab {
        windows: [panel]
        active: panel.visible
        onCleared: panel.close()
    }

    readonly property var heat: visible && service ? Stats.heatmap(service.days, service.todayKey, 53) : []
    readonly property var totals: visible && service ? Stats.totals(service.days) : ({ all: 0, daysUsed: 0 })
    readonly property var monthNames: service && service.lang === "pt"
        ? ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]
        : ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    Rectangle {
        id: frame
        width: panel.width
        height: content.implicitHeight + 32
        color: panel.bg
        border.width: 1
        border.color: Commons.Color.popups.border
        focus: panel.visible
        Keys.onEscapePressed: panel.close()

        Column {
            id: content
            x: 16; y: 16
            width: parent.width - 32
            spacing: 16

            // ---------------------------------------------------- header
            Item {
                width: parent.width
                height: 64
                Image {
                    id: face
                    width: 64; height: 64
                    smooth: false
                    source: panel.service ? panel.service.frameUrl(panel.service.mood === "wilting" ? "sad" : panel.service.mood === "thriving" ? "proud" : "idle") : ""
                }
                Column {
                    anchors.left: face.right
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text { textFormat: Text.PlainText;
                        text: panel.service ? panel.service.buddyName : ""
                        color: panel.fg
                        font.family: panel.font
                        font.pixelSize: Commons.Style.font.title + 4
                        font.bold: true
                    }
                    Text { textFormat: Text.PlainText;
                        text: panel.service ? panel.t(panel.service.mood) + (panel.service.paused ? " · " + panel.t("paused") : "") : ""
                        color: panel.muted
                        font.family: panel.font
                        font.pixelSize: Commons.Style.font.body
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 18
                    Stat { big: panel.service ? "🔥 " + panel.service.streak : "0"; small: panel.t("streak") }
                    Stat { big: panel.service ? String(panel.service.best) : "0"; small: panel.t("best") }
                }
            }

            // ---------------------------------------------------- today
            Column {
                width: parent.width
                spacing: 8
                Caption { text: panel.t("today").toUpperCase() }
                Row {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: ["water", "stretch", "move", "eyes"]
                        HabitTile {
                            required property string modelData
                            habit: modelData
                            width: (content.width - 24) / 4
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: 28
                    Text { textFormat: Text.PlainText;
                        anchors.verticalCenter: parent.verticalCenter
                        text: !panel.service ? "" : panel.service.pending ? "⏰ " + panel.t(panel.service.pending.habit) + "!"
                            : panel.service.paused ? panel.t("paused")
                            : panel.service.nextText ? panel.t("next") + ": " + panel.service.nextText : ""
                        color: panel.fg
                        font.family: panel.font
                        font.pixelSize: Commons.Style.font.body
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Btn {
                            text: panel.service && panel.service.paused ? panel.t("resume") : panel.t("pause1h")
                            onClicked: panel.service.pauseFor(panel.service.paused ? 0 : 60)
                        }
                        Btn {
                            text: panel.service && panel.s.enabled === true ? panel.t("hide") : panel.t("show")
                            onClicked: panel.service.setShown(panel.s.enabled !== true)
                        }
                    }
                }
            }

            // ---------------------------------------------------- year
            Column {
                visible: !panel.showSettings
                width: parent.width
                spacing: 6
                Item {
                    width: parent.width
                    height: 14
                    Caption { text: panel.t("year").toUpperCase() }
                    Caption {
                        anchors.right: parent.right
                        text: panel.t("totals", panel.totals.all, panel.totals.daysUsed)
                    }
                }
                // month labels
                Item {
                    width: parent.width
                    height: 12
                    Repeater {
                        model: panel.heat.length
                        Text { textFormat: Text.PlainText;
                            required property int index
                            readonly property var col: panel.heat[index]
                            readonly property int m: col ? Number(col[0].key.slice(5, 7)) - 1 : 0
                            readonly property bool first: index === 0 || (col && Number(panel.heat[index - 1][0].key.slice(5, 7)) - 1 !== m)
                            visible: first && index < panel.heat.length - 2
                            x: index * (heatGrid.cell + heatGrid.gap)
                            text: panel.monthNames[m]
                            color: panel.muted
                            font.family: panel.font
                            font.pixelSize: Commons.Style.font.caption
                        }
                    }
                }
                Row {
                    id: heatGrid
                    readonly property real gap: 2
                    readonly property real cell: Math.floor((content.width - 52 * gap) / 53)
                    spacing: gap
                    Repeater {
                        model: panel.heat
                        Column {
                            required property var modelData
                            spacing: heatGrid.gap
                            Repeater {
                                model: modelData
                                Rectangle {
                                    required property var modelData
                                    width: heatGrid.cell
                                    height: heatGrid.cell
                                    visible: !modelData.future
                                    color: panel.levelColor(modelData.level)
                                    border.width: panel.service && modelData.key === panel.service.todayKey ? 1 : 0
                                    border.color: panel.fg
                                    MouseArea {
                                        id: cellMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                    }
                                    Rectangle {
                                        visible: cellMouse.containsMouse
                                        z: 10
                                        color: panel.bg
                                        border.width: 1
                                        border.color: Qt.alpha(panel.fg, 0.3)
                                        width: tip.implicitWidth + 10
                                        height: tip.implicitHeight + 6
                                        y: -height - 4
                                        x: Math.min(0, -width / 2)
                                        Text { textFormat: Text.PlainText;
                                            id: tip
                                            anchors.centerIn: parent
                                            readonly property var day: panel.service ? panel.service.days[parent.parent.modelData.key] : null
                                            text: parent.parent.modelData.key + (day ? "  ·  " + Stats.doneOf(day) + "/" + Stats.askedOf(day) : "")
                                            color: panel.fg
                                            font.family: panel.font
                                            font.pixelSize: Commons.Style.font.caption
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 3
                    Caption { text: panel.t("less") + " " }
                    Repeater {
                        model: [0, 1, 2, 3, 4]
                        Rectangle {
                            required property int modelData
                            width: 9; height: 9
                            anchors.verticalCenter: parent.verticalCenter
                            color: panel.levelColor(modelData)
                        }
                    }
                    Caption { text: " " + panel.t("more") }
                }
            }

            // ---------------------------------------------------- settings
            Column {
                width: parent.width
                spacing: 8
                Text { textFormat: Text.PlainText;
                    text: (panel.showSettings ? "▾ " : "▸ ") + panel.t("settings")
                    color: panel.fg
                    font.family: panel.font
                    font.pixelSize: Commons.Style.font.body
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.showSettings = !panel.showSettings }
                }
                Column {
                    visible: panel.showSettings
                    width: parent.width
                    spacing: 8
                    Item {
                        width: parent.width
                        height: 58
                        Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: panel.t("buddy"); color: panel.fg; font.family: panel.font; font.pixelSize: Commons.Style.font.body }
                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Repeater {
                                model: panel.service ? panel.service.skinList : []
                                Rectangle {
                                    id: skinTile
                                    required property var modelData
                                    readonly property bool active: modelData.id === panel.s.skin
                                    width: 72; height: 58
                                    color: active ? Qt.alpha(panel.accent, 0.18) : (skm.containsMouse ? Qt.alpha(panel.fg, 0.08) : Qt.alpha(panel.fg, 0.03))
                                    border.width: 1
                                    border.color: active ? panel.accent : Qt.alpha(panel.fg, 0.14)
                                    Image { anchors.horizontalCenter: parent.horizontalCenter; y: 3; width: 38; height: 38; smooth: false; source: skinTile.modelData.thumb }
                                    Text { textFormat: Text.PlainText; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 3; text: skinTile.modelData.name; color: skinTile.active ? panel.accent : panel.muted; font.family: panel.font; font.pixelSize: Commons.Style.font.caption }
                                    MouseArea { id: skm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: panel.service.setSetting("skin", skinTile.modelData.id) }
                                }
                            }
                        }
                    }
                    Repeater {
                        model: ["water", "stretch", "move", "eyes"]
                        HabitSetting { required property string modelData; habit: modelData; width: parent.width }
                    }
                    ChoiceRow {
                        label: panel.t("size")
                        value: panel.s.size
                        options: [{ v: "small", t: panel.t("small") }, { v: "default", t: panel.t("medium") }, { v: "large", t: panel.t("large") }]
                        onPicked: function (v) { panel.service.setSetting("size", v) }
                    }
                    ChoiceRow {
                        label: panel.t("corner")
                        value: panel.s.corner
                        options: [{ v: "top-left", t: "↖" }, { v: "top-right", t: "↗" }, { v: "bottom-left", t: "↙" }, { v: "bottom-right", t: "↘" }]
                        onPicked: function (v) { panel.service.setSetting("corner", v) }
                    }
                    ChoiceRow {
                        label: panel.t("language")
                        value: panel.s.language
                        options: [{ v: "auto", t: "Auto" }, { v: "en", t: "English" }, { v: "pt", t: "Português" }]
                        onPicked: function (v) { panel.service.setSetting("language", v) }
                    }
                    ChoiceRow {
                        label: panel.t("goal")
                        value: panel.s.goal
                        options: [{ v: 50, t: "50%" }, { v: 70, t: "70%" }, { v: 85, t: "85%" }, { v: 100, t: "100%" }]
                        onPicked: function (v) { panel.service.setSetting("goal", v) }
                    }
                    ChoiceRow {
                        label: panel.t("chatter")
                        value: panel.s.chatter === true
                        options: [{ v: true, t: "On" }, { v: false, t: "Off" }]
                        onPicked: function (v) { panel.service.setSetting("chatter", v) }
                    }
                    ChoiceRow {
                        label: panel.t("roll")
                        value: panel.s.roll === true
                        options: [{ v: true, t: "On" }, { v: false, t: "Off" }]
                        onPicked: function (v) { panel.service.setSetting("roll", v) }
                    }
                    ChoiceRow {
                        visible: panel.s.roll === true && Quickshell.screens.length > 1
                        label: panel.t("roamScreens")
                        value: panel.s.roamScreens === true
                        options: [{ v: true, t: "On" }, { v: false, t: "Off" }]
                        onPicked: function (v) { panel.service.setSetting("roamScreens", v) }
                    }
                    ChoiceRow {
                        visible: panel.s.roll === true
                        label: panel.t("climbWindows")
                        value: panel.s.climbWindows === true
                        options: [{ v: true, t: "On" }, { v: false, t: "Off" }]
                        onPicked: function (v) { panel.service.setSetting("climbWindows", v) }
                    }
                    ChoiceRow {
                        label: panel.t("hideFs")
                        value: panel.s.hideFullscreen === true
                        options: [{ v: true, t: "On" }, { v: false, t: "Off" }]
                        onPicked: function (v) { panel.service.setSetting("hideFullscreen", v) }
                    }
                    Caption {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "~/.config/omalife/settings.json · omarchy-shell omalife status"
                    }
                }
            }
        }
    }

    function levelColor(l) {
        if (l <= 0) return Qt.alpha(panel.fg, 0.07)
        return Qt.alpha(panel.accent, [0, 0.28, 0.5, 0.75, 1][l])
    }

    // ---------------------------------------------------------------- kit
    component Caption: Text { textFormat: Text.PlainText;
        color: panel.muted
        font.family: panel.font
        font.pixelSize: Commons.Style.font.caption
        font.letterSpacing: 0.5
    }
    component Stat: Column {
        property string big: ""
        property string small: ""
        Text { textFormat: Text.PlainText; anchors.right: parent.right; text: parent.big; color: panel.fg; font.family: panel.font; font.pixelSize: Commons.Style.font.title + 6; font.bold: true }
        Text { textFormat: Text.PlainText; anchors.right: parent.right; text: parent.small; color: panel.muted; font.family: panel.font; font.pixelSize: Commons.Style.font.caption }
    }
    component Btn: Rectangle {
        id: btn
        property string text: ""
        property bool active: false
        signal clicked()
        implicitWidth: bt.implicitWidth + 18
        implicitHeight: 24
        color: active ? Qt.alpha(panel.accent, 0.22) : (bm.containsMouse ? Qt.alpha(panel.fg, 0.10) : Qt.alpha(panel.fg, 0.04))
        border.width: 1
        border.color: active ? panel.accent : Qt.alpha(panel.fg, bm.containsMouse ? 0.3 : 0.14)
        Text { textFormat: Text.PlainText; id: bt; anchors.centerIn: parent; text: btn.text; color: btn.active ? panel.accent : panel.fg; font.family: panel.font; font.pixelSize: Commons.Style.font.bodySmall }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }
    component HabitTile: Rectangle {
        id: tile
        property string habit: ""
        readonly property bool on: panel.s.habits && panel.s.habits[habit] ? panel.s.habits[habit].on : false
        readonly property bool asking: !!panel.service && !!panel.service.pending && panel.service.pending.habit === habit
        height: 64
        color: asking ? Qt.alpha(panel.accent, 0.15) : Qt.alpha(panel.fg, 0.04)
        border.width: 1
        border.color: asking ? panel.accent : Qt.alpha(panel.fg, 0.12)
        opacity: on ? 1 : 0.45
        Column {
            x: 10; y: 8
            spacing: 2
            Text { textFormat: Text.PlainText; text: panel.t(tile.habit); color: panel.muted; font.family: panel.font; font.pixelSize: Commons.Style.font.caption }
            Text { textFormat: Text.PlainText;
                text: panel.service ? String(panel.service.doneToday(tile.habit)) : "0"
                color: panel.fg
                font.family: panel.font
                font.pixelSize: Commons.Style.font.title + 6
                font.bold: true
            }
        }
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 6
            width: 26; height: 26
            color: plus.containsMouse ? panel.accent : Qt.alpha(panel.fg, 0.08)
            Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: "+"; color: plus.containsMouse ? panel.bg : panel.fg; font.family: panel.font; font.pixelSize: Commons.Style.font.title; font.bold: true }
            MouseArea {
                id: plus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.service.logHabit(tile.habit)
            }
        }
    }
    component HabitSetting: Item {
        id: hs
        property string habit: ""
        readonly property var cfg: panel.s.habits ? panel.s.habits[habit] : null
        height: 26
        Text { textFormat: Text.PlainText;
            anchors.verticalCenter: parent.verticalCenter
            text: panel.t(hs.habit)
            color: panel.fg
            font.family: panel.font
            font.pixelSize: Commons.Style.font.body
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Btn { text: "−"; visible: !!hs.cfg && hs.cfg.on; onClicked: panel.service.setHabit(hs.habit, "every", Math.max(5, hs.cfg.every - 5)) }
            Text { textFormat: Text.PlainText;
                width: 120
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
                text: hs.cfg && hs.cfg.on ? panel.t("every", hs.cfg.every) : panel.t("off")
                color: hs.cfg && hs.cfg.on ? panel.fg : panel.muted
                font.family: panel.font
                font.pixelSize: Commons.Style.font.bodySmall
            }
            Btn { text: "+"; visible: !!hs.cfg && hs.cfg.on; onClicked: panel.service.setHabit(hs.habit, "every", Math.min(240, hs.cfg.every + 5)) }
            Btn { text: hs.cfg && hs.cfg.on ? "On" : "Off"; active: !!hs.cfg && hs.cfg.on; onClicked: panel.service.setHabit(hs.habit, "on", !(hs.cfg && hs.cfg.on)) }
        }
    }
    component ChoiceRow: Item {
        id: cr
        property string label: ""
        property var options: []
        property var value
        signal picked(var v)
        width: parent ? parent.width : 0
        height: 26
        Text { textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: cr.label; color: panel.fg; font.family: panel.font; font.pixelSize: Commons.Style.font.body }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                model: cr.options
                Btn {
                    required property var modelData
                    text: modelData.t
                    active: modelData.v === cr.value
                    onClicked: cr.picked(modelData.v)
                }
            }
        }
    }
}
