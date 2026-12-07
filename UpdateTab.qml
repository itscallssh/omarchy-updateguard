import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Before an update: the preflight, how the community is taking the release,
// the known issues that match this machine, and what the update moves.
Column {
  id: tab

  property var service: null
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground

  readonly property var s: service
  readonly property var pend: s ? s.pend : ({})
  readonly property var radar: s ? s.radar : ({ issues: [] })
  readonly property var issues: radar.issues || []
  readonly property var comm: radar.community || ({})
  readonly property var pre: radar.preflight || []
  readonly property color dim: Qt.darker(fg, 1.45)

  spacing: Style.space(10)

  // ---------------------------------------------------------------- nothing to update
  Rectangle {
    width: parent.width
    visible: !!tab.s && !tab.s.updateReady
    implicitHeight: upRow.implicitHeight + Style.space(20)
    radius: Style.cornerRadius
    color: Qt.rgba(tab.fg.r, tab.fg.g, tab.fg.b, 0.035)
    Row {
      id: upRow
      x: Style.space(10)
      y: Style.space(10)
      width: parent.width - Style.space(20)
      spacing: Style.space(10)
      Text {
        id: upGlyph
        textFormat: Text.PlainText
        text: tab.s && tab.s.lastError === "offline" ? "\u{F092E}" : "\u{F05E0}"
        color: tab.s && tab.s.lastError ? Commons.Color.warning : Commons.Color.accent
        font.family: tab.fontFamily
        font.pixelSize: Style.font.heading
      }
      Column {
        width: parent.width - upGlyph.width - parent.spacing
        spacing: Style.space(2)
        GuardText {
          width: parent.width
          family: tab.fontFamily
          color: tab.fg
          text: !tab.ui ? "" : tab.s && tab.s.lastError === "offline" ? tab.ui.tr("sub.offline")
              : tab.s && tab.s.lastError === "no-checkupdates" ? tab.ui.tr("update.noTool")
              : tab.ui.tr("update.upToDate")
        }
        GuardText {
          width: parent.width
          family: tab.fontFamily
          color: tab.dim
          font.pixelSize: Style.font.caption
          text: tab.ui && tab.s && tab.s.checkedAt ? tab.ui.fmt("sub.checkedAt", tab.ui.clock(tab.s.checkedAt)) : ""
          visible: text !== ""
        }
      }
    }
  }

  // ---------------------------------------------------------------- preflight
  Column {
    width: parent.width
    spacing: Style.space(6)
    visible: !!tab.s && tab.s.updateReady && tab.pre.length > 0
    PanelSectionHeader { text: tab.ui ? tab.ui.tr("pre.header") : ""; foreground: tab.fg; fontFamily: tab.fontFamily }
    Flow {
      width: parent.width
      spacing: Style.space(6)
      Repeater {
        model: tab.pre
        delegate: Rectangle {
          id: pchip
          required property var modelData
          readonly property bool warn: modelData.ok === false
          height: pl.implicitHeight + Style.space(8)
          width: pl.implicitWidth + Style.space(16)
          radius: height / 2
          color: warn ? Qt.rgba(Commons.Color.warning.r, Commons.Color.warning.g, Commons.Color.warning.b, 0.10) : "transparent"
          border.width: 1
          border.color: warn ? Commons.Color.warning : Qt.rgba(tab.fg.r, tab.fg.g, tab.fg.b, 0.18)
          Text {
            id: pl
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: tab.ui ? tab.ui.preText(pchip.modelData) : ""
            color: pchip.warn ? Commons.Color.warning : tab.fg
            font.family: tab.fontFamily
            font.pixelSize: Style.font.caption
          }
          HoverHandler { id: phov }
          PanelToolTip { visible: phov.hovered && pchip.warn; text: tab.ui ? tab.ui.preHelp(pchip.modelData) : "" }
        }
      }
    }
    GuardText {
      width: parent.width
      visible: tab.pre.some(function(p) { return p.ok === false })
      family: tab.fontFamily
      color: tab.dim
      font.pixelSize: Style.font.caption
      text: tab.ui ? tab.ui.preAdvice(tab.pre) : ""
    }
  }

  // ---------------------------------------------------------------- community
  Item {
    width: parent.width
    visible: !!tab.s && tab.s.updateReady && tab.comm.issues !== undefined
    implicitHeight: commText.implicitHeight
    Text {
      id: commGlyph
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.top: parent.top
      text: "\u{F0849}"
      color: tab.ui && tab.ui.busyRelease ? Commons.Color.warning : tab.dim
      font.family: tab.fontFamily
      font.pixelSize: Style.font.body
    }
    GuardText {
      id: commText
      anchors.left: commGlyph.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      family: tab.fontFamily
      color: tab.fg
      font.pixelSize: Style.font.caption
      text: tab.ui ? tab.ui.communityText(tab.comm) : ""
    }
  }

  // ---------------------------------------------------------------- known issues
  Column {
    width: parent.width
    spacing: Style.space(6)
    visible: !!tab.s && tab.s.updateReady

    Item {
      width: parent.width
      implicitHeight: issuesHead.implicitHeight
      PanelSectionHeader {
        id: issuesHead
        anchors.left: parent.left
        text: tab.ui ? tab.ui.tr("radar.header") + (tab.issues.length ? "  \u00b7  " + tab.ui.num(tab.issues.length) : "") : ""
        foreground: tab.fg
        fontFamily: tab.fontFamily
      }
      GuardSpinner {
        anchors.right: parent.right
        anchors.verticalCenter: issuesHead.verticalCenter
        running: !!tab.s && tab.s.radarBusy
        opacity: running ? 1 : 0
        family: tab.fontFamily
        color: tab.dim
        font.pixelSize: Style.font.caption
      }
    }
    GuardText {
      width: parent.width
      visible: tab.issues.length === 0
      family: tab.fontFamily
      color: tab.dim
      font.pixelSize: Style.font.caption
      text: !tab.ui || !tab.s ? "" : tab.s.radarBusy ? tab.ui.tr("radar.checking")
          : !tab.s.radarOn ? tab.ui.tr("radar.off")
          : tab.radar.error === "rate-limited" && !tab.radar.scanned ? tab.ui.tr("radar.limited")
          : !tab.radar.ok ? tab.ui.tr("radar.unreachable")
          : tab.ui.trn("radar.none", tab.radar.scanned || 0)
    }
    Repeater {
      model: tab.issues.slice(0, 6)
      delegate: IssueCard {
        required property var modelData
        width: tab.width
        issue: modelData
        service: tab.s
        ui: tab.ui
        fontFamily: tab.fontFamily
        fg: tab.fg
      }
    }
    // tell me when it's safe
    Item {
      width: parent.width
      visible: tab.issues.length > 0
      implicitHeight: Math.max(safeText.implicitHeight, safeBtn.implicitHeight)
      GuardText {
        id: safeText
        anchors.left: parent.left
        anchors.right: safeBtn.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        family: tab.fontFamily
        color: tab.dim
        font.pixelSize: Style.font.caption
        text: !tab.ui ? "" : tab.s && tab.s.safeWatching ? tab.ui.trn("safe.watching", tab.issues.length) : tab.ui.tr("safe.hint")
      }
      Button {
        id: safeBtn
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        iconText: tab.s && tab.s.safeWatching ? "\u{F009B}" : "\u{F009D}"
        fontFamily: tab.fontFamily
        text: tab.ui ? (tab.s && tab.s.safeWatching ? tab.ui.tr("safe.stop") : tab.ui.tr("safe.button")) : ""
        onClicked: if (tab.s) tab.s.watchAll(!tab.s.safeWatching)
      }
    }
  }

  // ---------------------------------------------------------------- what changes
  Column {
    width: parent.width
    spacing: Style.space(4)
    visible: !!tab.s && tab.s.updateReady && (tab.pend.packages || []).length > 0
    PanelSectionHeader {
      text: tab.ui ? tab.ui.tr("changes.header") + "  \u00b7  " + tab.ui.trn("sub.packages", tab.pend.count || 0) : ""
      foreground: tab.fg
      fontFamily: tab.fontFamily
    }
    PackageGroups {
      width: parent.width
      packages: tab.pend.packages || []
      ui: tab.ui
      fontFamily: tab.fontFamily
      fg: tab.fg
    }
    Button {
      fontFamily: tab.fontFamily
      iconText: "\u{F0219}"
      text: tab.ui ? tab.ui.tr("action.whatsNew") : ""
      onClicked: if (tab.s) tab.s.openUrl("https://github.com/omacom/omarchy/releases/latest")
    }
  }
}
