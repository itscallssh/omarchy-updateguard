import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A shield in the bar: calm when everything checks out; an update sign when
// one is ready; amber when it's better to wait or risky; turning while it
// works; red when something stopped working after an update. The tooltip
// gives the verdict. Click for the panel; right-click to check again.
// `omarchy-shell shell toggle io.github.itscallssh.updateguard` opens it from a key.
BarWidget {
  id: root
  moduleName: "io.github.itscallssh.updateguard"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property var service: bar && bar.shell && typeof bar.shell.serviceFor === "function" ? bar.shell.serviceFor(moduleName) : null
  onSettingsChanged: if (service && service.configure) service.configure(settings)
  onServiceChanged: if (service && service.configure) service.configure(settings)

  property bool panelOpen: false
  readonly property bool opened: panelOpen
  function open() { panelOpen = true }
  function close() { panelOpen = false }
  function toggle() { panelOpen = !panelOpen }
  onPanelOpenChanged: {
    if (!service) return
    service.panelOpen = panelOpen
    if (panelOpen) {
      // a view asked for by a notification wins over the default one
      if (service.requestedView) { view.openView(service.requestedView); service.requestedView = "" }
      else view.resetView()
      // opening looks again if the last look is more than ten minutes old
      if (Date.now() - service.checkedAt > 600000) service.refresh()
    }
  }
  Connections {
    target: root.service
    function onPanelOpenChanged() { if (!root.service.panelOpen) root.panelOpen = false }
  }

  // ok | update | risky | running | broken
  readonly property string mood: service ? service.mood : "checking"
  readonly property string shield: {
    if (mood === "broken") return "broken"
    if (mood === "risky" || mood === "wait") return "risky"
    if (service && (service.updating || (service.busy && mood === "checking"))) return "running"
    if (mood === "ready") return "update"
    return "ok"
  }
  readonly property bool alwaysShow: String(settings && settings.alwaysShow !== undefined ? settings.alwaysShow : "true") !== "false"
  visible: alwaysShow || shield !== "ok" || panelOpen

  readonly property string tip: {
    if (!service) return "Update Guard"
    var t = service.strings
    if (mood === "broken") return t.tn("tooltip.broken", service.openProblems.length).split("%1").join(Commons.I18n.formatNumber(service.openProblems.length))
    if (mood === "risky") return t.t("tooltip.risky")
    if (mood === "wait") return t.t("tooltip.wait")
    if (mood === "ready") return service.verdictLevel === "safe" ? t.t("tooltip.safe") : t.t("tooltip.ready")
    if (mood === "checking") return t.t("tooltip.checking")
    return t.t("tooltip.calm")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.shield === "broken" ? "\u{F0ECC}" : root.shield === "risky" ? "\u{F0ECD}"
        : root.shield === "running" ? "\u{F01E0}" : root.shield === "update" ? "\u{F11A2}" : "\u{F0CC8}"
    // a subtle tint: amber for wait/risky, the bar's own urgent color when broken
    foreground: root.shield === "risky" ? Qt.tint(root.bar ? root.bar.barForeground : Commons.Color.foreground, Qt.rgba(Commons.Color.warning.r, Commons.Color.warning.g, Commons.Color.warning.b, 0.75))
              : root.bar ? root.bar.barForeground : Commons.Color.foreground
    active: root.shield === "broken"
    dimmed: root.shield === "running"
    tooltipText: root.tip
    onPressed: function(b) {
      if (!root.service) return
      if (b === Qt.RightButton) root.service.refresh()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.panelOpen
    centerOnBar: false
    focusTarget: view.focusItem
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(view.implicitHeight)

    GuardView {
      id: view
      width: parent ? parent.width : implicitWidth
      service: root.service
      fg: root.bar ? root.bar.foreground : Commons.Color.foreground
      fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
      onCloseRequested: root.panelOpen = false
    }
  }
}
