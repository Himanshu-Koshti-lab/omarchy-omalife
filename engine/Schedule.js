.pragma library
// The break scheduler. Pure functions over a plain state object; the
// service calls tick() once a minute and answer()/log()/away() on events.
//
// Only active minutes count: time idle, locked, paused, in quiet hours or
// with a fullscreen window never moves a timer. A break that is due is
// "called"; unanswered it is nudged after 2 and 5 active minutes and given
// up (missed) after 9. Later snoozes it; Skip records it as missed.

var HABITS = ["water", "stretch", "move", "eyes"]
var NUDGE_AT = [2, 5]
var GIVE_UP_AT = 9
var GAP = 3                      // active minutes between two calls

function defaultTimers() {
  var t = {}
  for (var i = 0; i < HABITS.length; i++) t[HABITS[i]] = { elapsed: 0, snoozeUntil: 0 }
  return t
}

function defaultState(now) {
  return {
    schema: 1,
    createdAt: now,
    lastTick: now,
    timers: defaultTimers(),
    pending: null,               // { habit, waited, nudges, tip, at }
    gap: GAP,
    tip: 0,                      // rotates the stretch shown
    missStreak: 0,
    days: {},
    best: 0,
    pausedUntil: 0
  }
}

function clone(o) { return JSON.parse(JSON.stringify(o)) }

// Bring a parsed state up to shape; anything unusable is replaced.
function sanitize(raw, now) {
  var d = defaultState(now)
  if (!raw || typeof raw !== "object") return d
  var s = clone(raw)
  var out = d
  out.createdAt = Number(s.createdAt) > 0 ? Number(s.createdAt) : now
  out.lastTick = Number(s.lastTick) > 0 ? Number(s.lastTick) : now
  var t = s.timers && typeof s.timers === "object" ? s.timers : {}
  for (var i = 0; i < HABITS.length; i++) {
    var h = HABITS[i], v = t[h] || {}
    out.timers[h] = {
      elapsed: Math.max(0, Math.min(10000, Number(v.elapsed) || 0)),
      snoozeUntil: Math.max(0, Number(v.snoozeUntil) || 0)
    }
  }
  var p = s.pending
  if (p && HABITS.indexOf(p.habit) >= 0)
    out.pending = { habit: p.habit, waited: Math.max(0, Number(p.waited) || 0), nudges: Math.max(0, Number(p.nudges) || 0), tip: Math.max(0, Number(p.tip) || 0), at: Number(p.at) || now }
  out.gap = Math.max(0, Number(s.gap) || 0)
  out.tip = Math.max(0, Number(s.tip) || 0)
  out.missStreak = Math.max(0, Number(s.missStreak) || 0)
  out.best = Math.max(0, Number(s.best) || 0)
  out.pausedUntil = Math.max(0, Number(s.pausedUntil) || 0)
  if (s.days && typeof s.days === "object") {
    for (var k in s.days) {
      if (!/^\d{4}-\d{2}-\d{2}$/.test(k)) continue
      var day = s.days[k] || {}
      out.days[k] = { done: counts(day.done), missed: counts(day.missed) }
    }
  }
  return out
}
function counts(m) {
  var o = {}
  if (!m || typeof m !== "object") return o
  for (var i = 0; i < HABITS.length; i++) {
    var n = Math.floor(Number(m[HABITS[i]]) || 0)
    if (n > 0) o[HABITS[i]] = Math.min(n, 1000)
  }
  return o
}

// Which enabled habit is due, most overdue first, or "".
function due(state, settings, now) {
  var best = "", bestScore = 0
  for (var i = 0; i < HABITS.length; i++) {
    var h = HABITS[i], cfg = settings.habits[h]
    if (!cfg || !cfg.on) continue
    var t = state.timers[h]
    if (t.snoozeUntil > now) continue
    var score = t.elapsed / cfg.every
    if (score >= 1 && score > bestScore) { best = h; bestScore = score }
  }
  return best
}

// Minutes until the next break comes up, for the panel ("next: water in 12 min").
function nextUp(state, settings, now) {
  var best = null
  for (var i = 0; i < HABITS.length; i++) {
    var h = HABITS[i], cfg = settings.habits[h]
    if (!cfg || !cfg.on) continue
    var t = state.timers[h]
    var left = Math.max(0, cfg.every - t.elapsed)
    if (t.snoozeUntil > now) left = Math.max(left, Math.ceil((t.snoozeUntil - now) / 60000))
    if (!best || left < best.minutes) best = { habit: h, minutes: left }
  }
  return best
}

