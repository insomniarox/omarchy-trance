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
