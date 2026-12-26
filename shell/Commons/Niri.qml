pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The desktop's connection to Niri's IPC. One event-stream process keeps the
// workspace, window, output and keyboard-layout state current; actions are
// sent as short `niri msg action` calls. Widgets use this the way they used
// Quickshell.Hyprland: workspaces, toplevels and monitors carry `.values`.
Singleton {
  id: root

  property var workspaces: ({ values: [] })
  property var toplevels: ({ values: [] })
  property var monitors: ({ values: [] })
  property var keyboardLayouts: ({ names: [], current_idx: 0 })
  property bool overviewOpen: false

  property var _workspacesRaw: []
  property var _windowsRaw: []
  property var _outputsRaw: ({})

  // workspacesChanged, monitorsChanged and keyboardLayoutsChanged come with the
  // properties above; declaring them again keeps the whole shell from loading.
  signal windowsChanged()
  signal focusChanged()
  signal castChanged()

  readonly property var focusedMonitor: {
    var list = monitors.values
    for (var i = 0; i < list.length; i++) {
      if (list[i].focused) return list[i]
    }
    return list.length > 0 ? list[0] : null
  }

  readonly property var focusedWorkspace: {
    var list = workspaces.values
    for (var i = 0; i < list.length; i++) {
      if (list[i].isFocused) return list[i]
    }
    return null
  }

  readonly property var keyboardLayoutNames: {
    var names = keyboardLayouts && keyboardLayouts.names ? keyboardLayouts.names : []
    var out = []
    for (var i = 0; i < names.length; i++) {
      var entry = names[i]
      if (typeof entry === "string") out.push(entry)
      else if (entry && entry.name) out.push(String(entry.name))
    }
    return out
  }

  function monitorFor(screen) {
    if (!screen) return null
    var name = String(screen.name || "")
    var list = monitors.values
    for (var i = 0; i < list.length; i++) {
      if (list[i].name === name) return list[i]
    }
    return null
  }

  function refreshMonitors() {
    if (!outputsProc.running) outputsProc.running = true
  }

  function refreshWorkspaces() {
    if (!workspacesProc.running) workspacesProc.running = true
  }

  function refreshToplevels() {
    if (!windowsProc.running) windowsProc.running = true
  }

  function refreshKeyboardLayouts() {
    if (!layoutsProc.running) layoutsProc.running = true
  }

  function runAction(args) {
    Quickshell.execDetached(["niri", "msg", "action"].concat(args))
  }

  function focusWindowById(id) {
    if (id === undefined || id === null || id === "") return
    runAction(["focus-window", "--id", String(id)])
  }

  function focusWindowAddress(address) {
    var id = String(address || "").replace(/^0x/i, "")
    var n = parseInt(id, address && /^0x/i.test(address) ? 16 : 10)
    if (isFinite(n)) focusWindowById(n)
  }

  function closeWindowById(id) {
    if (id === undefined || id === null || id === "") return
    runAction(["close-window", "--id", String(id)])
  }

  function focusWorkspaceById(id) {
    var list = workspaces.values
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === id) {
        runAction(["focus-workspace", list[i].name || String(list[i].index)])
        return
      }
    }
  }

  function focusWorkspaceIndex(index) {
    runAction(["focus-workspace", String(index)])
  }

  function focusOutput(name) {
    if (name) runAction(["focus-monitor", String(name)])
  }

  function switchKeyboardLayout() {
    runAction(["switch-layout", "next"])
  }

  function _workspaceList(raw) {
    var list = []
    for (var i = 0; i < raw.length; i++) {
      var w = raw[i]
      // Niri counts workspaces from 1.
      var index = Number(w.idx || 1)
      list.push({
        id: w.id,
        idx: w.idx,
        index: index,
        name: w.name || String(index),
        output: w.output || "",
        monitor: w.output ? ({ name: w.output }) : null,
        isActive: !!w.is_active,
        isFocused: !!w.is_focused,
        isUrgent: !!w.is_urgent,
        activeWindowId: w.active_window_id,
        activeWindow: w.active_window_id !== null && w.active_window_id !== undefined
          ? ({ id: w.active_window_id }) : null
      })
    }
    return list
  }

  function _setWorkspaces(raw) {
    _workspacesRaw = raw || []
    workspaces = ({ values: _workspaceList(_workspacesRaw) })
    _remapWindows()
  }

  function _outputForWorkspace(workspaceId) {
    for (var i = 0; i < _workspacesRaw.length; i++) {
      if (_workspacesRaw[i].id === workspaceId) return _workspacesRaw[i].output || ""
    }
    return ""
  }

  function _remapWindows() {
    var out = []
    var raw = _windowsRaw || []
    for (var i = 0; i < raw.length; i++) {
      var w = raw[i]
      var workspaceId = w.workspace_id
      var outputName = workspaceId !== null && workspaceId !== undefined ? _outputForWorkspace(workspaceId) : ""
      var output = outputName ? _outputsRaw[outputName] : null
      var logical = output ? output.logical : null
      var size = w.layout && w.layout.window_size ? w.layout.window_size : [0, 0]
      var fullscreen = 0
      if (logical && size[0] > 0 && size[1] > 0
          && Math.abs(size[0] - logical.width) <= 2 && Math.abs(size[1] - logical.height) <= 2) {
        fullscreen = 2
      }
      var id = w.id
      var title = w.title || ""
      var appId = w.app_id || ""
      var wayland = {
        appId: appId,
        title: title,
        activated: !!w.is_focused,
        parent: null,
        close: function() { root.closeWindowById(id) },
        activate: function() { root.focusWindowById(id) }
      }
      out.push({
        id: id,
        address: String(id),
        title: title,
        appId: appId,
        class: appId,
        pid: w.pid || 0,
        workspaceId: workspaceId,
        workspace: workspaceId !== null && workspaceId !== undefined ? ({ id: workspaceId }) : null,
        focused: !!w.is_focused,
        activated: !!w.is_focused,
        floating: !!w.is_floating,
        urgent: !!w.is_urgent,
        layout: w.layout,
        wayland: wayland,
        lastIpcObject: {
          address: String(id),
          class: appId,
          title: title,
          pid: w.pid || 0,
          fullscreen: fullscreen,
          focusHistoryID: w.is_focused ? 0 : i + 1
        }
      })
    }
    toplevels = ({ values: out })
    windowsChanged()
  }

  function _setWindows(raw) {
    _windowsRaw = raw || []
    _remapWindows()
  }

  function _upsertWindow(window) {
    var raw = _windowsRaw.slice()
    for (var i = 0; i < raw.length; i++) {
      if (raw[i].id === window.id) {
        raw[i] = window
        _windowsRaw = raw
        _remapWindows()
        return
      }
    }
    raw.push(window)
    _windowsRaw = raw
    _remapWindows()
  }

  function _removeWindow(id) {
    _windowsRaw = _windowsRaw.filter(function(w) { return w.id !== id })
    _remapWindows()
  }

  function _setKeyboardLayouts(layouts) {
    keyboardLayouts = layouts || ({ names: [], current_idx: 0 })
  }

  function _transformNumber(transform) {
    var t = String(transform || "normal").toLowerCase()
    if (t === "normal" || t === "0") return 0
    if (t === "90" || t === "1") return 1
    if (t === "180" || t === "2") return 2
    if (t === "270" || t === "3") return 3
    if (t === "flipped" || t === "4") return 4
    if (t === "flipped90" || t === "flipped-90" || t === "5") return 5
    if (t === "flipped180" || t === "flipped-180" || t === "6") return 6
    if (t === "flipped270" || t === "flipped-270" || t === "7") return 7
    return 0
  }

  function _applyOutputs(text) {
    var parsed
    try {
      parsed = JSON.parse(text || "{}")
    } catch (e) {
      return
    }
    if (!parsed || typeof parsed !== "object") return
    _outputsRaw = parsed

    var list = []
    var names = Object.keys(parsed)
    for (var i = 0; i < names.length; i++) {
      var name = names[i]
      var o = parsed[name] || {}
      var logical = o.logical || null
      var mode = (o.current_mode !== null && o.current_mode !== undefined && o.modes)
        ? o.modes[o.current_mode] : null
      var activeWorkspace = null
      for (var j = 0; j < _workspacesRaw.length; j++) {
        var w = _workspacesRaw[j]
        if (w.output === name && w.is_active) {
          // Niri counts workspaces from 1.
      var index = Number(w.idx || 1)
          activeWorkspace = {
            id: w.id,
            idx: w.idx,
            index: index,
            name: w.name || String(index),
            output: name,
            isActive: true,
            isFocused: !!w.is_focused
          }
          break
        }
      }
      var transform = logical ? String(logical.transform || "normal").toLowerCase() : "normal"
      var entry = {
        name: name,
        make: o.make || "",
        model: o.model || "",
        serial: o.serial || "",
        description: [o.make || "", o.model || ""].filter(function(part) { return part !== "" }).join(" "),
        focused: !!activeWorkspace && activeWorkspace.isFocused,
        activeWorkspace: activeWorkspace,
        enabled: !!logical,
        x: logical ? logical.x : 0,
        y: logical ? logical.y : 0,
        width: mode ? mode.width : (logical ? logical.width : 0),
        height: mode ? mode.height : (logical ? logical.height : 0),
        logicalWidth: logical ? logical.width : 0,
        logicalHeight: logical ? logical.height : 0,
        scale: logical ? logical.scale : 1,
        transform: transform,
        refreshRate: mode ? mode.refresh_rate / 1000 : 0
      }
      entry.lastIpcObject = {
        name: entry.name,
        make: entry.make,
        model: entry.model,
        serial: entry.serial,
        width: entry.width,
        height: entry.height,
        refreshRate: entry.refreshRate,
        x: entry.x,
        y: entry.y,
        scale: entry.scale,
        transform: _transformNumber(transform),
        focused: entry.focused,
        activeWorkspace: activeWorkspace,
        reserved: [0, 0, 0, 0]
      }
      list.push(entry)
    }
    monitors = ({ values: list })
    _remapWindows()
  }

  function _handleEvent(line) {
    var event
    try {
      event = JSON.parse(line)
    } catch (e) {
      return
    }
    if (!event || typeof event !== "object") return

    if (event.WorkspacesChanged) {
      _setWorkspaces(event.WorkspacesChanged.workspaces)
      refreshMonitors()
    } else if (event.WorkspaceActivated) {
      var act = event.WorkspaceActivated
      var activatedOutput = ""
      for (var aw = 0; aw < _workspacesRaw.length; aw++) {
        if (_workspacesRaw[aw].id === act.id) {
          activatedOutput = _workspacesRaw[aw].output || ""
          break
        }
      }
      var next = _workspacesRaw.map(function(w) {
        var copy = Object.assign({}, w)
        if (copy.id === act.id) {
          copy.is_active = true
          copy.is_focused = !!act.focused
        } else {
          if (activatedOutput && copy.output === activatedOutput) copy.is_active = false
          if (act.focused) copy.is_focused = false
        }
        return copy
      })
      _setWorkspaces(next)
      refreshMonitors()
      focusChanged()
    } else if (event.WorkspaceActiveWindowChanged) {
      var wa = event.WorkspaceActiveWindowChanged
      _workspacesRaw = _workspacesRaw.map(function(w) {
        var copy = Object.assign({}, w)
        if (copy.id === wa.workspace_id) copy.active_window_id = wa.active_window_id
        return copy
      })
      workspaces = ({ values: _workspaceList(_workspacesRaw) })
    } else if (event.WorkspaceUrgencyChanged) {
      var wu = event.WorkspaceUrgencyChanged
      _workspacesRaw = _workspacesRaw.map(function(w) {
        var copy = Object.assign({}, w)
        if (copy.id === wu.id) copy.is_urgent = wu.urgent
        return copy
      })
      workspaces = ({ values: _workspaceList(_workspacesRaw) })
    } else if (event.WindowsChanged) {
      _setWindows(event.WindowsChanged.windows)
    } else if (event.WindowOpenedOrChanged) {
      _upsertWindow(event.WindowOpenedOrChanged.window)
    } else if (event.WindowClosed) {
      _removeWindow(event.WindowClosed.id)
    } else if (event.WindowFocusChanged) {
      var focusId = event.WindowFocusChanged.id
      _windowsRaw = _windowsRaw.map(function(w) {
        var copy = Object.assign({}, w)
        copy.is_focused = w.id === focusId
        return copy
      })
      _remapWindows()
      focusChanged()
    } else if (event.WindowUrgencyChanged) {
      var ww = event.WindowUrgencyChanged
      _windowsRaw = _windowsRaw.map(function(w) {
        var copy = Object.assign({}, w)
        if (copy.id === ww.id) copy.is_urgent = ww.urgent
        return copy
      })
      _remapWindows()
    } else if (event.WindowLayoutsChanged) {
      var changes = event.WindowLayoutsChanged.changes || []
      _windowsRaw = _windowsRaw.map(function(w) {
        for (var i = 0; i < changes.length; i++) {
          if (changes[i][0] === w.id) {
            var copy = Object.assign({}, w)
            copy.layout = changes[i][1]
            return copy
          }
        }
        return w
      })
      _remapWindows()
    } else if (event.KeyboardLayoutsChanged) {
      _setKeyboardLayouts(event.KeyboardLayoutsChanged.keyboard_layouts)
    } else if (event.KeyboardLayoutSwitched) {
      var layouts = Object.assign({}, keyboardLayouts)
      layouts.current_idx = event.KeyboardLayoutSwitched.idx
      _setKeyboardLayouts(layouts)
    } else if (event.OverviewOpenedOrClosed) {
      overviewOpen = !!event.OverviewOpenedOrClosed.is_open
    } else if (event.ConfigLoaded) {
      refreshMonitors()
      refreshKeyboardLayouts()
    } else if (event.CastStartedOrChanged || event.CastStopped || event.CastsChanged) {
      castChanged()
    }
  }

  Process {
    id: eventStream
    command: ["niri", "msg", "--json", "event-stream"]
    running: true
    stdout: SplitParser {
      onRead: function(line) { root._handleEvent(line) }
    }
    onExited: restartTimer.restart()
  }

  Timer {
    id: restartTimer
    interval: 500
    onTriggered: eventStream.running = true
  }

  Process {
    id: outputsProc
    command: ["niri", "msg", "--json", "outputs"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root._applyOutputs(text)
    }
  }

  Process {
    id: workspacesProc
    command: ["niri", "msg", "--json", "workspaces"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          root._setWorkspaces(JSON.parse(text || "[]"))
        } catch (e) {}
      }
    }
  }

  Process {
    id: windowsProc
    command: ["niri", "msg", "--json", "windows"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          root._setWindows(JSON.parse(text || "[]"))
        } catch (e) {}
      }
    }
  }

  Process {
    id: layoutsProc
    command: ["niri", "msg", "--json", "keyboard-layouts"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          root._setKeyboardLayouts(JSON.parse(text || '{"names":[],"current_idx":0}'))
        } catch (e) {}
      }
    }
  }

  Component.onCompleted: {
    refreshMonitors()
    refreshKeyboardLayouts()
  }
}
