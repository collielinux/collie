import QtQuick
import Quickshell.Networking
import Quickshell.Services.UPower
import qs.Commons
import qs.Commons as Commons
import "../panels/network/Model.js" as NetworkModel
import "../panels/power/Model.js" as PowerModel

// The lock screen's corner readings: keyboard layout, battery, network. The
// full layout name, as on the bar: two English layouts type different passwords.
Row {
  id: root

  readonly property var layoutNames: Niri.keyboardLayoutNames
  readonly property string layoutName: layoutNames.length > 0
    ? String(layoutNames[Math.min(Number(Niri.keyboardLayouts.current_idx || 0), layoutNames.length - 1)] || "") : ""

  readonly property var battery: UPower.displayDevice
  readonly property bool batteryPresent: !!(battery && battery.isPresent)

  function connectedDevice(type) {
    var devices = Networking.devices ? Networking.devices.values : []
    for (var i = 0; i < devices.length; i++) {
      if (devices[i] && devices[i].type === type && devices[i].connected) return devices[i]
    }
    return null
  }

  readonly property var wifiDevice: connectedDevice(DeviceType.Wifi)
  readonly property string networkKind: connectedDevice(DeviceType.Wired) ? "ethernet" : (wifiDevice ? "wifi" : "disconnected")
  readonly property int wifiStrength: {
    var networks = wifiDevice && wifiDevice.networks ? wifiDevice.networks.values : []
    for (var i = 0; i < networks.length; i++) {
      if (networks[i] && networks[i].connected) return NetworkModel.connectedSignalStrength(networks[i].signalStrength, -1)
    }
    return 0
  }

  spacing: Style.space(18)

  component Reading: Text {
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    color: Commons.Color.lock.text
    font.family: Style.font.family
    font.pixelSize: Style.font.subtitle
  }

  Reading {
    objectName: "lockLayout"
    visible: text.length > 0
    text: root.layoutName

    MouseArea {
      anchors.fill: parent
      enabled: root.layoutNames.length > 1
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: Niri.switchKeyboardLayout()
    }
  }

  Row {
    anchors.verticalCenter: parent.verticalCenter
    visible: root.batteryPresent
    spacing: Style.space(6)

    Reading {
      font.pixelSize: Style.font.heading
      text: PowerModel.batteryIcon(root.battery, UPower.onBattery, {
        Charging: UPowerDeviceState.Charging,
        Discharging: UPowerDeviceState.Discharging,
        FullyCharged: UPowerDeviceState.FullyCharged,
        PendingCharge: UPowerDeviceState.PendingCharge
      })
    }

    Reading {
      text: Commons.I18n.formatNumber(Math.round(PowerModel.batteryFraction(root.battery) * 100)) + "%"
    }
  }

  Reading {
    font.pixelSize: Style.font.heading
    text: NetworkModel.connectionIcon(root.networkKind, root.wifiStrength, "unknown")
  }
}
