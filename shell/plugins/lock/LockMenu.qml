import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../menu/MenuModel.js" as MenuModel

// The Collie mark in the lock screen's corner, and the small menu under it: the
// Collie menu's System rows that make sense while locked. The rows come from
// the shipped menu, so labels, icons, guards and actions stay the same, but
// only the ids named here, and never from the user's own menu file: nothing
// that opens a window or a prompt may run in front of a locked session.
Item {
  id: root

  readonly property var allowedIds: ["system.screensaver", "system.suspend", "system.hibernate", "system.logout", "system.reboot", "system.shutdown"]
  property bool opened: false
  property int selected: -1
  property var whenResults: ({})
  readonly property var catalog: {
    try {
      return JSON.parse(catalogFile.text())
    } catch (e) {
      return ({})
    }
  }
  readonly property var entries: MenuModel.applyTranslations(MenuModel.parseMenuJsonc(menuFile.text()), root.catalog)
    .filter(function(entry) { return root.allowedIds.indexOf(entry.id) >= 0 })
  readonly property var rows: entries.filter(function(entry) { return !entry.when || root.whenResults[entry.id] === true })

  // The menu is up, and later gone: the password field takes the keys again.
  signal closed()
  signal actionRequested(string command)
  signal screensaverRequested()

  implicitWidth: mark.width
  implicitHeight: mark.height

  function open() {
    if (opened) return
    selected = -1
    var guarded = {}
    for (var i = 0; i < entries.length; i++) guarded[entries[i].id] = entries[i]
    guards.collected = ""
    guards.command = ["bash", "-lc", MenuModel.guardScript(guarded)]
    guards.running = true
    opened = true
    keys.forceActiveFocus()
  }

  function close() {
    if (!opened) return
    opened = false
    closed()
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function trigger(entry) {
    close()
    // The desktop's screensaver cannot show over a lock, so the lock has its own.
    if (entry.id === "system.screensaver") screensaverRequested()
    else actionRequested(entry.action)
  }

  FileView {
    id: menuFile
    path: Quickshell.env("COLLIE_PATH") + "/default/collie/collie-menu.jsonc"
  }

  FileView {
    id: catalogFile
    path: Quickshell.env("COLLIE_PATH") + "/default/i18n/" + Commons.I18n.language + "/menu.json"
    printErrors: false
  }

  // Rows with a condition stay out until it has been answered, so nothing
  // unavailable is ever offered.
  Process {
    id: guards
    property string collected: ""
    stdout: SplitParser { onRead: function(data) { guards.collected += data + "\n" } }
    onExited: function(exitCode, exitStatus) {
      if (exitCode !== 0 || exitStatus !== 0) return
      var results = {}
      guards.collected.split("\n").forEach(function(line) {
        var match = /^(.+):w:([01])$/.exec(line.trim())
        if (match) results[match[1]] = match[2] === "1"
      })
      root.whenResults = results
    }
  }

  Item {
    id: keys
    Keys.onPressed: function(event) {
      var count = root.rows.length
      if (event.key === Qt.Key_Escape) root.close()
      else if (event.key === Qt.Key_Down && count > 0) root.selected = (root.selected + 1) % count
      else if (event.key === Qt.Key_Up && count > 0) root.selected = root.selected <= 0 ? count - 1 : root.selected - 1
      else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.rows[root.selected]) root.trigger(root.rows[root.selected])
      event.accepted = true
    }
  }

  Rectangle {
    id: mark
    objectName: "lockMenuMark"
    width: 40
    height: 40
    radius: Style.cornerRadius
    color: root.opened || markMouse.containsMouse ? Style.hoverFill : "transparent"

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: "\ue900"
      color: Commons.Color.accent
      font.family: "collie"
      font.pixelSize: Style.font.heading
    }

    MouseArea {
      id: markMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: root.toggle()
    }
  }

  BorderSurface {
    id: card
    objectName: "lockMenuCard"
    anchors.top: mark.bottom
    anchors.topMargin: Style.space(6)
    anchors.left: mark.left
    width: 200
    height: list.implicitHeight + 2 * Style.space(6)
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    transformOrigin: Item.TopLeft
    enabled: root.opened
    visible: opacity > 0
    opacity: root.opened ? 1 : 0
    scale: root.opened ? 1 : 0.97

    Behavior on opacity { NumberAnimation { duration: Style.duration(140); easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

    Column {
      id: list
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(6)

      Repeater {
        model: root.rows

        Rectangle {
          id: row
          required property var modelData
          required property int index
          width: list.width
          height: Style.spacing.popupRowHeight
          radius: Style.cornerRadius
          color: rowMouse.containsMouse || root.selected === index ? Style.hoverFill : "transparent"

          Text {
            id: rowIcon
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.spacing.controlPaddingX
            width: Style.space(20)
            textFormat: Text.PlainText
            text: row.modelData.icon
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: rowIcon.right
            anchors.leftMargin: Style.space(8)
            textFormat: Text.PlainText
            text: row.modelData.label
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.trigger(row.modelData)
          }
        }
      }
    }
  }
}
