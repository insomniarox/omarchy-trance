import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons
import "Model.js" as Model

// Trance as the card sees it, and everything the card asks of it. Everything
// goes through the `trance` command; nothing here runs while the card is
// closed, except the list of open windows, which the compositor keeps anyway.
Item {
  id: root

  readonly property string releases: "https://github.com/insomniarox/trance/releases"

  // Whether Trance's window is open, from the compositor's list of windows:
  // free to know, and right even while the card is closed.
  readonly property bool running: {
    var windows = ToplevelManager.toplevels.values
    for (var i = 0; i < windows.length; ++i)
      if (String(windows[i].appId).toLowerCase() === "trance")
        return true
    return false
  }

  // What the last look found. checked is false until the first answer.
  property bool checked: false
  property bool installed: false
  property string version: ""
  property string window: ""
  // What the window shows and hears; known only from a Trance with
  // `current --json`. stateKnown is false for an older one.
  property bool stateKnown: false
  property string preset: ""
  property string source: ""
  property bool locked: false
  property var presets: []
  // Favorites, then the user's own lists, each
  // {name, own, presets}; see Model.parseLibrary.
  property var lists: []
  property var sources: []
  property string latest: ""
  // What this Trance says it can do, from `trance version --json`. The
  // wallpaper needs it to hide on its input, the lists to be in the list.
  property var capabilities: []
  readonly property bool canWallpaper: Model.canWallpaper(capabilities)
  readonly property bool canLists: capabilities.indexOf("lists") >= 0
  // A sentence for the card, from the last thing that went wrong.
  property string notice: ""
  property bool starting: false

  readonly property bool busy: steering.running || looking.running || starting
  readonly property bool windowOlder: running && window !== "" && window !== version
  // Whether the window answered without a version, as one from before 0.4.3
  // does. One that just opened doesn't answer yet, which says nothing.
  property bool versionless: false
  readonly property bool ancient: running && versionless
  // The package this plugin installs, from release.sha256; null without one.
  property var pin: null
  // Update installs the pin when that's newer than what's here. A release
  // newer than both needs the plugin's own update first, which brings its pin.
  readonly property bool pinNewer: installed && pin !== null && Model.newer(pin.version, version)
  readonly property bool pluginFirst: installed && !pinNewer && Model.newer(latest, version)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // `trance` with these arguments, or 127 if there is none. The arguments
  // travel as arguments, never inside the script.
  function trance(args) {
    return ["sh", "-c", "command -v trance >/dev/null || exit 127; exec trance \"$@\"", "trance"].concat(args)
  }

  // Everything the card shows, asked for when it opens.
  function refresh() {
    notice = ""
    // Read again each time: the shell keeps this widget after a plugin
    // update, and the update's pin is only in the file.
    pinFile.reload()
    if (!looking.running)
      looking.running = true
    if (!latestCheck.running)
      latestCheck.running = true
  }

  function lookAtWindow() {
    if (!running || !installed)
      return
    if (!stateCheck.running)
      stateCheck.running = true
  }

  function steer(args) {
    if (steering.running)
      return
    notice = ""
    steering.command = trance(args)
    steering.running = true
  }

  function start() {
    if (running || starting)
      return
    notice = ""
    starting = true
    startLimit.restart()
    Quickshell.execDetached(["trance", "open"])
  }

  function quit() { steer(["quit"]) }
  function next() { steer(["next"]) }
  function previous() { steer(["previous"]) }
  function random() { steer(["random"]) }
  function mashup() { steer(["mashup"]) }
  function hold() { steer(["lock"]) }
  function show(name) { if (name !== "" && name !== preset) steer(["preset", name]) }
  function listenTo(id) { if (id !== "" && id !== source) steer(["source", id]) }

  // Installs the pinned package, or says why not. pacman takes a file on disk
  // unsigned (LocalFileSigLevel is Optional), so the checksum in
  // release.sha256 is what says it's the right one. Whether it started.
  function install() {
    if (pin === null) {
      notice = strings.t("notice.noPin")
      return false
    }
    inTerminal(Model.installScript(releases, pin))
    return true
  }

  // Omarchy's own update of this plugin: it shows what changed, and asks.
  function updatePlugin() { inTerminal("omarchy plugin update insomniarox.trance") }

  function inTerminal(script) {
    Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", script])
  }

  onRunningChanged: {
    if (running) {
      starting = false
      startLimit.stop()
      // A window that just opened answers once its socket is up.
      afterStart.restart()
    } else {
      preset = ""
      stateKnown = false
      versionless = false
    }
  }

  // The window that was started never came.
  Timer {
    id: startLimit
    interval: 6000
    onTriggered: {
      if (!root.starting)
        return
      root.starting = false
      root.notice = strings.t("notice.noStart")
      // Asked again, for the reason if it can't run at all.
      if (!looking.running)
        looking.running = true
    }
  }

  Timer {
    id: afterStart
    interval: 700
    onTriggered: root.refresh()
  }

  Process {
    id: looking
    command: root.trance(["version", "--json"])
    stdout: StdioCollector { id: lookingOut; waitForEnd: true }
    stderr: StdioCollector { id: lookingErr; waitForEnd: true }
    onExited: function(exitCode) {
      root.checked = true
      // One that can't load a library ends with 127 as well, but says so.
      const why = exitCode === 0 ? "" : Model.line(lookingErr.text, 160)
      if (why !== "")
        root.notice = strings.t("notice.cantRun").arg(why)
      const found = exitCode === 0 ? Model.parseVersion(lookingOut.text) : null
      root.installed = exitCode !== 127 || why !== ""
      root.version = found ? found.version : ""
      root.window = found && found.running ? found.window : ""
      root.versionless = !!found && found.running && found.window === ""
      root.capabilities = found ? found.capabilities : []
      if (root.installed && !presetList.running)
        presetList.running = true
      if (root.installed && root.running && !sourceList.running)
        sourceList.running = true
      root.lookAtWindow()
    }
  }

  FileView {
    id: pinFile
    path: Qt.resolvedUrl("release.sha256").toString().replace(/^file:\/\//, "")
    printErrors: false
    onLoaded: root.pin = Model.parsePin(text())
    onLoadFailed: root.pin = null
  }

  // The window's preset, source and hold, from a Trance new enough to say;
  // an older one gets its preset's name from `trance current` instead.
  Process {
    id: stateCheck
    command: root.trance(["current", "--json"])
    stdout: StdioCollector { id: stateOut; waitForEnd: true }
    onExited: function(exitCode) {
      const state = exitCode === 0 ? Model.parseState(stateOut.text) : null
      root.stateKnown = !!state
      if (state) {
        root.preset = state.preset
        root.source = state.source
        root.locked = state.locked
      } else if (!nameCheck.running) {
        nameCheck.running = true
      }
    }
  }

  Process {
    id: nameCheck
    command: root.trance(["current"])
    stdout: StdioCollector { id: nameOut; waitForEnd: true }
    onExited: function(exitCode) { root.preset = exitCode === 0 ? Model.line(nameOut.text, 80) : "" }
  }

  Process {
    id: presetList
    command: root.trance(["list", "--json"])
    stdout: StdioCollector { id: presetOut; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0)
        return
      const library = Model.parseLibrary(presetOut.text)
      root.presets = library.presets
      root.lists = root.canLists ? library.lists : []
    }
  }

  Process {
    id: sourceList
    command: root.trance(["sources", "--json"])
    stdout: StdioCollector { id: sourceOut; waitForEnd: true }
    onExited: function(exitCode) { if (exitCode === 0) root.sources = Model.parseSources(sourceOut.text) }
  }

  Process {
    id: steering
    stdout: StdioCollector { id: steeringOut; waitForEnd: true }
    stderr: StdioCollector { id: steeringErr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        const said = Model.line(steeringErr.text || steeringOut.text, 160)
        root.notice = said !== "" ? said : strings.t("notice.failed")
      }
      root.lookAtWindow()
    }
  }

  // The newest tag, from where GitHub's latest release redirects: a request
  // for headers only, 5 s at most, and nothing kept but the address.
  Process {
    id: latestCheck
    command: ["curl", "-fsSIL", "--max-time", "5", "--max-redirs", "5", "-o", "/dev/null", "-w", "%{url_effective}", root.releases + "/latest"]
    stdout: StdioCollector { id: latestOut; waitForEnd: true }
    onExited: function(exitCode) { root.latest = exitCode === 0 ? Model.parseLatest(latestOut.text) : "" }
  }
}
