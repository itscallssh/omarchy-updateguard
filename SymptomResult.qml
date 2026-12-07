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

  spacing: Style.space(10)

  Item {
    width: parent.width
    implicitHeight: Math.max(backBtn.implicitHeight, title.implicitHeight)
    Button {
      id: backBtn
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      iconText: sr.ui ? sr.ui.backGlyph : ""
      fontFamily: sr.fontFamily
      text: sr.ui ? sr.ui.tr("symptom.back") : ""
      onClicked: sr.back()
    }
    GuardText {
      id: title
      anchors.left: backBtn.right
      anchors.leftMargin: Style.space(8)
      anchors.right: spin.left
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
        : sr.liveList.length ? sr.ui.tr("symptom.checksPass") : sr.ui.tr("symptom.noChecks")
  }

  // the likely culprit and the ways back
  Rectangle {
    width: parent.width
    visible: !!sr.doc
    implicitHeight: culpritCard.implicitHeight + Style.space(20)
    radius: Style.cornerRadius
    color: Qt.rgba(sr.fg.r, sr.fg.g, sr.fg.b, 0.035)
    border.width: 1
    border.color: Qt.rgba(sr.fg.r, sr.fg.g, sr.fg.b, 0.08)
    CulpritCard {
      id: culpritCard
      x: Style.space(10)
      y: Style.space(10)
      width: parent.width - Style.space(20)
      culprit: sr.culprits.length ? sr.culprits[0] : null
      others: sr.culprits.slice(1, 3)
      plan: sr.culprits.length && sr.doc && sr.doc.plans ? sr.doc.plans[sr.culprits[0].name] : null
      checkIds: sr.liveList.map(function(c) { return c.id })
      service: sr.s
      ui: sr.ui
      fontFamily: sr.fontFamily
      fg: sr.fg
    }
    GuardText {
      visible: sr.culprits.length === 0
      x: Style.space(10)
      y: Style.space(10)
      width: parent.width - Style.space(20)
      family: sr.fontFamily
      color: sr.dim
      font.pixelSize: Style.font.caption
      text: sr.ui ? sr.ui.tr("symptom.noCulprit") : ""
    }
  }

  // quick fixes Omarchy ships for this area
  Flow {
    width: parent.width
    spacing: Style.space(6)
    visible: sr.quick.length > 0
    Repeater {
      model: sr.quick
      delegate: Button {
        required property var modelData
        iconText: "\u{F0709}"
        fontFamily: sr.fontFamily
        text: sr.ui ? sr.ui.tr("fix." + modelData.cmd) : ""
        onClicked: if (sr.s) sr.s.quickFix(modelData.cmd)
      }
    }
  }

  Column {
    width: parent.width
    spacing: Style.space(3)
    visible: !!sr.doc && (sr.doc.changed || []).length > 0
    PanelSectionHeader { text: sr.ui ? sr.ui.tr("symptom.changed") : ""; foreground: sr.fg; fontFamily: sr.fontFamily }
    Repeater {
      model: sr.doc ? (sr.doc.changed || []).slice(0, 8) : []
      delegate: Item {
        id: ch
        required property var modelData
        readonly property bool isTop: sr.culprits.length > 0 && sr.culprits[0].name === modelData.name
        width: sr.width
        implicitHeight: cn.implicitHeight + Style.space(3)
        GuardText {
          id: cn
          anchors.left: parent.left
          anchors.leftMargin: Style.space(4)
          width: Math.min(implicitWidth, parent.width * 0.5)
          family: sr.fontFamily
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
          font.pixelSize: Style.font.caption + 1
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
          font.pixelSize: Style.font.caption + 1
          color: sr.dim
          text: sr.ui ? sr.ui.move(ch.modelData.old, ch.modelData.new) + "  \u00b7  " + sr.ui.day(ch.modelData.when) : ""
        }
      }
    }
  }
  GuardText {
    width: parent.width
    visible: !!sr.doc && (sr.doc.changed || []).length === 0
    family: sr.fontFamily
    color: sr.dim
    font.pixelSize: Style.font.caption
    text: sr.ui ? sr.ui.tr("symptom.nothingChanged") : ""
  }

  Column {
    width: parent.width
    spacing: Style.space(6)
    visible: !!sr.doc && (sr.doc.issues || []).length > 0
    PanelSectionHeader { text: sr.ui ? sr.ui.tr("symptom.issues") : ""; foreground: sr.fg; fontFamily: sr.fontFamily }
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
