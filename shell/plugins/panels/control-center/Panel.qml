import QtQuick
import Quickshell.Networking
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// One bar icon for Wi-Fi, Bluetooth, brightness, and volume. The panel holds
// the switches and sliders used most; each of its parts opens the full panel
// it belongs to.
//
// Those are the ordinary network, Bluetooth, display, and audio panels, built
// here without an icon of their own. Hotkeys and `collie-shell shell summon`
// find them through hostedPanels (Bar.slotPanel), and they open from this icon.
Panel {
  id: root
  moduleName: "collie.control-center"
  ipcTarget: "collie.control-center"

  readonly property var network: networkHost.item
  readonly property var bluetooth: bluetoothHost.item
  readonly property var display: displayHost.item
  readonly property var audio: audioHost.item
  readonly property var hostedPanels: ({
    "collie.network": network,
    "collie.bluetooth": bluetooth,
    "collie.monitor": display,
    "collie.audio": audio
  })

  readonly property bool wired: !!network && network.kind === "ethernet"
  readonly property bool networkOn: wired || (!!network && network.canToggleWifi && Networking.wifiEnabled)
  readonly property bool bluetoothOn: !!bluetooth && !!bluetooth.adapter && bluetooth.adapter.enabled
  readonly property bool hasBrightness: !!display && display.brightnessAvailable
  readonly property bool hasVolume: !!audio && audio.hasOutput

  readonly property string networkStatus: {
    if (!network) return ""
    if (network.restricted) return Commons.I18n.t("network.limitedAccess")
    if (wired) return Commons.I18n.t("bluetooth.connectedStatus")
    if (!networkOn) return Commons.I18n.t("bluetooth.turnedOff")
    if (network.connectedWifiNetwork) return network.connectedWifiNetwork.name
    return network.kind === "wifi" && network.info.ssid ? network.info.ssid : Commons.I18n.t("network.disconnected")
  }
  readonly property string bluetoothStatus: {
    if (!bluetooth || !bluetooth.adapter) return Commons.I18n.t("bluetooth.noAdapter")
    if (!bluetoothOn) return Commons.I18n.t("bluetooth.turnedOff")
    var connected = bluetooth.connectedDevices
    if (connected.length > 0) return bluetooth.deviceLabel(connected[0])
    return Commons.I18n.t("network.disconnected")
  }

  // The one cursor, for keyboard and mouse: "network", "bluetooth", "display"
  // or "audio".
  property string focused: "network"
  property bool cursorActive: false
  property real wheelAccumulator: 0

  function details(part) {
    var panels = { network: network, bluetooth: bluetooth, display: display, audio: audio }
    if (panels[part]) panels[part].open()
  }

  function toggleNetwork() {
    if (network && network.canToggleWifi) network.toggleNetwork()
  }

  function toggleBluetooth() {
    if (bluetooth) bluetooth.toggleBluetooth()
  }

  function moveCursor(dx, dy) {
    var tile = focused === "network" || focused === "bluetooth"
    if (dy > 0) focused = tile ? "display" : "audio"
    else if (dy < 0) focused = focused === "audio" ? "display" : tile ? focused : "network"
    else if (tile) focused = dx > 0 ? "bluetooth" : "network"
    else if (focused === "display" && hasBrightness) display.setBrightness(display.brightnessPercent + dx * 5)
    else if (focused === "audio" && hasVolume) audio.setOutputVolume(audio.outputVolume + dx * 0.05)
  }

  onOpenedChanged: {
    if (!opened) return
    focused = "network"
    cursorActive = false
    if (display) display.refresh()
  }

  // Brightness has no change signal, so while its slider is on screen it's
  // read again now and then, as the display panel does.
  Timer {
    interval: 5000
    running: root.opened
    repeat: true
    onTriggered: if (root.display) root.display.refresh()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // As large as the icon and never drawn, so a hosted panel hangs from it.
  component HostedPanel: Loader {
    id: host
    property string panelId: ""

    anchors.fill: parent
    visible: false
    sourceComponent: {
      var registry = root.bar ? root.bar.barWidgetRegistry : null
      var widget = registry ? registry.widgets[host.panelId] : null
      return widget ? widget.component : null
    }
    onLoaded: item.bar = Qt.binding(function() { return root.bar })
  }

  HostedPanel { id: networkHost; panelId: "collie.network" }
  HostedPanel { id: bluetoothHost; panelId: "collie.bluetooth" }
  HostedPanel { id: displayHost; panelId: "collie.monitor" }
  HostedPanel { id: audioHost; panelId: "collie.audio" }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󱕂"
    active: !!root.network && root.network.restricted
    onPressed: function(b) {
      if (b === Qt.RightButton && root.audio) root.audio.toggleAllMuted()
      else root.toggle()
    }
    onWheelMoved: function(delta) {
      if (!root.hasVolume) return
      var wheel = Util.wheelSteps(root.wheelAccumulator, delta)
      root.wheelAccumulator = wheel.remainder
      if (wheel.steps === 0) return
      root.audio.showVolumeOsd(root.audio.setOutputVolume(root.audio.outputVolume + wheel.steps * 0.05))
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(380))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dx, dy)
      }
      onActivateRequested: if (root.cursorActive) root.details(root.focused)
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(t) {
        if (t === "w" || t === "W") root.toggleNetwork()
        else if (t === "b" || t === "B") root.toggleBluetooth()
        else if ((t === "m" || t === "M") && root.hasVolume) root.audio.toggleOutputMute()
      }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(10)

        Row {
          id: tiles
          width: parent.width
          spacing: Style.space(10)

          Tile {
            part: "network"
            glyph: root.network ? root.network.icon : ""
            title: root.wired ? Commons.I18n.t("network.ethernet") : "Wi-Fi"
            status: root.networkStatus
            on: root.networkOn
            onToggled: root.toggleNetwork()
          }

          Tile {
            part: "bluetooth"
            glyph: root.bluetooth && root.bluetooth.icon ? root.bluetooth.icon : "󰂲"
            title: Commons.I18n.t("bluetooth.title")
            status: root.bluetoothStatus
            on: root.bluetoothOn
            onToggled: root.toggleBluetooth()
          }
        }

        Control {
          part: "display"
          glyph: "󰃟"
          title: Commons.I18n.t("monitor.display")
          available: root.hasBrightness
          percent: root.hasBrightness ? root.display.brightnessPercent : 0
          onMoved: function(value) { root.display.previewBrightness(root.display.focusedMonitor, value) }
          onReleased: function(value) { root.display.setBrightness(value) }
        }

        Control {
          part: "audio"
          glyph: root.audio && root.audio.outputIcon() ? root.audio.outputIcon() : ""
          title: Commons.I18n.t("controlCenter.volume")
          available: root.hasVolume
          percent: root.hasVolume ? root.audio.outputVolume * 100 : 0
          muted: root.hasVolume && root.audio.outputMuted
          onMoved: function(value) { root.audio.setOutputVolume(value / 100) }
          onReleased: function(value) { root.audio.setOutputVolume(value / 100) }
          onRightClicked: if (root.hasVolume) root.audio.toggleOutputMute()
        }
      }
    }
  }

  // A radio: the round mark turns it on and off, the rest opens its panel.
  component Tile: BorderSurface {
    id: tile

    property string part: ""
    property string glyph: ""
    property string title: ""
    property string status: ""
    property bool on: false
    readonly property bool hasCursor: root.cursorActive && root.focused === part

    signal toggled()

    width: (tiles.width - tiles.spacing) / 2
    height: Style.space(56)
    radius: Style.cornerRadius
    color: hasCursor ? Style.hoverFillFor(root.bar.foreground, Commons.Color.accent)
      : Style.normalFillFor(root.bar.foreground, Commons.Color.accent)
    borderSpec: Border.controlSpec(hasCursor ? "hover-cursor" : "normal", root.bar.foreground, Commons.Color.accent)

    Behavior on color { ColorAnimation { duration: Style.duration(120) } }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (containsMouse) {
        root.cursorActive = true
        root.focused = tile.part
      }
      onClicked: function(mouse) {
        if (mouse.button === Qt.RightButton) tile.toggled()
        else root.details(tile.part)
      }
    }

    Rectangle {
      id: mark
      anchors.left: parent.left
      anchors.leftMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(34)
      height: width
      radius: Style.cornerRadius > 0 ? height / 2 : 0
      color: tile.on ? Commons.Color.accent : Util.alpha(root.bar.foreground, 0.12)

      Behavior on color { ColorAnimation { duration: Style.duration(120) } }

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: tile.glyph
        color: tile.on ? Commons.Color.popups.background : root.bar.foreground
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.title
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.toggled()
      }
    }

    Column {
      anchors.left: mark.right
      anchors.leftMargin: Style.space(10)
      anchors.right: parent.right
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: tile.title
        color: root.bar.foreground
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        elide: Text.ElideRight
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: tile.status
        color: Util.alpha(root.bar.foreground, 0.65)
        font.family: root.bar.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }
  }

  // A slider under a heading that opens the full panel.
  component Control: CursorSurface {
    id: control

    property string part: ""
    property string glyph: ""
    property string title: ""
    property bool available: false
    property bool muted: false
    property real percent: 0

    signal moved(real value)
    signal released(real value)
    signal rightClicked()

    width: parent.width
    implicitHeight: controlColumn.implicitHeight + Style.space(20)
    height: implicitHeight
    foreground: root.bar.foreground
    hasCursor: root.cursorActive && root.focused === part
    // The same card as the tiles above.
    bordered: true
    color: hasCursor ? fill : Style.normalFillFor(foreground, accent)

    HoverHandler {
      onHoveredChanged: if (hovered) {
        root.cursorActive = true
        root.focused = control.part
      }
    }

    // Everything but the slider, laid over it below.
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: root.details(control.part)
    }

    Column {
      id: controlColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.margins: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)

      Item {
        width: parent.width
        implicitHeight: heading.implicitHeight

        Text {
          id: mark
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(24)
          textFormat: Text.PlainText
          text: control.glyph
          color: root.bar.foreground
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.title
        }

        Text {
          id: heading
          anchors.left: mark.right
          anchors.leftMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: control.title
          color: root.bar.foreground
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          anchors.right: more.left
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          visible: control.available
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(Math.round(slider.dragging ? slider.liveValue : control.percent)) + "%"
          color: Util.alpha(root.bar.foreground, 0.65)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Text {
          id: more
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Commons.I18n.rightToLeft ? "󰅁" : "󰅂"
          color: Util.alpha(root.bar.foreground, 0.65)
          font.family: root.bar.fontFamily
          font.pixelSize: Style.font.body
        }
      }

      PanelSlider {
        id: slider
        visible: control.available
        width: parent.width
        height: knobSize + Style.spacing.sm
        bar: root.bar
        maximum: 100
        integer: true
        step: 5
        fillColor: Commons.Color.accent
        opacity: control.muted ? 0.4 : 1
        value: control.percent
        onMoved: function(value) { control.moved(value) }
        onReleased: function(value) { control.released(value) }
        onRightClicked: control.rightClicked()
      }
    }
  }
}
