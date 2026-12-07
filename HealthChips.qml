import QtQuick
import qs.Commons
import qs.Commons as Commons

// The health checks as chips. A check still running shows a turning glyph,
// then settles into a check mark or a cross.
Flow {
  id: chips

  property var service: null
  property var checks: []        // [{ id, result, detail }]
  property var running: []       // ids still being checked
  property string fontFamily: Style.font.family
  property color fg: Commons.Color.foreground

  spacing: Style.spacing.sm

  Repeater {
    model: chips.checks
    delegate: GuardChip {
      id: chip
      required property var modelData
      spinning: chips.running.indexOf(modelData.id) !== -1
      alert: !spinning && modelData.result === "fail"
      faded: modelData.result === "skip"
      foreground: chips.fg
      fontFamily: chips.fontFamily
      glyph: modelData.result === "fail" ? "\u2715" : modelData.result === "skip" ? "\u2013" : "\u2713"
      text: chips.service ? chips.service.checkName(modelData.id) : modelData.id
    }
  }
}
