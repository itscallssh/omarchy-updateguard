import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The panel. A hero card says where you stand in one line (safe, wait,
// risky, broken, all good) with the one thing to do next; three tabs hold the
// rest: Update (before), Health (after, and "something's wrong"), History.
// Keys: 1 2 3 tabs, u update, r check again, s something's wrong, Esc back/close.
Item {
  id: root

  property var service: null
  property color fg: Commons.Color.foreground
  property string fontFamily: Style.font.family
  property real maxBodyHeight: Style.space(430)
  signal closeRequested()

  readonly property var s: service
  readonly property var t: service ? service.strings : null
  readonly property bool rtl: Commons.I18n.rightToLeft || LayoutMirroring.enabled

  // ---------------------------------------------------------------- strings
  function tr(k) { return t ? t.t(k) : k }
  function fmt(k) {
    var out = tr(k)
    for (var i = 1; i < arguments.length; i++) out = out.split("%" + i).join(String(arguments[i]))
    return out
  }
  function trn(k, n) { return t ? t.tn(k, n).split("%1").join(Commons.I18n.formatNumber(n)) : String(n) }
  function num(n) { return Commons.I18n.formatNumber(n) }
  function plain(x) { return service ? service.plain(x) : String(x || "") }
  function shortVer(v) { return String(v || "").replace(/^\d+:/, "").replace(/-\d+(\.\d+)?$/, "") }
  // versions stay left-to-right inside Persian text
  function move(a, b) {
    var x = shortVer(a) || tr("pkg.new")
    var y = shortVer(b) || tr("pkg.removed")
    return "\u2066" + x + " \u2192 " + y + "\u2069"
  }
  function day(ts) {
    if (!ts) return ""
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(ts * 1000), "d MMM").replace(/ /g, "\u00a0")
  }
  function clock(ms) {
    if (!ms) return ""
    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(ms), "HH:mm")
  }
  function fold(open) { return open ? "\u{F0140}" : (rtl ? "\u{F0141}" : "\u{F0142}") }
  readonly property string backGlyph: rtl ? "\u{F0054}" : "\u{F004D}"

  // ---------------------------------------------------------------- state
  readonly property color dim: Qt.darker(fg, 1.45)
  readonly property string mood: s ? s.mood : "checking"
  readonly property color moodColor: mood === "broken" ? Commons.Color.urgent
      : mood === "risky" || mood === "wait" ? Commons.Color.warning
      : Commons.Color.accent
  readonly property var pend: s ? s.pend : ({})
  readonly property var radar: s ? s.radar : ({ issues: [] })
  readonly property var verdict: radar && radar.verdict ? radar.verdict : null
  readonly property var doc: s ? s.watchDoc : ({ health: [], updates: [], open: [] })
  readonly property var lastUpdate: s ? s.lastUpdate : null
  readonly property var firstProblem: s && s.openProblems.length ? s.openProblems[0] : null
  readonly property var firstHelp: firstProblem && doc.help ? doc.help[firstProblem.id] : null
  readonly property var firstCulprit: firstHelp && firstHelp.culprits && firstHelp.culprits.length ? firstHelp.culprits[0] : null
  readonly property bool busyRelease: !!verdict && verdict.reason && verdict.reason.kind === "busy"

  property int tab: 0                 // 0 update, 1 health, 2 history
  property string healthMode: "main"  // main | picker | symptom

  function showTab(i) { tab = i; flick.contentY = 0 }
  function resetView() {
    healthMode = "main"
    showTab(mood === "broken" ? 1 : (s && s.updateReady) ? 0 : 1)
  }
  function openView(v) {
    if (v === "update") showTab(0)
    else if (v === "history") showTab(2)
    else if (v === "symptom") { healthMode = "picker"; showTab(1) }
    else { healthMode = "main"; showTab(1) }
  }
  function somethingWrong() { healthMode = "picker"; showTab(1) }
  Connections {
    target: root.s
    function onViewRequestsChanged() { root.openView(root.s.requestedView) }
  }

  readonly property Item focusItem: keys
  // room kept at the right of the scrolling body for its scroll bar, only
  // when it scrolls. Stable: narrowing only makes the content taller, so a
  // body that scrolls at full width still scrolls with the lane taken out.
  readonly property real scrollLane: bodyScrolls ? Style.space(10) : 0
  property bool bodyScrolls: false
  implicitWidth: Style.space(420)
  implicitHeight: column.implicitHeight

  // ---------------------------------------------------------------- words built from data
  function hwName(w) {
    var names = { nvidia: "NVIDIA", geforce: "NVIDIA", rtx: "NVIDIA", amd: "AMD", amdgpu: "AMD", radeon: "AMD", intel: "Intel",
                  thinkpad: "ThinkPad", xps: "XPS", rog: "ROG", macbook: "MacBook", apple: "Mac", framework: "Framework",
                  i915: "Intel", iwlwifi: "Intel Wi-Fi", secureboot: "Secure Boot", luks: tr("hw.luks"), vm: "VM" }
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
      else if (r.kind === "symptom") bits.push(fmt("reason.symptom", plain(r.what)))
    }
    if (!bits.length && issue.comments) bits.push(trn("issue.comments", issue.comments))
    return bits.join(" \u00b7 ")
  }
  function workaroundHead(wa) {
    if (!wa) return ""
    var who = wa.who === "maintainer" ? tr("wa.fromMaintainer") : wa.who === "reporter" ? tr("wa.fromReporter") : tr("wa.fromComment")
    return wa.votes ? fmt("wa.headVotes", who, num(wa.votes)) : fmt("wa.head", who)
  }
  function culpritWhy(c, others) {
    var bits = []
    var why = c.why || []
    if (why.indexOf("crashed") !== -1) bits.push(tr("why.crashed"))
    if (why.indexOf("area") !== -1) bits.push(tr("why.area"))
    if (c.issues) bits.push(trn("why.issues", c.issues))
    if (why.indexOf("jump") !== -1) bits.push(tr("why.jump"))
    var line = bits.join(" \u00b7 ")
    if (others && others.length)
      line += (line ? "\n" : "") + fmt("culprit.then", others.map(function(o) { return o.name + " " + move(o.old, o.new) }).join(", "))
    return line
  }
  function goBackNote(plan) {
    var names = (plan.items || []).map(function(i) { return i.name })
    return names.length > 1 ? fmt("culprit.with", names.slice(1).join(", ")) + " " + tr("culprit.terminal") : tr("culprit.terminal")
  }
  function rollbackExplain() {
    var u = lastUpdate
    return u && u.omarchy ? fmt("rollback.explain", shortVer(u.omarchy.old), day(u.start)) : tr("rollback.explainNoVer")
  }
  function downgradeText(d) {
    var base = fmt("down.done", d.pkg, shortVer(d.to))
    if (!d.ok) return fmt("down.failed", d.pkg)
    if (d.fixed === true) return base + " " + tr("down.fixed")
    if (d.fixed === false) return base + " " + tr("down.notFixed")
    if (d.reboot) return base + " " + tr("down.reboot")
    return base
  }
  function preGlyph(p) {
    if (p.id === "disk") return "\u{F02CA}"
    if (p.id === "snapshot") return "\u{F006F}"
    if (p.id === "power") return p.value === "ac" || p.value === "mains" ? "\u{F06A5}" : "\u{F0079}"
    if (p.id === "network") return "\u{F059F}"
    if (p.id === "lock") return "\u{F033E}"
    return ""
  }
  function preLabel(p) {
    if (p.id === "disk") return p.value !== null && p.value !== undefined ? fmt("pre.disk", num(Math.round(p.value))) : tr("pre.diskUnknown")
    if (p.id === "snapshot") return p.ok ? tr("pre.snapshot") : tr("pre.noSnapshot")
    if (p.id === "power") return p.value === "ac" || p.value === "mains" ? tr("pre.ac") : fmt("pre.battery", num(p.value))
    if (p.id === "network") return p.ok ? tr("pre.online") : tr("pre.offline")
    if (p.id === "lock") return tr("pre.lock")
    return p.id
  }
  function preHelp(p) { return tr("preHelp." + p.id) }
  function preAdvice(list) {
    var bad = list.filter(function(p) { return p.ok === false }).map(function(p) { return tr("preHelp." + p.id) })
    return bad.join(" ")
  }
  function communityText(c) {
    if (c.issues === undefined) return ""
    var days = c.days < 1 ? tr("comm.today") : trn("comm.days", Math.round(c.days))
    var line = fmt("comm.since", trn("comm.issues", c.issues), "\u2066" + plain(c.version) + "\u2069", days)
    if (c.usual !== undefined && c.usual !== null) line += " " + fmt("comm.usual", num(c.usual), "\u2066" + plain(c.previous || "") + "\u2069")
    return line
  }
  function reasonSentence(v) {
    if (!v || !v.reason) return s && s.radarBusy ? tr("radar.checking") : ""
    var r = v.reason
    if (r.kind === "likely") return r.n > 1 ? fmt("why.likelyMany", num(r.n), r.what || "") : fmt("why.likelyOne", r.what || "")
    if (r.kind === "busy") return fmt("why.busy", num(r.n), trn("comm.span", Math.max(1, Math.round(r.days))), num(r.usual))
    if (r.kind === "noSnapshot") return r.what === "kernel" ? tr("why.noSnapshotKernel") : tr("why.noSnapshotGpu")
    if (r.kind === "possible") return fmt("why.possible", num(r.n))
    if (r.possible) return trn("why.someLoose", r.possible)
    if (r.kind === "quiet") return r.usual !== undefined && r.usual !== null ? fmt("why.quietUsual", num(r.n), num(r.usual)) : fmt("why.quiet", num(r.n))
    return tr("why.clear")
  }
  function historyTitle(u) {
    var what = u.kind === "downgrade" ? tr("history.wentBack")
        : u.omarchy ? fmt("history.omarchy", move(u.omarchy.old, u.omarchy.new)) : trn("sub.packages", u.count || 0)
    return day(u.end) + "  \u00b7  " + what
  }
  function historyNote(u, health) {
    var regs = u.regressions || []
    var names = regs.map(function(r) { return s.checkName(r.id) }).join(", ")
    if (health === "back") return trn("sub.packages", u.count || 0)
    if (health === "broke") return fmt("history.broke", names)
    if (health === "recovered") return u.resolved_by ? fmt("history.recoveredBack", names) : fmt("history.recovered", names)
    if (health === "pending") return tr("history.awaitReboot")
    return fmt("history.healthy", trn("sub.packages", u.count || 0))
  }
  function historyPackages(u) {
    var n = (u.notable || []).filter(function(p) { return p.name !== "omarchy" && p.name !== "omarchy-dev" }).slice(0, 3)
    return n.map(function(p) { return p.name + " " + shortVer(p.new) }).join(", ")
  }

  // ---------------------------------------------------------------- keys
  Item {
    id: keys
    focus: true
    Keys.onPressed: function(event) {
      var k = event.key
      if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
        if (root.tab === 1 && root.healthMode === "symptom") root.healthMode = "picker"
        else if (root.tab === 1 && root.healthMode === "picker") root.healthMode = "main"
        else if (k === Qt.Key_Escape) root.closeRequested()
        event.accepted = true
      }
      else if (k === Qt.Key_1) { root.showTab(0); event.accepted = true }
      else if (k === Qt.Key_2) { root.healthMode = "main"; root.showTab(1); event.accepted = true }
      else if (k === Qt.Key_3) { root.showTab(2); event.accepted = true }
      else if (k === Qt.Key_S) { root.somethingWrong(); event.accepted = true }
      else if (k === Qt.Key_R && root.s) { if (root.tab === 1) root.s.runChecks(); else root.s.refresh(); event.accepted = true }
      else if (k === Qt.Key_U && root.s && root.s.updateReady) { root.s.updateNow(); event.accepted = true }
      else if (k === Qt.Key_Down || k === Qt.Key_J) { flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY + Style.space(40)); event.accepted = true }
      else if (k === Qt.Key_Up || k === Qt.Key_K) { flick.contentY = Math.max(0, flick.contentY - Style.space(40)); event.accepted = true }
    }
  }

  Column {
    id: column
    width: parent.width
    spacing: Style.space(12)

    // ---------------------------------------------------------------- hero
    Rectangle {
      id: hero
      width: parent.width
      implicitHeight: heroCol.implicitHeight + Style.space(24)
      radius: Style.cornerRadius
      color: Qt.rgba(root.moodColor.r, root.moodColor.g, root.moodColor.b, 0.07)
      border.width: 1
      border.color: Qt.rgba(root.moodColor.r, root.moodColor.g, root.moodColor.b, 0.30)
      Behavior on color { ColorAnimation { duration: Style.duration(220) } }
      Behavior on border.color { ColorAnimation { duration: Style.duration(220) } }

      Column {
        id: heroCol
        x: Style.space(12)
        y: Style.space(12)
        width: parent.width - Style.space(24)
        spacing: Style.space(12)

        Item {
          width: parent.width
          implicitHeight: Math.max(heroGlyph.implicitHeight, heroText.implicitHeight)

          Text {
            id: heroGlyph
            anchors.left: parent.left
            anchors.top: parent.top
            textFormat: Text.PlainText
            text: root.mood === "broken" ? "\u{F0ECC}" : root.mood === "risky" ? "\u{F0ECD}"
                : root.mood === "wait" ? "\u{F0ECD}" : root.mood === "ready" ? "\u{F0565}"
                : root.mood === "checking" ? "\u{F01E0}" : "\u{F0CC8}"
            color: root.moodColor
            font.family: root.fontFamily
            font.pixelSize: Style.font.displayLarge + 4
            Behavior on color { ColorAnimation { duration: Style.duration(220) } }
          }
          HeroButton {
            id: wrongBtn
            anchors.right: parent.right
            anchors.top: parent.top
            glyph: "\u{F087E}"
            fontFamily: root.fontFamily
            tooltip: root.tr("wrong.title")
            onClicked: root.somethingWrong()
          }
          Column {
            id: heroText
            anchors.left: heroGlyph.right
            anchors.leftMargin: Style.space(12)
            anchors.right: wrongBtn.left
            anchors.rightMargin: Style.space(8)
            spacing: Style.space(4)
            GuardText {
              width: parent.width
              family: root.fontFamily
              color: root.mood === "calm" || root.mood === "checking" || root.mood === "ready" ? root.fg : root.moodColor
              font.pixelSize: Style.font.heading
              font.bold: true
              text: {
                if (!root.s) return ""
                if (root.mood === "broken") return root.trn("hero.broken", root.s.openProblems.length)
                if (root.mood === "risky") return root.tr("verdict.risky")
                if (root.mood === "wait") return root.tr("verdict.wait")
                if (root.mood === "ready") return root.verdict ? root.tr("verdict.safe") : root.tr("hero.ready")
                if (root.mood === "checking") return root.tr("hero.checking")
                return root.tr("hero.calm")
              }
            }
            GuardText {
              width: parent.width
              family: root.fontFamily
              color: root.fg
              opacity: 0.9
              text: {
                if (!root.s) return ""
                if (root.mood === "broken") {
                  var names = root.s.openProblems.map(function(o) { return root.s.checkName(o.id) }).join(", ")
                  var when = root.lastUpdate ? root.day(root.lastUpdate.end) : ""
                  var first = root.fmt("hero.brokenWhat", names, when)
                  return root.firstCulprit ? first + " " + root.fmt("hero.brokenCulprit", root.firstCulprit.name + " " + root.move(root.firstCulprit.old, root.firstCulprit.new)) : first
                }
                if (root.s.updateReady) return root.reasonSentence(root.verdict)
                if (root.s.lastError === "offline") return root.tr("sub.offline")
                var passed = (root.doc.health || []).filter(function(c) { return c.result === "pass" }).length
                return passed ? root.trn("sub.passed", passed) : root.tr("hero.calmSub")
              }
            }
            Text {
              width: parent.width
              textFormat: Text.PlainText
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.0
              wrapMode: Text.Wrap
              maximumLineCount: 2
              elide: Text.ElideRight
              visible: text !== ""
              text: {
                if (!root.s) return ""
                var parts = []
                if (root.mood === "broken" && root.lastUpdate && root.lastUpdate.omarchy)
                  parts.push(root.fmt("sub.omarchy", root.move(root.lastUpdate.omarchy.old, root.lastUpdate.omarchy.new)))
                else if (root.s.updateReady) {
                  var om = root.pend.omarchy
                  if (om) parts.push(root.fmt("sub.omarchy", root.move(om.old, om.new)))
                  parts.push(root.trn("sub.packages", root.pend.count || 0))
                  if (root.pend.reboot) parts.push(root.tr("sub.reboot"))
                } else {
                  var meta = root.doc.meta || {}
                  if (meta.omarchy) parts.push("Omarchy \u2066" + root.plain(meta.omarchy) + "\u2069")
                  if (root.s.checkedAt) parts.push(root.fmt("sub.checkedAt", root.clock(root.s.checkedAt)))
                }
                return parts.join("  \u00b7  ").toUpperCase()
              }
            }
          }
        }

        Flow {
          width: parent.width
          spacing: Style.space(8)
          // the one thing to do next
          GuardButton {
            id: primary
            kind: "primary"
            fontFamily: root.fontFamily
            tone: root.moodColor
            foreground: root.mood === "broken" ? Commons.Color.urgent : root.fg
            iconText: {
              if (root.mood === "broken") return root.firstHelp && root.firstHelp.plan && root.firstHelp.plan.ok ? "\u{F054C}" : "\u{F087E}"
              if (root.mood === "risky" || root.mood === "wait") return root.s && root.s.safeWatching ? "\u{F009E}" : "\u{F009D}"
              if (root.mood === "ready") return "\u{F06B0}"
              return "\u{F0450}"
            }
            iconSpinning: root.mood === "calm" && !!root.s && root.s.busy
            text: {
              if (!root.s) return ""
              if (root.mood === "broken")
                return root.firstHelp && root.firstHelp.plan && root.firstHelp.plan.ok && root.firstCulprit
                       ? root.fmt("action.goBack", root.firstCulprit.name, root.shortVer(root.firstCulprit.old)) : root.tr("action.whatToDo")
              if (root.mood === "risky" || root.mood === "wait") return root.s.safeWatching ? root.tr("safe.watchingShort") : root.tr("safe.button")
              if (root.mood === "ready") return root.s.updating ? root.tr("action.starting") : root.tr("action.update")
              return root.s.busy ? root.tr("action.checking") : root.tr("action.check")
            }
            onClicked: {
              if (!root.s) return
              if (root.mood === "broken") {
                if (root.firstHelp && root.firstHelp.plan && root.firstHelp.plan.ok && root.firstCulprit)
                  root.s.downgrade(root.firstCulprit.name, root.firstCulprit.old, root.s.openProblems.map(function(o) { return o.id }))
                else { root.healthMode = "main"; root.showTab(1) }
              } else if (root.mood === "risky" || root.mood === "wait") root.s.watchAll(!root.s.safeWatching)
              else if (root.mood === "ready") root.s.updateNow()
              else { root.s.refresh(); root.s.runChecks() }
            }
          }
          GuardButton {
            visible: root.mood === "risky" || root.mood === "wait"
            fontFamily: root.fontFamily
            iconText: "\u{F06B0}"
            text: root.s && root.s.updating ? root.tr("action.starting") : root.mood === "risky" ? root.tr("action.updateAnyway") : root.tr("action.update")
            onClicked: if (root.s) root.s.updateNow()
          }
        }
      }
    }

    // ---------------------------------------------------------------- tabs
    Item {
      width: parent.width
      implicitHeight: tabRow.implicitHeight + 2

      Row {
        id: tabRow
        anchors.left: parent.left
        spacing: Style.space(4)
        Repeater {
          id: tabRepeater
          model: [
            { label: "tab.update", glyph: "\u{F06B0}", badge: root.s && root.s.updateReady ? ((root.radar.issues || []).length || "") : "", tone: root.mood === "risky" || root.mood === "wait" ? "warn" : "" },
            { label: "tab.health", glyph: "\u{F04D9}", badge: root.s && root.s.openProblems.length ? root.s.openProblems.length : "", tone: "bad" },
            { label: "tab.history", glyph: "\u{F0BD1}", badge: "", tone: "" }
          ]
          delegate: Item {
            id: tb
            required property var modelData
            required property int index
            readonly property bool current: root.tab === index
            width: tbRow.implicitWidth + Style.space(16)
            height: tbRow.implicitHeight + Style.space(12)
            Rectangle {
              anchors.fill: parent
              radius: Style.cornerRadius
              color: tbArea.containsMouse && !tb.current ? Style.hoverFillFor(root.fg, Commons.Color.accent) : "transparent"
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            }
            Row {
              id: tbRow
              anchors.centerIn: parent
              spacing: Style.space(6)
              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: tb.modelData.glyph
                color: tb.current ? Commons.Color.accent : root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
              }
              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                text: root.tr(tb.modelData.label)
                color: tb.current ? root.fg : root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: tb.current
              }
              Rectangle {
                visible: tb.modelData.badge !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(height, badgeText.implicitWidth + Style.space(8))
                height: badgeText.implicitHeight + Style.space(2)
                radius: height / 2
                color: tb.modelData.tone === "bad" ? Commons.Color.urgent : tb.modelData.tone === "warn" ? Commons.Color.warning : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.18)
                Text {
                  id: badgeText
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: tb.modelData.badge === "" ? "" : root.num(tb.modelData.badge)
                  color: tb.modelData.tone ? Commons.Color.background : root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                }
              }
            }
            MouseArea {
              id: tbArea
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: { if (tb.index === 1) root.healthMode = "main"; root.showTab(tb.index) }
            }
          }
        }
      }
      // the line under the tabs, with the current one marked
      Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)
      }
      Rectangle {
        id: marker
        anchors.bottom: parent.bottom
        height: 2
        color: Commons.Color.accent
        readonly property Item target: tabRepeater.count > root.tab ? tabRepeater.itemAt(root.tab) : null
        x: target ? tabRow.x + target.x : 0
        width: target ? target.width : 0
        Behavior on x { NumberAnimation { duration: Style.duration(200); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
        Behavior on width { NumberAnimation { duration: Style.duration(200); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
      }
    }

    // ---------------------------------------------------------------- the tab's content, scrolling inside
    Item {
      width: parent.width
      implicitHeight: Math.min(current.implicitHeight, root.maxBodyHeight)
      height: implicitHeight
      readonly property Item current: root.tab === 0 ? updateTab : root.tab === 1 ? healthTab : historyTab
      readonly property bool overflows: current.implicitHeight > root.maxBodyHeight
      onOverflowsChanged: root.bodyScrolls = overflows
      Component.onCompleted: root.bodyScrolls = overflows

      Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: width
        // the scroll bar's lane: content always stops short of it, so the
        // layout doesn't shift when the bar appears
        readonly property real contentRoom: width - root.scrollLane
        contentHeight: parent.current.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        UpdateTab {
          id: updateTab
          x: root.rtl ? root.scrollLane : 0
          width: flick.contentRoom
          visible: root.tab === 0
          service: root.s
          ui: root
          fontFamily: root.fontFamily
          fg: root.fg
        }
        HealthTab {
          id: healthTab
          x: root.rtl ? root.scrollLane : 0
          width: flick.contentRoom
          visible: root.tab === 1
          mode: root.healthMode
          service: root.s
          ui: root
          fontFamily: root.fontFamily
          fg: root.fg
          onModeRequested: function(m) { root.healthMode = m; flick.contentY = 0; if (m === "main" && root.s) root.s.clearSymptom() }
        }
        HistoryTab {
          id: historyTab
          x: root.rtl ? root.scrollLane : 0
          width: flick.contentRoom
          visible: root.tab === 2
          service: root.s
          ui: root
          fontFamily: root.fontFamily
          fg: root.fg
        }
      }
      WheelScroll { flickable: flick }
      // a thin bar shows there's more below
      Rectangle {
        anchors.right: parent.right
        width: Style.space(3)
        radius: width / 2
        visible: flick.contentHeight > flick.height
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.25)
        height: Math.max(Style.space(20), flick.height * flick.height / Math.max(1, flick.contentHeight))
        y: (flick.height - height) * (flick.contentY / Math.max(1, flick.contentHeight - flick.height))
      }
    }
  }
}
