import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "Model.js" as Model

// Trance as the desktop's wallpaper: runs `trance wallpaper` while it is
// wanted, and stops it while it would cost for nothing. It is the plugin's
// service, so it goes on with the panel closed. The panel sets its mode and
// shows what it says. Switched off, it listens to nothing and runs nothing.
Item {
  id: root

  // Given by the shell, which loads it.
  property var shell: null

  // "off", "on" or "glass", kept between sessions.
  readonly property string mode: Model.wallpaperMode(saved.text())
  readonly property bool wanted: mode !== "off"
  readonly property bool running: process.running
  // Why it isn't drawing: "off", "failed", "battery", "screensaver",
  // "fullscreen", "window" or "quiet", or "" when nothing is in its way.
  readonly property string reason: Model.wallpaperReason({
    mode: mode, failed: failures >= 3, battery: wanted && UPower.onBattery, screensaver: screensavers > 0,
    fullscreen: covered, window: windowInView, playing: heard
  })
  // What Trance said when it couldn't run.
  property string error: ""

  function setMode(value) {
    failures = 0
    error = ""
    saved.setText(Model.wallpaperMode(value) + "\n")
  }

  FileView {
    id: saved
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/trance-wallpaper"
    blockLoading: true
    atomicWrites: true
    printErrors: false
  }

  // ------------------------------------------------------------ the process

  property int failures: 0
  property string shownMode: ""
  // Set while a wallpaper this service stopped is on its way out.
  property bool stopping: false

  onReasonChanged: settle.restart()
  onModeChanged: settle.restart()
  Component.onCompleted: {
    if (wanted) refresh.restart()
    settle.restart()
  }

  // A moment's wait, so that passing a workspace doesn't start it over.
  Timer {
    id: settle
    interval: 1200
    onTriggered: root.apply()
  }

  function apply() {
    if (process.running && (reason !== "" || shownMode !== mode)) {
      // Started again, if it is to be, once this one is gone.
      stopping = true
      process.running = false
    } else if (!process.running && reason === "" && !retry.running) {
      shownMode = mode
      // Ended by the kernel when the shell dies, however it dies, or it would
      // go on drawing with nothing left to stop it.
      process.command = ["setpriv", "--pdeathsig", "TERM", "trance", "wallpaper"].concat(mode === "glass" ? ["--glass"] : [])
      process.running = true
      steady.restart()
    }
  }

  Process {
    id: process
    stderr: StdioCollector { id: said; waitForEnd: true }
    onExited: function(exitCode) {
      steady.stop()
      if (root.stopping) {
        root.stopping = false
        settle.restart()
        return
      }
      root.error = Model.line(said.text, 160)
      root.failures += 1
      retry.restart()
    }
  }

  // Three times in a row, and it is left alone until the mode is set again.
  Timer { id: retry; interval: 5000; onTriggered: root.apply() }
  Timer { id: steady; interval: 60000; onTriggered: { root.failures = 0; root.error = "" } }

  // --------------------------------------------------- is anything playing

  readonly property bool playing: {
    if (!wanted) return false
    var players = Mpris.players.values
    for (var i = 0; i < players.length; ++i)
      if (players[i].isPlaying)
        return true
    return false
  }
  // Still true for a minute after the last player stops.
  property bool heard: false
  onPlayingChanged: {
    if (playing) {
      quiet.stop()
      heard = true
    } else {
      quiet.restart()
    }
  }
  Timer { id: quiet; interval: 60000; onTriggered: root.heard = false }

  // ------------------------------------------------------ what is on screen

  // Whether every screen shows a fullscreen window, as one Trance draws on
  // all of them, and whether Trance's own window is on a workspace in view.
  property bool covered: false
  property bool windowInView: false
  property int screensavers: 0

  onWantedChanged: if (wanted) refresh.restart()

  Connections {
    target: Hyprland
    enabled: root.wanted
    function onRawEvent(event) {
      switch (event.name) {
      case "openlayer":
        if (Model.isScreensaver(event.data)) root.screensavers += 1
        break
      case "closelayer":
        if (Model.isScreensaver(event.data)) root.screensavers = Math.max(0, root.screensavers - 1)
        break
      case "fullscreen": case "openwindow": case "closewindow": case "movewindowv2": case "workspacev2":
      case "moveworkspacev2": case "focusedmonv2": case "activespecialv2": case "monitoraddedv2": case "monitorremovedv2":
        refresh.restart()
      }
    }
  }

  // Asked once a burst of changes is over, and read once the answer is in.
  Timer {
    id: refresh
    interval: 100
    onTriggered: {
      Hyprland.refreshMonitors()
      Hyprland.refreshWorkspaces()
      Hyprland.refreshToplevels()
      look.restart()
    }
  }
  Timer {
    id: look
    interval: 150
    // By name, as a special workspace has no number.
    function name(workspace) { return workspace ? String(workspace.name || "") : "" }
    onTriggered: {
      var monitors = Hyprland.monitors.values
      var all = Hyprland.toplevels.values
      var windows = []
      for (var i = 0; i < all.length; ++i) {
        var ipc = all[i].lastIpcObject || {}
        windows.push({ app: String(ipc["class"] || ""), fullscreen: Number(ipc.fullscreen) || 0,
                       workspace: name(ipc.workspace) })
      }
      var shown = []
      for (var j = 0; j < monitors.length; ++j) {
        var monitor = monitors[j].lastIpcObject || {}
        shown.push({ active: name(monitor.activeWorkspace), special: name(monitor.specialWorkspace) })
      }
      root.covered = Model.allCovered(shown, windows)
      root.windowInView = Model.inView("trance", shown, windows)
    }
  }
}
