import QtQuick
import qs.Commons
import qs.Commons as Commons

// What an update moves, grouped (System, Graphics, Audio, Network, Desktop,
// Other) and folded with a count; the important packages are named on the
// folded line and stand out when it opens.
Column {
  id: groups

  property var packages: []
  property var ui: null
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground
  property var open: ({})

  readonly property var order: ["system", "graphics", "audio", "network", "desktop", "other"]
  readonly property color dim: Qt.darker(fg, 1.45)
  // the packages people look for first, then the other important ones
  readonly property var first: ["linux-omarchy", "linux", "linux-lts", "linux-zen", "omarchy", "hyprland", "mesa", "nvidia-open",
                                "nvidia", "quickshell", "pipewire", "wireplumber", "networkmanager", "iwd", "bluez", "systemd",
                                "linux-firmware", "glibc"]
  function rank(p) {
    var i = first.indexOf(p.name)
    return i !== -1 ? i : p.notable ? first.length : first.length + 1
  }
  readonly property var grouped: {
    var g = {}
    for (var i = 0; i < packages.length; i++) {
      var p = packages[i]
      var k = p.group || "other"
      if (!g[k]) g[k] = []
      g[k].push(p)
    }
    var out = []
    for (var j = 0; j < order.length; j++) {
      var list = g[order[j]]
      if (!list) continue
      list.sort(function(a, b) { return groups.rank(a) - groups.rank(b) || (a.name < b.name ? -1 : 1) })
      out.push({ key: order[j], items: list, notable: list.filter(function(p) { return p.notable }) })
    }
    return out
  }

  spacing: Style.space(2)

  Repeater {
    model: groups.grouped
    delegate: Column {
      id: grp
      required property var modelData
      readonly property bool isOpen: !!groups.open[modelData.key]
      width: groups.width
      spacing: Style.space(1)

      Rectangle {
        width: parent.width
        implicitHeight: head.implicitHeight + Style.space(10)
        radius: Style.cornerRadius
        color: headArea.containsMouse ? Style.hoverFillFor(groups.fg, Commons.Color.accent) : "transparent"
        Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        MouseArea {
          id: headArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            var o = Object.assign({}, groups.open)
            o[grp.modelData.key] = !o[grp.modelData.key]
            groups.open = o
          }
        }
        Text {
          id: chev
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.leftMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          text: groups.ui ? groups.ui.fold(grp.isOpen) : ""
          color: groups.dim
          font.family: groups.fontFamily
          font.pixelSize: Style.font.body
        }
        GuardText {
          id: head
          anchors.left: chev.right
          anchors.leftMargin: Style.space(6)
          anchors.right: count.left
          anchors.rightMargin: Style.space(8)
          anchors.verticalCenter: parent.verticalCenter
          family: groups.fontFamily
          color: groups.fg
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
          text: (groups.ui ? groups.ui.tr("group." + grp.modelData.key) : grp.modelData.key)
                + (!grp.isOpen && grp.modelData.notable.length
                   ? "  \u00b7  " + grp.modelData.notable.slice(0, 2).map(function(p) {
                       return p.name + " " + groups.ui.shortVer(p.new) }).join(", ")
                   : "")
        }
        GuardText {
          id: count
          anchors.right: parent.right
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          family: groups.fontFamily
          color: groups.dim
          font.pixelSize: Style.font.caption
          wrapMode: Text.NoWrap
          text: groups.ui ? groups.ui.num(grp.modelData.items.length) : String(grp.modelData.items.length)
        }
      }

      Repeater {
        model: grp.isOpen ? grp.modelData.items.slice(0, 40) : []
        delegate: Item {
          id: row
          required property var modelData
          width: grp.width
          implicitHeight: name.implicitHeight + Style.space(3)
          GuardText {
            id: name
            anchors.left: parent.left
            anchors.leftMargin: Style.space(26)
            width: Math.min(implicitWidth, parent.width * 0.5)
            family: groups.fontFamily
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            color: row.modelData.notable ? groups.fg : groups.dim
            font.bold: !!row.modelData.notable
            font.pixelSize: Style.font.caption + 1
            text: row.modelData.name
          }
          GuardText {
            anchors.left: name.right
            anchors.leftMargin: Style.space(8)
            anchors.right: parent.right
            family: groups.fontFamily
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            color: groups.dim
            font.pixelSize: Style.font.caption + 1
            text: groups.ui ? groups.ui.move(row.modelData.old, row.modelData.new) : ""
          }
        }
      }
      GuardText {
        visible: grp.isOpen && grp.modelData.items.length > 40
        leftPadding: Style.space(26)
        family: groups.fontFamily
        color: groups.dim
        font.pixelSize: Style.font.caption
        text: groups.ui ? groups.ui.trn("changes.more", grp.modelData.items.length - 40) : ""
      }
    }
  }
}
