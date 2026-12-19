import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Niri's dynamic workspaces, one row of numbered pills per output. The bar
// shows its own monitor's workspaces in order, highlights the active one, and
// clicking a pill focuses it.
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

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : Math.max(1, root.workspaces.length)
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    Repeater {
      model: root.workspaces

      WidgetButton {
        required property var modelData
        required property int index

        readonly property bool shown: root.activeId === modelData.id
        readonly property bool occupied: root.occupied(modelData.id)

        bar: root.bar
        text: String(modelData.index)
        active: shown
        activeColor: Commons.Color.accent
        opacity: occupied || shown ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize : Style.space(20)
        fixedHeight: root.barSize
        onPressed: function() {
          root.focusWorkspace(modelData.id)
        }
        onWheelMoved: function(delta) { root.scrollWorkspaces(delta) }

        // A soft accent pill marks the workspace in front.
        Rectangle {
          anchors.fill: parent
          anchors.topMargin: Style.space(3)
          anchors.bottomMargin: Style.space(3)
          anchors.leftMargin: Style.space(1)
          anchors.rightMargin: Style.space(1)
          z: -1
          radius: Math.min(Style.cornerRadius, height / 2)
          color: parent.shown ? Util.alpha(Commons.Color.accent, 0.22) : "transparent"
        }
      }
    }
  }
}
