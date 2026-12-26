import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "WindowFitModel.js" as WindowFitModel

// Lets the windows of a workspace share the screen: one takes all of it, two
// half each, three a third. Widths are set only when a column comes or goes, so
// one resized by hand keeps its size until then.
Scope {
  id: root

  property bool active: false
  // Columns per workspace at the last look; null before the first one, which
  // leaves the windows alone: the shell also restarts in the middle of a session.
  property var previous: null
  // Workspaces resized and not yet seen to fit, by id.
  property var unsettled: ({})

  function update(everything) {
    if (Niri.monitors.values.length === 0) return
    var columns = WindowFitModel.columnsByWorkspace(Niri.toplevels.values)
    var before = everything ? {} : previous
    previous = WindowFitModel.counts(columns)
    if (!active || !before) return

    var outputWidths = {}
    Niri.monitors.values.forEach(function(monitor) { outputWidths[monitor.name] = monitor.logicalWidth })
    var screenWidths = {}
    Niri.workspaces.values.forEach(function(workspace) { screenWidths[workspace.id] = outputWidths[workspace.output] })

    WindowFitModel.resizes(columns, before, screenWidths).forEach(function(resize) {
      Niri.runAction(["set-window-width", "--id", String(resize.id), resize.width])
    })

    for (var id in columns) {
      if (columns[id].length !== (before[id] || 0)) {
        unsettled[id] = true
      } else if (unsettled[id]) {
        // The windows answer a resize in their own time, each with a change here.
        var turns = WindowFitModel.reveal(columns[id], Niri.toplevels.values, screenWidths[id] || 0)
        if (!turns) continue
        delete unsettled[id]
        // One process, because their order is what matters.
        if (turns.length > 0) {
          Quickshell.execDetached(["bash", "-c", 'for id; do niri msg action focus-window --id "$id"; done', "bash"].concat(turns.map(String)))
        }
      }
    }
  }

  Connections {
    target: Niri
    function onWindowsChanged() { root.update(false) }
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/collie/toggles/window-fit-off"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.active = false
    onLoadFailed: {
      var turnedOn = !root.active && root.previous !== null
      root.active = true
      if (turnedOn) root.update(true)
    }
  }
}
