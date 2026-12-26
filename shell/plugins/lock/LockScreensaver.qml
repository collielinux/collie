import QtQuick
import Quickshell.Io
import qs.Commons

// The screensaver while the session is locked. Nothing but the lock's own
// surfaces shows then, so collie-screensaver streams its animation and this
// draws it, still inside the lock: input only ever leads back to the password.
Item {
  id: root

  property bool active: false
  signal dismissed()

  readonly property real cellWidth: cell.advanceWidth
  readonly property real cellHeight: metrics.height
  readonly property int rowCount: Math.max(1, Math.floor(height / cellHeight))

  visible: active

  onActiveChanged: {
    if (!active) return
    pointer.origin = null
    keys.forceActiveFocus()
  }

  FontMetrics {
    id: metrics
    // The interface font can be proportional; the animation is a grid.
    font.family: Style.resolvedFontFamily
    font.pixelSize: 24
  }

  // A property, unlike FontMetrics.advanceWidth(), follows the font as it loads.
  TextMetrics {
    id: cell
    font: metrics.font
    text: "M"
  }

  Process {
    running: root.active
    command: ["/usr/lib/collie-screensaver/collie-screensaver", "--stream",
      "--cols", String(Math.max(1, Math.floor(root.width / root.cellWidth))), "--rows", String(root.rowCount)]
    stdout: SplitParser {
      onRead: function(line) {
        var parts = line.split("\t")
        var row = rows.itemAt(Number(parts[0]))
        if (!row) return
        row.x = Number(parts[1]) * root.cellWidth
        row.text = parts[2]
      }
    }
    // It never ends by itself, so an end, or no start, leaves nothing to show.
    onRunningChanged: if (!running && root.active) root.dismissed()
  }

  Rectangle {
    anchors.fill: parent
    color: "black"
  }

  Item {
    anchors.centerIn: parent
    width: Math.floor(parent.width / root.cellWidth) * root.cellWidth
    height: root.rowCount * root.cellHeight

    Repeater {
      id: rows
      model: root.active ? root.rowCount : 0

      Text {
        required property int index
        y: index * root.cellHeight
        textFormat: Text.StyledText
        color: "#dcdcdc"
        font: metrics.font
      }
    }
  }

  Item {
    id: keys
    Keys.onPressed: function(event) {
      event.accepted = true
      root.dismissed()
    }
  }

  // The first position only says where the pointer already was.
  MouseArea {
    id: pointer
    property var origin: null
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.BlankCursor
    onPressed: root.dismissed()
    onWheel: root.dismissed()
    onPositionChanged: function(mouse) {
      if (origin === null) origin = Qt.point(mouse.x, mouse.y)
      else if (Math.abs(mouse.x - origin.x) + Math.abs(mouse.y - origin.y) > 8) root.dismissed()
    }
  }
}
