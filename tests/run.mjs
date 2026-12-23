// OmaLife engine tests. Run: node tests/run.mjs
// The engine files are QML JavaScript libraries (".pragma library"): plain
// functions, so they load into a Node VM context unchanged.
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import assert from "node:assert/strict"

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), "..")
function load(file) {
  const code = fs.readFileSync(path.join(root, "engine", file), "utf8").replace(/^\.pragma library\s*$/m, "")
  const ctx = vm.createContext({ Math, JSON, Date, Number, String, Object, Array, isFinite })
  vm.runInContext(code, ctx, { filename: file })
  return ctx
}
const Settings = load("Settings.js")
const Schedule = load("Schedule.js")
const Stats = load("Stats.js")
const Words = load("Words.js")
const Skin = load("Skin.js")

const plain = v => JSON.parse(JSON.stringify(v))
let passed = 0, failed = 0
function test(name, fn) {
  try { fn(); passed++; console.log("  ok  " + name) }
  catch (e) { failed++; console.log("  FAIL " + name + "\n       " + (e && e.stack || e)) }
}
const MIN = 60e3
const T0 = new Date(2026, 11, 23, 9, 0, 0).getTime()
const S = Settings.normalize({})

function run(state, minutes, ctx = {}) {
  let s = state, events = []
  for (let i = 0; i < minutes; i++) {
    const r = Schedule.tick(s, S, { now: (ctx.t0 || T0) + i * MIN, active: ctx.active ?? true, blocked: ctx.blocked ?? false })
    s = r.state
    events.push(...plain(r.events))
  }
  return { state: s, events }
}

console.log("Settings")
test("defaults survive normalize", () => assert.deepEqual(plain(Settings.normalize({})), plain(Settings.defaults())))
test("garbage is clamped or dropped", () => {
  const s = Settings.normalize({ habits: { water: { every: 1, on: "yes" } }, corner: "middle", goal: 900, quietStart: "25:00", skin: "../x" })
  assert.equal(s.habits.water.every, 5)
  assert.equal(s.habits.water.on, true)
  assert.equal(s.corner, "bottom-right")
  assert.equal(s.goal, 100)
  assert.equal(s.quietStart, "")
  assert.equal(s.skin, "sprout")
})
test("quiet hours wrap midnight", () => {
  const s = Settings.normalize({ quietStart: "22:00", quietEnd: "07:00" })
  assert.equal(Settings.inQuiet(s, new Date(2026, 0, 1, 23, 30)), true)
  assert.equal(Settings.inQuiet(s, new Date(2026, 0, 1, 6, 59)), true)
  assert.equal(Settings.inQuiet(s, new Date(2026, 0, 1, 12, 0)), false)
})
test("pixel unit is whole device pixels", () => {
  assert.equal(Settings.unit("default", 1.25) * 1.25 % 1, 0)
  assert.equal(Settings.devicePixelsPerArtPixel("default", 1), 2)
})
test("language follows LANG on auto", () => {
  assert.equal(Settings.language("auto", "pt_BR.UTF-8"), "pt")
  assert.equal(Settings.language("auto", "en_US.UTF-8"), "en")
  assert.equal(Settings.language("en", "pt_BR"), "en")
})

