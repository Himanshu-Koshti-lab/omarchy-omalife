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
const Path = load("Path.js")
const Ledges = load("Ledges.js")
const Air = load("Air.js")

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

test("roll frames: optional, plain file names only, one turn wraps", () => {
  const make = roll => plain(Skin.validate(JSON.stringify({ name: "x", size: 16, frames: { idle: "idle.png" }, roll })))
  assert.deepEqual(make(undefined).skin.roll, [])
  assert.deepEqual(make(["a.png", "b.png"]).skin.roll, ["a.png", "b.png"])
  for (const bad of [["a.png"], ["a.png", "../b.png"], "a.png", null]) assert.equal(make(bad).ok, false)
  assert.deepEqual([0, 45, 350, 360, -45, -360].map(a => Skin.rollIndex(a, 8)), [0, 1, 0, 0, 7, 0])
  assert.equal(Skin.rollIndex(90, 0), 0)
})
test("walk frames: optional, plain file names only, in step with the ground", () => {
  const make = (steps, stride) => plain(Skin.validate(JSON.stringify({ name: "x", size: 40, frames: { idle: "idle.png" }, steps, stride })))
  assert.deepEqual(make(undefined).skin.steps, [])
  assert.deepEqual(make(["a.png", "b.png"]).skin.steps, ["a.png", "b.png"])
  assert.equal(make(["a.png", "b.png"]).skin.stride, 16)
  assert.equal(make(["a.png", "b.png"], 20).skin.stride, 20)
  for (const bad of [["a.png"], ["a.png", "../b.png"], "a.png", null]) assert.equal(make(bad).ok, false)
  for (const bad of [0, -4, 999, "x"]) assert.equal(make(["a.png", "b.png"], bad).ok, false)
  assert.deepEqual([0, 1, 15, 16, -1, -16].map(a => Skin.stepIndex(a, 16, 16)), [0, 1, 15, 0, 15, 0])
  assert.deepEqual([0, 3, 4, 15, 16].map(a => Skin.stepIndex(a, 16, 4)), [0, 0, 1, 3, 0])
  assert.equal(Skin.stepIndex(5, 16, 0), 0)
})
test("rest frames are optional, and a skin may refuse to roll", () => {
  const make = extra => plain(Skin.validate(JSON.stringify({ name: "x", size: 40, frames: { idle: "idle.png" }, ...extra })))
  assert.deepEqual([make({}).skin.rest, make({}).skin.rolls], [[], true])
  assert.deepEqual(make({ rest: ["a.png", "b.png"] }).skin.rest, ["a.png", "b.png"])
  for (const bad of [["a.png"], ["a.png", "../b.png"], "a.png", false, null]) assert.equal(make({ rest: bad }).ok, false)
  const still = make({ roll: false })
  assert.deepEqual([still.ok, still.skin.roll, still.skin.rolls], [true, [], false])
})
test("leaving for another screen heads the way the path runs", () => {
  const W = 1000, H = 600, foot = 4, at = { left: 100, right: H + W + 500 }
  for (const dir of ["left", "right", "up", "down"]) for (const side of ["left", "right"]) {
    const way = Path.leave(dir, at[side], W, H, foot, () => 0)
    const on = Path.enter(dir, way.left, W, H, foot), far = Path.place(on, W, H), near = Path.place(on + Path.heading(way), W, H)
    // one step along the path in that heading moves the way it left (or stays at a clamped end)
    const go = (near.x - far.x) * way.dx + (near.y - far.y) * way.dy
    assert.ok(go >= 0, dir + " " + side)
  }
  assert.equal(Path.heading({ dx: 0, dy: -1, left: true }), -1)
  assert.equal(Path.heading({ dx: 0, dy: -1, left: false }), 1)
})
test("every built-in skin is valid and has its files", () => {
  const dir = path.join(root, "skins")
  for (const { id } of JSON.parse(fs.readFileSync(path.join(dir, "index.json"), "utf8")).skins) {
    const r = plain(Skin.validate(fs.readFileSync(path.join(dir, id, "skin.json"), "utf8")))
    assert.ok(r.ok, id)
    for (const f of [...Object.values(r.skin.frames), ...r.skin.roll, ...r.skin.steps, ...r.skin.rest]) assert.ok(fs.existsSync(path.join(dir, id, f)), id + "/" + f)
  }
})
test("roaming path: feet on the surface, corners join up, drops snap to the nearest edge", () => {
  const W = 1000, H = 600
  assert.deepEqual(plain(Path.place(H, W, H)), { x: 0, y: H, angle: 0 })
  assert.deepEqual(plain(Path.place(H - 1, W, H)), { x: 0, y: H - 1, angle: 90 })
  assert.deepEqual(plain(Path.place(H + W + 100, W, H)), { x: W, y: 500, angle: -90 })
  for (const u of [0, 50, 599, 600, 1100, 1600, 1700, 2200]) {
    const p = Path.place(u, W, H)
    assert.equal(Path.nearest(p.x, p.y, W, H), u)
  }
})
test("roaming: every move stays on the path, rolls stay on the floor in whole turns", () => {
  const W = 1000, H = 600, lap = 180, seen = {}
  let u = H + W
  for (let i = 0; i < 5000; i++) {
    const go = Path.next(u, W, H, lap, Math.random)
    assert.ok(go.to >= 0 && go.to <= 2 * H + W)
    if (go.mode === "roll") {
      assert.equal(Path.side(u, W, H), "floor"); assert.equal(Path.side(go.to, W, H), "floor")
      const n = Math.abs(go.to - u) / lap
      assert.ok(n >= 0.999 && Math.abs(n - Math.round(n)) < 1e-6)
    }
    u = go.to
    seen[go.mode + " " + Path.side(u, W, H)] = true
    const ms = Path.rest(Math.random)
    assert.ok(ms >= 2000 && ms <= 25000)
  }
  assert.deepEqual(Object.keys(seen).sort(), ["roll floor", "walk floor", "walk left", "walk right"])
})
test("other screens: nearest each way, out one side and in the other", () => {
  const scr = (name, x, y) => ({ name, x, y, width: 1000, height: 600 })
  const a = scr("a", 0, 0)
  assert.deepEqual(plain(Path.neighbours(a, [a])), [])
  assert.deepEqual(plain(Path.neighbours(a, [a, scr("mirror", 0, 0)])), [])
  assert.deepEqual(plain(Path.neighbours(a, [scr("far", 2000, 0), scr("b", 1000, 0), a, scr("top", 0, -600)])), [{ name: "b", dir: "right" }, { name: "top", dir: "up" }])
  assert.equal(Path.direction(a, scr("l", -1000, 50)), "left")
  assert.equal(Path.direction(a, scr("d", 0, 600)), "down")
  const W = 900, H = 500, foot = 4
  const spot = u => { const p = plain(Path.place(u, W, H)); return [p.x, p.y, p.angle] }
  const go = (dir, u, r) => { const l = Path.leave(dir, u, W, H, foot, () => r); return [spot(l.edge), spot(Path.enter(dir, l.left, W, H, foot))] }
  assert.deepEqual(go("right", H + 10, 0), [[W, H, 0], [0, H, 0]])
  assert.deepEqual(go("left", H + 10, 0), [[0, H, 0], [W, H, 0]])
  assert.deepEqual(go("up", H + 10, 0.1), [[0, 0, 90], [0, H - foot, 90]])
  assert.deepEqual(go("up", H + W + 50, 0.1), [[W, 0, -90], [W, H - foot, -90]])
  assert.deepEqual(go("down", 20, 0.9), [[0, H - foot, 90], [0, 0, 90]])
})
const client = (o) => ({ address: "0x1", at: [200, 1000], size: [800, 400], workspace: { id: 1 }, monitor: 0, floating: true, focusHistoryID: 0, class: "foot", tags: [], mapped: true, hidden: false, ...o })
const VIEW = { x: 0, y: 890, width: 1536, height: 838, workspace: 1, monitor: 0 }
test("ledges: only windows here, with room above; title bars count", () => {
  const find = (...c) => plain(Ledges.find(c, VIEW, 90))
  assert.deepEqual(find(client({})), [{ id: "0x1", x: 200, y: 110, spans: [[200, 1000]] }])
  assert.equal(find(client({ at: [200, 1030], tags: ["omarchy-titlebar*"] }))[0].y, 110)
  assert.equal(find(client({ at: [200, 1030], tags: ["omarchy-titlebar*"], class: "google-chrome" }))[0].y, 140)
  assert.equal(find(client({ at: [200, 1030], tags: ["omarchy-titlebar*"], floating: false }))[0].y, 140)
  assert.deepEqual(find(client({ at: [-100, 1000] }))[0].spans, [[0, 700]])
  for (const no of [{ workspace: { id: 2 } }, { hidden: true }, { mapped: false }, { at: [0, 890] }, { at: [0, 1720] }, { at: undefined }, { size: [40, 400] }]) assert.deepEqual(find(client(no)), [])
  assert.equal(find(client({ workspace: { id: 2 }, pinned: true })).length, 1)
  assert.deepEqual(find(undefined, null, {}), [])
})
test("ledges: the part behind another window does not count", () => {
  const under = client({ focusHistoryID: 0 }), over = client({ address: "0x2", at: [500, 950], size: [200, 300], focusHistoryID: 1 })
  const of = (cs, id) => plain(Ledges.byId(Ledges.find(cs, VIEW, 60), id))
  // the list's order decides, not which was focused last
  assert.deepEqual(of([under, over], "0x1").spans, [[200, 500], [700, 1000]])
  assert.deepEqual(of([over, under], "0x1").spans, [[200, 1000]])
  assert.deepEqual(of([over, { ...under, floating: false }], "0x1").spans, [[200, 500], [700, 1000]])
  const l = of([under, over], "0x1")
  assert.equal(Ledges.spanAt(l, 600), null)
  assert.deepEqual(plain(Ledges.spanAt(l, 800)), [700, 1000])
  assert.equal(Ledges.spanAt(null, 5), null)
})
const fly = (m, ledges, through, dt = 1 / 60) => {
  for (let i = 0; i < 2000; i++) { m = Air.step(m, dt, 1400, 740, 90, ledges, through); if (m.landed) return m }
  throw new Error("never landed")
}
test("air: jumps land where they aim, whatever the frame rate", () => {
  const ledges = plain(Ledges.find([client({})], VIEW, 90))
  for (const dt of [1 / 30, 1 / 60, 1 / 144]) for (const [x, tx] of [[100, 300], [700, 600], [1300, 800]]) {
    const m = fly({ x, y: 740, ...Air.jump(x, 740, tx, 20) }, ledges, "", dt)
    assert.equal(m.landed, "0x1"); assert.equal(m.y, 20); assert.ok(Math.abs(m.x - tx) < 45, `${x}->${tx}: ${m.x}`)
  }
})
test("air: throws stay on screen and settle; falling past the ledge just left", () => {
  const ledges = plain(Ledges.find([client({})], VIEW, 90))
  for (const vx of [-2600, -300, 0, 900, 2600]) for (const vy of [-2600, 0, 2600]) {
    const m = fly({ x: 700, y: 300, vx, vy }, [], "")
    assert.equal(m.landed, "floor"); assert.ok(m.x >= 0 && m.x <= 1400); assert.equal(m.y, 740)
  }
  assert.equal(fly({ x: 400, y: 20, vx: 0, vy: 0 }, ledges, "0x1").landed, "floor")
  assert.equal(fly({ x: 400, y: 0, vx: 0, vy: 0 }, ledges, "").landed, "0x1")
})
test("air: throw speed comes from the last moments only, and is capped", () => {
  assert.deepEqual(plain(Air.speed([], 0)), { vx: 0, vy: 0 })
  assert.deepEqual(plain(Air.speed([{ t: 0, x: 0, y: 0 }, { t: 50, x: 500, y: 0 }], 400)), { vx: 0, vy: 0 })
  assert.deepEqual(plain(Air.speed([{ t: 0, x: 0, y: 0 }, { t: 50, x: 50, y: -25 }], 60)), { vx: 1000, vy: -500 })
  const v = Air.speed([{ t: 0, x: 0, y: 0 }, { t: 10, x: 900, y: 900 }], 10)
  assert.ok(Math.hypot(v.vx, v.vy) <= 2600.001)
})
test("rolling is off unless asked for", () => {
  assert.equal(Settings.normalize({}).roll, false)
  assert.equal(Settings.normalize({ roll: true }).roll, true)
  assert.equal(Settings.normalize({ roll: "yes" }).roll, false)
})

console.log(`\n${passed} passed, ${failed} failed`)
process.exit(failed ? 1 : 0)
