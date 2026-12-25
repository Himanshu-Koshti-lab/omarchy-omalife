import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons as Commons
import "core"
import "ui"
import "engine/Settings.js" as Settings
import "engine/Schedule.js" as Schedule
import "engine/Stats.js" as Stats
import "engine/Words.js" as Words
import "engine/Skin.js" as Skin
import "engine/Path.js" as Path

// OmaLife: a pixel buddy in the corner of the screen that reminds you to
// drink water, stretch and move, and keeps score of how well you looked
// after yourself. Runs inside the shared omarchy-shell process: one timer a
// minute, no network, no extra processes.
Item {
    id: root

    property var shell: null
    property var manifest: null
    readonly property Item self: root
    readonly property var habitList: ["water", "stretch", "move", "eyes"]

    // ------------------------------------------------------------ paths
    readonly property string pluginDir: String(Qt.resolvedUrl(".")).replace(/\/$/, "")
    function localPath(url) { return decodeURIComponent(String(url).replace(/^file:\/\//, "")) }

    // ------------------------------------------------------------ persistence
    Store { id: store; onStateReady: root.boot() }
    readonly property var settings: store.settings
    readonly property var st: store.state
    readonly property string lang: Settings.language(settings.language, Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG"))
    function t(key, a, b) { return Words.t(key, root.lang, a, b) }

    // ------------------------------------------------------------ skin
    // A user skin in ~/.config/omalife/skins/<id>/ wins over a built-in one.
    property var skin: null
    property string skinDir: ""
    property int _skinTry: 0
    readonly property string skinId: settings.skin
    readonly property string buddyName: settings.name || (skin ? skin.name : "Sprout")
    function skinCandidates(id) {
        return [
            "file://" + store.configDir + "/skins/" + id,
            root.pluginDir + "/skins/" + id,
            root.pluginDir + "/skins/sprout"
        ]
    }
    function loadSkin() {
        _skinTry = 0
        skinFile.path = root.localPath(skinCandidates(skinId)[0]) + "/skin.json"
        skinFile.reload()
    }
    onSkinIdChanged: loadSkin()
    FileView {
        id: skinFile
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            var res = Skin.validate(text())
            if (!res.ok) { console.warn("omalife: skin rejected:", res.errors.join("; ")); Qt.callLater(next); return }
            root.skinDir = root.skinCandidates(root.skinId)[root._skinTry]
            root.skin = res.skin
        }
        onLoadFailed: function (err) { Qt.callLater(next) }
        function next() {
            root._skinTry++
            var c = root.skinCandidates(root.skinId)
            if (root._skinTry < c.length) { path = root.localPath(c[root._skinTry]) + "/skin.json"; reload() }
        }
    }
    // Every skin to choose from: the built-in ones, then folders in
    // ~/.config/omalife/skins/ (a user skin with a built-in's id replaces it).
    property var builtinSkins: []
    FileView {
        path: root.localPath(root.pluginDir) + "/skins/index.json"
        printErrors: false
        onLoaded: { try { root.builtinSkins = JSON.parse(text()).skins || [] } catch (e) { root.builtinSkins = [] } }
        onLoadFailed: function (e) { console.warn("omalife: skins/index.json", e, path) }
    }
    FolderListModel {
        id: userSkinDirs
        folder: "file://" + store.configDir + "/skins"
        showDirs: true
        showFiles: false
        showDotAndDotDot: false
    }
    readonly property var skinList: {
        var out = [], seen = {}
        var n = userSkinDirs.count
        for (var i = 0; i < n; i++) {
            var id = String(userSkinDirs.get(i, "fileName"))
            var where = String(userSkinDirs.get(i, "filePath"))
            // a missing folder makes the model list the working directory instead
            if (where !== store.configDir + "/skins/" + id) continue
            if (!/^[a-z0-9][a-z0-9._-]{0,63}$/.test(id)) continue
            seen[id] = true
            out.push({ id: id, name: id, thumb: "file://" + store.configDir + "/skins/" + id + "/idle.png" })
        }
        var b = []
        for (var j = 0; j < root.builtinSkins.length; j++) {
            var sk = root.builtinSkins[j]
            if (!sk || seen[sk.id]) continue
            b.push({ id: sk.id, name: sk.name, thumb: root.pluginDir + "/skins/" + sk.id + "/idle.png" })
        }
        return b.concat(out)
    }

    function frameUrl(pose) { return root.skin ? root.skinDir + "/" + Skin.frame(root.skin, pose) : "" }

    function rollUrl(i) { return root.skin && root.skin.roll.length ? root.skinDir + "/" + root.skin.roll[i % root.skin.roll.length] : "" }
    function stepUrl(i) { return root.skin && root.skin.steps.length ? root.skinDir + "/" + root.skin.steps[i % root.skin.steps.length] : "" }
    function restUrl(i) { return root.skin && root.skin.rest.length ? root.skinDir + "/" + root.skin.rest[i % root.skin.rest.length] : "" }
    readonly property bool panelOpen: panel.visible

    // ------------------------------------------------------------ screen
    property string autoMonitor: ""
    property string roamScreen: ""     // where a roaming buddy has wandered to; "" = its own screen
    readonly property bool roamsScreens: settings.roll === true && settings.roamScreens === true
    onRoamsScreensChanged: if (!roamsScreens) root.roamScreen = ""
    readonly property string monitorSetting: settings.monitor || ""
    onMonitorSettingChanged: root.roamScreen = ""
    // Screens it can walk to from here. Not one with a fullscreen window when
    // the buddy hides from those: it would vanish and stop counting time.
    function roamTargets() {
        if (!root.roamsScreens || !root.targetScreen) return []
        return Path.neighbours(root.targetScreen, Quickshell.screens).filter(function (n) {
            if (settings.hideFullscreen !== true) return true
            var sc = Quickshell.screens
            for (var i = 0; i < sc.length; i++) {
                if (sc[i].name !== n.name) continue
                var m = Hyprland.monitorFor(sc[i])
                return !(m && m.activeWorkspace && m.activeWorkspace.hasFullscreen === true)
            }
            return false
        })
    }
    // A screen's size in logical px, the unit layer margins use. On a scaled
    // Hyprland monitor Quickshell can report physical pixels instead.
    function logicalSize(scr) {
        if (!scr) return { w: 4000, h: 4000 }
        var m = Hyprland.monitorFor(scr)
        var k = m && m.scale > 1 && (scr.width === m.width || scr.width === m.height) ? m.scale : 1
        return { w: scr.width / k, h: scr.height / k }
    }
    readonly property var targetScreen: {
        var want = settings.monitor || root.autoMonitor
        var sc = Quickshell.screens
        if (root.roamScreen) for (var j = 0; j < sc.length; j++) if (sc[j].name === root.roamScreen) return sc[j]
        for (var i = 0; i < sc.length; i++) if (sc[i].name === want) return sc[i]
        return sc.length ? sc[0] : null
    }
    readonly property var hyprMonitor: targetScreen ? Hyprland.monitorFor(targetScreen) : null
    readonly property bool fullscreen: !!hyprMonitor && !!hyprMonitor.activeWorkspace && hyprMonitor.activeWorkspace.hasFullscreen === true

    // ------------------------------------------------------------ presence
    // Someone at the keyboard: no input for 90 s reads as away. Apps holding an
    // idle inhibitor (a video call, a film) keep us "present".
    IdleMonitor { id: idle; timeout: 90; respectInhibitors: true; enabled: true }
    readonly property bool present: !idle.isIdle
    property double idleSince: 0
    onPresentChanged: {
        var now = Date.now()
        if (!present) { root.idleSince = now - 90000; return }
        if (!root.st || root.idleSince <= 0) return
        var minutes = (now - root.idleSince) / 60000
        root.idleSince = 0
        root.applyAway(minutes, now)
    }

    // ------------------------------------------------------------ derived
    property double nowTick: Date.now()
    readonly property bool paused: !!st && st.pausedUntil > nowTick
    readonly property bool quiet: Settings.inQuiet(settings, new Date(nowTick))
    readonly property bool blocked: paused || quiet || (settings.hideFullscreen === true && fullscreen)
    readonly property string todayKey: Stats.dayKey(nowTick)
    readonly property var days: st ? st.days : ({})
    readonly property var today: days[todayKey]
    readonly property int streak: Stats.streak(days, todayKey, settings.goal)
    readonly property int best: Math.max(streak, Stats.bestStreak(days, settings.goal))
    readonly property string mood: st ? Stats.mood(today, st.missStreak) : "fresh"
    readonly property var pending: st ? st.pending : null
    readonly property var upNext: st ? Schedule.nextUp(st, settings, nowTick) : null
    readonly property string nextText: {
        if (!upNext) return ""
        return t(upNext.habit) + " " + (upNext.minutes <= 0 ? t("now") : t("inMin", upNext.minutes))
    }
    function doneToday(h) { return today && today.done[h] ? today.done[h] : 0 }

    // ------------------------------------------------------------ talking
    // What the bubble shows: { text, sub, ask } where ask = a call waiting
    // for Done / Later / Skip. Plain remarks fade after a few seconds.
    property var talk: null
    property string reaction: ""       // a pose held for a moment: cheer, proud, sad
    function say(text, ms) {
        if (root.pending) return
        root.talk = { text: text, sub: "", ask: false }
        talkTimer.interval = ms || 6000
        talkTimer.restart()
    }
    function react(pose, ms) {
        root.reaction = pose
        reactTimer.interval = ms || 2600
        reactTimer.restart()
    }
    Timer { id: talkTimer; onTriggered: if (!root.pending) root.talk = null }
    Timer { id: reactTimer; onTriggered: root.reaction = "" }

    function askText(p) {
        var line = Words.call(p.habit, root.lang, p.at / 60000)
        var sub = ""
        if (p.habit === "stretch") {
            var ex = Words.stretch(p.tip, root.lang)
            sub = ex.title + ": " + ex.how
        }
        return { text: line, sub: sub, ask: true, habit: p.habit, nudges: p.nudges }
    }
    function showPending() {
        if (!root.pending) return
        talkTimer.stop()
        root.talk = root.askText(root.pending)
    }

    // ------------------------------------------------------------ boot
    function boot() {
        var now = Date.now()
        root.nowTick = now
        // The computer was off or the shell was down: that time counts as away.
        var gap = (now - store.state.lastTick) / 60000
        if (gap >= 1) root.applyAway(gap, now)
        var first = Object.keys(store.state.days).length === 0
        if (store.state.pending) root.showPending()
        else greet.start()
        root._first = first
        root.publish()
    }
    property bool _first: false
    Timer { id: greet; interval: 2200; onTriggered: root.say(Words.intro(root._first, root.buddyName, root.lang), root._first ? 11000 : 6000) }

    function commit(r, urgent) {
        var before = Stats.counts(root.today || { done: {}, missed: {} }, settings.goal)
        store.update(r.state, urgent)
        root.handle(r.events, before)
        root.publish()
    }

    function applyAway(minutes, now) {
        var r = Schedule.away(store.state, settings, minutes, now)
        var s = r.state
        s.lastTick = now
        root.commit({ state: s, events: r.events }, r.events.length > 0)
    }

    function handle(events, countedBefore) {
        for (var i = 0; i < events.length; i++) {
            var e = events[i]
            switch (e.type) {
            case "call":
                root.showPending()
                break
            case "nudge":
                root.showPending()
                root.talk = { text: Words.nudge(e.nudges, root.lang), sub: root.talk ? root.talk.sub : "", ask: true, habit: e.habit, nudges: e.nudges }
                break
            case "withdraw":
                root.talk = null
                break
            case "missed":
                root.talk = null
                root.react("sad", 5000)
                root.say(Words.react("missed", root.lang), 5000)
                break
            case "skipped":
                root.talk = null
                root.react("sad", 2600)
                root.say(Words.react("skipped", root.lang), 3500)
                break
            case "later":
                root.talk = null
                root.say(Words.react("later", root.lang), 3500)
                break
            case "done":
            case "credit":
                root.talk = null
                var nowCounts = Stats.counts(root.today || { done: {}, missed: {} }, settings.goal)
                if (!countedBefore && nowCounts) {
                    root.react("proud", 4000)
                    root.say(Words.react("streak", root.lang) + "  🔥 " + root.streak, 5000)
                } else {
                    root.react("cheer", 2600)
                    root.say(Words.react(e.type, root.lang), 3500)
                }
                break
            }
        }
    }

    // ------------------------------------------------------------ the minute
    Timer {
        interval: 60000
        repeat: true
        running: store.stateLoaded
        onTriggered: root.minute()
    }
    function minute() {
        var now = Date.now()
        root.nowTick = now
        var r = Schedule.tick(store.state, settings, { now: now, active: root.present, blocked: root.blocked })
        root.commit(r, r.events.length > 0)
        root.maybeChatter()
    }

    // Now and then, a small remark (never during a call, never while away).
    property int chatterIn: 30
    function maybeChatter() {
        if (!root.present || root.blocked || root.pending || root.talk || settings.chatter !== true) return
        if (--root.chatterIn > 0) return
        root.chatterIn = 25 + Math.floor(Math.random() * 30)
        root.say(Words.chatter(root.mood, new Date().getHours(), root.lang))
    }

    // ------------------------------------------------------------ actions
    function answer(kind) {
        if (!store.state || !store.state.pending) return
        root.commit(Schedule.answer(store.state, settings, kind, Date.now()), true)
    }
    function logHabit(h) {
        if (!store.state) return
        root.commit(Schedule.log(store.state, h, Date.now()), true)
    }
    function pauseFor(minutes) {
        var s = JSON.parse(JSON.stringify(store.state))
        s.pausedUntil = minutes > 0 ? Date.now() + minutes * 60000 : 0
        if (s.pending && minutes > 0) s.pending = null
        if (minutes > 0) root.talk = null
        store.update(s, true)
        root.nowTick = Date.now()
        root.publish()
    }
    // Ask for a break right now (demo, or "remind me now").
    function callNow(h) {
        if (root.habitList.indexOf(h) < 0) h = "water"
        var s = JSON.parse(JSON.stringify(store.state))
        s.pending = { habit: h, waited: 0, nudges: 0, tip: s.tip, at: Date.now() }
        store.update(s, true)
        root.showPending()
        root.publish()
    }
    function poke() {
        if (root.pending) { root.showPending(); return }
        root.react(root.mood === "wilting" || root.mood === "tired" ? "sad" : "cheer", 1400)
        root.say(Words.chatter(root.mood, new Date().getHours(), root.lang), 4500)
    }
    function setShown(on) { store.setSetting("enabled", on === true) }
    function setOffset(o) { store.setSetting("offset", o) }
    function setSetting(k, v) { store.setSetting(k, v) }
    function setHabit(h, k, v) { store.setHabit(h, k, v) }

    // ------------------------------------------------------------ windows
    LazyLoader {
        id: buddy
        active: store.stateLoaded && !!root.skin && settings.enabled === true
        Buddy { service: self }
    }
    Panel { id: panel; service: self }
    function togglePanel() { panel.toggle() }
    function openSettings() { panel.openSettings() }

    // ------------------------------------------------------------ bar bridge
    function publish() {
        Bridge.ready = !!store.state
        Bridge.shown = settings.enabled === true
        Bridge.name = root.buddyName
        Bridge.moodKey = root.mood
        Bridge.mood = root.t(root.mood)
        Bridge.streak = root.streak
        Bridge.pending = root.pending ? root.pending.habit : ""
        Bridge.paused = root.paused
        Bridge.next = root.nextText
        Bridge.iconSource = root.frameUrl(root.pending ? "call" : (root.mood === "wilting" ? "sad" : "idle"))
        var lines = [root.buddyName + " · " + Bridge.mood + (root.streak > 0 ? "  🔥 " + root.streak : "")]
        if (root.pending) lines.push(root.t(root.pending.habit) + "!")
        else if (root.paused) lines.push(root.t("paused"))
        else if (root.nextText) lines.push(root.t("next") + ": " + root.nextText)
        Bridge.tooltip = lines.join("\n")
    }
    onSkinChanged: publish()
    onSettingsChanged: { root.nowTick = Date.now(); publish() }
    onLangChanged: if (root.pending) showPending()
    Connections {
        target: Bridge
        function onPanelRequested() { root.togglePanel() }
        function onActionRequested(a) {
            if (a === "toggle") root.setShown(settings.enabled !== true)
            else if (a === "done" || a === "later" || a === "skip") root.answer(a)
        }
    }

    Component.onCompleted: {
        var fm = Hyprland.focusedMonitor
        root.autoMonitor = fm ? fm.name : ""
        loadSkin()
    }

    // ------------------------------------------------------------ IPC
    // omarchy-shell omalife <command>
    Commons.ShellIpc {
        target: "omalife"
        function panel(): void { root.togglePanel() }
        function settings(): void { root.openSettings() }
        function done(): string { if (!root.pending) return "nothing asked"; root.answer("done"); return "ok" }
        function later(): string { if (!root.pending) return "nothing asked"; root.answer("later"); return "ok" }
        function skip(): string { if (!root.pending) return "nothing asked"; root.answer("skip"); return "ok" }
        function log(habit: string): string {
            if (root.habitList.indexOf(habit) < 0) return "unknown habit: water | stretch | move | eyes"
            root.logHabit(habit); return "ok"
        }
        function remind(habit: string): string { root.callNow(habit); return "ok" }
        function pause(minutes: int): string { root.pauseFor(minutes > 0 ? minutes : 60); return "paused" }
        function resume(): string { root.pauseFor(0); return "resumed" }
        function show(): void { root.setShown(true) }
        function hide(): void { root.setShown(false) }
        function toggle(): string { root.setShown(root.settings.enabled !== true); return root.settings.enabled === true ? "shown" : "hidden" }
        function roll(): string { root.setSetting("roll", root.settings.roll !== true); return root.settings.roll === true ? "rolling" : "still" }
        function say(text: string): void { root.say(String(text).slice(0, 140)) }
        function status(): string {
            return JSON.stringify({
                name: root.buddyName, mood: root.mood, streak: root.streak, best: root.best,
                pending: root.pending ? root.pending.habit : null, next: root.upNext, paused: root.paused,
                present: root.present, blocked: root.blocked, today: root.today || null,
                skin: root.skin ? root.skin.name : null, skinDir: root.skinDir, skins: root.skinList.map(function (k) { return k.id }), talk: root.talk, screen: root.targetScreen ? root.targetScreen.name : null
            })
        }
        // Developer helper: only answers with "developer": true set by hand in settings.json.
        function devSeed(days: int): string {
            if (root.settings.developer !== true) return "developer mode is off"
            var s = JSON.parse(JSON.stringify(store.state))
            var now = Date.now()
            for (var i = 1; i <= Math.min(400, days); i++) {
                var k = Stats.dayKey(now - i * 86400000)
                var dow = new Date(now - i * 86400000).getDay()
                if ((dow === 0 || dow === 6) && Math.random() < 0.7) continue
                var asked = 6 + Math.floor(Math.random() * 6)
                var p = Math.random() < 0.15 ? Math.random() * 0.6 : 0.6 + Math.random() * 0.4
                var dn = Math.round(asked * p)
                s.days[k] = { done: { water: Math.ceil(dn / 2), stretch: Math.floor(dn / 2) }, missed: { water: asked - dn } }
            }
            store.update(s, true)
            root.publish()
            return "seeded"
        }
    }
}