console.log("Schedule")
test("water is called after 45 active minutes", () => {
  const { events } = run(Schedule.defaultState(T0), 45)
  const call = events.find(e => e.type === "call")
  assert.ok(call, "a call happened")
  assert.equal(call.habit, "water")
})
test("idle minutes never count", () => {
  const { state, events } = run(Schedule.defaultState(T0), 120, { active: false })
  assert.equal(events.length, 0)
  assert.equal(state.timers.water.elapsed, 0)
})
test("blocked time does not count and withdraws a call", () => {
  let { state } = run(Schedule.defaultState(T0), 45)
  assert.ok(state.pending)
  const r = run(state, 5, { blocked: true })
  assert.equal(r.state.pending, null)
  assert.ok(r.events.some(e => e.type === "withdraw"))
  assert.equal(r.state.timers.water.elapsed >= 45, true, "comes back later")
})
test("unanswered: two nudges then missed", () => {
  let { state } = run(Schedule.defaultState(T0), 45)
  const r = run(state, 10)
  const types = r.events.map(e => e.type)
  assert.deepEqual(types.filter(t => t === "nudge").length, 2)
  assert.ok(types.includes("missed"))
  assert.equal(r.state.missStreak, 1)
  const day = Object.values(plain(r.state.days))[0]
  assert.equal(day.missed.water, 1)
})
test("done records, resets and clears", () => {
  let { state } = run(Schedule.defaultState(T0), 45)
  const r = Schedule.answer(state, S, "done", T0 + 46 * MIN)
  assert.equal(r.state.pending, null)
  assert.equal(r.state.timers.water.elapsed, 0)
  assert.equal(Object.values(plain(r.state.days))[0].done.water, 1)
})
test("later snoozes and comes back", () => {
  let { state } = run(Schedule.defaultState(T0), 45)
  let r = Schedule.answer(state, S, "later", T0 + 45 * MIN)
  assert.equal(r.state.pending, null)
  const back = run(r.state, 15, { t0: T0 + 46 * MIN })
  assert.ok(back.events.some(e => e.type === "call" && e.habit === "water"))
  const firstCall = back.events.findIndex(e => e.type === "call")
  assert.ok(firstCall >= 0)
})
test("only one call at a time, most overdue first", () => {
  const st = Schedule.defaultState(T0)
  st.timers.stretch.elapsed = 200
  st.timers.water.elapsed = 50
  const r = run(st, 1)
  assert.equal(r.events.filter(e => e.type === "call").length, 1)
  assert.equal(r.events[0].habit, "stretch")
})
test("stretch done rotates the exercise", () => {
  const st = Schedule.defaultState(T0)
  const r = Schedule.log(st, "stretch", T0)
  assert.equal(r.state.tip, 1)
})
test("a long time away credits a walk and resets stretch", () => {
  const st = Schedule.defaultState(T0)
  st.timers.move.elapsed = 60
  st.timers.stretch.elapsed = 50
  st.timers.water.elapsed = 30
  const r = Schedule.away(st, S, 10, T0)
  assert.ok(plain(r.events).some(e => e.type === "credit"))
  assert.equal(r.state.timers.stretch.elapsed, 0)
  assert.equal(r.state.timers.water.elapsed, 30, "water still needs drinking")
})
test("a short absence changes nothing", () => {
  const st = Schedule.defaultState(T0)
  st.timers.move.elapsed = 80
  const r = Schedule.away(st, S, 2, T0)
  assert.equal(r.state.timers.move.elapsed, 80)
})
test("disabled habits are never called", () => {
  const s2 = Settings.normalize({ habits: { water: { on: false }, stretch: { on: false }, move: { on: false } } })
  let st = Schedule.defaultState(T0)
  let any = false
  for (let i = 0; i < 300; i++) { const r = Schedule.tick(st, s2, { now: T0 + i * MIN, active: true, blocked: false }); st = r.state; if (r.events.length) any = true }
  assert.equal(any, false)
})
test("sanitize repairs junk state", () => {
  const s = Schedule.sanitize({ timers: { water: { elapsed: "x" } }, pending: { habit: "nope" }, days: { "bad": 1, "2026-12-01": { done: { water: 3, evil: 9 } } } }, T0)
  assert.equal(s.timers.water.elapsed, 0)
  assert.equal(s.pending, null)
  assert.deepEqual(plain(s.days), { "2026-12-01": { done: { water: 3 }, missed: {} } })
})
test("nextUp reports the closest break", () => {
  const st = Schedule.defaultState(T0)
  st.timers.water.elapsed = 40
  const n = plain(Schedule.nextUp(st, S, T0))
  assert.deepEqual(n, { habit: "water", minutes: 5 })
})

