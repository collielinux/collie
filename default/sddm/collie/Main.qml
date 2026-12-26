import QtQuick
import QtQuick.Effects
import SddmComponents 2.0

// The login screen, laid out like the lock screen in shell/plugins/lock: blurred
// wallpaper, date and clock at the top, picture, name and password below. The
// greeter runs as its own user and cannot read anyone's home, so the wallpaper
// is a packaged picture, blurred ahead of time.
Rectangle {
  id: root
  width: 640
  height: 480
  color: "#2c2525"

  // collie-plymouth-set replaces both colors with the chosen theme's.
  property color textColor: "#ffffff"
  property color failedColor: "#fd6883"
  property string fontFamily: "JetBrainsMono Nerd Font"

  property string currentUser: userModel.lastUser
  property string displayName: currentUser
  property string pictureUrl: ""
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

  // SDDM's user model offers name, real name, home and icon, in that order.
  function loadUser() {
    for (var i = 0; i < userModel.rowCount(); i++) {
      var index = userModel.index(i, 0)
      if (userModel.data(index, Qt.UserRole + 1) !== currentUser) continue

      displayName = userModel.data(index, Qt.UserRole + 2) || currentUser
      // Someone without a picture gets SDDM's anonymous one; their initial says more.
      var icon = (userModel.data(index, Qt.UserRole + 4) || "").toString()
      if (!/\/faces\/\.face\.icon$/.test(icon)) pictureUrl = icon
      return
    }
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

  Image {
    anchors.fill: parent
    source: "background.jpg"
    fillMode: Image.PreserveAspectCrop
    smooth: true
  }

  // Keeps the text readable. A light theme's dark text needs far more of it over
  // this dark picture than light text does.
  Rectangle {
    anchors.fill: parent
    color: root.color
    opacity: root.color.hslLightness > 0.5 ? 0.75 : 0.35
  }

  Column {
    anchors.top: parent.top
    anchors.topMargin: parent.height * 0.1
    anchors.horizontalCenter: parent.horizontalCenter

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.now.toLocaleDateString(Qt.locale(), "dddd, d MMMM")
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 20
      font.weight: Font.DemiBold
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 98
      font.weight: Font.Bold
    }
  }

  Column {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: entry.top
    anchors.bottomMargin: 16
    spacing: 10

    Item {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 88
      height: 88

      Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Qt.tint(root.color, Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.28))
        visible: picture.status !== Image.Ready

        Text {
          anchors.centerIn: parent
          text: root.displayName.charAt(0).toUpperCase()
          color: root.textColor
          font.family: root.fontFamily
          font.pixelSize: 48
          font.weight: Font.DemiBold
        }
      }

      Image {
        id: picture
        anchors.fill: parent
        source: root.pictureUrl
        fillMode: Image.PreserveAspectCrop
        visible: false
      }

      Rectangle {
        id: disc
        anchors.fill: parent
        radius: width / 2
        visible: false
        layer.enabled: true
      }

      MultiEffect {
        anchors.fill: parent
        visible: picture.status === Image.Ready
        source: picture
        maskEnabled: true
        maskSource: disc
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }
    }

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      textFormat: Text.PlainText
      text: root.displayName
      color: root.textColor
      font.family: root.fontFamily
      font.pixelSize: 16
      font.weight: Font.DemiBold
    }
  }

  Rectangle {
    id: entry
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: parent.height * 0.12
    width: 300
    height: 46
    radius: height / 2
    color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.8)
    border.width: 2
    border.color: root.loginFailed ? root.failedColor : Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.5)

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

  // The mark of the theme picked with collie-plymouth-set.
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
    password.forceActiveFocus()
  }
}
