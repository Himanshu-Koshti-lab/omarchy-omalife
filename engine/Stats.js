.pragma library
// Day records, mood, streak and the year heatmap. Pure functions.
//
// A day is { done: {habit: n}, missed: {habit: n} }, keyed by local date
// "YYYY-MM-DD". Days you were not at the computer simply have no record and
// never break a streak.

var HABITS = ["water", "stretch", "move", "eyes"]
var KEEP_DAYS = 400

function pad(n) { return (n < 10 ? "0" : "") + n }
function dayKey(ms) {
  var d = new Date(ms)
  return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
}
// Noon avoids DST edges when stepping whole days.
function keyToMs(key) {
  var p = key.split("-")
  return new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]), 12).getTime()
}
function addDays(key, n) {
  var d = new Date(keyToMs(key))
  d.setDate(d.getDate() + n)
  return dayKey(d.getTime())
}

function sum(m) { var n = 0; for (var k in m) n += m[k] || 0; return n }
function doneOf(day) { return day ? sum(day.done) : 0 }
function missedOf(day) { return day ? sum(day.missed) : 0 }
function askedOf(day) { return doneOf(day) + missedOf(day) }

// Share of the day's breaks taken, 0..1, or -1 when none were asked.
function ratio(day) {
  var a = askedOf(day)
  return a > 0 ? doneOf(day) / a : -1
}

// A day keeps the streak when at least two breaks came up and enough were taken.
function counts(day, goal) {
  return askedOf(day) >= 2 && ratio(day) * 100 >= goal - 1e-9
}
// A day was "used" when any break came up.
function used(day) { return askedOf(day) > 0 }

// Current streak: counted back from today. Today only adds once it already
// counts; an unfinished today never breaks it. Unused days are skipped.
function streak(days, todayKey, goal) {
  var n = 0
  var k = todayKey
  var today = days[k]
  if (today && counts(today, goal)) n++
  for (var i = 0; i < KEEP_DAYS; i++) {
    k = addDays(k, -1)
    var d = days[k]
    if (!d || !used(d)) continue
    if (counts(d, goal)) n++
    else break
  }
  return n
}

function bestStreak(days, goal) {
  var keys = Object.keys(days).sort()
  var best = 0, run = 0
  for (var i = 0; i < keys.length; i++) {
    var d = days[keys[i]]
    if (!used(d)) continue
    if (counts(d, goal)) { run++; if (run > best) best = run }
    else run = 0
  }
  return best
}

// 0 = no record, 1..4 = how much of the day was looked after.
function level(day) {
  var r = ratio(day)
  if (r < 0) return 0
  if (r >= 0.9) return 4
  if (r >= 0.7) return 3
  if (r >= 0.4) return 2
  return 1
}

// Columns of weeks (Sunday first), oldest first, ending with this week.
// Each cell: { key, level, future }.
function heatmap(days, todayKey, weeks) {
  weeks = weeks || 53
  var today = new Date(keyToMs(todayKey))
  var start = addDays(todayKey, -(weeks - 1) * 7 - today.getDay())
  var cols = []
  var k = start
  for (var w = 0; w < weeks; w++) {
    var col = []
    for (var d = 0; d < 7; d++) {
      var future = k > todayKey
      col.push({ key: k, level: future ? -1 : level(days[k]), future: future })
      k = addDays(k, 1)
    }
    cols.push(col)
  }
  return cols
}

// Mood from today's record and how many calls in a row went unanswered.
// fresh (nothing asked yet) | thriving | happy | okay | tired | wilting
function mood(day, missStreak) {
  var r = ratio(day)
  var m
  if (r < 0) m = "fresh"
  else if (r >= 0.85) m = "thriving"
  else if (r >= 0.65) m = "happy"
  else if (r >= 0.45) m = "okay"
  else if (r >= 0.25) m = "tired"
  else m = "wilting"
  if (missStreak >= 3 && (m === "fresh" || m === "thriving" || m === "happy" || m === "okay")) m = "tired"
  else if (missStreak >= 2 && (m === "fresh" || m === "thriving" || m === "happy")) m = "okay"
  return m
}

function totals(days) {
  var t = { water: 0, stretch: 0, move: 0, eyes: 0, all: 0, daysUsed: 0 }
  for (var k in days) {
    var d = days[k]
    for (var h in d.done) { t[h] = (t[h] || 0) + d.done[h]; t.all += d.done[h] }
    if (used(d)) t.daysUsed++
  }
  return t
}