console.log("Stats")
const day = (d, m) => ({ done: { water: d }, missed: m ? { water: m } : {} })
test("streak counts back and skips unused days", () => {
  const days = {
    "2026-12-23": day(1, 0),        // today, 1 asked: not counting yet, not breaking
    "2026-12-22": day(4, 1),        // 80%
    "2026-12-20": day(3, 1),        // 75% (21st unused: weekend)
    "2026-12-19": day(1, 3),        // 25%: breaks
    "2026-12-18": day(5, 0)
  }
  assert.equal(Stats.streak(days, "2026-12-23", 70), 2)
  assert.equal(Stats.bestStreak(days, 70), 2)
})
test("today joins the streak once it counts", () => {
  const days = { "2026-12-23": day(3, 0), "2026-12-22": day(3, 0) }
  assert.equal(Stats.streak(days, "2026-12-23", 70), 2)
})
test("mood follows the day and missed calls", () => {
  assert.equal(Stats.mood(undefined, 0), "fresh")
  assert.equal(Stats.mood(day(9, 1), 0), "thriving")
  assert.equal(Stats.mood(day(1, 9), 0), "wilting")
  assert.equal(Stats.mood(day(9, 1), 2), "okay")
  assert.equal(Stats.mood(undefined, 3), "tired")
})
test("heatmap is 53 weeks of 7, ending this week", () => {
  const h = plain(Stats.heatmap({ "2026-12-23": day(5, 0) }, "2026-12-23"))
  assert.equal(h.length, 53)
  assert.ok(h.every(c => c.length === 7))
  const last = h[52]
  const today = last.find(c => c.key === "2026-12-23")
  assert.equal(today.level, 4)
  assert.equal(h[0][0].level, 0)
  assert.ok(last.some(c => c.future) || new Date(2026, 11, 23).getDay() === 6)
})
test("totals add up", () => {
  const t = plain(Stats.totals({ a: { done: { water: 2, move: 1 }, missed: {} }, b: { done: {}, missed: { water: 1 } } }))
  assert.equal(t.all, 3)
  assert.equal(t.daysUsed, 2)
})

console.log("Words")
test("every habit has lines in both languages", () => {
  for (const h of ["water", "stretch", "move", "eyes"]) for (const l of ["en", "pt"]) assert.ok(Words.call(h, l, 1).length > 3)
  assert.ok(Words.stretch(3, "pt").title)
  assert.equal(Words.t("inMin", "pt", 5), "em 5 min")
})
test("frames exist for every call", () => {
  const skin = JSON.parse(fs.readFileSync(path.join(root, "skins/sprout/skin.json"), "utf8"))
  for (const h of ["water", "stretch", "move", "eyes"]) for (let tip = 0; tip < 8; tip++) assert.ok(skin.frames[Words.frameFor(h, tip)])
})

console.log("Skin")
test("built-in skin validates and its files exist", () => {
  const text = fs.readFileSync(path.join(root, "skins/sprout/skin.json"), "utf8")
  const r = plain(Skin.validate(text))
  assert.equal(r.ok, true, r.errors.join("; "))
  for (const f of Object.values(r.skin.frames)) assert.ok(fs.existsSync(path.join(root, "skins/sprout", f)), f)
})
test("only idle is required; poses fall back", () => {
  const r = Skin.validate(JSON.stringify({ name: "Blob", size: 16, frames: { idle: "idle.png" } }))
  assert.equal(r.ok, true)
  assert.equal(Skin.frame(r.skin, "drink"), "idle.png")
})
test("names cannot carry markup", () => {
  const S = load("Settings.js")
  assert(S.normalize({ name: "<img src=x>Bob&" }).name === "img src=xBob")
  const K = load("Skin.js")
  const r = K.validate(JSON.stringify({ name: "<b>Hi</b>", size: 32, frames: { idle: "idle.png" } }))
  assert(r.ok && r.skin.name === "bHi/b")
})

test("path tricks are refused", () => {
  const r = plain(Skin.validate(JSON.stringify({ name: "x", size: 16, frames: { idle: "../../etc/passwd.png" } })))
  assert.equal(r.ok, false)
})

console.log(`\n${passed} passed, ${failed} failed`)
process.exit(failed ? 1 : 0)
