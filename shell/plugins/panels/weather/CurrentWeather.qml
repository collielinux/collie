import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "Model.js" as Model

// The weather outside right now, as an icon and a temperature, for a surface
// that shows only that. It asks for nothing until it is active, then keeps
// itself current.
Item {
  id: root

  property bool active: false

  readonly property string icon: shown ? Model.currentIcon(current, "") : ""
  readonly property string temperature: {
    if (!shown) return ""
    var imperial = Model.shouldUseImperial("", Qt.locale().name, country)
    return Model.formatTemp(imperial ? current.temp_F : current.temp_C, imperial, Commons.I18n.formatNumber)
  }

  readonly property int refreshMs: 15 * 60 * 1000
  // Weather older than this says nothing about now.
  readonly property int staleMs: 60 * 60 * 1000

  property var current: null
  property string country: ""
  property double updatedAtMs: 0
  property bool stale: false
  property int retries: 0
  readonly property bool shown: current !== null && !stale

  property var configuredLocation: Model.parseLocationFile("")
  property var detectedLocation: Model.parseLocationFile("")
  readonly property var location: Model.effectiveLocation(configuredLocation, detectedLocation)

  onActiveChanged: if (active) refreshIfOld()
  onConfiguredLocationChanged: {
    updatedAtMs = 0
    current = null
    if (active) refreshIfOld()
  }

  // Timers stand still while the machine sleeps, so whoever shows this also
  // calls it on wake.
  function refreshIfOld() {
    var age = Date.now() - updatedAtMs
    stale = age >= staleMs
    if (age < refreshMs) return
    retries = 0
    refresh()
  }

  function refresh() {
    if (locationProc.running || weatherProc.running) return
    if (Model.isAutoLocation(configuredLocation)) locationProc.running = true
    else fetchWeather()
  }

  function fetchWeather() {
    var place = Model.wttrLocationQuery(location.name, location.latitude, location.longitude)
    if (place === "") {
      retryLater()
      return
    }
    // A place known by name alone has no coordinates for Open-Meteo.
    weatherProc.byName = location.latitude === null
    weatherProc.command = ["curl", "-fsS", "--max-time", "8", weatherProc.byName
      ? "https://wttr.in/" + place + "?format=j1"
      : "https://api.open-meteo.com/v1/forecast?latitude=" + location.latitude + "&longitude=" + location.longitude
        + "&current=temperature_2m,weather_code,is_day&timezone=auto"]
    weatherProc.running = true
  }

  function applyWeather(text) {
    var report = null
    try {
      report = JSON.parse(String(text || ""))
    } catch (e) {
      report = null
    }

    var next = null
    var area = null
    if (report && weatherProc.byName) {
      next = report.current_condition ? report.current_condition[0] : null
      area = report.nearest_area ? report.nearest_area[0] : null
    } else {
      next = Model.openMeteoCurrentCondition(report)
    }
    if (!next) {
      retryLater()
      return
    }

    country = weatherProc.byName
      ? (area && area.country && area.country[0] ? area.country[0].value : "")
      : Model.countryForTimezone(zoneFile.text(), report.timezone)
    current = next
    updatedAtMs = Date.now()
    stale = false
  }

  function retryLater() {
    if (!active || retries >= 4) return
    retries++
    retryTimer.restart()
  }

  // The network is often still coming up when the machine wakes.
  Timer {
    id: retryTimer
    interval: 5000
    onTriggered: if (root.active) root.refresh()
  }

  Timer {
    interval: root.refreshMs
    running: root.active
    repeat: true
    onTriggered: root.refreshIfOld()
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/collie/settings/weather.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.configuredLocation = Model.parseLocationFile(text())
    onLoadFailed: root.configuredLocation = Model.parseLocationFile("")
  }

  FileView {
    id: zoneFile
    path: "/usr/share/zoneinfo/zone.tab"
    printErrors: false
  }

  // City and coordinates from Cloudflare's view of this network. When it does
  // not answer, the last place it named still stands.
  Process {
    id: locationProc
    command: ["curl", "-fsS", "--max-time", "4", "https://geo.embie.tech/"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var detected = Model.parseLocationFile(text)
        if (detected.latitude !== null) root.detectedLocation = detected
        root.fetchWeather()
      }
    }
  }

  Process {
    id: weatherProc
    property bool byName: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyWeather(text)
    }
  }
}
