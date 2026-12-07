import QtQuick
import qs.Commons
import qs.Commons as Commons

// "What's wrong?" as a grid of tiles, one per area.
Grid {
  id: picker

  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground
  signal picked(string area)

  readonly property var tiles: [
    { area: "wifi", glyph: "\u{F05A9}" }, { area: "bluetooth", glyph: "\u{F00AF}" },
    { area: "sound", glyph: "\u{F057E}" }, { area: "microphone", glyph: "\u{F036C}" },
    { area: "display", glyph: "\u{F0379}" }, { area: "graphics", glyph: "\u{F08AE}" },
    { area: "bar", glyph: "\u{F1513}" }, { area: "input", glyph: "\u{F030C}" },
    { area: "sleep", glyph: "\u{F0904}" }, { area: "boot", glyph: "\u{F0425}" },
    { area: "other", glyph: "\u{F02D7}" }
  ]

  columns: 4
  spacing: Style.space(6)
  readonly property real tileWidth: (width - spacing * (columns - 1)) / columns

  Repeater {
    model: picker.tiles
    delegate: Rectangle {
      id: tile
      required property var modelData
      required property int index
      width: picker.tileWidth
      height: Style.space(62)
      radius: Style.cornerRadius
      color: area.containsMouse ? Style.hoverFillFor(picker.fg, Commons.Color.accent) : Qt.rgba(picker.fg.r, picker.fg.g, picker.fg.b, 0.04)
      border.width: area.containsMouse ? Math.max(1, Style.hoverBorderWidth) : 1
      border.color: area.containsMouse ? Commons.Color.accent : Qt.rgba(picker.fg.r, picker.fg.g, picker.fg.b, 0.10)
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }

      Column {
        anchors.centerIn: parent
        width: parent.width - Style.space(6)
        spacing: Style.space(4)
        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: tile.modelData.glyph
          color: area.containsMouse ? Commons.Color.accent : picker.fg
          font.family: picker.fontFamily
          font.pixelSize: Style.font.iconLarge + 2
        }
        GuardText {
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          family: picker.fontFamily
          color: picker.fg
          font.pixelSize: Style.font.caption
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
          text: picker.ui ? picker.ui.tr("area." + tile.modelData.area) : tile.modelData.area
        }
      }
      MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: picker.picked(tile.modelData.area)
      }
    }
  }
}
