import QtQuick
import SddmComponents 2.0

// The login screen, laid out like the lock screen in shell/plugins/lock: the
// theme's background, date and clock on the left, password below. It adds the
// name of who is logging in, and has no weather: nobody's location is known yet.
// The greeter runs as its own user and cannot read anyone's home, so the colors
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
  property int sessionIndex: {
    for (var i = 0; i < sessionModel.rowCount(); i++) {
      var name = (sessionModel.data(sessionModel.index(i, 0), Qt.DisplayRole) || "").toString()
      if (name.indexOf("uwsm") !== -1)
        return i
    }
    return sessionModel.lastIndex
  }

  // SDDM's user model offers name, real name and more, in that order.
  function loadUser() {
    for (var i = 0; i < userModel.rowCount(); i++) {
      var index = userModel.index(i, 0)
      if (userModel.data(index, Qt.UserRole + 1) !== currentUser) continue

      displayName = userModel.data(index, Qt.UserRole + 2) || currentUser
      return
    }
  }

  // The theme colors collie-theme-set-login left. Another user's file, so only
  // plain hex colors are taken from it.
  function loadLook() {
    if (!currentUser) return
    var request = new XMLHttpRequest()
    request.onreadystatechange = function() {
      if (request.readyState !== XMLHttpRequest.DONE) return
      try {
        var look = JSON.parse(request.responseText)
        var valid = function(value) { return /^#[0-9a-fA-F]{6}$/.test(value) }
        if (!valid(look.background) || !valid(look.foreground) || !valid(look.accent)) return
        root.color = look.background
        root.textColor = look.foreground
        root.accentColor = look.accent
      } catch (e) {
        // Nothing saved yet: keep the packaged colors.
      }
    }
    request.open("GET", "file:///var/lib/collie/login/" + currentUser + ".json")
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
    onTriggered: root.now = new Date()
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

  Text {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: entry.top
    anchors.bottomMargin: 14
    textFormat: Text.PlainText
    text: root.displayName
    color: root.textColor
    font.family: root.fontFamily
    font.pixelSize: 16
    font.weight: Font.DemiBold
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
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          sddm.login(root.currentUser, password.text, root.sessionIndex)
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

  Component.onCompleted: {
    loadUser()
    loadLook()
    password.forceActiveFocus()
  }
}
