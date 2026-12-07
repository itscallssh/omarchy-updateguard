import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The panel: where you stand, what an update would change and which known
// issues match your machine, what broke after the last one, and the history.
Item {
  id: root

  property var service: null
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  signal closeRequested()

  readonly property var s: service
  readonly property var t: service ? service.strings : null
  function tr(k) { return t ? t.t(k) : k }
  function fmt(k) {
    var out = tr(k)
    for (var i = 1; i < arguments.length; i++) out = out.split("%" + i).join(String(arguments[i]))
    return out
  }
  function trn(k, n) { return t ? t.tn(k, n).split("%1").join(Commons.I18n.formatNumber(n)) : String(n) }
  function plain(x) { return service ? service.plain(x) : String(x || "") }
  function shortVer(v) { return String(v || "").replace(/^\d+:/, "").replace(/-\d+(\.\d+)?$/, "") }
  function day(ts) {
    if (!ts) return ""
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(ts * 1000), "d MMM")
  }
  function clock(ms) {
    if (!ms) return ""
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(ms), "HH:mm")
  }

  readonly property color dim: Qt.darker(fg, 1.45)
  readonly property color good: Commons.Color.accent
  readonly property color warn: Commons.Color.warning
  readonly property color bad: Commons.Color.urgent
  readonly property string mood: s ? s.mood : "checking"
  readonly property color moodColor: mood === "broken" ? bad : mood === "caution" ? warn : mood === "ready" ? fg : good
  readonly property var pend: s ? s.pend : ({})
  readonly property var radar: s ? s.radar : ({ issues: [] })
  readonly property var doc: s ? s.watchDoc : ({ health: [], updates: [], open: [] })
  readonly property var lastUpdate: s ? s.lastUpdate : null

  readonly property Item focusItem: keys
  implicitWidth: Style.space(400)
  implicitHeight: column.implicitHeight

  component Label: Text {
    textFormat: Text.PlainText
    color: root.fg
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
    wrapMode: Text.Wrap
  }

  // a line you can click: an issue, a check, a past update
  component Row2: Item {
    id: row
    property string glyph: ""
    property color glyphColor: root.fg
    property string title: ""
    property string note: ""
    property bool clickable: false
    property bool compact: false
    property string trailing: ""
    property string trailingTip: ""
    signal clicked()
    signal trailingClicked()
    width: parent ? parent.width : 0
    implicitHeight: row.compact ? titleText.implicitHeight + Style.space(4)
                    : Math.max(titleText.implicitHeight + (note ? noteText.implicitHeight + Style.space(2) : 0), Style.space(20)) + Style.space(10)
    Rectangle {
      anchors.fill: parent
      radius: Style.space(6)
      color: Style.hoverFillFor(root.fg, Commons.Color.accent)
      opacity: row.clickable && area.containsMouse ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    }
    MouseArea {
      id: area
      anchors.fill: parent
      hoverEnabled: row.clickable
      enabled: row.clickable
      cursorShape: row.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: row.clicked()
    }
    Text {
      id: glyphText
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.leftMargin: Style.space(6)
      y: row.compact ? Style.space(2) : Style.space(5)
      width: Style.space(20)
      text: row.glyph
      color: row.glyphColor
      font.family: root.fontFamily
      font.pixelSize: Style.font.body + 2
    }
    Text {
      id: titleText
      textFormat: Text.PlainText
      anchors.left: glyphText.right
      anchors.right: trail.left
      anchors.rightMargin: Style.space(4)
      y: row.compact ? Style.space(2) : Style.space(5)
      text: row.title
      color: root.fg
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      wrapMode: Text.Wrap
      maximumLineCount: 2
      elide: Text.ElideRight
    }
    Text {
      id: noteText
      textFormat: Text.PlainText
      anchors.left: titleText.left
      anchors.right: titleText.right
      anchors.top: titleText.bottom
      anchors.topMargin: Style.space(2)
      visible: row.note !== ""
      text: row.note
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.Wrap
      maximumLineCount: 2
      elide: Text.ElideRight
    }
    Text {
      id: trail
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.rightMargin: Style.space(6)
      y: Style.space(5)
      width: row.trailing ? implicitWidth : 0
      text: row.trailing
      color: trailArea.containsMouse ? Commons.Color.accent : root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.body + 2
      MouseArea {
        id: trailArea
        anchors.fill: parent
        anchors.margins: -Style.space(6)
        hoverEnabled: true
        enabled: row.trailing !== ""
        cursorShape: Qt.PointingHandCursor
        onClicked: row.trailingClicked()
      }
    }
  }

  // keys: u update, r recheck, Esc close
  Item {
    id: keys
    focus: true
    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Escape) { root.closeRequested(); event.accepted = true }
      else if (event.key === Qt.Key_R && root.s) { root.s.refresh(); event.accepted = true }
      else if (event.key === Qt.Key_U && root.s && root.s.updateReady) { root.s.updateNow(); event.accepted = true }
    }
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(8)

    // ---------------------------------------------------------------- where you stand
    Item {
      width: parent.width
      implicitHeight: Math.max(heroGlyph.implicitHeight, heroText.implicitHeight)

      Text {
        id: heroGlyph
        anchors.left: parent.left
        textFormat: Text.PlainText
        text: root.mood === "broken" ? "\u{F0ECC}" : root.mood === "caution" ? "\u{F0ECD}"
            : root.mood === "ready" ? "\u{F11A2}" : root.mood === "checking" ? "\u{F01E0}" : "\u{F0CC8}"
        color: root.moodColor
        font.family: root.fontFamily
        font.pixelSize: Style.font.title * 1.6
        Behavior on color { ColorAnimation { duration: Style.duration(180) } }
      }
      Column {
        id: heroText
        anchors.left: heroGlyph.right
        anchors.leftMargin: Style.space(12)
        anchors.right: parent.right
        anchors.verticalCenter: heroGlyph.verticalCenter
        spacing: Style.space(2)
        Label {
          width: parent.width
          font.pixelSize: Style.font.subtitle
          font.bold: true
          text: {
            if (root.mood === "broken") return root.trn("hero.broken", root.s.openProblems.length)
            if (root.mood === "caution") return root.trn("hero.caution", root.s.likelyIssues)
            if (root.mood === "ready") return root.tr("hero.ready")
            if (root.mood === "checking") return root.tr("hero.checking")
            return root.tr("hero.calm")
          }
        }
        Label {
          width: parent.width
          color: root.dim
          font.pixelSize: Style.font.caption
          text: {
            if (!root.s) return ""
            if (root.mood === "broken" && root.lastUpdate) {
              var o = root.lastUpdate.omarchy
              return o ? root.fmt("hero.brokenSub", root.shortVer(o.old), root.shortVer(o.new), root.day(root.lastUpdate.end))
                       : root.fmt("hero.brokenSubNoVer", root.day(root.lastUpdate.end))
            }
            if (root.s.updateReady) {
              var parts = []
              var om = root.pend.omarchy
              if (om) parts.push(root.fmt("sub.omarchy", root.shortVer(om.old), root.shortVer(om.new)))
              parts.push(root.trn("sub.packages", root.pend.count || 0))
              if (root.pend.reboot) parts.push(root.tr("sub.reboot"))
              return parts.join(" \u00b7 ")
            }
            if (root.s.lastError === "offline") return root.tr("sub.offline")
            var passed = (root.doc.health || []).filter(function(c) { return c.result === "pass" }).length
            var when = root.s.checkedAt ? root.fmt("sub.checkedAt", root.clock(root.s.checkedAt)) : ""
            return [passed ? root.trn("sub.passed", passed) : "", when].filter(function(x) { return x }).join(" \u00b7 ")
          }
        }
      }
    }

    // ---------------------------------------------------------------- what broke
    Column {
      width: parent.width
      spacing: Style.space(4)
      visible: root.mood === "broken"

      PanelSeparator { width: parent.width }
      PanelSectionHeader { text: root.tr("broken.header"); foreground: root.fg; fontFamily: root.fontFamily }
      Repeater {
        model: root.s ? root.s.openProblems : []
        delegate: Row2 {
          glyph: "\u{F0159}"
          glyphColor: root.bad
          title: root.s.checkName(modelData.id)
          note: root.plain(modelData.detail)
        }
      }
      PanelSectionHeader {
        visible: (root.doc.related || []).length > 0
        text: root.tr("broken.others"); foreground: root.fg; fontFamily: root.fontFamily
      }
      Repeater {
        model: root.doc.related || []
        delegate: Row2 {
          clickable: true
          glyph: "\u{F02A4}"
          glyphColor: root.dim
          title: "#" + modelData.number + "  " + root.plain(modelData.title)
          note: root.trn("issue.comments", modelData.comments || 0)
          onClicked: root.s.openUrl(modelData.url)
        }
      }
      Flow {
        width: parent.width
        spacing: Style.space(6)
        topPadding: Style.space(4)
        Button {
          bordered: true
          iconText: "\u{F03CC}"
          text: root.tr("broken.report")
          onClicked: if (root.lastUpdate) root.s.makeReport(root.lastUpdate.id, "open")
        }
        Button {
          iconText: "\u{F018F}"
          text: copied.running ? root.tr("broken.copied") : root.tr("broken.copy")
          onClicked: if (root.lastUpdate) { root.s.makeReport(root.lastUpdate.id, "copy"); copied.restart() }
          Timer { id: copied; interval: 2200 }
        }
        Button {
          iconText: "\u{F006F}"
          text: root.tr("broken.rollback")
          onClicked: confirmRollback.visible = !confirmRollback.visible
        }
      }
      Column {
        id: confirmRollback
        visible: false
        width: parent.width
        spacing: Style.space(6)
        Label {
          width: parent.width
          color: root.dim
          font.pixelSize: Style.font.caption
          text: root.lastUpdate && root.lastUpdate.omarchy
                ? root.fmt("rollback.explain", root.shortVer(root.lastUpdate.omarchy.old), root.day(root.lastUpdate.start))
                : root.tr("rollback.explainNoVer")
        }
        Button {
          bordered: true
          text: root.tr("rollback.go")
          onClicked: { confirmRollback.visible = false; root.s.rollback() }
        }
      }
    }

    // ---------------------------------------------------------------- before you update
    Column {
      width: parent.width
      spacing: Style.space(4)
      visible: !!root.s && root.s.updateReady

      PanelSeparator { width: parent.width }
      PanelSectionHeader { text: root.tr("radar.header"); foreground: root.fg; fontFamily: root.fontFamily }

      Label {
        width: parent.width
        visible: !!root.s && root.s.radarBusy && (root.radar.issues || []).length === 0
        color: root.dim
        font.pixelSize: Style.font.caption
        text: root.tr("radar.checking")
      }
      Label {
        width: parent.width
        visible: !!root.s && !root.s.radarBusy && (root.radar.issues || []).length === 0
        color: root.dim
        font.pixelSize: Style.font.caption
        text: !root.s || !root.s.radarOn ? root.tr("radar.off")
              : !root.radar.ok ? root.tr("radar.unreachable")
              : root.trn("radar.none", root.radar.scanned || 0)
      }
      Repeater {
        model: (root.radar.issues || []).slice(0, 5)
        delegate: Row2 {
          readonly property bool watched: root.s.isWatched(modelData.number)
          clickable: true
          glyph: modelData.verdict === "likely" ? "\u{F0028}" : "\u{F0377}"
          glyphColor: modelData.verdict === "likely" ? root.warn : root.dim
          title: "#" + modelData.number + "  " + root.plain(modelData.title)
          note: root.reasonText(modelData)
          trailing: watched ? "\u{F009F}" : "\u{F009C}"
          onClicked: root.s.openUrl(modelData.url)
          onTrailingClicked: root.s.watchIssue(modelData.number, !watched)
        }
      }
      Label {
        width: parent.width
        visible: (root.radar.issues || []).length > 0
        color: root.dim
        font.pixelSize: Style.font.caption
        text: root.tr("radar.hint")
      }

      PanelSectionHeader {
        text: root.tr("changes.header"); foreground: root.fg; fontFamily: root.fontFamily
        visible: root.notable.length > 0
      }
      Repeater {
        model: root.notable
        delegate: Row2 {
          compact: true
          glyph: "\u{F03D5}"
          glyphColor: root.dim
          title: modelData.name + "  " + root.shortVer(modelData.old) + " \u2192 " + root.shortVer(modelData.new)
        }
      }
      Label {
        width: parent.width
        visible: (root.pend.count || 0) > root.notable.length
        color: root.dim
        font.pixelSize: Style.font.caption
        leftPadding: Style.space(26)
        text: root.trn("changes.more", (root.pend.count || 0) - root.notable.length)
      }

      Flow {
        width: parent.width
        spacing: Style.space(6)
        topPadding: Style.space(6)
        Button {
          bordered: true
          iconText: "\u{F06B0}"
          text: root.s && root.s.updating ? root.tr("action.starting") : root.tr("action.update")
          onClicked: root.s.updateNow()
        }
        Button {
          text: root.tr("action.whatsNew")
          onClicked: root.s.openUrl("https://github.com/omacom/omarchy/releases/latest")
        }
      }
    }

    // ---------------------------------------------------------------- health
    Column {
      width: parent.width
      spacing: Style.space(4)
      visible: (root.doc.health || []).length > 0 && root.mood === "calm"

      PanelSeparator { width: parent.width }
      PanelSectionHeader { text: root.tr("health.header"); foreground: root.fg; fontFamily: root.fontFamily }
      Flow {
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: (root.doc.health || []).filter(function(c) { return c.result !== "skip" })
          delegate: Rectangle {
            height: chip.implicitHeight + Style.space(8)
            width: chip.implicitWidth + Style.space(16)
            radius: height / 2
            color: "transparent"
            border.width: 1
            border.color: modelData.result === "fail" ? root.bad : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.18)
            Text {
              id: chip
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: (modelData.result === "fail" ? "\u2715 " : "\u2713 ") + root.s.checkName(modelData.id)
              color: modelData.result === "fail" ? root.bad : root.fg
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }
      }
    }

    // ---------------------------------------------------------------- history
    Column {
      width: parent.width
      spacing: Style.space(2)
      visible: (root.doc.updates || []).length > 0

      PanelSeparator { width: parent.width }
      PanelSectionHeader { text: root.tr("history.header"); foreground: root.fg; fontFamily: root.fontFamily }
      Repeater {
        model: (root.doc.updates || []).slice(0, 4)
        delegate: Row2 {
          readonly property var regs: modelData.regressions || []
          readonly property var resolved: modelData.resolved || []
          readonly property int stillOpen: regs.filter(function(r) { return resolved.indexOf(r.id) === -1 }).length
          glyph: stillOpen > 0 ? "\u{F0159}" : regs.length > 0 ? "\u{F099B}" : "\u{F05E0}"
          glyphColor: stillOpen > 0 ? root.bad : regs.length > 0 ? root.dim : root.good
          title: root.day(modelData.end) + "  \u00b7  " + (modelData.omarchy
                 ? root.fmt("history.omarchy", root.shortVer(modelData.omarchy.old), root.shortVer(modelData.omarchy.new))
                 : root.trn("sub.packages", modelData.count || 0))
          note: {
            if (stillOpen > 0) return root.fmt("history.broke", regs.map(function(r) { return root.s.checkName(r.id) }).join(", "))
            if (regs.length > 0) return root.fmt("history.recovered", regs.map(function(r) { return root.s.checkName(r.id) }).join(", "))
            if (modelData.reboot_pending) return root.tr("history.awaitReboot")
            return root.fmt("history.healthy", root.trn("sub.packages", modelData.count || 0))
          }
        }
      }
    }
  }

  // the important packages an update moves, kernel and Omarchy first
  readonly property var notable: {
    var pk = root.pend.packages || []
    var order = ["omarchy", "omarchy-dev", "linux-omarchy", "linux", "hyprland", "mesa", "nvidia-open", "nvidia-utils",
                 "quickshell", "pipewire", "wireplumber", "networkmanager", "systemd", "linux-firmware"]
    var out = []
    for (var k = 0; k < order.length; k++)
      for (var i = 0; i < pk.length; i++)
        if (pk[i].name === order[k] && pk[i].name !== "omarchy" && pk[i].name !== "omarchy-dev") out.push(pk[i])
    return out.slice(0, 5)
  }

  function hwName(w) {
    var names = { nvidia: "NVIDIA", geforce: "NVIDIA", rtx: "NVIDIA", amd: "AMD", amdgpu: "AMD", radeon: "AMD", intel: "Intel",
                  thinkpad: "ThinkPad", xps: "XPS", rog: "ROG", macbook: "MacBook", apple: "Mac", framework: "Framework",
                  i915: "Intel", iwlwifi: "Intel Wi-Fi", secureboot: "Secure Boot", luks: "encrypted disk", vm: "VM" }
    var k = String(w || "").toLowerCase()
    return names[k] || (k.charAt(0).toUpperCase() + k.slice(1))
  }

  function reasonText(issue) {
    var bits = []
    var rs = issue.reasons || []
    for (var i = 0; i < rs.length && bits.length < 3; i++) {
      var r = rs[i]
      if (r.kind === "version-new") bits.push(fmt("reason.versionNew", r.what, shortVer(r.version)))
      else if (r.kind === "version-series") bits.push(fmt("reason.series", r.what, shortVer(r.version).split(".").slice(0, 2).join(".")))
      else if (r.kind === "version-current") bits.push(fmt("reason.current", r.what, shortVer(r.version)))
      else if (r.kind === "body-version") continue
      else if (r.kind === "package") bits.push(fmt("reason.package", r.what))
      else if (r.kind === "hardware") bits.push(fmt("reason.hardware", hwName(r.what)))
      else if (r.kind === "verified") bits.push(tr("reason.verified"))
      else if (r.kind === "discussed") bits.push(trn("issue.comments", parseInt(r.what) || 0))
    }
    return bits.join(" \u00b7 ")
  }
}
