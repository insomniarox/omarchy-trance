.pragma library

// What the widget makes of what `trance` and GitHub answer. All of it comes
// from outside the shell, so each answer is bounded and checked before the
// card shows any of it.

var version = /^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$/

// `trance version --json`: {"version", "running", "window"}. Null when it
// isn't that shape; window is "" for a window older than 0.4.3.
function parseVersion(text) {
  text = String(text || "")
  if (text.length > 4096)
    return null
  var data
  try {
    data = JSON.parse(text)
  } catch (e) {
    return null
  }
  if (!data || typeof data !== "object" || typeof data.running !== "boolean")
    return null
  var installed = typeof data.version === "string" && version.test(data.version) ? data.version : ""
  var window = typeof data.window === "string" && version.test(data.window) ? data.window : ""
  if (installed === "")
    return null
  return { version: installed, running: data.running, window: window }
}

// The address GitHub's /releases/latest redirects to ends in the newest tag:
// .../releases/tag/v0.4.3.
function parseLatest(url) {
  var match = /\/releases\/tag\/v([0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4})$/.exec(String(url || "").trim())
  return match ? match[1] : ""
}

// Whether version a is newer than b; "" is older than anything.
function newer(a, b) {
  if (!version.test(a))
    return false
  if (!version.test(b))
    return true
  var x = a.split(".").map(Number), y = b.split(".").map(Number)
  for (var i = 0; i < 3; ++i)
    if (x[i] !== y[i])
      return x[i] > y[i]
  return false
}

// One line of a command's answer, fit to show: the first line, without
// control characters, and no longer than max.
function line(text, max) {
  var first = String(text || "").split("\n")[0].replace(/[\u0000-\u001f\u007f]/g, "").trim()
  return first.length > max ? first.slice(0, max - 1) + "…" : first
}

// JSON from a command, or null when it's too long or isn't JSON.
function json(text, max) {
  text = String(text || "")
  if (text.length > max)
    return null
  try {
    return JSON.parse(text)
  } catch (e) {
    return null
  }
}

function plain(value, max) {
  return typeof value === "string" ? line(value, max) : ""
}

// `trance current --json`: {"preset", "source", "locked"}. Null for an older
// Trance, which doesn't have it.
function parseState(text) {
  var data = json(text, 4096)
  if (!data || typeof data !== "object" || typeof data.preset !== "string")
    return null
  return { preset: plain(data.preset, 80), source: plain(data.source, 200), locked: data.locked === true }
}

// `trance list --json`: the presets as the searchable list wants them, by name,
// with what kind of picture each is underneath.
function parsePresets(text) {
  var data = json(text, 2 * 1024 * 1024)
  var list = data && Array.isArray(data.presets) ? data.presets : []
  var out = []
  for (var i = 0; i < list.length && out.length < 2000; ++i) {
    var p = list[i]
    var name = p ? plain(p.name, 80) : ""
    if (name === "")
      continue
    var about = []
    if (typeof p.family === "string" && p.family !== "")
      about.push(plain(p.family, 24))
    if (Array.isArray(p.features))
      about = about.concat(p.features.slice(0, 6).map(function(f) { return plain(f, 24) }))
    out.push({ value: name, label: name, description: about.filter(function(a) { return a !== "" }).join(" · ") })
  }
  return out
}

// `trance sources --json`: what there is to listen to.
function parseSources(text) {
  var data = json(text, 256 * 1024)
  var list = data && Array.isArray(data.sources) ? data.sources : []
  var out = []
  for (var i = 0; i < list.length && out.length < 200; ++i) {
    var s = list[i]
    var id = s ? plain(s.id, 200) : ""
    if (id === "")
      continue
    out.push({ value: id, label: plain(s.label, 80) || id, description: plain(s.section, 40) })
  }
  return out
}

// `trance help` lists what this Trance can do. The wallpaper came after 0.4.4.
function canWallpaper(help) {
  return /^\s+wallpaper\b/m.test(String(help || "").slice(0, 16384))
}

// The wallpaper's mode as kept in its file, where anything else is "off".
function wallpaperMode(text) {
  var mode = String(text || "").slice(0, 16).trim()
  return mode === "on" || mode === "glass" ? mode : "off"
}

// Why the wallpaper isn't to draw, the first that applies, or "".
function wallpaperReason(s) {
  if (s.mode === "off") return "off"
  if (s.failed) return "failed"
  if (s.battery) return "battery"
  if (s.screensaver) return "screensaver"
  if (s.fullscreen) return "fullscreen"
  if (s.window) return "window"
  if (!s.playing) return "quiet"
  return ""
}

// Omarchy's own screensavers, and Trance's.
function isScreensaver(namespace) {
  return namespace === "org.omarchy.screensaver" || namespace === "trance-screensaver"
}

// Whether a window is really fullscreen (bit 2; 1 is maximized) on the
// workspace on top of every screen: a special one lies over the active one.
function allCovered(screens, windows) {
  return screens.length > 0 && screens.every(function(screen) {
    var top = screen.special !== "" ? screen.special : screen.active
    return windows.some(function(w) { return w.workspace === top && (w.fullscreen & 2) !== 0 })
  })
}

// Whether a window of that application is on a workspace a screen shows.
function inView(app, screens, windows) {
  return windows.some(function(w) {
    return w.app.toLowerCase() === app && screens.some(function(s) {
      return w.workspace !== "" && (w.workspace === s.active || w.workspace === s.special)
    })
  })
}
