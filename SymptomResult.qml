import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// After picking a symptom: its checks run live, then what changed for that
// area lately, the likely culprit and the ways back, the open issues that
// describe it, and a quick fix when Omarchy has one.
Column {
  id: sr

  property var service: null
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground
  signal back()

  readonly property var s: service
  readonly property var doc: s ? s.symptomDoc : null
  readonly property string area: s ? s.symptomArea : ""
  readonly property color dim: Qt.darker(fg, 1.45)
  readonly property var liveList: {
    if (!s) return []
    var ids = (doc && doc.checks ? doc.checks.map(function(c) { return c.id }) : [])
    var live = s.symptomLive
    for (var k in live) if (ids.indexOf(k) === -1) ids.push(k)
    for (var i = 0; i < s.symptomPending.length; i++) if (ids.indexOf(s.symptomPending[i]) === -1) ids.push(s.symptomPending[i])
    return ids.map(function(id) { return { id: id, result: live[id] ? live[id].result : "skip", detail: live[id] ? live[id].detail : "" } })
  }
  readonly property var failing: liveList.filter(function(c) { return c.result === "fail" })
  readonly property var culprits: doc && doc.culprits ? doc.culprits : []
  readonly property var quick: doc ? (doc.fixes || []).filter(function(f) { return f.kind === "quick" }) : []

  readonly property var changed: doc ? (doc.changed || []) : []

  spacing: Style.space(16)

  // Back, then the area's name
  Item {
    width: parent.width
    implicitHeight: backBtn.implicitHeight
    GuardButton {
      id: backBtn
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      kind: "link"
      foreground: sr.dim
      iconText: sr.ui ? sr.ui.backGlyph : ""
      fontFamily: sr.fontFamily
      text: sr.ui ? sr.ui.tr("symptom.back") : ""
      onClicked: sr.back()
    }
    GuardText {
      id: title
      anchors.left: backBtn.right
      anchors.leftMargin: Style.space(12)
      anchors.right: spin.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      family: sr.fontFamily
      color: sr.fg
      font.bold: true
      font.pixelSize: Style.font.subtitle
      wrapMode: Text.NoWrap
      elide: Text.ElideRight
      text: sr.ui ? sr.ui.tr("area." + sr.area) : ""
    }
    GuardSpinner {
      id: spin
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      family: sr.fontFamily
      running: !!sr.s && sr.s.symptomBusy
      opacity: running ? 1 : 0
      color: sr.dim
    }
  }

  // its checks, live, and what they say
  Column {
    width: parent.width
    spacing: Style.space(8)
    HealthChips {
      width: parent.width
      visible: sr.liveList.length > 0
      service: sr.s
      checks: sr.liveList
      running: sr.s ? sr.s.symptomPending : []
      fontFamily: sr.fontFamily
      fg: sr.fg
    }
    GuardText {
      width: parent.width
      family: sr.fontFamily
      color: sr.failing.length ? Commons.Color.urgent : sr.dim
      font.pixelSize: Style.font.caption
      text: !sr.ui ? "" : sr.s && sr.s.symptomBusy && !sr.doc ? sr.ui.tr("symptom.looking")
          : sr.failing.length ? sr.ui.fmt("symptom.failing", sr.failing.map(function(c) { return sr.s.checkName(c.id) }).join(", "))
          : sr.liveList.length ? (sr.doc && !sr.culprits.length ? sr.ui.tr("symptom.checksPassOnly") : sr.ui.tr("symptom.checksPass"))
          : sr.ui.tr("symptom.noChecks")
    }
  }

  // the likely culprit and the ways back (or, with no culprit, one line
  // saying so), with Omarchy's quick fix for this area beside them
  Rectangle {
    width: parent.width
    visible: !!sr.doc
    implicitHeight: culpritCard.implicitHeight + Style.space(24)
    radius: Style.cornerRadius
    color: Qt.rgba(sr.fg.r, sr.fg.g, sr.fg.b, 0.035)
    border.width: 1
    border.color: Qt.rgba(sr.fg.r, sr.fg.g, sr.fg.b, 0.10)
    CulpritCard {
      id: culpritCard
      x: Style.space(12)
      y: Style.space(12)
      width: parent.width - Style.space(24)
      culprit: sr.culprits.length ? sr.culprits[0] : null
      others: sr.culprits.slice(1, 3)
      plan: sr.culprits.length && sr.doc && sr.doc.plans ? sr.doc.plans[sr.culprits[0].name] : null
      checkIds: sr.liveList.map(function(c) { return c.id })
      note: !sr.ui ? "" : sr.changed.length ? sr.ui.tr("symptom.noCulprit") : sr.ui.tr("symptom.nothingChanged")
      quick: sr.quick.map(function(f) { return f.cmd })
      service: sr.s
      ui: sr.ui
      fontFamily: sr.fontFamily
      fg: sr.fg
    }
  }

  Column {
    width: parent.width
    spacing: Style.space(8)
    visible: sr.changed.length > 0
    PanelSectionHeader { width: parent.width; text: sr.ui ? sr.ui.tr("symptom.changed") : ""; foreground: sr.fg; fontFamily: sr.fontFamily }
    Column {
      width: parent.width
      spacing: Style.space(4)
      Repeater {
        model: sr.changed.slice(0, 8)
        delegate: Item {
          id: ch
          required property var modelData
          readonly property bool isTop: sr.culprits.length > 0 && sr.culprits[0].name === modelData.name
          width: sr.width
          implicitHeight: cn.implicitHeight
          GuardText {
            id: cn
            anchors.left: parent.left
            width: Math.min(implicitWidth, parent.width * 0.5)
            family: sr.fontFamily
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Style.font.bodySmall
            font.bold: ch.isTop
            color: ch.isTop ? Commons.Color.warning : sr.fg
            text: ch.modelData.name
          }
          GuardText {
            anchors.left: cn.right
            anchors.leftMargin: Style.space(8)
            anchors.right: parent.right
            family: sr.fontFamily
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Style.font.bodySmall
            color: sr.dim
            text: sr.ui ? sr.ui.move(ch.modelData.old, ch.modelData.new) + "  \u00b7  " + sr.ui.day(ch.modelData.when) : ""
          }
        }
      }
    }
  }

  Column {
    width: parent.width
    spacing: Style.space(8)
    visible: !!sr.doc && (sr.doc.issues || []).length > 0
    PanelSectionHeader { width: parent.width; text: sr.ui ? sr.ui.tr("symptom.issues") : ""; foreground: sr.fg; fontFamily: sr.fontFamily }
    Repeater {
      model: sr.doc ? (sr.doc.issues || []).slice(0, 4) : []
      delegate: IssueCard {
        required property var modelData
        width: sr.width
        issue: modelData
        service: sr.s
        ui: sr.ui
        fontFamily: sr.fontFamily
        fg: sr.fg
      }
    }
  }
}
