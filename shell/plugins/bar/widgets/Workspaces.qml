import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Niri's dynamic workspaces, one row of squares per output. The bar shows its
// own monitor's workspaces in order: the active one in the accent color, ones
// with windows filled, and empty ones as an outline. Clicking one focuses it.
BarWidget {
  id: root
  moduleName: "collie.workspaces"

  readonly property var monitor: {
    var window = root.QsWindow.window
    var screen = window ? window.screen : null
    return screen ? Niri.monitorFor(screen) : Niri.focusedMonitor
  }
  readonly property string monitorName: root.monitor ? root.monitor.name : ""

  readonly property var workspaces: {
    var all = Niri.workspaces.values || []
    var mine = all.filter(function(w) { return w.output === root.monitorName })
    mine.sort(function(a, b) { return a.index - b.index })
    return mine
  }

  // Niri keeps only the workspaces in use and one empty one after them. The
  // row pads that out to a steady few, so it doesn't shift the bar with every
  // window; Niri takes a click on one it doesn't have yet to its last, empty
  // workspace.
  readonly property int minimumShown: 5
  readonly property int shownCount: Math.max(minimumShown, workspaces.length)

  readonly property int activeId: root.monitor && root.monitor.activeWorkspace
    ? root.monitor.activeWorkspace.id : -1

  function occupied(id) {
    var windows = Niri.toplevels.values || []
    for (var i = 0; i < windows.length; i++) {
      if (windows[i].workspaceId === id) return true
    }
    return false
  }

  function focusWorkspace(id) {
    Niri.focusWorkspaceById(id)
  }

  function scrollWorkspaces(delta) {
    var steps = delta > 0 ? -1 : (delta < 0 ? 1 : 0)
    if (steps === 0) return
    Niri.runAction([steps > 0 ? "focus-workspace-down" : "focus-workspace-up"])
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.barSpaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : root.shownCount
    columnSpacing: root.vertical ? 0 : Style.barSpace(1)
    rowSpacing: root.vertical ? Style.barSpace(2) : 0

    Repeater {
      model: root.shownCount

      WidgetButton {
        id: button
        required property int index

        readonly property var workspace: root.workspaces[index] || null
        readonly property bool shown: !!workspace && root.activeId === workspace.id
        readonly property bool occupied: !!workspace && root.occupied(workspace.id)

        bar: root.bar
        labelVisible: false
        hasVisualContent: true
        fixedWidth: root.vertical ? root.barSize : Style.barSpace(18)
        fixedHeight: root.vertical ? Style.barSpace(18) : root.barSize
        onPressed: function() {
          if (workspace) root.focusWorkspace(workspace.id)
          else Niri.focusWorkspaceIndex(index + 1)
        }
        onWheelMoved: function(delta) { root.scrollWorkspaces(delta) }

        Rectangle {
          anchors.centerIn: parent
          width: Style.barSpace(11)
          height: width
          scale: button.pressScale
          color: button.shown ? Commons.Color.accent
            : button.occupied ? Util.alpha(button.foreground, 0.45)
            : "transparent"
          border.width: button.shown || button.occupied ? 0 : 1
          border.color: Util.alpha(button.foreground, 0.45)

          Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        }
      }
    }
  }
}
