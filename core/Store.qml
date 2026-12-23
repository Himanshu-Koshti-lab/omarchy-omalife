import QtQuick
import Quickshell
import Quickshell.Io
import "../engine/Settings.js" as Settings
import "../engine/Schedule.js" as Schedule

// Persistence. Settings live in $XDG_CONFIG_HOME/omalife/settings.json
// (watched, so hand edits apply live); the day records and timers live in
// $XDG_STATE_HOME/omalife/state.json (atomic writes, debounced). A state file
// that does not parse is kept aside before it is replaced.
Item {
    id: store

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")) + "/omalife"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/omalife"

    property var settings: Settings.defaults()
    property var state: null
    property bool stateLoaded: false
    property bool dirty: false
    property bool _dirsMade: false

    signal stateReady()

    function ensureDirs() {
        if (_dirsMade) return
        _dirsMade = true
        Quickshell.execDetached(["mkdir", "-p", store.configDir, store.stateDir])
    }

    function saveSettings(next) {
        store.settings = Settings.normalize(next)
        ensureDirs()
        settingsWrite.restart()
    }
    function setSetting(key, value) {
        var s = JSON.parse(JSON.stringify(store.settings))
        s[key] = value
        saveSettings(s)
    }
    function setHabit(habit, key, value) {
        var s = JSON.parse(JSON.stringify(store.settings))
        if (!s.habits[habit]) return
        s.habits[habit][key] = value
        saveSettings(s)
    }

    // History is only written once it is safe to: after a clean read, after a
    // missing file (first run), or after a corrupt file has been copied aside
    // and the copy read back byte for byte. Any other read error (permission,
    // I/O) keeps the session in memory only, so the file on disk is never lost.
    property bool writable: false
    property string _corruptText: ""

    function update(next, urgent) {
        store.state = next
        store.dirty = true
        if (urgent) saveSoon.restart()
    }
    function saveNow() {
        if (!store.state || !store.writable) return
        ensureDirs()
        stateFile.setText(JSON.stringify(store.state) + "\n")
        store.dirty = false
    }
    function _ready(raw) {
        if (store.stateLoaded) return
        store.state = Schedule.sanitize(raw, Date.now())
        store.stateLoaded = true
        store.stateReady()
    }

    Timer { id: saveSoon; interval: 1500; onTriggered: store.saveNow() }
    Timer { interval: 120000; running: store.stateLoaded; repeat: true; onTriggered: if (store.dirty) store.saveNow() }
    Timer { id: settingsWrite; interval: 300; onTriggered: settingsFile.setText(JSON.stringify(store.settings, null, 2) + "\n") }

    FileView {
        id: settingsFile
        path: store.configDir + "/settings.json"
        watchChanges: true
        printErrors: false
        atomicWrites: true
        onFileChanged: reload()
        onLoaded: {
            var raw = null
            try { raw = JSON.parse(text()) } catch (e) { raw = null }
            if (raw) store.settings = Settings.normalize(raw)
        }
    }

    FileView {
        id: stateFile
        path: store.stateDir + "/state.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (store.stateLoaded) return
            var txt = text()
            var raw = null
            try { raw = JSON.parse(txt) } catch (e) { raw = null }
            if (raw === null && txt.trim() !== "") {
                // Corrupt: keep writes blocked until a verified copy exists.
                store._corruptText = txt
                store.ensureDirs()
                backupFile.path = store.stateDir + "/state.corrupt-" + Date.now() + ".json"
                Qt.callLater(function () { backupFile.setText(store._corruptText) })
            } else {
                store.writable = true
            }
            store._ready(raw)
        }
        onLoadFailed: function (error) {
            if (store.stateLoaded) return
            if (error === FileViewError.FileNotFound) store.writable = true
            else console.warn("omalife: could not read state.json (" + FileViewError.toString(error) + "); history will not be saved this session")
            store._ready(null)
        }
    }

    FileView {
        id: backupFile
        printErrors: false
        atomicWrites: true
        preload: false
        onSaved: {
            // Read the copy back from disk before trusting it.
            verifyFile.path = backupFile.path
            var back = verifyFile.text()
            if (back === store._corruptText) {
                store.writable = true
                if (store.dirty) store.saveNow()
            } else {
                console.warn("omalife: backup of the unreadable state.json did not verify; history will not be saved this session")
            }
        }
        onSaveFailed: function (error) {
            console.warn("omalife: could not back up the unreadable state.json (" + FileViewError.toString(error) + "); history will not be saved this session")
        }
    }
    FileView { id: verifyFile; printErrors: false; preload: false; blockLoading: true }

    Component.onDestruction: if (store.stateLoaded && store.writable && store.dirty) store.saveNow()
}
