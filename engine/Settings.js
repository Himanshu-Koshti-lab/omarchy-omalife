.pragma library
// User settings: defaults, normalisation and size maths. Pure functions.

var HABITS = ["water", "stretch", "move", "eyes"]
var SIZES = { small: 1.5, "default": 2.0, large: 3.0 }   // logical px per art px (before snapping)
var CORNERS = ["bottom-right", "bottom-left", "top-right", "top-left"]

function defaults() {
  return {
    schema: 1,
    enabled: true,
    language: "auto",          // auto | en | pt
    skin: "sprout",
    name: "",                  // "" = the skin's own name
    size: "default",
    corner: "bottom-right",
    offset: { x: 24, y: 24 },  // logical px from the corner
    monitor: "",               // output name; "" = the focused one at startup
    layer: "top",              // top (over windows) | bottom (desktop only)
    strictness: "remind",      // remind (v1). "pause" is reserved for the break overlay.
    habits: {
      water:   { on: true,  every: 45 },
      stretch: { on: true,  every: 60 },
      move:    { on: true,  every: 90 },
      eyes:    { on: false, every: 20 }
    },
    goal: 70,                  // % of a day's breaks that keeps the streak
    awayMinutes: 5,            // away this long counts as a break
    snoozeMinutes: 10,
    quietStart: "",            // "HH:MM" .. quietEnd: no reminders
    quietEnd: "",
    hideFullscreen: true,
    chatter: true,             // little remarks now and then
    roll: false,               // roll back and forth along the bottom edge
    roamScreens: true,         // when roaming, visit the other monitors too
    climbWindows: true,        // when roaming, jump onto windows and walk along their tops
    reducedMotion: false,
    developer: false
  }
}

function pick(v, allowed, d) { return allowed.indexOf(v) >= 0 ? v : d }
function bool(v, d) { return typeof v === "boolean" ? v : d }
function int(v, lo, hi, d) { var n = Math.round(Number(v)); return (v !== null && v !== "" && isFinite(n)) ? Math.max(lo, Math.min(hi, n)) : d }
function hhmm(v) { return typeof v === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(v) ? v : "" }
function obj(v) { return v && typeof v === "object" && !Array.isArray(v) ? v : {} }

function normalize(raw) {
  var d = defaults()
  var s = obj(raw)
  var off = obj(s.offset)
  var hs = obj(s.habits)
  var habits = {}
  for (var i = 0; i < HABITS.length; i++) {
    var k = HABITS[i]
    var h = obj(hs[k])
    habits[k] = { on: bool(h.on, d.habits[k].on), every: int(h.every, 5, 240, d.habits[k].every) }
  }
  return {
    schema: 1,
    enabled: bool(s.enabled, d.enabled),
    language: pick(s.language, ["auto", "en", "pt"], d.language),
    skin: typeof s.skin === "string" && /^[a-z0-9][a-z0-9._-]{0,63}$/.test(s.skin) ? s.skin : d.skin,
    name: typeof s.name === "string" ? s.name.replace(/[\u0000-\u001f<>&]/g, "").trim().slice(0, 24) : "",
    size: pick(s.size, ["small", "default", "large"], d.size),
    corner: pick(s.corner, CORNERS, d.corner),
    offset: { x: int(off.x, 0, 4000, d.offset.x), y: int(off.y, 0, 4000, d.offset.y) },
    monitor: typeof s.monitor === "string" ? s.monitor.slice(0, 64) : "",
    layer: pick(s.layer, ["top", "bottom"], d.layer),
    strictness: pick(s.strictness, ["remind", "pause"], d.strictness),
    habits: habits,
    goal: int(s.goal, 30, 100, d.goal),
    awayMinutes: int(s.awayMinutes, 2, 60, d.awayMinutes),
    snoozeMinutes: int(s.snoozeMinutes, 2, 60, d.snoozeMinutes),
    quietStart: hhmm(s.quietStart),
    quietEnd: hhmm(s.quietEnd),
    hideFullscreen: bool(s.hideFullscreen, d.hideFullscreen),
    chatter: bool(s.chatter, d.chatter),
    roll: bool(s.roll, d.roll),
    roamScreens: bool(s.roamScreens, d.roamScreens),
    climbWindows: bool(s.climbWindows, d.climbWindows),
    reducedMotion: bool(s.reducedMotion, d.reducedMotion),
    developer: s.developer === true
  }
}

// Is the local time inside the quiet window? Windows may wrap midnight.
function inQuiet(s, date) {
  if (!s.quietStart || !s.quietEnd || s.quietStart === s.quietEnd) return false
  var m = date.getHours() * 60 + date.getMinutes()
  var a = toMin(s.quietStart), b = toMin(s.quietEnd)
  return a < b ? (m >= a && m < b) : (m >= a || m < b)
}
function toMin(t) { var p = t.split(":"); return Number(p[0]) * 60 + Number(p[1]) }

// Device pixels per art pixel: always whole so pixels stay crisp on
// fractional scales (1.25, 1.6, ...).
function devicePixelsPerArtPixel(size, dpr) {
  var target = (SIZES[size] || SIZES["default"]) * (dpr || 1)
  return Math.max(1, Math.round(target))
}
function unit(size, dpr) { return devicePixelsPerArtPixel(size, dpr) / (dpr || 1) }
function snap(v, dpr) { dpr = dpr || 1; return Math.round(v * dpr) / dpr }

function language(setting, envLang) {
  if (setting === "en" || setting === "pt") return setting
  return /^pt/i.test(String(envLang || "")) ? "pt" : "en"
}
