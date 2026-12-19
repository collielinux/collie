import QtQuick
import Quickshell
import Quickshell.Io
import "NightlightModel.js" as NightlightModel
import qs.Commons

Item {
  id: root

  // Injected by collie-shell (the first-party service loader).
  property var shell: null

  // Keep in sync with bin/collie-toggle-nightlight, which sets the same
  // temperatures for callers outside the shell (keybindings, menu, ssh).
  readonly property int nightTemperature: 4000
  readonly property int dayTemperature: 6500

  readonly property string statePath: Quickshell.env("XDG_STATE_HOME")
    ? Quickshell.env("XDG_STATE_HOME") + "/collie/nightlight-temperature"
    : Quickshell.env("HOME") + "/.local/state/collie/nightlight-temperature"

  property bool stateLoaded: false
  property var temperature: null
  readonly property bool enabled: stateLoaded && NightlightModel.isNightlight(temperature)

  function refresh() {
    if (!statusProbe.running) statusProbe.running = true
  }

  function setNightlight(value) {
    applyTemperature(value ? nightTemperature : dayTemperature)
  }

  function toggle() {
    setNightlight(!enabled)
  }

  function applyTemperature(temp) {
    root.temperature = temp
    root.stateLoaded = true
    if (applyProcess.running) {
      pendingTemperature = temp
      return
    }
    runApply(temp)
  }

  property int pendingTemperature: 0

  function runApply(temp) {
    applyProcess.command = ["bash", "-lc",
      "mkdir -p \"$(dirname \"$0\")\" && printf '%s\\n' \"$1\" > \"$0\" && " +
      "pkill -x wlsunset 2>/dev/null || true; " +
      "if (( $1 < 6000 )); then setsid uwsm-app -- wlsunset -T \"$1\" -t \"$1\" >/dev/null 2>&1 & fi",
      root.statePath, String(temp)]
    applyProcess.running = true
  }

  Process {
    id: statusProbe
    command: ["cat", root.statePath]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var temp = NightlightModel.temperatureFromOutput(text)
        if (temp === null) temp = root.dayTemperature
        root.temperature = temp
        root.stateLoaded = true
      }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.temperature = root.dayTemperature
        root.stateLoaded = true
      }
    }
  }

  Process {
    id: applyProcess
    onExited: function() {
      if (root.pendingTemperature !== 0) {
        var next = root.pendingTemperature
        root.pendingTemperature = 0
        root.runApply(next)
        return
      }
      root.refresh()
    }
  }

  Component.onCompleted: refresh()

  ShellIpc {
    target: "nightlight"

    function status(): string {
      return JSON.stringify({ enabled: root.enabled, temperature: root.temperature })
    }

    function refresh(): void {
      root.refresh()
    }

    function enable(): string {
      root.setNightlight(true)
      return "enabled"
    }

    function disable(): string {
      root.setNightlight(false)
      return "disabled"
    }

    function toggle(): string {
      var enabling = !root.enabled
      root.setNightlight(enabling)
      return enabling ? "enabled" : "disabled"
    }
  }
}
