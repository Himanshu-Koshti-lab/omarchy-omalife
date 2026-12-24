import QtQuick
import Quickshell.Io
import Quickshell.Hyprland

// Hyprland's own list of windows, asked for on demand over its socket (no
// process). Unlike Quickshell's toplevels it comes in stacking order, bottom
// first, which is what decides whose top edge is in view.
Item {
    id: clients

    property var list: []
    property string _text: ""

    signal updated()

    function refresh() { if (!socket.connected) socket.connected = true }

    Socket {
        id: socket
        path: Hyprland.requestSocketPath
        parser: SplitParser { splitMarker: ""; onRead: function (data) { clients._text += data } }
        onConnectionStateChanged: {
            if (connected) {
                clients._text = ""
                write("j/clients")
                flush()
                return
            }
            // Hyprland hangs up when it has said everything
            var next = null
            try { next = JSON.parse(clients._text) } catch (e) { next = null }
            clients._text = ""
            if (Array.isArray(next)) { clients.list = next; clients.updated() }
        }
    }
}
