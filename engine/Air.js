.pragma library
// Falling, jumping and being thrown. Positions are the top left of the sprite's
// box in logical px, speeds in px/s, y grows downwards. Pure functions.

var GRAVITY = 2400
var MAX_SPEED = 2600
var SETTLE = 420        // landing slower than this stays down

// The speed that takes a box from (x, y) over a small arc onto (tx, ty).
function jump(x, y, tx, ty) {
  var top = Math.max(0, Math.min(y, ty) - 30)
  var up = Math.sqrt(2 * GRAVITY * Math.max(0, y - top))
  var time = up / GRAVITY + Math.sqrt(2 * Math.max(0, ty - top) / GRAVITY)
  return { vx: time > 0 ? (tx - x) / time : 0, vy: -up }
}

// Speed of a throw from the last pointer samples [{ t (ms), x, y }].
function speed(samples, now) {
  var recent = samples.filter(function (p) { return now - p.t <= 100 })
  if (recent.length < 2) return { vx: 0, vy: 0 }
  var a = recent[0], b = recent[recent.length - 1]
  var dt = Math.max(8, b.t - a.t) / 1000
  var vx = (b.x - a.x) / dt, vy = (b.y - a.y) / dt
  var k = Math.min(1, MAX_SPEED / Math.max(1, Math.sqrt(vx * vx + vy * vy)))
  return { vx: vx * k, vy: vy * k }
}

// One frame. m: { x, y, vx, vy }; W, H: how far the box can travel; ledges from
// Ledges.js, solid only from above; `through` is one to fall past. Adds
// `landed`: "" in the air, "floor", or the id of a ledge.
function step(m, dt, W, H, size, ledges, through) {
  dt = Math.min(dt, 1 / 30)
  var vx = m.vx, vy = m.vy + GRAVITY * dt
  var x = m.x + vx * dt, y = m.y + (m.vy + vy) / 2 * dt
  if (x < 0) { x = 0; vx = Math.abs(vx) * 0.6 }
  if (x > W) { x = W; vx = -Math.abs(vx) * 0.6 }
  if (y < 0) { y = 0; vy = Math.max(0, vy) }
  var ground = H, on = "floor"
  if (vy > 0) {
    var mid = x + size / 2
    for (var i = 0; i < ledges.length; i++) {
      var l = ledges[i], top = l.y - size
      if (l.id === through || top >= ground || m.y > top + 0.5 || y < top) continue
      for (var j = 0; j < l.spans.length; j++) {
        if (mid >= l.spans[j][0] && mid <= l.spans[j][1]) { ground = top; on = l.id; break }
      }
    }
  }
  if (y < ground || vy < 0) return { x: x, y: Math.min(y, H), vx: vx, vy: vy, landed: "" }
  if (vy > SETTLE) return { x: x, y: ground, vx: vx * 0.75, vy: -vy * 0.45, landed: "" }
  return { x: x, y: ground, vx: vx, vy: 0, landed: on }
}

// How far it rolls on after landing with speed vx.
function slide(vx) { return vx * Math.abs(vx) / 1400 }
