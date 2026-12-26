// Which columns to resize so that the windows of a workspace share the screen.
// Kept apart from WindowFit.qml because it needs nothing from Quickshell.

// A column narrower than this is no use, so a workspace that would need one
// scrolls instead, as Niri does.
var MIN_COLUMN_WIDTH = 400

// The tiled columns of each workspace, left to right, as one window id each.
function columnsByWorkspace(windows) {
  var out = {}
  for (var i = 0; i < windows.length; i++) {
    var w = windows[i]
    var position = w.layout && w.layout.pos_in_scrolling_layout
    if (w.floating || !position || w.workspaceId === null || w.workspaceId === undefined) continue
    var columns = out[w.workspaceId] || (out[w.workspaceId] = {})
    var column = position[0]
    if (columns[column] === undefined) columns[column] = w.id
  }
  for (var id in out) {
    var byColumn = out[id]
    out[id] = Object.keys(byColumn).map(Number)
      .sort(function(a, b) { return a - b })
      .map(function(column) { return byColumn[column] })
  }
  return out
}

function columnShare(count, screenWidth) {
  var most = screenWidth > 0 ? Math.max(1, Math.floor(screenWidth / MIN_COLUMN_WIDTH)) : count
  return 100 / Math.min(count, most)
}

// The resizes that bring every workspace whose number of columns differs from
// <previous> back to equal shares. A workspace whose number is the same keeps
// the widths its windows were given by hand.
function resizes(columns, previous, screenWidths) {
  var out = []
  for (var id in columns) {
    var ids = columns[id]
    if (ids.length === (previous[id] || 0)) continue
    var width = columnShare(ids.length, screenWidths[id] || 0).toFixed(4) + "%"
    for (var i = 0; i < ids.length; i++) out.push({ id: ids[i], width: width })
  }
  return out
}

// Niri scrolls to a new column at the width it opens with, and stays scrolled
// once the columns shrink to fit. The windows to focus in turn so that all of
// <ids> are in view again, ending on the focused one: null while they are still
// wider than the screen, and none when the focus is on another workspace.
function reveal(ids, windows, screenWidth) {
  var byId = {}
  var focused = null
  for (var i = 0; i < windows.length; i++) {
    byId[windows[i].id] = windows[i]
    if (windows[i].focused) focused = windows[i]
  }
  var width = 0
  for (var j = 0; j < ids.length; j++) {
    var size = byId[ids[j]].layout.tile_size
    width += size ? size[0] : 0
  }
  if (width > screenWidth) return null
  if (ids.length < 2 || !focused || focused.workspaceId !== byId[ids[0]].workspaceId) return []
  return [ids[0], ids[ids.length - 1], focused.id]
}

function counts(columns) {
  var out = {}
  for (var id in columns) out[id] = columns[id].length
  return out
}

if (typeof module !== "undefined") {
  module.exports = {
    columnsByWorkspace: columnsByWorkspace,
    columnShare: columnShare,
    resizes: resizes,
    reveal: reveal,
    counts: counts
  }
}
