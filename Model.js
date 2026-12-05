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
  // What it can do, as words: wallpaper, wallpaper-hide, screensaver, lists.
  var can = Array.isArray(data.capabilities) ? data.capabilities.slice(0, 32).map(function(c) { return plain(c, 40) }) : []
  return { version: installed, running: data.running, window: window, capabilities: can }
}

// The address GitHub's /releases/latest redirects to ends in the newest tag:
// .../releases/tag/v0.4.3.
function parseLatest(url) {
  var match = /\/releases\/tag\/v([0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4})$/.exec(String(url || "").trim())
  return match ? match[1] : ""
}

// release.sha256: the one package this plugin installs, as sha256sum writes it,
// a SHA-256 and a file name. Null for anything else, so nothing but this shape
// ever reaches the install's command line.
function parsePin(text) {
  var match = /^([0-9a-f]{64})  (trance-([0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4})-[0-9]{1,4}-x86_64\.pkg\.tar\.zst)\n?$/.exec(String(text || ""))
  return match ? { sha256: match[1], file: match[2], version: match[3] } : null
}

// What the terminal runs to install the pinned package: one chain, so sudo is
// reached only when the download and the checksum both passed. In a folder of
// its own, so no earlier download can stand in, and in a subshell, so the
// terminal reports its exit code.
function installScript(releases, pin) {
  return "(dir=$(mktemp -d) && trap 'rm -rf \"$dir\"' EXIT && cd \"$dir\""
    + " && curl -fL --proto '=https' --max-time 300 -o " + pin.file + " " + releases + "/download/v" + pin.version + "/" + pin.file
    + " && echo '" + pin.sha256 + "  " + pin.file + "' | sha256sum --check --strict"
    + " && sudo pacman -U ./" + pin.file + ")"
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

// One preset as the searchable lists want it, by name, with what kind of
// picture it is underneath; null without a name.
function presetOption(p) {
  var name = p ? plain(p.name, 80) : ""
  if (name === "")
    return null
  var about = []
  if (typeof p.family === "string" && p.family !== "")
    about.push(plain(p.family, 24))
  if (Array.isArray(p.features))
    about = about.concat(p.features.slice(0, 6).map(function(f) { return plain(f, 24) }))
  return { value: name, label: name, description: about.filter(function(a) { return a !== "" }).join(" · ") }
}

// `trance list --json`: every preset, and the lists to pick from: Favorites,
// Custom (the user's own presets) when there are any, and the user's own
// lists, marked own. Skipped isn't one; its presets are there to stay away.
function parseLibrary(text) {
  var data = json(text, 2 * 1024 * 1024)
  var list = data && Array.isArray(data.presets) ? data.presets : []
  var presets = [], custom = [], byName = Object.create(null)
  for (var i = 0; i < list.length && presets.length < 2000; ++i) {
    var option = presetOption(list[i])
    if (option === null)
      continue
    presets.push(option)
    byName[option.value] = option
    if (list[i].builtin === false)
      custom.push(option)
  }
  var lists = [], own = []
  var kept = data && Array.isArray(data.lists) ? data.lists : []
  for (var j = 0; j < kept.length && own.length < 50; ++j) {
    var name = kept[j] ? plain(kept[j].name, 80) : ""
    if (name === "" || name === "Skipped")
      continue
    var names = Array.isArray(kept[j].presets) ? kept[j].presets : []
    var options = []
    for (var k = 0; k < names.length && options.length < 2000; ++k)
      if (typeof names[k] === "string" && byName[names[k]] !== undefined)
        options.push(byName[names[k]])
    if (name === "Favorites")
      lists.push({ name: name, own: false, presets: options })
    else
      own.push({ name: name, own: true, presets: options })
  }
  if (custom.length > 0)
    lists.push({ name: "Custom", own: false, presets: custom })
  return { presets: presets, lists: lists.concat(own) }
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

// Whether a Trance with these capabilities can be the wallpaper: it has to
// hide on its input, which came after 0.4.6.
function canWallpaper(capabilities) {
  return capabilities.indexOf("wallpaper") >= 0 && capabilities.indexOf("wallpaper-hide") >= 0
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
  if (s.old) return "old"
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
