import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Trance in the bar: its five bars, lit while its window is open, and in the
// accent colour while the wallpaper is on. A click opens a panel
// that starts and quits it, changes and finds presets, picks what it listens
// to, and installs or updates it. Scrolling the bars changes the preset, and
// a middle click picks one at random.
//
//   omarchy-shell insomniarox.trance toggle    opens or closes the panel
Panel {
  id: root
  moduleName: "insomniarox.trance"
  ipcTarget: "insomniarox.trance"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  // The keyboard's place in the panel: an index into stops, which lists the
  // controls on show from top to bottom.
  property bool cursorActive: false
  // The hero's bars, clicked, show the keys for Trance's secret preset.
  property bool secretShown: false
  // The user's own lists, shown from the icon in the Lists header. Kept
  // while the shell runs, so whoever uses them opens them once.
  property bool ownListsShown: false
  // Whether one of the lists' pickers has its popup, and so the keys.
  property bool listPopupOpen: false
  readonly property bool hasOwnLists: trance.lists.some(function(l) { return l.own })
  readonly property var shownLists: trance.lists.filter(function(l) { return !l.own || root.ownListsShown })
  property int cursor: 0
  readonly property var stops: {
    var list = []
    if (trance.installed) list.push("switch")
    if (trance.running) list.push("previous", "random", "next", "mashup", "hold", "preset")
    if (trance.running && hasOwnLists) list.push("own-lists")
    if (trance.running)
      for (let i = 0; i < shownLists.length; ++i) list.push("list-" + i)
    if (trance.running && trance.stateKnown && trance.sources.length > 0) list.push("source")
    if (wallpaperShown) list.push("wallpaper-off", "wallpaper-on", "wallpaper-glass")
    if (!trance.installed && trance.checked) list.push("install")
    if (trance.pinNewer || trance.pluginFirst) list.push("update")
    return list
  }
  readonly property string stop: cursorActive && stops.length > 0 ? stops[Math.min(cursor, stops.length - 1)] : ""

  // The plugin's service, which runs the wallpaper. Null until the shell has
  // loaded it, which may be after the bar.
  readonly property var wallpaper: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
  // What the five bars say, here and in the panel, is two things at once: their
  // colour that the wallpaper is switched on, drawing or waiting, and their
  // brightness that Trance's window is open.
  readonly property bool wallpaperOn: wallpaper !== null && wallpaper.wanted
  // Also while one switched on waits for a newer Trance, to say so and be
  // switched off.
  readonly property bool wallpaperShown: wallpaper !== null && (trance.canWallpaper || wallpaper.mode !== "off")

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  TranceControl { id: trance }

  onOpenedChanged: {
    if (opened) {
      trance.refresh()
      if (wallpaper !== null) wallpaper.lookAgain()
    } else {
      cursorActive = false
      secretShown = false
      cursor = 0
    }
  }

  function moveCursor(step) {
    if (!cursorActive) {
      cursorActive = true
      return
    }
    cursor = Math.max(0, Math.min(stops.length - 1, cursor + step))
  }

  function toggleRunning() {
    if (trance.busy)
      return
    if (trance.running) trance.quit()
    else trance.start()
  }

  function activate(name) {
    if (name === "switch") toggleRunning()
    else if (name === "previous") trance.previous()
    else if (name === "random") trance.random()
    else if (name === "next") trance.next()
    else if (name === "mashup") trance.mashup()
    else if (name === "hold") trance.hold()
    else if (name === "preset" && panel.loadedContent) panel.loadedContent.presetPicker.open()
    else if (name === "own-lists") ownListsShown = !ownListsShown
    else if (name.indexOf("list-") === 0 && panel.loadedContent) panel.loadedContent.listPickers.itemAt(Number(name.slice(5))).open()
    else if (name === "source" && panel.loadedContent) panel.loadedContent.sourcePicker.open()
    else if (name.indexOf("wallpaper-") === 0) wallpaper.setMode(name.slice(10))
    else if (name === "install" || name === "update") install()
  }

  function install() {
    if (trance.pluginFirst)
      trance.updatePlugin()
    else if (!trance.install())
      return
    close()
  }

  // The hero's status line: what Trance is doing, in a few words.
  readonly property string meta: {
    if (!trance.checked) return strings.t("state.looking")
    if (!trance.installed) return strings.t("state.missing")
    if (trance.starting) return strings.t("state.starting")
    if (!trance.running) return strings.t("state.stopped")
    if (trance.ancient) return strings.t("state.ancient")
    if (trance.windowOlder) return strings.t("state.older").arg(trance.window)
    if (trance.preset === "") return strings.t("state.running")
    return (trance.locked ? strings.t("state.holding") : strings.t("state.showing")).arg(trance.preset)
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    tooltipText: trance.running && trance.preset !== "" ? trance.preset : strings.t("tooltip")
    iconComponent: Component {
      TranceIcon {
        iconSize: button.iconSize
        color: root.wallpaperOn ? Commons.Color.accent : trance.running ? root.barForeground : Qt.darker(root.barForeground, 1.55)
        opacity: trance.running ? 1.0 : 0.6
        Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.MiddleButton) {
        if (trance.running) trance.random()
      } else {
        root.toggle()
      }
    }
    onWheelMoved: function(delta) {
      if (!trance.running || delta === 0) return
      if (delta > 0) trance.previous()
      else trance.next()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(560))

    content: PanelKeyCatcher {
      id: keys
      property alias presetPicker: presetPicker
      property alias sourcePicker: sourcePicker
      property alias listPickers: listPickers
      blocked: presetPicker.popupOpen || sourcePicker.popupOpen || root.listPopupOpen
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      onMoveRequested: function(dx, dy) { root.moveCursor(dy !== 0 ? dy : dx) }
      onActivateRequested: if (root.cursorActive) root.activate(root.stop)
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (!trance.running) return
        var key = t.toLowerCase()
        if (key === "n") trance.next()
        else if (key === "p") trance.previous()
        else if (key === "r") trance.random()
        else if (key === "m") trance.mashup()
        // Shift+H: the shell takes a plain h, j, k or l as an arrow key.
        else if (key === "h") trance.hold()
      }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        Item {
          id: header
          width: parent.width
          implicitHeight: hero.implicitHeight
          // The switch is the hero's trailing control, whose `root` is the
          // hero; it reaches the panel through these.
          readonly property bool ringVisible: root.stop === "switch"

          PanelHero {
            id: hero
            width: parent.width
            title: "Trance"
            meta: root.meta
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconOpacity: trance.running ? 1.0 : 0.5
            iconComponent: Component {
              Item {
                implicitWidth: heroIcon.width
                implicitHeight: heroIcon.height

                TranceIcon {
                  id: heroIcon
                  iconSize: Style.font.display
                  color: root.wallpaperOn || root.secretShown ? Commons.Color.accent : root.foreground
                  // Gives a little when pressed, so the click is felt.
                  scale: secretMouse.pressed ? 0.92 : 1
                  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
                }
                MouseArea {
                  id: secretMouse
                  anchors.fill: parent
                  onClicked: root.secretShown = !root.secretShown
                }
              }
            }
            trailingControl: Component {
              ToggleSwitch {
                id: power
                visible: trance.installed
                checked: trance.running || trance.starting
                busy: trance.busy
                hasCursor: header.ringVisible
                foreground: hero.foreground
                onToggled: root.toggleRunning()

                PanelToolTip {
                  visible: power.containsMouse
                  text: trance.running ? strings.t("action.quit") : strings.t("action.start")
                  fontFamily: hero.fontFamily
                }
              }
            }
          }
        }

        // Ten keycaps: what to type on Trance's picture for the preset no
        // list shows. Arrows and letters keep their order in every language.
        Column {
          id: secret
          width: parent.width
          spacing: Style.space(8)
          visible: opacity > 0
          opacity: root.secretShown ? 1 : 0
          scale: root.secretShown ? 1 : 0.97
          Behavior on opacity { NumberAnimation { duration: Style.duration(root.secretShown ? 180 : 120); easing.type: Easing.OutCubic } }
          Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: strings.t("secret.how")
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          Row {
            spacing: Style.space(4)
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            Repeater {
              // md-arrow_up, _down, _left and _right, weighted like the letters.
              model: ["󰁝", "󰁝", "󰁅", "󰁅", "󰁍", "󰁔", "󰁍", "󰁔", "B", "A"]
              BorderSurface {
                required property string modelData
                width: Style.space(26)
                height: Style.space(26)
                radius: Style.spacing.labelGap
                color: Style.normalFillFor(root.foreground, Commons.Color.accent)
                borderSpec: Border.controlSpec("normal", root.foreground, Commons.Color.accent)

                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }
              }
            }
          }
        }

        Text {
          width: parent.width
          visible: text !== ""
          textFormat: Text.PlainText
          wrapMode: Text.Wrap
          text: trance.notice
          color: Commons.Color.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Column {
          visible: trance.running
          width: parent.width
          spacing: Style.space(10)

          PanelSeparator { width: parent.width; foreground: root.foreground }
          PanelSectionHeader { text: strings.t("section.preset"); foreground: root.foreground; fontFamily: root.fontFamily }

          Row {
            spacing: Style.space(6)
            // Previous and next keep their places in every language.
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            Button {
              iconText: "󰒮"
              tooltipText: strings.t("action.previous")
              foreground: root.foreground
              fontFamily: root.fontFamily
              hasCursor: root.stop === "previous"
              enabled: !trance.busy
              onClicked: trance.previous()
            }
            Button {
              iconText: "󰒝"
              tooltipText: strings.t("action.random")
              foreground: root.foreground
              fontFamily: root.fontFamily
              hasCursor: root.stop === "random"
              enabled: !trance.busy
              onClicked: trance.random()
            }
            Button {
              iconText: "󰒭"
              tooltipText: strings.t("action.next")
              foreground: root.foreground
              fontFamily: root.fontFamily
              hasCursor: root.stop === "next"
              enabled: !trance.busy
              onClicked: trance.next()
            }
            Button {
              text: strings.t("action.mashup")
              tooltipText: strings.t("action.mashupTip")
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              hasCursor: root.stop === "mashup"
              enabled: !trance.busy
              onClicked: trance.mashup()
            }
            Button {
              text: strings.t("action.hold")
              tooltipText: strings.t("action.holdTip")
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              selected: trance.locked
              hasCursor: root.stop === "hold"
              enabled: !trance.busy
              onClicked: trance.hold()
            }
          }

          SearchableDropdown {
            id: presetPicker
            width: parent.width
            showLabel: false
            value: trance.preset
            options: trance.presets
            triggerLabel: trance.preset !== "" ? trance.preset : strings.t("preset.pick")
            placeholderText: strings.tn("preset.search", trance.presets.length).arg(Commons.I18n.formatNumber(trance.presets.length))
            foreground: root.foreground
            fontFamily: root.fontFamily
            hasCursor: root.stop === "preset"
            onChanged: function(value) { trance.show(value) }
          }
        }

        // Favorites and, behind the header's icon, the lists the user made.
        // Skipped isn't one.
        Column {
          visible: trance.running && trance.lists.length > 0
          width: parent.width
          spacing: Style.space(10)

          PanelSeparator { width: parent.width; foreground: root.foreground }

          Item {
            width: parent.width
            implicitHeight: Math.max(listsHeader.implicitHeight, ownListsButton.visible ? ownListsButton.implicitHeight : 0)

            PanelSectionHeader {
              id: listsHeader
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("section.lists")
              foreground: root.foreground
              fontFamily: root.fontFamily
            }
            Button {
              id: ownListsButton
              visible: root.hasOwnLists
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              // md-playlist_music
              iconText: "󰲸"
              tooltipText: root.ownListsShown ? strings.t("lists.hideOwn") : strings.t("lists.showOwn")
              foreground: root.foreground
              fontFamily: root.fontFamily
              selected: root.ownListsShown
              hasCursor: root.stop === "own-lists"
              onClicked: root.ownListsShown = !root.ownListsShown
            }
          }

          Repeater {
            id: listPickers
            model: root.shownLists

            // A picker that never holds a value, so its row keeps the list's
            // name after a pick; what shows is in the hero.
            SearchableDropdown {
              required property var modelData
              required property int index
              width: parent.width
              showLabel: false
              value: ""
              options: modelData.presets
              triggerLabel: modelData.own ? modelData.name : strings.t("lists." + modelData.name.toLowerCase())
              placeholderText: strings.tn("preset.search", modelData.presets.length).arg(Commons.I18n.formatNumber(modelData.presets.length))
              emptyText: modelData.presets.length > 0 ? Commons.I18n.t("common.noMatches")
                : modelData.name === "Favorites" && !modelData.own ? strings.t("lists.noFavorites") : strings.t("lists.empty")
              foreground: root.foreground
              fontFamily: root.fontFamily
              hasCursor: root.stop === "list-" + index
              onPopupOpenChanged: root.listPopupOpen = popupOpen
              onChanged: function(name) {
                value = ""
                trance.show(name)
              }
            }
          }
        }

        Column {
          visible: trance.running && trance.stateKnown && trance.sources.length > 0
          width: parent.width
          spacing: Style.space(10)

          PanelSeparator { width: parent.width; foreground: root.foreground }
          PanelSectionHeader { text: strings.t("section.source"); foreground: root.foreground; fontFamily: root.fontFamily }

          Dropdown {
            id: sourcePicker
            width: parent.width
            showLabel: false
            value: trance.source
            options: trance.sources
            foreground: root.foreground
            fontFamily: root.fontFamily
            hasCursor: root.stop === "source"
            onChanged: function(value) { trance.listenTo(value) }
          }
        }

        Column {
          visible: root.wallpaperShown
          width: parent.width
          spacing: Style.space(10)

          PanelSeparator { width: parent.width; foreground: root.foreground }
          PanelSectionHeader { text: strings.t("section.wallpaper"); foreground: root.foreground; fontFamily: root.fontFamily }

          ButtonGroup {
            options: [
              { value: "off", label: strings.t("wallpaper.off") },
              { value: "on", label: strings.t("wallpaper.on") },
              { value: "glass", label: strings.t("wallpaper.glass"), tooltip: strings.t("wallpaper.glassTip") }
            ]
            value: root.wallpaper ? root.wallpaper.mode : "off"
            foreground: root.foreground
            fontFamily: root.fontFamily
            focusable: false
            cursorIndex: ["wallpaper-off", "wallpaper-on", "wallpaper-glass"].indexOf(root.stop)
            onChanged: function(value) { root.wallpaper.setMode(value) }
          }

          // Why it isn't drawing, so a wallpaper that is on but not there
          // doesn't look broken.
          Text {
            width: parent.width
            visible: root.wallpaper !== null && root.wallpaper.mode !== "off"
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            text: {
              if (!root.wallpaper) return ""
              var reason = root.wallpaper.reason
              if (reason === "failed" && root.wallpaper.error !== "") return root.wallpaper.error
              return strings.t("wallpaper." + (reason === "" ? "showing" : reason))
            }
            color: root.wallpaper && root.wallpaper.reason === "failed" ? Commons.Color.urgent : root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }

        Button {
          visible: trance.checked && !trance.installed
          width: parent.width
          text: strings.t("action.install")
          foreground: root.foreground
          fontFamily: root.fontFamily
          bordered: true
          hasCursor: root.stop === "install"
          onClicked: root.install()
        }

        Column {
          visible: trance.pinNewer || trance.pluginFirst
          width: parent.width
          spacing: Style.space(10)

          PanelSeparator { width: parent.width; foreground: root.foreground }

          Item {
            width: parent.width
            implicitHeight: Math.max(updateText.implicitHeight, updateButton.implicitHeight)

            Text {
              id: updateText
              anchors.left: parent.left
              anchors.right: updateButton.left
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              elide: Text.ElideRight
              text: trance.pluginFirst ? strings.t("update.plugin").arg(trance.latest) : strings.t("update.out").arg(trance.pin ? trance.pin.version : "")
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Button {
              id: updateButton
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("action.update")
              foreground: root.foreground
              fontFamily: root.fontFamily
              bordered: true
              hasCursor: root.stop === "update"
              onClicked: root.install()
            }
          }
        }

        // Last and faint: wanted now and then, and in nobody's way.
        Text {
          width: parent.width
          visible: trance.version !== ""
          horizontalAlignment: Text.AlignRight
          textFormat: Text.PlainText
          text: trance.version
          color: root.dim
          opacity: 0.6
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
