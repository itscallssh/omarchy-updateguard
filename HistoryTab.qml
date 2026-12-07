import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Recent updates as a timeline, each dot colored by how health came through
// it, and the way back in when the desktop doesn't start at all.
Column {
  id: tab

  property var service: null
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground

  readonly property var s: service
  readonly property var updates: s ? (s.watchDoc.updates || []).slice(0, 8) : []
  readonly property color dim: Qt.darker(fg, 1.45)

  spacing: Style.space(16)

  GuardText {
    width: parent.width
    visible: tab.updates.length === 0
    family: tab.fontFamily
    color: tab.dim
    font.pixelSize: Style.font.caption
    text: tab.ui ? tab.ui.tr("history.empty") : ""
  }

  Column {
    width: parent.width
    spacing: 0
    Repeater {
      model: tab.updates
      delegate: Item {
        id: ev
        required property var modelData
        required property int index
        readonly property var regs: modelData.regressions || []
        readonly property var resolved: modelData.resolved || []
        readonly property int stillOpen: regs.filter(function(r) { return resolved.indexOf(r.id) === -1 }).length
        readonly property string health: modelData.kind === "downgrade" ? "back"
            : stillOpen > 0 ? "broke" : regs.length > 0 ? "recovered" : modelData.reboot_pending ? "pending" : "ok"
        readonly property color dot: health === "broke" ? Commons.Color.urgent : health === "recovered" ? Commons.Color.warning
            : health === "ok" ? Commons.Color.accent : tab.dim
        // x from the start edge, so the timeline sits on the right in Persian
        function fromStart(px, w) { return LayoutMirroring.enabled ? width - px - w : px }
        width: tab.width
        implicitHeight: evCol.implicitHeight + Style.space(12)

        // the line through the dots
        Rectangle {
          x: ev.fromStart(Style.space(7), width)
          y: ev.index === 0 ? Style.space(8) : 0
          width: 2
          height: ev.index === tab.updates.length - 1 ? Style.space(8) : parent.height - (ev.index === 0 ? Style.space(8) : 0)
          color: Qt.rgba(tab.fg.r, tab.fg.g, tab.fg.b, 0.22)
        }
        Rectangle {
          x: ev.fromStart(Style.space(8) - width / 2, width)
          y: Style.space(4)
          width: Style.space(ev.health === "broke" ? 11 : 9)
          height: width
          radius: width / 2
          color: ev.health === "pending" || ev.health === "back" ? "transparent" : ev.dot
          border.width: 1.5
          border.color: ev.dot
        }
        Column {
          id: evCol
          x: ev.fromStart(Style.space(24), width)
          width: parent.width - Style.space(24)
          spacing: Style.space(4)
          GuardText {
            width: parent.width
            family: tab.fontFamily
            color: tab.fg
            text: tab.ui ? tab.ui.historyTitle(ev.modelData) : ""
          }
          GuardText {
            width: parent.width
            family: tab.fontFamily
            color: ev.health === "broke" ? Commons.Color.urgent : tab.dim
            font.pixelSize: Style.font.caption
            text: tab.ui ? tab.ui.historyNote(ev.modelData, ev.health) : ""
          }
          GuardText {
            width: parent.width
            visible: text !== ""
            family: tab.fontFamily
            color: tab.dim
            font.pixelSize: Style.font.caption
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            text: tab.ui ? tab.ui.historyPackages(ev.modelData) : ""
          }
        }
      }
    }
  }

  PanelSeparator { foreground: tab.fg }

  // when the desktop doesn't come up
  Item {
    width: parent.width
    implicitHeight: emCol.implicitHeight
    Text {
      id: emGlyph
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.top: parent.top
      text: "\u{F018D}"
      color: tab.dim
      font.family: tab.fontFamily
      font.pixelSize: Style.font.heading
    }
    Column {
      id: emCol
      anchors.left: emGlyph.right
      anchors.leftMargin: Style.space(12)
      anchors.right: parent.right
      spacing: Style.space(8)
      GuardText { width: parent.width; family: tab.fontFamily; color: tab.fg; font.bold: true; text: tab.ui ? tab.ui.tr("tty.title") : "" }
      GuardText { width: parent.width; family: tab.fontFamily; color: tab.dim; font.pixelSize: Style.font.caption; text: tab.ui ? tab.ui.tr("tty.how") : "" }
      Rectangle {
        width: parent.width
        implicitHeight: cmdText.implicitHeight + Style.space(16)
        color: Qt.rgba(0, 0, 0, 0.22)
        radius: Style.cornerRadius
        GuardText {
          id: cmdText
          x: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - Style.space(16)
          family: tab.fontFamily
          color: tab.fg
          font.pixelSize: Style.font.caption
          text: "Ctrl+Alt+F3  \u2192  update-guard doctor"
        }
      }
      GuardButton {
        visible: !!tab.s
        kind: tab.s && tab.s.cliInstalled ? "link" : "secondary"
        iconText: tab.s && tab.s.cliInstalled ? "\u{F012C}" : "\u{F0415}"
        fontFamily: tab.fontFamily
        text: tab.ui ? (tab.s && tab.s.cliInstalled ? tab.ui.tr("tty.ready") : tab.ui.tr("tty.install")) : ""
        onClicked: if (tab.s) tab.s.installCli()
      }
    }
  }
}
