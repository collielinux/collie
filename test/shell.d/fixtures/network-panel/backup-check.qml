import QtQuick
import Quickshell
import Quickshell.Networking
import qs.Commons
import qs.Commons as Commons
import "mocks"
import "network" as Network

// NetworkManager's probe fails while the backup server answers, as when our
// own server is down, and then the internet goes away for real.
ShellRoot {
  id: test
  property bool failed: false
  property int step: 0
  function check(ok, message) {
    if (!ok) {
      failed = true
      console.log("RESULT fail " + message)
    }
  }

  Item {
    Network.Panel {
      id: panel
      bar: QtObject {
        property color foreground: Commons.Color.foreground
        property color barForeground: Commons.Color.foreground
        property color urgent: Commons.Color.urgent
        property string fontFamily: Style.font.family
        property string position: "top"
        property int barSize: 24
        property bool vertical: false
        property bool foregroundAnimationEnabled: false
        property var activePopout: null
        function requestPopout(owner) { activePopout = owner }
        function releasePopout(owner) { activePopout = null }
        function registerClickTarget(target) {}
        function unregisterClickTarget(target) {}
        function hideTooltip(target) {}
        function showTooltip(target, text) {}
      }
    }
  }

  readonly property var steps: [
    function() {
      check(panel.connectivity === "full" && !panel.testPoll.running, "a working probe asks nobody else")
      NetworkMock.connectivity = NetworkConnectivity.Limited
    },
    function() {
      check(panel.connectivity === "full" && !panel.restricted, "the backup overrules a failed probe")
      check(panel.testPoll.running && panel.testPoll.interval === 60000, "both are checked again, gently")
      NetworkMock.connectivity = NetworkConnectivity.Full
    },
    function() {
      check(!panel.backupOnline && !panel.testPoll.running, "a recovered probe drops the backup's answer")
      NetworkMock.connectivity = NetworkConnectivity.Portal
    },
    function() {
      check(!panel.hasCaptivePortal, "an error page from our server is not a sign-in page")
      panel.testPoll.triggered()
    },
    function() {
      check(!panel.hasCaptivePortal, "a later check that still answers changes nothing")
      panel.testPoll.triggered()
    },
    function() {
      check(panel.hasCaptivePortal && panel.testPoll.interval === 10000, "a silent backup brings the restriction back")
      if (!failed) console.log("RESULT pass")
      Qt.quit()
    }
  ]

  Timer {
    interval: 500
    running: true
    repeat: true
    onTriggered: test.steps[test.step++]()
  }
}
