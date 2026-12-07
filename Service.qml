import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Update Guard. Before an update: a verdict (safe, wait, risky) from the open
// Omarchy issues that match this machine and these versions, the community's
// reaction to the release, and a preflight. After it: the same health checks
// as before, so anything that stopped working is caught, its likely culprit
// named, and a way back offered: one package from the cache, or the snapshot.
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

  readonly property string pluginId: "io.github.itscallssh.updateguard"
  readonly property string helper: Qt.resolvedUrl("guard").toString().replace(/^file:\/\//, "")
  readonly property bool radarOn: String(setting("issueRadar", "true")) !== "false"
  readonly property bool notifyOn: String(setting("notify", "true")) !== "false"
  readonly property int checkHours: Math.max(1, Math.min(48, parseInt(setting("checkHours", 6)) || 6))

  // ---------------------------------------------------------------- what the helper said

  property var pend: ({ ok: false, count: 0, packages: [], ready: false, omarchy: null, reboot: false })
  property var radar: ({ ok: false, issues: [], likely: 0, scanned: 0, machine: [], verdict: null, community: ({}), preflight: [] })
  property var watchDoc: ({ health: [], updates: [], open: [], watched: [], related: [], help: ({}), downgrades: [], safe: null })
  property bool pendBusy: false
  property bool radarBusy: false
  property bool watchBusy: false
  property bool updating: false
  property string lastError: ""
  property real checkedAt: 0
  property bool panelOpen: false

  // the view the panel should show next (a notification or a key asks for one)
  property string requestedView: ""
  property int viewRequests: 0
  signal openRequested()
  function requestView(view) {
    requestedView = String(view || "")
    viewRequests++
  }

  readonly property bool updateReady: !!pend.ready
  readonly property var openProblems: watchDoc.open || []
  readonly property var lastUpdate: (watchDoc.updates || []).length ? watchDoc.updates[0] : null
  readonly property int likelyIssues: radar && radar.issues ? radar.issues.filter(function(i) { return i.verdict === "likely" }).length : 0
  readonly property string verdictLevel: updateReady && radar && radar.verdict ? String(radar.verdict.level || "") : ""
  readonly property bool busy: pendBusy || radarBusy || watchBusy || healthRunning || updating
  // broken | risky | wait | ready | calm | checking
  readonly property string mood: {
    if (openProblems.length > 0) return "broken"
    if (updateReady && verdictLevel === "risky") return "risky"
    if (updateReady && verdictLevel === "wait") return "wait"
    if (updateReady) return "ready"
    if (watchBusy && !lastUpdate && (watchDoc.health || []).length === 0) return "checking"
    return "calm"
  }

  function plain(s) { return String(s === undefined || s === null ? "" : s).replace(/[\u0000-\u0008\u000B-\u001F\u007F]/g, "") }
  function parse(line) { try { return JSON.parse(line) } catch (e) { return null } }
  function quote(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }

  // ---------------------------------------------------------------- refresh

  function refresh() {
    if (!pendBusy) { pendBusy = true; pendProc.running = true }
    if (!watchBusy) { watchBusy = true; watchProc.running = true }
  }
  function refreshRadar() {
    if (radarBusy) return
    radarBusy = true
    radarProc.command = radarOn ? [root.helper, "radar"] : [root.helper, "radar", "--no-github"]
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
      else if (root.pend.ok) root.radar = ({ ok: true, issues: [], likely: 0, scanned: 0, machine: [], verdict: null, community: ({}), preflight: [] })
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

  // the likely culprit for an open problem, as "linux-omarchy 7.2.15 → 7.3.6"
  function culpritFor(checkId) {
    var h = watchDoc.help ? watchDoc.help[checkId] : null
    return h && h.culprits && h.culprits.length ? h.culprits[0] : null
  }
  function shortVer(v) { return String(v || "").replace(/^\d+:/, "").replace(/-\d+(\.\d+)?$/, "") }

  // one notification per new regression, never repeated; it opens the panel
  // on the problem and says how to recover from a TTY if the desktop is gone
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
    var body = strings.t("notify.broken.body").split("%1").join(names)
    var c = culpritFor(fresh[0].id)
    if (c) body += " " + strings.t("notify.broken.culprit").split("%1").join(c.name + " " + shortVer(c.old) + " \u2192 " + shortVer(c.new))
    body += " " + strings.t("notify.broken.tty")
    notify(strings.t("notify.broken.title"), body, "critical", "health")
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
                      strings.t("notify.fixed.body").split("%1").join("#" + j.closed[i].number).split("%2").join(root.plain(j.closed[i].title)), "normal", "update")
        if (j.safe_now) {
          if (j.safe_now.reason === "release")
            root.notify(strings.t("notify.release.title").split("%1").join(root.plain(j.safe_now.version)), strings.t("notify.release.body"), "normal", "update")
          else
            root.notify(strings.t("notify.safe.title"), strings.t("notify.safe.body"), "normal", "update")
          root.refresh()
        }
        root.watchDoc = Object.assign({}, root.watchDoc, { watched: j.watched || [], safe: j.safe || null })
      }
    }
  }

  // notifications are queued so two in a row both arrive
  property var notifyQueue: []
  Process {
    id: notifyProc
    onExited: if (root.notifyQueue.length) root.sendNext()
  }
  function notify(title, body, urgency, view) {
    var q = notifyQueue.slice()
    q.push(["omarchy-notification-send", "--app-name", "Update Guard", "-g", "\u{F0ECC}",
            "-u", urgency || "normal", plain(title).slice(0, 120), plain(body).slice(0, 400),
            "--exec", root.helper, "open", String(view || "update")])
    notifyQueue = q
    if (!notifyProc.running) sendNext()
  }
  function sendNext() {
    var q = notifyQueue.slice()
    var next = q.shift()
    notifyQueue = q
    if (!next) return
    notifyProc.command = next
    notifyProc.running = true
  }

  // ---------------------------------------------------------------- health, streamed

  // id -> { result, detail }; a check in `pendingIds` shows a spinner
  property var liveChecks: ({})
  property var pendingIds: []
  property bool healthRunning: false
  function runChecks() {
    if (checkProc.running) return
    var ids = (watchDoc.health || []).map(function(c) { return c.id })
    pendingIds = ids
    liveChecks = ({})
    healthRunning = true
    checkProc.running = true
  }
  Process {
    id: checkProc
    command: [root.helper, "check", "--stream"]
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (!j) return
        if (j.phase === "start" && j.ids && j.ids.length) root.pendingIds = j.ids
        else if (j.phase === "check") {
          var m = Object.assign({}, root.liveChecks)
          m[j.id] = { result: j.result, detail: j.detail }
          root.liveChecks = m
          root.pendingIds = root.pendingIds.filter(function(x) { return x !== j.id })
        } else if (j.phase === "done" && j.checks) {
          root.watchDoc = Object.assign({}, root.watchDoc, { health: j.checks })
        }
      }
    }
    onExited: { root.healthRunning = false; root.pendingIds = [] }
  }

  // ---------------------------------------------------------------- something's wrong

  property string symptomArea: ""
  property var symptomDoc: null
  property var symptomLive: ({})
  property var symptomPending: []
  property bool symptomBusy: false
  readonly property var areas: ["wifi", "bluetooth", "sound", "microphone", "display", "graphics", "bar", "input", "sleep", "boot", "other"]
  function diagnose(area) {
    if (areas.indexOf(area) === -1 || symptomProc.running) return
    symptomArea = area
    symptomDoc = null
    symptomLive = ({})
    symptomPending = []
    symptomBusy = true
    symptomProc.command = radarOn ? [root.helper, "symptom", area] : [root.helper, "symptom", area, "--no-github"]
    symptomProc.running = true
  }
  function clearSymptom() { if (!symptomProc.running) { symptomArea = ""; symptomDoc = null } }
  Process {
    id: symptomProc
    stdout: SplitParser {
      onRead: function(line) {
        var j = root.parse(line)
        if (!j) return
        if (j.phase === "start") root.symptomPending = j.ids || []
        else if (j.phase === "check") {
          var m = Object.assign({}, root.symptomLive)
          m[j.id] = { result: j.result, detail: j.detail }
          root.symptomLive = m
          root.symptomPending = root.symptomPending.filter(function(x) { return x !== j.id })
        } else if (j.phase === "done") root.symptomDoc = j
      }
    }
    onExited: { root.symptomBusy = false; root.symptomPending = [] }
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
        if (j && j.updates) root.watchDoc = Object.assign({}, root.watchDoc, j)
      }
    }
    onExited: {
      root.launch("omarchy-update")
      root.updating = false
      root.panelOpen = false
    }
  }
  Process { id: launchProc }
  // Omarchy's own floating terminal; `cmd` is a bash command line built only
  // from fixed words and quoted, validated arguments.
  function launch(cmd) {
    if (launchProc.running) return
    launchProc.command = ["omarchy-launch-floating-terminal-with-presentation", cmd]
    launchProc.running = true
  }

  function rollback() { launch("omarchy-snapshot restore") }

  readonly property var quickFixes: ["omarchy-restart-wifi", "omarchy-restart-bluetooth", "omarchy-restart-audio", "omarchy-restart-shell"]
  function quickFix(cmd) {
    if (quickFixes.indexOf(cmd) === -1) return
    launch(cmd)
  }

  // Go back to one package: the terminal shows what it will install, asks,
  // runs sudo pacman -U on the cached files (you type your password), checks
  // again and says whether it helped.
  function downgrade(pkg, version, checkIds) {
    if (!/^[a-z0-9@_+][a-z0-9@._+-]{0,120}$/.test(String(pkg))) return
    if (version && !/^(\d+:)?[0-9A-Za-z._+~]+-[0-9.]+$/.test(String(version))) return
    var ids = (checkIds || []).filter(function(i) { return /^[a-z0-9-]{1,32}$/.test(String(i)) })
    var cmd = quote(helper) + " downgrade " + quote(pkg) + (version ? " " + quote(version) : "")
    if (ids.length) cmd += " --checks " + quote(ids.join(","))
    launch(cmd)
  }

  function installCli() { if (!cliProc.running) cliProc.running = true }
  property bool cliInstalled: false
  Process {
    id: cliProc
    command: [root.helper, "install-cli"]
    stdout: SplitParser { onRead: function(line) { var j = root.parse(line); if (j && j.ok) root.cliInstalled = true } }
  }

  function openUrl(url) {
    if (!/^https:\/\/github\.com\/omacom\/omarchy\/(issues\/[0-9]+(#issuecomment-[0-9]+)?|issues\/new\?[^\s]*|releases\/latest)$/.test(String(url))) return
    Qt.openUrlExternally(url)
  }

  function copyText(text) {
    if (copyProc.running) return
    copyProc.command = ["wl-copy", "--type", "text/plain", "--", plain(text).slice(0, 8000)]
    copyProc.running = true
  }

  property var report: null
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
          root.copyText(String(j.body))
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
  // "Tell me when it's safe": watch every matched issue and the next release
  function watchAll(on) {
    if (issueProc.running) return
    issueProc.command = [root.helper, on ? "watch-all" : "unwatch-all"]
    issueProc.running = true
  }
  readonly property bool safeWatching: !!watchDoc.safe && !watchDoc.safe.done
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
        if (j && j.watched) root.watchDoc = Object.assign({}, root.watchDoc, { watched: j.watched, safe: j.safe === undefined ? root.watchDoc.safe : j.safe })
      }
    }
  }

  // ---------------------------------------------------------------- names

  function checkName(id) {
    var k = "check." + id
    var t = strings.t(k)
    return t === k ? String(id) : t
  }

  // ---------------------------------------------------------------- IPC

  // `omarchy update` calls these on the built-in widget; Update Guard takes its place.
  ShellIpc {
    target: "omarchy.system-update"
    function refresh(): void { root.refresh() }
    function clear(): void { root.pend = Object.assign({}, root.pend, { ready: false, count: 0, packages: [] }); settle.restart() }
  }

  // Notifications run `guard open <view>`, which asks for the view here and
  // then summons the panel through the shell.
  ShellIpc {
    target: "io.github.itscallssh.updateguard"
    function show(view: string): void { root.requestView(view) }
    function refresh(): void { root.refresh() }
  }

  // ---------------------------------------------------------------- when to look

  // Right after login the session is still settling (Wi-Fi joins, PipeWire
  // starts), so the first look waits a minute and a half.
  Timer { id: settle; interval: 90000; onTriggered: root.refresh() }
  Timer { interval: root.checkHours * 3600000; running: true; repeat: true; onTriggered: root.refresh() }
  Component.onCompleted: { stateProc.running = true; settle.start() }
}
