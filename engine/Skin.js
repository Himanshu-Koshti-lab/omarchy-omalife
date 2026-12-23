.pragma library
// Skin packages: a folder with skin.json and one PNG per pose.
// Only "idle" is required; every other pose falls back along FALLBACK.

var POSES = ["idle", "blink", "call", "alert", "drink", "neck", "reach", "walk", "cheer", "sad", "sleep", "proud"]
var FALLBACK = {
  blink: "idle", call: "alert", alert: "idle", drink: "call", neck: "reach", reach: "cheer",
  walk: "idle", cheer: "proud", proud: "idle", sad: "idle", sleep: "blink"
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
  if (errors.length) return { ok: false, errors: errors }
  return {
    ok: true,
    errors: [],
    skin: {
      name: name,
      author: typeof raw.author === "string" ? raw.author.slice(0, 60) : "",
      size: size,
      frames: frames,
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
