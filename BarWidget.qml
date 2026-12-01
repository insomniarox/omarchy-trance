import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Trance in the bar: a click opens a card that installs, starts, steers and
// stops it, and says when a newer one is out. Everything goes through the
// `trance` command; nothing runs while the card is closed.
BarWidget {
  id: root
  moduleName: "insomniarox.trance"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string releases: "https://github.com/insomniarox/trance/releases"
  readonly property string packageUrl: releases + "/latest/download/trance-x86_64.pkg.tar.zst"

  property bool popupOpen: false
  function close() { popupOpen = false }

  // What the last look found. checked is false until the first answer.
  property bool checked: false
  property bool installed: false
  property bool running: false
  property string version: ""
  property string window: ""
  property string preset: ""
  property string latest: ""
  // A sentence for the card, from the last thing that went wrong.
  property string notice: ""
  readonly property bool busy: steering.running || looking.running

  // The card's colour and font, the bar's once it has one.
  readonly property color ink: bar ? bar.foreground : Commons.Color.popups.text
  readonly property string face: bar ? bar.fontFamily : Style.font.family

  readonly property bool windowOlder: running && window !== version
  readonly property bool updateOut: installed && Model.newer(latest, version)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Trance's own icon, its five bars, drawn in the bar's colour: no glyph
    // in the icon font is close enough.
    labelVisible: false
    hasVisualContent: true
    fixedWidth: vertical ? -1 : Style.bar.iconSlot
    fixedHeight: vertical ? Style.bar.iconSlot : -1
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) { root.popupOpen = !root.popupOpen }

    Item {
      id: mark
      // The icon's bars span 42 by 44 of its 64; k turns those units into
      // pixels at the bar's icon size.
      readonly property real k: Style.bar.iconSize / 44
      width: 42 * k
      height: 44 * k
      anchors.centerIn: parent
      scale: button.pressScale

      Repeater {
        model: [[0, 15, 14], [9, 6, 32], [18, 0, 44], [27, 9, 26], [36, 17, 10]]
        Rectangle {
          required property var modelData
          x: modelData[0] * mark.k
          y: modelData[1] * mark.k
          width: 6 * mark.k
          height: modelData[2] * mark.k
          radius: width / 2
          color: button.foreground
          antialiasing: true
        }
      }
    }
  }

  onPopupOpenChanged: {
    if (!popupOpen)
      return
    notice = ""
    look()
    if (!latestCheck.running)
      latestCheck.running = true
  }

  // `trance` with these arguments, or 127 if there is none. The arguments
  // travel as arguments, never inside the script.
  function trance(args) {
    return ["sh", "-c", "command -v trance >/dev/null || exit 127; exec trance \"$@\"", "trance"].concat(args)
  }

  function look() {
    if (!looking.running)
      looking.running = true
  }

  function steer(word) {
    if (steering.running)
      return
    notice = ""
    steering.word = word
    steering.command = trance([word])
    steering.running = true
  }

  function start() {
    notice = ""
    Quickshell.execDetached(["trance", "open"])
    waitForWindow.tries = 0
    waitForWindow.start()
  }

  function install() {
    // Downloaded first, then installed from the file: given the address,
    // pacman also asks for a .sig beside it, which the release has none of,
    // and gives up. A file on disk needs none (LocalFileSigLevel is
    // Optional). In a subshell, so the terminal reports its exit code, and
    // the address is this file's own, so nothing from outside reaches the
    // command line.
    const file = "\"$dir/trance-x86_64.pkg.tar.zst\""
    Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation",
      "(dir=$(mktemp -d) && trap 'rm -rf \"$dir\"' EXIT && curl -fL --max-time 300 -o " + file + " " + packageUrl
      + " && sudo pacman -U " + file + ")"])
    close()
  }

  Process {
    id: looking
    command: root.trance(["version", "--json"])
    stdout: StdioCollector { id: lookingOut; waitForEnd: true }
    onExited: function(exitCode) {
      root.checked = true
      const found = exitCode === 0 ? Model.parseVersion(lookingOut.text) : null
      root.installed = exitCode !== 127
      root.running = !!found && found.running
      root.version = found ? found.version : ""
      root.window = found ? found.window : ""
      if (!found && root.installed)
        root.notice = strings.t("notice.noVersion")
      if (root.running && root.window !== "")
        current.running = true
      else
        root.preset = ""
    }
  }

  Process {
    id: current
    command: root.trance(["current"])
    stdout: StdioCollector { id: currentOut; waitForEnd: true }
    onExited: function(exitCode) { root.preset = exitCode === 0 ? Model.line(currentOut.text, 60) : "" }
  }

  Process {
    id: steering
    property string word: ""
    stdout: StdioCollector { id: steeringOut; waitForEnd: true }
    stderr: StdioCollector { id: steeringErr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        const said = Model.line(steeringErr.text || steeringOut.text, 160)
        root.notice = said !== "" ? said : strings.t("notice.failed")
      }
      root.look()
    }
  }

  // The window takes a moment to open its socket.
  Timer {
    id: waitForWindow
    property int tries: 0
    interval: 500
    repeat: true
    onTriggered: {
      tries += 1
      if (root.running || tries > 10) {
        stop()
        if (!root.running)
          root.notice = strings.t("notice.noStart")
        return
      }
      root.look()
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

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: "Trance"
        color: root.ink
        font.family: root.face
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        wrapMode: Text.Wrap
        color: Qt.darker(root.ink, 1.3)
        font.family: root.face
        font.pixelSize: Style.font.bodySmall
        text: !root.checked ? strings.t("state.looking")
            : !root.installed ? strings.t("state.missing")
            : !root.running ? strings.t("state.stopped").arg(root.version)
            : root.window === "" ? strings.t("state.ancient")
            : root.windowOlder ? strings.t("state.older").arg(root.window).arg(root.version)
            : root.preset !== "" ? strings.t("state.showing").arg(root.version).arg(root.preset)
            : strings.t("state.running").arg(root.version)
      }

      Text {
        textFormat: Text.PlainText
        width: parent.width
        wrapMode: Text.Wrap
        visible: text !== ""
        color: root.ink
        font.family: root.face
        font.pixelSize: Style.font.bodySmall
        text: root.notice
      }

      Row {
        spacing: Style.space(6)
        visible: root.checked
        // Previous and next keep their places in every language.
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true

        Button {
          visible: !root.installed
          text: strings.t("action.install")
          foreground: root.ink
          bordered: true
          onClicked: root.install()
        }
        Button {
          visible: root.installed && !root.running
          text: strings.t("action.start")
          foreground: root.ink
          bordered: true
          enabled: !waitForWindow.running
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.start()
        }
        Button {
          visible: root.running
          iconText: "󰒮"
          tooltipText: strings.t("action.previous")
          foreground: root.ink
          enabled: !root.busy
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.steer("previous")
        }
        Button {
          visible: root.running
          iconText: "󰒝"
          tooltipText: strings.t("action.random")
          foreground: root.ink
          enabled: !root.busy
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.steer("random")
        }
        Button {
          visible: root.running
          iconText: "󰒭"
          tooltipText: strings.t("action.next")
          foreground: root.ink
          enabled: !root.busy
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.steer("next")
        }
        Button {
          visible: root.running
          text: strings.t("action.quit")
          foreground: root.ink
          bordered: true
          enabled: !root.busy
          opacity: enabled ? 1.0 : 0.4
          onClicked: root.steer("quit")
        }
      }

      PanelSeparator {
        visible: root.updateOut
        foreground: root.ink
      }

      Row {
        visible: root.updateOut
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          color: root.ink
          font.family: root.face
          font.pixelSize: Style.font.bodySmall
          text: strings.t("update.out").arg(root.latest)
        }
        Button {
          text: strings.t("action.update")
          foreground: root.ink
          bordered: true
          onClicked: root.install()
        }
      }
    }
  }
}