// One minute passed. ctx: { now, active, blocked }.
// active: someone is at the keyboard. blocked: paused, quiet hours or fullscreen.
// Returns { state, events: [{type, habit, nudges}] }.
function tick(state, settings, ctx) {
  var s = clone(state)
  var ev = []
  s.lastTick = ctx.now
  if (!ctx.active) return { state: s, events: ev }

  if (ctx.blocked) {
    if (s.pending) { ev.push({ type: "withdraw", habit: s.pending.habit }); s.pending = null }
    return { state: s, events: ev }
  }

  for (var i = 0; i < HABITS.length; i++) {
    var h = HABITS[i], cfg = settings.habits[h]
    if (!cfg || !cfg.on) continue
    if (s.pending && s.pending.habit === h) continue
    s.timers[h].elapsed = Math.min(10000, s.timers[h].elapsed + 1)
  }

  if (s.pending) {
    var p = s.pending
    if (!settings.habits[p.habit] || !settings.habits[p.habit].on) { s.pending = null; return { state: s, events: ev } }
    p.waited++
    if (p.waited >= GIVE_UP_AT) {
      var r = resolve(s, p.habit, false, ctx.now)
      r.events = [{ type: "missed", habit: p.habit }]
      return r
    }
    if (p.nudges < NUDGE_AT.length && p.waited >= NUDGE_AT[p.nudges]) {
      p.nudges++
      ev.push({ type: "nudge", habit: p.habit, nudges: p.nudges })
    }
    return { state: s, events: ev }
  }

  s.gap++
  if (s.gap < GAP) return { state: s, events: ev }
  var h2 = due(s, settings, ctx.now)
  if (h2) {
    s.pending = { habit: h2, waited: 0, nudges: 0, tip: s.tip, at: ctx.now }
    ev.push({ type: "call", habit: h2, nudges: 0 })
  }
  return { state: s, events: ev }
}

// Record a break taken (ok) or missed, reset its timer, clear the call.
function resolve(state, habit, ok, now) {
  var s = clone(state)
  s.timers[habit] = { elapsed: 0, snoozeUntil: 0 }
  if (s.pending && s.pending.habit === habit) s.pending = null
  s.gap = 0
  s.missStreak = ok ? 0 : s.missStreak + 1
  if (ok && habit === "stretch") s.tip++
  s.days = record(s.days, habit, ok, now)
  return { state: s, events: [] }
}

// The user answered the current call: done | later | skip.
function answer(state, settings, kind, now) {
  if (!state.pending) return { state: clone(state), events: [] }
  var h = state.pending.habit
  if (kind === "done") { var r = resolve(state, h, true, now); r.events = [{ type: "done", habit: h }]; return r }
  if (kind === "skip") { var r2 = resolve(state, h, false, now); r2.events = [{ type: "skipped", habit: h }]; return r2 }
  var s = clone(state)
  s.timers[h].snoozeUntil = now + settings.snoozeMinutes * 60000
  s.pending = null
  s.gap = 0
  return { state: s, events: [{ type: "later", habit: h }] }
}

// "I just did it" from the panel or the command line, called or not.
function log(state, habit, now) {
  if (HABITS.indexOf(habit) < 0) return { state: clone(state), events: [] }
  var r = resolve(state, habit, true, now)
  r.events = [{ type: "done", habit: habit }]
  return r
}

// The user was away (idle, locked, computer off) for `minutes`. A real
// break resets the timers that a break satisfies; a walk is credited when
// one was due or at least half due. Water still needs drinking.
function away(state, settings, minutes, now) {
  var s = clone(state)
  var ev = []
  if (minutes < settings.awayMinutes) return { state: s, events: ev }
  var moveCfg = settings.habits.move
  var credit = moveCfg && moveCfg.on && (s.timers.move.elapsed >= moveCfg.every / 2 || (s.pending && s.pending.habit === "move"))
  if (s.pending && s.pending.habit !== "water") s.pending = null
  if (credit) {
    var r = resolve(s, "move", true, now)
    s = r.state
    ev.push({ type: "credit", habit: "move" })
  }
  var reset = ["stretch", "move", "eyes"]
  for (var i = 0; i < reset.length; i++) s.timers[reset[i]] = { elapsed: 0, snoozeUntil: 0 }
  s.gap = GAP
  return { state: s, events: ev }
}

// ---- day records (kept here so the scheduler stays self-contained)
function pad(n) { return (n < 10 ? "0" : "") + n }
function dayKey(ms) { var d = new Date(ms); return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }
function record(days, habit, ok, ms) {
  var k = dayKey(ms)
  var out = {}
  var cutoffMs = ms - 400 * 86400000
  var cutoff = dayKey(cutoffMs)
  for (var key in days) if (key > cutoff) out[key] = days[key]
  var d = out[k] ? clone(out[k]) : { done: {}, missed: {} }
  var bucket = ok ? d.done : d.missed
  bucket[habit] = (bucket[habit] || 0) + 1
  out[k] = d
  return out
}
