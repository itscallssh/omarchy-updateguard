import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Update Guard. Before an update: what it changes and which open Omarchy
// issues match this machine and these versions. After it: the same health
// checks as before the update, so anything that stopped working is caught,
// named, and can be reported or rolled back.
//
// The helper `guard` does all the reading (pacman, rollcall, GitHub) and keeps
// the state; this service runs it and holds what it said.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property var settings: ({})

  function configure(nextSettings) { settings = nextSettings || ({}) }
  function setting(name, fallback) {
    var v = settings ? settings[name] : undefined
    return v === undefined || v === null || v === "" ? fallback : v
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  property alias strings: strings

  readonly property string helper: Qt.resolvedUrl("guard").toString().replace(/^file:\/\//, "")
  readonly property bool radarOn: String(setting("issueRadar", "true")) !== "false"
  readonly property bool notifyOn: String(setting("notify", "true")) !== "false"
  readonly property int checkHours: Math.max(1, Math.min(48, parseInt(setting("checkHours", 6)) || 6))

  // ---------------------------------------------------------------- what the helper said

  property var pend: ({ ok: false, count: 0, packages: [], ready: false, omarchy: null, reboot: false })
  property var radar: ({ ok: false, issues: [], likely: 0, scanned: 0, machine: [] })
  property var watchDoc: ({ health: [], updates: [], open: [], watched: [], related: [] })
  property bool pendBusy: false
  property bool radarBusy: false
  property bool watchBusy: false
  property bool updating: false
  property string lastError: ""
  property real checkedAt: 0
  property bool panelOpen: false
  property int panelRequests: 0

  readonly property bool updateReady: !!pend.ready
  readonly property var openProblems: watchDoc.open || []
  readonly property var lastUpdate: (watchDoc.updates || []).length ? watchDoc.updates[0] : null
  readonly property int likelyIssues: radar && radar.issues ? radar.issues.filter(function(i) { return i.verdict === "likely" }).length : 0
  // calm | ready | caution | broken | checking
  readonly property string mood: {
    if (openProblems.length > 0) return "broken"
    if (updateReady && likelyIssues > 0) return "caution"
    if (updateReady) return "ready"
    if (watchBusy && !lastUpdate && (watchDoc.health || []).length === 0) return "checking"
    return "calm"
  }

  function plain(s) { return String(s === undefined || s === null ? "" : s).replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "") }
  function parse(line) { try { return JSON.parse(line) } catch (e) { return null } }

  // ---------------------------------------------------------------- refresh

  function refresh() {
    if (!pendBusy) { pendBusy = true; pendProc.running = true }
    if (!watchBusy) { watchBusy = true; watchProc.running = true }
  }
  function refreshRadar() {
    if (!radarOn || radarBusy) return
    radarBusy = true
    radarProc.running = true
  }

  Process {
    id: stateProc
    command: [root.helper, "state"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (j && j.updates) root.watchDoc = j
      }
    }
  }

  Process {
    id: pendProc
    command: [root.helper, "pending"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (!j) return
        if (j.error === "internal") { root.lastError = "internal"; return }
        root.pend = j
        root.lastError = j.ok ? "" : String(j.error || "")
        root.checkedAt = Date.now()
      }
    }
    onExited: {
      root.pendBusy = false
      if (root.pend.ok && root.pend.count > 0) root.refreshRadar()
      else if (root.pend.ok) root.radar = ({ ok: true, issues: [], likely: 0, scanned: 0, machine: [] })
    }
  }

  Process {
    id: radarProc
    command: [root.helper, "radar"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (j && j.issues) root.radar = j
      }
    }
    onExited: root.radarBusy = false
  }

  property var announced: ({})
  Process {
    id: watchProc
    command: [root.helper, "watch"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (!j || !j.updates) return
        root.watchDoc = j
        root.announce(j)
      }
    }
    onExited: {
      root.watchBusy = false
      if (root.watchDoc.watched && root.watchDoc.watched.length) pollProc.running = true
    }
  }

  // one notification per new regression, never repeated
  function announce(j) {
    if (!notifyOn) return
    var seen = announced
    var fresh = []
    for (var i = 0; i < (j.open || []).length; i++) {
      var o = j.open[i]
      var key = o.update + ":" + o.id
      if (!seen[key]) { seen[key] = true; fresh.push(o) }
    }
    announced = seen
    if (!fresh.length) return
    var names = fresh.map(function(o) { return checkName(o.id) }).join(", ")
    notify(strings.t("notify.broken.title"), strings.t("notify.broken.body").split("%1").join(names), "critical")
  }

  Process {
    id: pollProc
    command: [root.helper, "poll-watched"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (!j || !j.closed) return
        for (var i = 0; i < j.closed.length; i++)
          root.notify(strings.t("notify.fixed.title"),
                      strings.t("notify.fixed.body").split("%1").join("#" + j.closed[i].number).split("%2").join(root.plain(j.closed[i].title)), "normal")
        root.watchDoc = Object.assign({}, root.watchDoc, { watched: j.watched || [] })
      }
    }
  }

  Process { id: notifyProc }
  function notify(title, body, urgency) {
    if (notifyProc.running) return
    notifyProc.command = ["omarchy-notification-send", "--app-name", "Update Guard", "-g", "\u{F0ECC}",
                          "-u", urgency || "normal", plain(title).slice(0, 120), plain(body).slice(0, 400),
                          "--exec", "omarchy-shell", "shell", "toggle", "io.github.itscallssh.updateguard"]
    notifyProc.running = true
  }

  // ---------------------------------------------------------------- actions

  // Take a fresh baseline, then run Omarchy's own update in a terminal.
  function updateNow() {
    if (baselineProc.running || updating) return
    updating = true
    baselineProc.running = true
  }
  Process {
    id: baselineProc
    command: [root.helper, "baseline"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (j && j.updates) root.watchDoc = j
      }
    }
    onExited: {
      launchProc.command = ["omarchy-launch-floating-terminal-with-presentation", "omarchy-update"]
      launchProc.running = true
      root.updating = false
      root.panelOpen = false
    }
  }
  Process { id: launchProc }

  function rollback() {
    if (launchProc.running) return
    launchProc.command = ["omarchy-launch-floating-terminal-with-presentation", "omarchy-snapshot", "restore"]
    launchProc.running = true
  }

  function openUrl(url) {
    if (!/^https:\/\/github\.com\/omacom\/omarchy\/(issues\/[0-9]+|issues\/new\?[^\s]*|releases\/latest)$/.test(String(url))) return
    Qt.openUrlExternally(url)
  }

  property var report: null
  property string reportFor: ""
  signal reportReady(string how)
  property string reportHow: ""
  function makeReport(updateId, how) {
    if (reportProc.running || !/^[0-9a-f]{6,16}$/.test(String(updateId))) return
    reportHow = how
    reportProc.command = [root.helper, "report", updateId]
    reportProc.running = true
  }
  Process {
    id: reportProc
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (!j || !j.ok) return
        root.report = j
        if (root.reportHow === "copy") {
          copyProc.command = ["wl-copy", "--type", "text/plain", "--", String(j.body)]
          copyProc.running = true
          root.reportReady("copy")
        } else {
          root.openUrl(String(j.url))
          root.reportReady("open")
        }
      }
    }
  }
  Process { id: copyProc }

  function watchIssue(number, on) {
    if (issueProc.running) return
    issueProc.command = [root.helper, on ? "watch-issue" : "unwatch-issue", String(parseInt(number))]
    issueProc.running = true
  }
  function isWatched(number) {
    var w = watchDoc.watched || []
    for (var i = 0; i < w.length; i++) if (w[i].number === number && w[i].state === "open") return true
    return false
  }
  Process {
    id: issueProc
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (j && j.watched) root.watchDoc = Object.assign({}, root.watchDoc, { watched: j.watched })
      }
    }
  }

  // ---------------------------------------------------------------- names

  function checkName(id) {
    var k = "check." + id
    var t = strings.t(k)
    return t === k ? String(id) : t
  }

  // ---------------------------------------------------------------- Omarchy's own update icon

  // `omarchy update` calls these on the built-in widget; Update Guard takes its place.
  ShellIpc {
    target: "omarchy.system-update"
    function refresh(): void { root.refresh() }
    function clear(): void { root.pend = Object.assign({}, root.pend, { ready: false, count: 0, packages: [] }); settle.restart() }
  }

  // ---------------------------------------------------------------- when to look

  // Right after login the session is still settling (Wi-Fi joins, PipeWire
  // starts), so the first look waits a minute and a half.
  Timer { id: settle; interval: 90000; onTriggered: root.refresh() }
  Timer { interval: root.checkHours * 3600000; running: true; repeat: true; onTriggered: root.refresh() }
  Component.onCompleted: { stateProc.running = true; settle.start() }
}
