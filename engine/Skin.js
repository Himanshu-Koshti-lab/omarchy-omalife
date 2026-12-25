.pragma library
// Skin packages: a folder with skin.json and one PNG per pose.
// Only "idle" is required; every other pose falls back along FALLBACK.

var POSES = ["idle", "blink", "call", "alert", "drink", "neck", "reach", "walk", "cheer", "sad", "sleep", "proud"]
var FALLBACK = {
  blink: "idle", call: "alert", alert: "idle", drink: "call", neck: "reach", reach: "cheer",
  walk: "idle", cheer: "proud", proud: "idle", sad: "idle", sleep: "blink"
}

function fileList(v) {
  return Array.isArray(v) && v.length >= 2 && v.length <= 32
    && v.every(function (f) { return typeof f === "string" && /^[A-Za-z0-9_-]{1,48}\.png$/.test(f) })
}

function validate(text) {
  var errors = []
  var raw
  try { raw = JSON.parse(text) } catch (e) { return { ok: false, errors: ["skin.json is not valid JSON"] } }
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return { ok: false, errors: ["skin.json must be an object"] }
  var name = typeof raw.name === "string" ? raw.name.replace(/[\u0000-\u001f<>&]/g, "").trim().slice(0, 24) : ""
  if (!name) errors.push("name is required")
  var size = Math.round(Number(raw.size))
  if (!(size >= 8 && size <= 128)) errors.push("size must be 8..128 (art pixels, square)")
  var frames = {}
  var fr = raw.frames && typeof raw.frames === "object" ? raw.frames : {}
  for (var i = 0; i < POSES.length; i++) {
    var p = POSES[i], f = fr[p]
    if (f === undefined) continue
    if (typeof f !== "string" || !/^[A-Za-z0-9_-]{1,48}\.png$/.test(f)) { errors.push("frames." + p + " must be a plain .png file name"); continue }
    frames[p] = f
  }
  if (!frames.idle) errors.push("frames.idle is required")
  // Optional: one full clockwise turn, evenly spaced, for rolling. false = never rolls.
  var roll = []
  if (raw.roll !== undefined && raw.roll !== false) {
    if (fileList(raw.roll)) roll = raw.roll.slice()
    else errors.push("roll must be a list of 2..32 plain .png file names")
  }
  // Optional: one full walk cycle, evenly spaced, facing left.
  var steps = []
  if (raw.steps !== undefined) {
    if (fileList(raw.steps)) steps = raw.steps.slice()
    else errors.push("steps must be a list of 2..32 plain .png file names")
  }
  var stride = raw.stride === undefined ? Math.round(size * 0.4) : Math.round(Number(raw.stride))
  if (steps.length && !(stride >= 2 && stride <= 256)) errors.push("stride must be 2..256 (art pixels one walk cycle covers)")
  // Optional: a loop for standing still, blinks included.
  var rest = []
  if (raw.rest !== undefined) {
    if (fileList(raw.rest)) rest = raw.rest.slice()
    else errors.push("rest must be a list of 2..32 plain .png file names")
  }
  // Optional: empty art rows under the feet, so the buddy stands on the edge.
  var ground = raw.ground === undefined ? 0 : Math.round(Number(raw.ground))
  if (!(ground >= 0 && ground <= 16)) errors.push("ground must be 0..16 (empty art rows under the feet)")
  if (errors.length) return { ok: false, errors: errors }
  return {
    ok: true,
    errors: [],
    skin: {
      name: name,
      author: typeof raw.author === "string" ? raw.author.slice(0, 60) : "",
      size: size,
      frames: frames,
      roll: roll,
      rolls: raw.roll !== false,
      rest: rest,
      steps: steps,
      stride: stride,
      ground: ground,
      // pale skins read better on light themes with a soft outline; art decides
      tint: typeof raw.accent === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.accent) ? raw.accent : ""
    }
  }
}

// The file to draw for a pose, following fallbacks.
function frame(skin, pose) {
  if (!skin) return ""
  var p = pose, guard = 0
  while (p && !skin.frames[p] && guard++ < 8) p = FALLBACK[p]
  return skin.frames[p] || skin.frames.idle
}

// Which of n walk frames to show `far` art pixels into a walk, so the feet keep
// pace with the ground whatever the size and speed.
function stepIndex(far, stride, n) {
  if (!(n > 0) || !(stride > 0)) return 0
  return ((Math.floor(far * n / stride) % n) + n) % n
}

// Which of n evenly spaced frames shows a clockwise turn of `angle` degrees.
function rollIndex(angle, n) {
  if (!(n > 0)) return 0
  return ((Math.round(angle / (360 / n)) % n) + n) % n
}
