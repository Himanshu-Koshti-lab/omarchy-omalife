pragma Singleton
import QtQuick

// Shared between the service (which owns everything) and the bar widget (a
// tiny view of it). Plain data plus request signals: the widget never
// touches state directly.
QtObject {
    property bool ready: false
    property bool shown: true          // the buddy is on screen
    property string name: ""
    property string mood: ""           // localized mood word
    property string moodKey: "fresh"
    property int streak: 0
    property string pending: ""        // habit being asked for, or ""
    property string next: ""           // "Water in 12 min"
    property bool paused: false
    property string iconSource: ""     // a frame of the current skin
    property string tooltip: ""

    signal panelRequested()
    signal actionRequested(string action)
}
