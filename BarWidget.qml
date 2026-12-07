import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A shield in the bar. Calm when everything checks out; turns into an update
// sign when one is ready, amber when a known issue matches your machine, and
// red when something stopped working after an update. Click for the details.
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
    // opening looks again if the last look is more than ten minutes old
    if (panelOpen && Date.now() - service.checkedAt > 600000) service.refresh()
  }
  Connections {
    target: root.service
    function onPanelOpenChanged() { if (!root.service.panelOpen) root.panelOpen = false }
  }

  readonly property string mood: service ? service.mood : "checking"
  readonly property bool alwaysShow: String(settings && settings.alwaysShow !== undefined ? settings.alwaysShow : "true") !== "false"
  visible: alwaysShow || mood !== "calm" || panelOpen

  readonly property string tip: {
    if (!service) return "Update Guard"
    var t = service.strings
    if (mood === "broken") return t.tn("tooltip.broken", service.openProblems.length).split("%1").join(Commons.I18n.formatNumber(service.openProblems.length))
    if (mood === "caution") return t.tn("tooltip.caution", service.likelyIssues).split("%1").join(Commons.I18n.formatNumber(service.likelyIssues))
    if (mood === "ready") return t.t("tooltip.ready")
    return t.t("tooltip.calm")
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.mood === "broken" ? "\u{F0ECC}" : root.mood === "caution" ? "\u{F0ECD}"
        : root.mood === "ready" ? "\u{F11A2}" : "\u{F0CC8}"
    active: root.mood === "broken"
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
    contentWidth: panel.fittedContentWidth(Style.space(400))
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
