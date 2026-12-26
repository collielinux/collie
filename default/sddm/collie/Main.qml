import QtQuick
import SddmComponents 2.0

// The login screen, laid out like the lock screen in shell/plugins/lock: the
// theme's background, date and clock on the left, password below. It adds the
// name of who is logging in, and has no weather: nobody's location is known yet.
// The corners hold what the lock screen's do: the mark with a power menu, and
// the readings collie-sddm-status writes. The greeter runs as its own user and cannot read anyone's home, so the colors
// come from the copy collie-theme-set-login leaves for it.
Rectangle {
  id: root
  width: 640
  height: 480
  color: "#2c2525"

  // collie-plymouth-set replaces both colors, and loadLook the user's theme's.
  property color textColor: "#ffffff"
  property color accentColor: Qt.rgba(textColor.r, textColor.g, textColor.b, 0.5)
  property color failedColor: "#fd6883"
  property string fontFamily: "JetBrainsMono Nerd Font"

  property string currentUser: userModel.lastUser
  property string displayName: currentUser
  property bool loginFailed: false
  property date now: new Date()
  property bool menuOpen: false
  property int menuSelected: -1
  property var status: ({ network: "", signal: 0, layout: "", battery: null })

  readonly property var menuRows: [
    { icon: "\u{F1104}", label: status.screensaver || "", available: !!status.screensaver, run: startScreensaver },
    { icon: "\u{F04B2}", label: textConstants.suspend, available: sddm.canSuspend, run: function() { sddm.suspend() } },
    { icon: "\u{F0901}", label: textConstants.hibernate, available: sddm.canHibernate, run: function() { sddm.hibernate() } },
    { icon: "\u{F0709}", label: textConstants.reboot, available: sddm.canReboot, run: function() { sddm.reboot() } },
    { icon: "\u{F0425}", label: textConstants.shutdown, available: sddm.canPowerOff, run: function() { sddm.powerOff() } }
  ].filter(function(row) { return row.available })

  TextConstants { id: textConstants }

  function toggleMenu() {
    menuSelected = -1
    menuOpen = !menuOpen
  }

  function runMenuRow(row) {
    menuOpen = false
    if (row) row.run()
  }

  // collie-sddm-status starts it: the greeter itself can only write a file.
  function startScreensaver() {
    var request = new XMLHttpRequest()
    request.open("PUT", "file:///run/collie-login/screensaver")
    request.send("1")
  }

  function loadStatus() {
    var request = new XMLHttpRequest()
    request.onreadystatechange = function() {
      if (request.readyState !== XMLHttpRequest.DONE) return
      try {
        root.status = JSON.parse(request.responseText)
      } catch (e) {
        // Not written yet: keep what is shown.
      }
    }
    request.open("GET", "file:///run/collie-login/status.json")
    request.send()
  }

  function networkIcon() {
    if (status.network === "ethernet") return "\u{F0200}"
    if (status.network !== "wifi") return "\u{F092E}"
    var icons = ["\u{F092F}", "\u{F091F}", "\u{F0922}", "\u{F0925}", "\u{F0928}"]
    return icons[Math.max(0, Math.min(4, Math.ceil(status.signal / 20) - 1))]
  }

  function batteryIcon() {
    var charging = ["\u{F089C}", "\u{F0086}", "\u{F0087}", "\u{F0088}", "\u{F089D}", "\u{F0089}", "\u{F089E}", "\u{F008A}", "\u{F008B}", "\u{F0085}"]
    var draining = ["\u{F007A}", "\u{F007B}", "\u{F007C}", "\u{F007D}", "\u{F007E}", "\u{F007F}", "\u{F0080}", "\u{F0081}", "\u{F0082}", "\u{F0079}"]
    return (status.battery.charging ? charging : draining)[Math.max(0, Math.min(9, Math.floor(status.battery.percent / 10)))]
  }
  property int sessionIndex: {
    for (var i = 0; i < sessionModel.rowCount(); i++) {
      var name = (sessionModel.data(sessionModel.index(i, 0), Qt.DisplayRole) || "").toString()
      if (name.indexOf("uwsm") !== -1)
        return i
    }
    return sessionModel.lastIndex
  }

  // SDDM's user model offers name, real name and more, in that order.
  property int userIndex: 0
  readonly property int userCount: userModel.rowCount()

  function userField(row, field) {
    return (userModel.data(userModel.index(row, 0), Qt.UserRole + field) || "").toString()
  }

  function showUser(row) {
    userIndex = row
    currentUser = userField(row, 1)
    displayName = userField(row, 2) || currentUser
    loginFailed = false
    password.text = ""
    loadLook()
    password.forceActiveFocus()
  }

  // The user who logged in last, or the first one before anyone has.
  function showLastUser() {
    for (var i = 0; i < userCount; i++) {
      if (userField(i, 1) === userModel.lastUser) return showUser(i)
    }
    if (userCount > 0) showUser(0)
  }

  function switchUser(step) {
    if (userCount > 1) showUser((userIndex + step + userCount) % userCount)
  }

  // The packaged colors, for a user who has saved none.
  property var packagedLook: null

  function applyLook(look) {
    root.color = look.background
    root.textColor = look.foreground
    root.accentColor = look.accent
  }

  // The theme colors collie-theme-set-login left. Another user's file, so only
  // plain hex colors are taken from it.
  function loadLook() {
    // As text: a color kept in an object goes on following its property.
    if (!packagedLook) packagedLook = { background: String(root.color), foreground: String(root.textColor), accent: String(root.accentColor) }
    if (!currentUser) return
    var user = currentUser
    var request = new XMLHttpRequest()
    request.onreadystatechange = function() {
      if (request.readyState !== XMLHttpRequest.DONE || user !== root.currentUser) return
      try {
        var look = JSON.parse(request.responseText)
        var valid = function(value) { return /^#[0-9a-fA-F]{6}$/.test(value) }
        if (!valid(look.background) || !valid(look.foreground) || !valid(look.accent)) look = packagedLook
        applyLook(look)
      } catch (e) {
        // Nothing saved yet.
        applyLook(packagedLook)
      }
    }
    request.open("GET", "file:///var/lib/collie/login/" + user + ".json")
    request.send()
  }

  Connections {
    target: sddm
    function onLoginFailed() {
      root.loginFailed = true
      password.text = ""
      password.focus = true
    }
    function onLoginSucceeded() {
      root.loginFailed = false
    }
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      root.now = new Date()
      root.loadStatus()
    }
  }

  Column {
    anchors.top: parent.top
    anchors.topMargin: parent.height * 0.1
    anchors.left: parent.left
    anchors.leftMargin: parent.width * 0.06

    Text {
      text: root.now.toLocaleDateString(Qt.locale(), "ddd d MMM")
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 32
      font.weight: Font.DemiBold
    }

    Text {
      text: Qt.formatTime(root.now, "HH:mm")
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 98
      font.weight: Font.Bold
    }
  }

  // Who is logging in. With more than one account, pointing here brings up an
  // arrow on each side to switch; Left and Right do the same from the keyboard.
  Item {
    id: userSwitcher
    anchors.horizontalCenter: entry.horizontalCenter
    anchors.bottom: entry.top
    anchors.bottomMargin: 6
    width: entry.width
    height: 36

    HoverHandler { id: switcherHover }

    Text {
      anchors.centerIn: parent
      width: parent.width - 2 * parent.height
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: root.displayName
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 16
      font.weight: Font.DemiBold
    }

    Repeater {
      model: root.userCount > 1 ? [-1, 1] : []

      Rectangle {
        required property int modelData
        x: modelData < 0 ? 0 : userSwitcher.width - width
        width: height
        height: userSwitcher.height
        radius: 10
        color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, arrowArea.containsMouse ? 0.12 : 0)
        opacity: switcherHover.hovered ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        Text {
          anchors.centerIn: parent
          text: parent.modelData < 0 ? "\u2039" : "\u203A"
          color: root.textColor
          font.family: root.fontFamily
          font.pixelSize: 24
        }

        MouseArea {
          id: arrowArea
          anchors.fill: parent
          hoverEnabled: true
          onClicked: root.switchUser(parent.modelData)
        }
      }
    }
  }

  Rectangle {
    id: entry
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: parent.height * 0.12
    width: 300
    height: 46
    radius: 10
    color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.8)
    border.width: 2
    border.color: root.loginFailed ? root.failedColor : root.accentColor

    TextInput {
      id: password
      anchors.fill: parent
      anchors.leftMargin: 20
      anchors.rightMargin: 20
      verticalAlignment: TextInput.AlignVCenter
      horizontalAlignment: TextInput.AlignHCenter
      echoMode: TextInput.Password
      passwordCharacter: "\u25CF"
      clip: true
      color: root.textColor
      selectionColor: "transparent"
      selectedTextColor: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 16
      font.letterSpacing: 3
      cursorDelegate: Item {}
      focus: true

      onTextChanged: if (text.length > 0) root.loginFailed = false

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape && event.modifiers & Qt.MetaModifier) {
          root.toggleMenu()
          event.accepted = true
        } else if (root.menuOpen) {
          var count = root.menuRows.length
          if (event.key === Qt.Key_Escape) root.menuOpen = false
          else if (event.key === Qt.Key_Down && count > 0) root.menuSelected = (root.menuSelected + 1) % count
          else if (event.key === Qt.Key_Up && count > 0) root.menuSelected = root.menuSelected <= 0 ? count - 1 : root.menuSelected - 1
          else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.menuSelected >= 0) root.runMenuRow(root.menuRows[root.menuSelected])
          event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          sddm.login(root.currentUser, password.text, root.sessionIndex)
          event.accepted = true
        } else if (text.length === 0 && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
          root.switchUser(event.key === Qt.Key_Left ? -1 : 1)
          event.accepted = true
        }
      }
    }
  }

  // The mark, which collie-plymouth-set can replace.
  Image {
    source: "logo.png"
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: parent.height * 0.035
    height: 16
    mipmap: true
    fillMode: Image.PreserveAspectFit
    opacity: 0.7
  }

  // Anywhere else closes the menu.
  MouseArea {
    anchors.fill: parent
    enabled: root.menuOpen
    onClicked: root.menuOpen = false
  }

  Rectangle {
    id: mark
    anchors.top: parent.top
    anchors.topMargin: 16
    anchors.left: parent.left
    anchors.leftMargin: 18
    width: 40
    height: 40
    radius: 10
    color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, root.menuOpen || markArea.containsMouse ? 0.08 : 0)

    Text {
      anchors.centerIn: parent
      text: "\uE900"
      color: root.accentColor
      font.family: "collie"
      font.pixelSize: 16
    }

    MouseArea {
      id: markArea
      anchors.fill: parent
      hoverEnabled: true
      onClicked: root.toggleMenu()
    }
  }

  Rectangle {
    anchors.top: mark.bottom
    anchors.topMargin: 6
    anchors.left: mark.left
    width: 200
    height: menuColumn.height + 12
    radius: 10
    color: root.color
    border.width: 1
    border.color: root.accentColor
    transformOrigin: Item.TopLeft
    enabled: root.menuOpen
    visible: opacity > 0
    opacity: root.menuOpen ? 1 : 0
    scale: root.menuOpen ? 1 : 0.97

    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Column {
      id: menuColumn
      x: 6
      y: 6
      width: parent.width - 12

      Repeater {
        model: root.menuRows

        Rectangle {
          id: menuRow
          required property var modelData
          required property int index
          width: menuColumn.width
          height: 28
          radius: 10
          color: Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, rowArea.containsMouse || root.menuSelected === index ? 0.08 : 0)

          Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 10
            text: menuRow.modelData.icon
            color: root.textColor
            font.family: root.fontFamily
            font.pixelSize: 14
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 38
            textFormat: Text.PlainText
            text: menuRow.modelData.label
            color: root.textColor
            font.family: root.fontFamily
            font.pixelSize: 13
          }

          MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.runMenuRow(menuRow.modelData)
          }
        }
      }
    }
  }

  component Reading: Text {
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    color: root.textColor
    font.family: root.fontFamily
    font.pixelSize: 14
  }

  Row {
    anchors.top: parent.top
    anchors.topMargin: 24
    anchors.right: parent.right
    anchors.rightMargin: 28
    spacing: 18

    Reading {
      visible: text.length > 0
      text: root.status.layout || ""
    }

    Row {
      anchors.verticalCenter: parent.verticalCenter
      visible: !!root.status.battery
      spacing: 6

      Reading {
        font.pixelSize: 16
        text: root.status.battery ? root.batteryIcon() : ""
      }

      Reading { text: root.status.battery ? root.status.battery.percent + "%" : "" }
    }

    Reading {
      font.pixelSize: 16
      visible: root.status.network.length > 0
      text: root.networkIcon()
    }
  }

  Component.onCompleted: {
    showLastUser()
    password.forceActiveFocus()
  }
}
