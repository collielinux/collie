import QtQuick
import Quickshell
import qs.Ui
import qs.Commons
import "KeyboardLayoutModel.js" as KeyboardLayoutModel

// The active keyboard layout, from Niri's keyboard-layouts state. Clicking
// cycles layouts; with several input methods it cycles those instead.
BarWidget {
  id: root
  moduleName: "collie.keyboard-layout"

  readonly property var inputState: InputMethodState.state
  readonly property var layoutNames: Niri.keyboardLayoutNames
  readonly property int layoutIndex: Number(Niri.keyboardLayouts.current_idx || 0)
  readonly property bool multipleLayouts: layoutNames.length > 1
  readonly property bool multipleInputs: (inputState.methods || []).length > 1
  readonly property string layoutFull: layoutNames.length > 0
    ? String(layoutNames[Math.min(layoutIndex, layoutNames.length - 1)] || "") : ""
  readonly property string layoutLabel: layoutFull
  readonly property string inputLabel: KeyboardLayoutModel.inputLabel(inputState, layoutLabel)

  visible: inputLabel !== "" && KeyboardLayoutModel.showIndicator(layoutLabel, multipleLayouts, multipleInputs)
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.inputLabel
    fontSize: Style.font.caption
    horizontalMargin: 6
    tooltipText: KeyboardLayoutModel.inputTooltip(root.inputState, root.layoutFull, root.multipleLayouts)
    onPressed: function(button) {
      if (root.multipleInputs && button === Qt.LeftButton) {
        InputMethodState.cycle()
      } else if (root.multipleLayouts) {
        Niri.switchKeyboardLayout()
      }
    }
  }
}
