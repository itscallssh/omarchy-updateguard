import QtQuick
import qs.Commons
import qs.Commons as Commons

// "Most likely: linux-omarchy 7.2.15 → 7.3.6", why, and the ways back: that
// one package from the pacman cache (with its split and linked packages), or
// the whole snapshot.
Column {
  id: cc

  property var culprit: null      // { name, old, new, why, issues }
  property var others: []         // the next suspects
  property var plan: null         // guard plan for the culprit
  property var checkIds: []       // checks to run again after going back
  property var service: null
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground
  property bool showIgnore: false
  property string note: ""        // said instead of a culprit when there's none
  property var quick: []          // Omarchy's own quick fixes for this area (commands)
  property bool urgent: false     // "go back" in the urgent color (a card about something broken)

  readonly property color dim: Qt.darker(fg, 1.45)
  spacing: Style.space(8)

  // what we think did it, and why; or, when nothing points anywhere, the note
  Column {
    width: parent.width
    spacing: Style.space(4)
    visible: !!cc.culprit || cc.note !== ""
    GuardText {
      width: parent.width
      family: cc.fontFamily
      color: cc.fg
      font.bold: !!cc.culprit
      text: cc.culprit && cc.ui ? cc.ui.fmt("culprit.most", cc.culprit.name + " " + cc.ui.move(cc.culprit.old, cc.culprit.new)) : cc.note
    }
    GuardText {
      width: parent.width
      visible: !!cc.culprit && text !== ""
      family: cc.fontFamily
      color: cc.dim
      font.pixelSize: Style.font.caption
      text: cc.culprit && cc.ui ? cc.ui.culpritWhy(cc.culprit, cc.others) : ""
    }
  }

  Flow {
    width: parent.width
    spacing: Style.space(8)
    GuardButton {
      visible: !!cc.culprit && !!cc.plan && !!cc.plan.ok
      kind: "primary"
      tone: cc.urgent ? Commons.Color.urgent : Commons.Color.accent
      foreground: cc.urgent ? Commons.Color.urgent : cc.fg
      iconText: "\u{F054C}"
      fontFamily: cc.fontFamily
      text: cc.culprit && cc.ui ? cc.ui.fmt("action.goBack", cc.culprit.name, cc.ui.shortVer(cc.culprit.old)) : ""
      onClicked: if (cc.service) cc.service.downgrade(cc.culprit.name, cc.culprit.old, cc.checkIds)
    }
    Repeater {
      model: cc.quick
      delegate: GuardButton {
        required property var modelData
        iconText: "\u{F0709}"
        fontFamily: cc.fontFamily
        text: cc.ui ? cc.ui.tr("fix." + modelData) : ""
        onClicked: if (cc.service) cc.service.quickFix(modelData)
      }
    }
    GuardButton {
      iconText: "\u{F006F}"
      fontFamily: cc.fontFamily
      text: cc.ui ? cc.ui.tr("action.snapshot") : ""
      onClicked: confirm.opacity = confirm.opacity > 0 ? 0 : 1
    }
  }

  GuardText {
    width: parent.width
    visible: !!cc.culprit && !!cc.plan && !cc.plan.ok
    family: cc.fontFamily
    color: Commons.Color.warning
    font.pixelSize: Style.font.caption
    text: cc.plan && cc.ui ? cc.ui.fmt("culprit.notCached", (cc.plan.missing || []).join(", ")) : ""
  }

  GuardText {
    width: parent.width
    visible: !!cc.culprit && !!cc.plan && !!cc.plan.ok
    family: cc.fontFamily
    color: cc.dim
    font.pixelSize: Style.font.caption
    text: cc.plan && cc.ui ? cc.ui.goBackNote(cc.plan) : ""
  }

  // keep the old version until a fix ships: shown, copied, never applied
  GuardButton {
    visible: !!cc.plan && !!cc.plan.ok
    kind: "link"
    foreground: cc.dim
    fontFamily: cc.fontFamily
    fontSize: Style.font.caption
    iconText: cc.ui ? cc.ui.fold(cc.showIgnore) : ""
    text: cc.ui ? cc.ui.tr("culprit.keep") : ""
    onClicked: cc.showIgnore = !cc.showIgnore
  }
  Rectangle {
    width: parent.width
    visible: cc.showIgnore && !!cc.plan && !!cc.plan.ok
    implicitHeight: Math.max(igCol.implicitHeight + Style.space(16), igCopy.height + Style.space(8))
    color: Qt.rgba(0, 0, 0, 0.22)
    radius: Style.cornerRadius
    Column {
      id: igCol
      anchors.left: parent.left
      anchors.leftMargin: Style.space(8)
      anchors.right: igCopy.left
      anchors.rightMargin: Style.space(4)
      anchors.top: parent.top
      anchors.topMargin: Style.space(8)
      spacing: Style.space(4)
      GuardText { width: parent.width; family: cc.fontFamily; color: cc.dim; font.pixelSize: Style.font.caption; text: cc.ui ? cc.ui.tr("culprit.keepHow") : "" }
      GuardText { width: parent.width; family: cc.fontFamily; color: cc.fg; font.pixelSize: Style.font.caption; wrapMode: Text.WrapAnywhere; text: cc.plan ? cc.service.plain(cc.plan.ignore) : "" }
    }
    GuardButton {
      id: igCopy
      anchors.right: parent.right
      anchors.rightMargin: Style.space(4)
      anchors.top: parent.top
      anchors.topMargin: Style.space(4)
      kind: "link"
      foreground: cc.dim
      fontFamily: cc.fontFamily
      iconText: "\u{F018F}"
      tooltipText: cc.ui ? cc.ui.tr("wa.copy") : ""
      onClicked: if (cc.service && cc.plan) cc.service.copyText(cc.plan.ignore)
    }
  }

  // the snapshot: what it does, then Omarchy's own restore
  Column {
    id: confirm
    width: parent.width
    spacing: Style.space(8)
    opacity: 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    GuardText {
      width: parent.width
      family: cc.fontFamily
      color: cc.dim
      font.pixelSize: Style.font.caption
      text: cc.ui ? cc.ui.rollbackExplain() : ""
    }
    GuardButton {
      kind: "primary"
      tone: Commons.Color.warning
      iconText: "\u{F006F}"
      fontFamily: cc.fontFamily
      text: cc.ui ? cc.ui.tr("rollback.go") : ""
      onClicked: { confirm.opacity = 0; if (cc.service) cc.service.rollback() }
    }
  }
}
