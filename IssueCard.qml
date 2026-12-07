import QtQuick
import qs.Commons
import qs.Commons as Commons

// One open issue: a strip in its severity color, the title, why it matched
// this machine, a bell to hear when it's closed, and the workaround people
// posted (shown as plain text to copy, never run).
Rectangle {
  id: card

  property var issue: ({})
  property var service: null
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground
  property bool showBell: true
  property bool expanded: false

  readonly property var workarounds: issue.workarounds || []
  readonly property bool watched: service ? service.isWatched(issue.number) : false
  readonly property color severity: issue.verdict === "likely"
      ? ((issue.reasons || []).some(function(r) { return r.kind === "hardware" || r.kind === "verified" }) ? Commons.Color.urgent : Commons.Color.warning)
      : Qt.darker(fg, 1.6)
  readonly property color dim: Qt.darker(fg, 1.45)

  width: parent ? parent.width : implicitWidth
  implicitHeight: body.implicitHeight + Style.space(24)
  radius: Style.cornerRadius
  color: hover.hovered ? Style.hoverFillFor(fg, Commons.Color.accent) : Qt.rgba(fg.r, fg.g, fg.b, 0.035)
  Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  HoverHandler { id: hover }

  Rectangle {
    id: strip
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: Style.space(3)
    color: card.severity
  }

  Column {
    id: body
    anchors.left: parent.left
    anchors.leftMargin: Style.space(12)
    anchors.right: parent.right
    anchors.rightMargin: Style.space(12)
    anchors.top: parent.top
    anchors.topMargin: Style.space(12)
    spacing: Style.space(4)

    Item {
      width: parent.width
      implicitHeight: title.implicitHeight

      GuardText {
        id: title
        anchors.left: parent.left
        anchors.right: bell.visible ? bell.left : parent.right
        anchors.rightMargin: bell.visible ? Style.space(4) : 0
        family: card.fontFamily
        color: card.fg
        text: "#" + card.issue.number + "  " + (card.service ? card.service.plain(card.issue.title) : "")
        maximumLineCount: 2
        elide: Text.ElideRight
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: if (card.service) card.service.openUrl(card.issue.url)
        }
      }
      FontMetrics { id: titleMetrics; font: title.font }
      // a bell to hear when it's closed; its glyph sits on the title's first line
      GuardButton {
        id: bell
        visible: card.showBell
        anchors.right: parent.right
        anchors.rightMargin: -Style.space(8)
        y: Math.round(titleMetrics.height / 2 - height / 2)
        kind: "link"
        foreground: card.watched ? Commons.Color.accent : card.dim
        fontFamily: card.fontFamily
        iconText: card.watched ? "\u{F009E}" : "\u{F009C}"
        tooltipText: card.ui ? (card.watched ? card.ui.tr("issue.bellOn") : card.ui.tr("issue.bellOff")) : ""
        onClicked: if (card.service) card.service.watchIssue(card.issue.number, !card.watched)
      }
    }

    GuardText {
      width: parent.width
      family: card.fontFamily
      color: card.dim
      font.pixelSize: Style.font.caption
      text: card.ui ? card.ui.reasonText(card.issue) : ""
      visible: text !== ""
      maximumLineCount: 2
      elide: Text.ElideRight
    }

    // the workaround, folded until asked for
    GuardButton {
      visible: card.workarounds.length > 0
      kind: "link"
      fontFamily: card.fontFamily
      fontSize: Style.font.caption
      bold: true
      iconText: card.ui ? card.ui.fold(card.expanded) : ""
      text: card.ui ? card.ui.workaroundHead(card.workarounds[0]) : ""
      onClicked: card.expanded = !card.expanded
    }

    Repeater {
      model: card.expanded ? card.workarounds : []
      delegate: Rectangle {
        id: wa
        required property var modelData
        width: body.width
        implicitHeight: Math.max(waCol.implicitHeight + Style.space(16), copyBtn.height + Style.space(8))
        radius: Style.cornerRadius
        color: Qt.rgba(0, 0, 0, 0.22)
        border.width: 1
        border.color: Qt.rgba(card.fg.r, card.fg.g, card.fg.b, 0.10)
        Column {
          id: waCol
          anchors.left: parent.left
          anchors.leftMargin: Style.space(8)
          anchors.right: copyBtn.left
          anchors.rightMargin: Style.space(4)
          anchors.top: parent.top
          anchors.topMargin: Style.space(8)
          spacing: Style.space(4)
          GuardText {
            width: parent.width
            visible: wa.modelData.lead !== undefined && wa.modelData.lead !== ""
            family: card.fontFamily
            color: card.dim
            font.pixelSize: Style.font.caption
            text: card.service ? card.service.plain(wa.modelData.lead) : ""
          }
          GuardText {
            width: parent.width
            family: card.fontFamily
            color: card.fg
            font.pixelSize: Style.font.caption
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 12
            elide: Text.ElideRight
            text: card.service ? card.service.plain(wa.modelData.text) : ""
          }
        }
        GuardButton {
          id: copyBtn
          anchors.right: parent.right
          anchors.rightMargin: Style.space(4)
          anchors.top: parent.top
          anchors.topMargin: Style.space(4)
          kind: "link"
          foreground: copiedTimer.running ? Commons.Color.accent : card.dim
          fontFamily: card.fontFamily
          iconText: copiedTimer.running ? "\u{F012C}" : "\u{F018F}"
          tooltipText: card.ui ? card.ui.tr("wa.copy") : ""
          onClicked: { if (card.service) card.service.copyText(wa.modelData.text); copiedTimer.restart() }
          Timer { id: copiedTimer; interval: 1600 }
        }
      }
    }
    GuardText {
      width: parent.width
      visible: card.expanded
      family: card.fontFamily
      color: card.dim
      font.pixelSize: Style.font.caption
      text: card.ui ? card.ui.tr("wa.caution") : ""
    }
  }
}
