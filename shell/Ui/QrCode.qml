import QtQuick

// A QR code drawn from its module matrix: rows of "0" and "1", quiet zone
// included. Every run of dark modules is one integer-sized native rectangle,
// which stays crisp and avoids temporary images and file-cache races.
Rectangle {
  id: root

  property var rows: []
  readonly property int count: rows.length
  // The size to draw at, rounded down to whole pixels per module.
  property real extent: 0
  property int minimumModuleSize: 1
  readonly property int moduleSize: count > 0 ? Math.max(minimumModuleSize, Math.floor(extent / count)) : 0

  readonly property var runs: {
    var list = []
    for (var y = 0; y < rows.length; y++) {
      var pattern = /1+/g
      var match
      while ((match = pattern.exec(rows[y])) !== null)
        list.push({ x: match.index, y: y, length: match[0].length })
    }
    return list
  }

  width: count * moduleSize
  height: width
  implicitWidth: width
  implicitHeight: height
  color: "white"
  // A mirrored QR code does not scan: modules stay left to right in
  // right-to-left languages too.
  LayoutMirroring.enabled: false
  LayoutMirroring.childrenInherit: true

  Repeater {
    model: root.runs

    Rectangle {
      required property var modelData

      x: modelData.x * root.moduleSize
      y: modelData.y * root.moduleSize
      width: modelData.length * root.moduleSize
      height: root.moduleSize
      color: "#111111"
    }
  }
}
