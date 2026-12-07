import QtQuick
import qs.Commons
import qs.Commons as Commons

// The health checks as chips. A check still running shows a turning glyph,
// then settles into a check mark or a cross.
Flow {
  id: chips

  property var service: null
  property var checks: []        // [{ id, result, detail }]
  property var running: []       // ids still being checked
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground

  spacing: Style.space(6)

  Repeater {
    model: chips.checks
    delegate: Rectangle {
      id: chip
      required property var modelData
      readonly property bool spinning: chips.running.indexOf(modelData.id) !== -1
      readonly property bool failed: !spinning && modelData.result === "fail"
      readonly property color tone: failed ? Commons.Color.urgent : chips.fg
      height: label.implicitHeight + Style.space(8)
      width: label.implicitWidth + mark.width + Style.space(22)
      radius: height / 2
      color: failed ? Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.10) : "transparent"
      border.width: 1
      border.color: failed ? Commons.Color.urgent : Qt.rgba(chips.fg.r, chips.fg.g, chips.fg.b, spinning ? 0.10 : 0.20)
      opacity: modelData.result === "skip" && !spinning ? 0.55 : 1
      Behavior on border.color { ColorAnimation { duration: Style.duration(220) } }

      Item {
        id: mark
        width: Style.font.caption + Style.space(2)
        height: width
        anchors.left: parent.left
        anchors.leftMargin: Style.space(9)
        anchors.verticalCenter: parent.verticalCenter

        GuardSpinner {
          anchors.centerIn: parent
          running: chip.spinning
          opacity: chip.spinning ? 1 : 0
          family: chips.fontFamily
          color: Qt.darker(chips.fg, 1.3)
          font.pixelSize: Style.font.caption
          Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        }
        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: chip.modelData.result === "fail" ? "\u2715" : chip.modelData.result === "skip" ? "\u2013" : "\u2713"
          color: chip.tone
          font.family: chips.fontFamily
          font.pixelSize: Style.font.caption
          opacity: chip.spinning ? 0 : 1
          scale: chip.spinning ? 0.4 : 1
          Behavior on opacity { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
          Behavior on scale { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutBack } }
        }
      }
      Text {
        id: label
        textFormat: Text.PlainText
        anchors.left: mark.right
        anchors.leftMargin: Style.space(4)
        anchors.verticalCenter: parent.verticalCenter
        text: chips.service ? chips.service.checkName(chip.modelData.id) : chip.modelData.id
        color: chip.spinning ? Qt.darker(chips.fg, 1.3) : chip.tone
        font.family: chips.fontFamily
        font.pixelSize: Style.font.caption
      }
    }
  }
}
