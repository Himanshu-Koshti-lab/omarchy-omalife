.pragma library
// Window tops the buddy can stand on. Pure functions over Hyprland's client
// objects (`hyprctl clients -j`, bottom window first), in the coordinates of the buddy's own window.

// Omarchy's title bars sit above the rectangle Hyprland reports, on floating
// windows; browsers draw their own.
var TITLEBAR = 30
var BROWSERS = /^((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivaldi-stable|helium)/

function pair(v) { return !!v && v.length === 2 && isFinite(v[0]) && isFinite(v[1]) }

function titlebar(c) {
  if (!c.floating || BROWSERS.test(String(c["class"] || ""))) return 0
  var tags = c.tags || []
  for (var i = 0; i < tags.length; i++) if (/^omarchy-titlebar\*?$/.test(tags[i])) return TITLEBAR
  return 0
}

// view: { x, y, width, height } on the desktop, plus workspace and monitor ids.
// Returns [{ id, x, y, spans: [[from, to]] }]: the parts of each top edge that
// are on screen, not behind another window, and have room for `size` above.
function find(clients, view, size) {
  var wins = []
  for (var i = 0; i < clients.length; i++) {
    var c = clients[i]
    if (!c || !pair(c.at) || !pair(c.size) || c.hidden || c.mapped === false) continue
    var here = c.pinned ? c.monitor === view.monitor : !!c.workspace && c.workspace.id === view.workspace
    if (!here) continue
    var bar = titlebar(c)
    wins.push({
      id: String(c.address), floating: !!c.floating, order: i,
      x: c.at[0] - view.x, y: c.at[1] - bar - view.y, right: c.at[0] - view.x + c.size[0], bottom: c.at[1] - view.y + c.size[1]
    })
  }
  var out = []
  for (var a = 0; a < wins.length; a++) {
    var w = wins[a]
    if (w.y < size || w.y > view.height - size / 2) continue
    var spans = [[Math.max(0, w.x), Math.min(view.width, w.right)]]
    for (var b = 0; b < wins.length; b++) {
      var o = wins[b]
      if (b !== a && above(o, w) && o.y <= w.y && o.bottom > w.y) spans = cut(spans, o.x, o.right)
    }
    spans = spans.filter(function (s) { return s[1] - s[0] >= size })
    if (spans.length) out.push({ id: w.id, x: w.x, y: w.y, spans: spans })
  }
  return out
}
// Floating windows are over tiled ones; within a kind, the later in the list.
function above(o, w) { return o.floating !== w.floating ? o.floating : o.order > w.order }
function cut(spans, from, to) {
  var out = []
  for (var i = 0; i < spans.length; i++) {
    var s = spans[i]
    if (to <= s[0] || from >= s[1]) { out.push(s); continue }
    if (from > s[0]) out.push([s[0], from])
    if (to < s[1]) out.push([to, s[1]])
  }
  return out
}

function byId(ledges, id) {
  for (var i = 0; i < ledges.length; i++) if (ledges[i].id === id) return ledges[i]
  return null
}
// The part of a ledge under the point x, or null.
function spanAt(ledge, x) {
  for (var i = 0; ledge && i < ledge.spans.length; i++) {
    var s = ledge.spans[i]
    if (x >= s[0] - 1 && x <= s[1] + 1) return s
  }
  return null
}
// Somewhere to stand on a span, whole body over it.
function spotOn(span, size, rnd) { return span[0] + size / 2 + rnd() * (span[1] - span[0] - size) }
