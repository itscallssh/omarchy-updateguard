import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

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

  readonly property color dim: Qt.darker(fg, 1.45)
  spacing: Style.space(6)

  Item {
    width: parent.width
    visible: !!cc.culprit
    implicitHeight: lab.implicitHeight
    GuardText {
      id: lab
      width: parent.width
      family: cc.fontFamily
      color: cc.fg
      text: cc.culprit && cc.ui ? cc.ui.fmt("culprit.most", cc.culprit.name + " " + cc.ui.move(cc.culprit.old, cc.culprit.new)) : ""
      font.bold: true
    }
  }
  GuardText {
    width: parent.width
    visible: !!cc.culprit && text !== ""
    family: cc.fontFamily
    color: cc.dim
    font.pixelSize: Style.font.caption
    text: cc.culprit && cc.ui ? cc.ui.culpritWhy(cc.culprit, cc.others) : ""
  }

  Flow {
    width: parent.width
    spacing: Style.space(6)
    Button {
      visible: !!cc.culprit && !!cc.plan && !!cc.plan.ok
      bordered: true
      iconText: "\u{F054C}"
      fontFamily: cc.fontFamily
      text: cc.culprit && cc.ui ? cc.ui.fmt("action.goBack", cc.culprit.name, cc.ui.shortVer(cc.culprit.old)) : ""
      onClicked: if (cc.service) cc.service.downgrade(cc.culprit.name, cc.culprit.old, cc.checkIds)
    }
    Button {
      bordered: !cc.plan || !cc.plan.ok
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
  Item {
    width: parent.width
    visible: !!cc.plan && !!cc.plan.ok
    implicitHeight: ig.implicitHeight
    GuardText {
      id: ig
      width: parent.width
      family: cc.fontFamily
      color: igArea.containsMouse ? Commons.Color.accent : cc.dim
      font.pixelSize: Style.font.caption
      text: cc.ui ? cc.ui.fold(cc.showIgnore) + " " + cc.ui.tr("culprit.keep") : ""
      MouseArea { id: igArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cc.showIgnore = !cc.showIgnore }
    }
  }
  Rectangle {
    width: parent.width
    visible: cc.showIgnore && !!cc.plan && !!cc.plan.ok
    implicitHeight: igCol.implicitHeight + Style.space(12)
    color: Qt.rgba(0, 0, 0, 0.22)
    radius: Style.cornerRadius
    Column {
      id: igCol
      anchors.left: parent.left
      anchors.right: igCopy.left
      anchors.margins: Style.space(8)
      anchors.top: parent.top
      anchors.topMargin: Style.space(6)
      spacing: Style.space(3)
      GuardText { width: parent.width; family: cc.fontFamily; color: cc.dim; font.pixelSize: Style.font.caption; text: cc.ui ? cc.ui.tr("culprit.keepHow") : "" }
      GuardText { width: parent.width; family: cc.fontFamily; color: cc.fg; font.pixelSize: Style.font.caption; wrapMode: Text.WrapAnywhere; text: cc.plan ? cc.service.plain(cc.plan.ignore) : "" }
    }
    Text {
      id: igCopy
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(6)
      text: "\u{F018F}"
      color: igCopyArea.containsMouse ? Commons.Color.accent : cc.dim
      font.family: cc.fontFamily
      font.pixelSize: Style.font.body
      MouseArea { id: igCopyArea; anchors.fill: parent; anchors.margins: -Style.space(5); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (cc.service && cc.plan) cc.service.copyText(cc.plan.ignore) }
    }
  }

  // the snapshot: what it does, then Omarchy's own restore
  Column {
    id: confirm
    width: parent.width
    spacing: Style.space(6)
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
    Button {
      bordered: true
      fontFamily: cc.fontFamily
      text: cc.ui ? cc.ui.tr("rollback.go") : ""
      onClicked: { confirm.opacity = 0; if (cc.service) cc.service.rollback() }
    }
  }
}
