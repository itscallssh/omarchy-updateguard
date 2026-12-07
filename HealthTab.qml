import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// After an update: what stopped working, its likely culprit and the ways
// back, then the health checks (live while they run). "Something's wrong"
// leads to the symptom picker and from there to one area's diagnosis.
Column {
  id: tab

  property var service: null
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground
  property string mode: "main"           // main | picker | symptom
  signal modeRequested(string mode)

  readonly property var s: service
  readonly property var doc: s ? s.watchDoc : ({ health: [], open: [] })
  readonly property var problems: s ? s.openProblems : []
  readonly property var lastDown: (doc.downgrades || []).length ? doc.downgrades[0] : null
  readonly property color dim: Qt.darker(fg, 1.45)
  readonly property var chipList: {
    if (!s) return []
    var base = (doc.health || []).slice()
    var live = s.liveChecks
    var ids = base.map(function(c) { return c.id })
    for (var i = 0; i < s.pendingIds.length; i++) if (ids.indexOf(s.pendingIds[i]) === -1) { base.push({ id: s.pendingIds[i], result: "skip", detail: "" }); ids.push(s.pendingIds[i]) }
    for (var k in live) if (ids.indexOf(k) === -1) base.push({ id: k, result: live[k].result, detail: live[k].detail })
    return base.map(function(c) { return live[c.id] ? { id: c.id, result: live[c.id].result, detail: live[c.id].detail } : c })
              .filter(function(c) { return c.result !== "skip" || (s.pendingIds.indexOf(c.id) !== -1) })
  }

  spacing: Style.space(16)

  // ---------------------------------------------------------------- main
  Column {
    width: parent.width
    spacing: Style.space(16)
    visible: tab.mode === "main"

    Repeater {
      model: tab.problems
      delegate: Rectangle {
        id: prob
        required property var modelData
        readonly property var help: tab.doc.help ? tab.doc.help[modelData.id] : null
        width: tab.width
        implicitHeight: probCol.implicitHeight + Style.space(24)
        radius: Style.cornerRadius
        color: Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.06)
        border.width: 1
        border.color: Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.35)
        Column {
          id: probCol
          x: Style.space(12)
          y: Style.space(12)
          width: parent.width - Style.space(24)
          spacing: Style.space(12)
          Item {
            width: parent.width
            implicitHeight: Math.max(pg.implicitHeight, pt.implicitHeight)
            Text {
              id: pg
              textFormat: Text.PlainText
              anchors.left: parent.left
              text: "\u{F0159}"
              color: Commons.Color.urgent
              font.family: tab.fontFamily
              font.pixelSize: Style.font.title
            }
            Column {
              id: pt
              anchors.left: pg.right
              anchors.leftMargin: Style.space(8)
              anchors.right: parent.right
              spacing: Style.space(4)
              GuardText {
                width: parent.width
                family: tab.fontFamily
                color: tab.fg
                font.bold: true
                text: tab.ui ? tab.ui.fmt("problem.title", tab.s.checkName(prob.modelData.id)) : ""
              }
              GuardText {
                width: parent.width
                family: tab.fontFamily
                color: tab.dim
                font.pixelSize: Style.font.caption
                maximumLineCount: 3
                elide: Text.ElideRight
                text: tab.s ? tab.s.plain(prob.modelData.detail) : ""
              }
            }
          }
          CulpritCard {
            width: parent.width
            culprit: prob.help && prob.help.culprits && prob.help.culprits.length ? prob.help.culprits[0] : null
            others: prob.help && prob.help.culprits ? prob.help.culprits.slice(1, 3) : []
            plan: prob.help ? prob.help.plan : null
            checkIds: tab.problems.map(function(o) { return o.id })
            urgent: true
            service: tab.s
            ui: tab.ui
            fontFamily: tab.fontFamily
            fg: tab.fg
          }
        }
      }
    }

    Flow {
      width: parent.width
      spacing: Style.space(8)
      visible: tab.problems.length > 0
      GuardButton {
        iconText: "\u{F03CC}"
        fontFamily: tab.fontFamily
        text: tab.ui ? tab.ui.tr("broken.report") : ""
        onClicked: if (tab.s && tab.s.lastUpdate) tab.s.makeReport(tab.s.lastUpdate.id, "open")
      }
      GuardButton {
        iconText: copied.running ? "\u{F012C}" : "\u{F018F}"
        fontFamily: tab.fontFamily
        text: tab.ui ? (copied.running ? tab.ui.tr("broken.copied") : tab.ui.tr("broken.copy")) : ""
        onClicked: if (tab.s && tab.s.lastUpdate) { tab.s.makeReport(tab.s.lastUpdate.id, "copy"); copied.restart() }
        Timer { id: copied; interval: 2200 }
      }
    }

    Column {
      width: parent.width
      spacing: Style.space(8)
      visible: tab.problems.length > 0 && (tab.doc.related || []).length > 0
      PanelSectionHeader { width: parent.width; text: tab.ui ? tab.ui.tr("broken.others") : ""; foreground: tab.fg; fontFamily: tab.fontFamily }
      Repeater {
        model: (tab.doc.related || []).slice(0, 3)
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
    }

    // what the last "go back" did
    Item {
      width: parent.width
      visible: !!tab.lastDown && Date.now() / 1000 - (tab.lastDown.at || 0) < 7 * 86400
      implicitHeight: dText.implicitHeight
      Text {
        id: dGlyph
        textFormat: Text.PlainText
        anchors.left: parent.left
        text: tab.lastDown && tab.lastDown.fixed ? "\u{F05E0}" : "\u{F054C}"
        color: tab.lastDown && tab.lastDown.fixed ? Commons.Color.accent : tab.lastDown && tab.lastDown.fixed === false ? Commons.Color.warning : tab.dim
        font.family: tab.fontFamily
        font.pixelSize: Style.font.body
      }
      GuardText {
        id: dText
        anchors.left: dGlyph.right
        anchors.leftMargin: Style.space(8)
        anchors.right: parent.right
        family: tab.fontFamily
        color: tab.fg
        font.pixelSize: Style.font.caption
        text: tab.ui && tab.lastDown ? tab.ui.downgradeText(tab.lastDown) : ""
      }
    }

    // the checks, with "check again" at the header's end
    Column {
      width: parent.width
      spacing: Style.space(8)
      Item {
        width: parent.width
        implicitHeight: recheck.implicitHeight
        PanelSectionHeader {
          id: hHead
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          text: tab.ui ? tab.ui.tr("health.header") : ""
          foreground: tab.fg
          fontFamily: tab.fontFamily
        }
        GuardButton {
          id: recheck
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          kind: "link"
          foreground: tab.dim
          iconText: "\u{F0450}"
          iconSpinning: !!tab.s && tab.s.healthRunning
          fontFamily: tab.fontFamily
          fontSize: Style.font.caption
          text: tab.ui ? tab.ui.tr("health.recheck") : ""
          onClicked: if (tab.s) tab.s.runChecks()
        }
      }
      HealthChips {
        width: parent.width
        service: tab.s
        checks: tab.chipList
        running: tab.s ? tab.s.pendingIds : []
        fontFamily: tab.fontFamily
        fg: tab.fg
      }
      GuardText {
        width: parent.width
        visible: tab.chipList.length === 0
        family: tab.fontFamily
        color: tab.dim
        font.pixelSize: Style.font.caption
        text: tab.ui ? tab.ui.tr("health.none") : ""
      }
    }

    Rectangle {
      width: parent.width
      implicitHeight: swRow.implicitHeight + Style.space(24)
      radius: Style.cornerRadius
      color: swArea.containsMouse ? Style.hoverFillFor(tab.fg, Commons.Color.accent) : Qt.rgba(tab.fg.r, tab.fg.g, tab.fg.b, 0.035)
      border.width: swArea.containsMouse ? Math.max(1, Style.hoverBorderWidth) : 1
      border.color: swArea.containsMouse ? Commons.Color.accent : Qt.rgba(tab.fg.r, tab.fg.g, tab.fg.b, 0.10)
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
      Item {
        id: swRow
        x: Style.space(12)
        y: Style.space(12)
        width: parent.width - Style.space(24)
        implicitHeight: Math.max(swGlyph.implicitHeight, swCol.implicitHeight)
        Text {
          id: swGlyph
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          text: "\u{F087E}"
          color: Commons.Color.accent
          font.family: tab.fontFamily
          font.pixelSize: Style.font.heading
        }
        Column {
          id: swCol
          anchors.left: swGlyph.right
          anchors.leftMargin: Style.space(12)
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(4)
          GuardText { width: parent.width; family: tab.fontFamily; color: tab.fg; font.bold: true; text: tab.ui ? tab.ui.tr("wrong.title") : "" }
          GuardText { width: parent.width; family: tab.fontFamily; color: tab.dim; font.pixelSize: Style.font.caption; text: tab.ui ? tab.ui.tr("wrong.sub") : "" }
        }
      }
      MouseArea { id: swArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.modeRequested("picker") }
    }
  }

  // ---------------------------------------------------------------- picker
  Column {
    width: parent.width
    spacing: Style.space(16)
    visible: tab.mode === "picker"
    Item {
      width: parent.width
      implicitHeight: Math.max(pBack.implicitHeight, pTitle.implicitHeight)
      GuardButton {
        id: pBack
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        kind: "link"
        foreground: tab.dim
        iconText: tab.ui ? tab.ui.backGlyph : ""
        fontFamily: tab.fontFamily
        text: tab.ui ? tab.ui.tr("symptom.back") : ""
        onClicked: tab.modeRequested("main")
      }
      GuardText {
        id: pTitle
        anchors.left: pBack.right
        anchors.leftMargin: Style.space(12)
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        family: tab.fontFamily
        color: tab.fg
        font.bold: true
        font.pixelSize: Style.font.subtitle
        text: tab.ui ? tab.ui.tr("wrong.pick") : ""
      }
    }
    SymptomPicker {
      width: parent.width
      ui: tab.ui
      fontFamily: tab.fontFamily
      fg: tab.fg
      onPicked: function(area) { if (tab.s) tab.s.diagnose(area); tab.modeRequested("symptom") }
    }
    GuardText {
      width: parent.width
      family: tab.fontFamily
      color: tab.dim
      font.pixelSize: Style.font.caption
      text: tab.ui ? tab.ui.tr("wrong.explain") : ""
    }
  }

  // ---------------------------------------------------------------- one symptom
  SymptomResult {
    width: parent.width
    visible: tab.mode === "symptom"
    service: tab.s
    ui: tab.ui
    fontFamily: tab.fontFamily
    fg: tab.fg
    onBack: tab.modeRequested("picker")
  }
}
