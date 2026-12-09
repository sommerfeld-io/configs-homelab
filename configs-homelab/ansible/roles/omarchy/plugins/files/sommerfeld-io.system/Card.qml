import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The card the System bar widget opens, laid out like the header of htop: a meter
// per core, memory and swap, the load average, tasks and uptime. Everything it
// shows comes from `widget` (the BarWidget), so the card can also be drawn on its
// own for a preview.
Item {
  id: card
  required property var widget
  implicitHeight: column.implicitHeight

  readonly property int coreCount: card.widget.cores.length

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  // "Mem  ━━━━━━━━━━━━━──────  12.4G / 31.0G": a label, a rounded track filled
  // with up to two segments (fractions of the whole, in their own colors, like
  // htop's used and cache), and a value on the trailing edge.
  component MeterRow: Item {
    id: meterRow
    property string text: ""
    property real labelWidth: Style.space(44)
    property real valueWidth: Style.space(110)
    property real first: 0
    property color firstColor: Commons.Color.popups.text
    property real second: 0
    property color secondColor: Commons.Color.warning
    property string value: ""
    readonly property color foreground: Commons.Color.popups.text
    width: parent ? parent.width : 0
    implicitHeight: Math.max(meterText.implicitHeight, meterValue.implicitHeight)

    Label {
      id: meterText
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: meterRow.labelWidth
      text: meterRow.text
      opacity: 0.75
      font.pixelSize: Style.font.bodySmall
      font.bold: true
    }
    Rectangle {
      id: track
      anchors.left: meterText.right
      anchors.right: meterValue.left
      anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      height: Math.max(Style.space(5), Math.round(Style.spacing.controlHeight * 0.16))
      radius: height / 2
      color: Style.selectedFillFor(meterRow.foreground, Commons.Color.accent)
      clip: true

      Rectangle {
        id: firstSegment
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        radius: parent.radius
        width: parent.width * Math.max(0, Math.min(1, meterRow.first))
        color: meterRow.firstColor
        Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      }
      Rectangle {
        x: firstSegment.width
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: parent.width * Math.max(0, Math.min(1 - Math.max(0, meterRow.first), meterRow.second))
        color: meterRow.secondColor
        opacity: 0.8
        Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      }
    }
    Label {
      id: meterValue
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: meterRow.valueWidth
      horizontalAlignment: Text.AlignRight
      text: meterRow.value
      opacity: 0.7
      font.pixelSize: Style.font.bodySmall
    }
  }

  // A labelled figure: "1 min" over "1.69".
  component Figure: Column {
    id: figure
    property string title: ""
    property string value: ""
    property color valueColor: Commons.Color.popups.text
    spacing: Style.space(2)
    Label {
      text: figure.title
      opacity: 0.5
      font.pixelSize: Style.font.caption
      font.bold: true
    }
    Label {
      text: figure.value
      color: figure.valueColor
      font.pixelSize: Style.font.heading
      font.bold: true
    }
  }

  // Small rounded tag, filled with a tint of its color.
  component Pill: Rectangle {
    id: pill
    property string text: ""
    property color tint: Commons.Color.popups.text
    implicitWidth: pillText.implicitWidth + Style.space(14)
    implicitHeight: pillText.implicitHeight + Style.space(6)
    radius: height / 2
    color: Qt.rgba(tint.r, tint.g, tint.b, 0.16)
    border.width: 1
    border.color: Qt.rgba(tint.r, tint.g, tint.b, 0.45)
    Label {
      id: pillText
      anchors.centerIn: parent
      text: pill.text
      color: pill.tint
      font.pixelSize: Style.font.caption
      font.bold: true
    }
  }

  Column {
    id: column
    width: card.width
    spacing: Style.space(10)

    PanelHero {
      width: parent.width
      title: "System"
      meta: card.widget.hostname + " · " + card.coreCount + (card.coreCount === 1 ? " core" : " cores")
      foreground: Commons.Color.popups.text
      iconComponent: Component {
        Label {
          text: card.widget.cpuGlyph
          font.pixelSize: Style.font.display
          color: card.widget.levelColor(Math.max(card.widget.cpuTotal, card.widget.memPercent))
        }
      }
      trailingControl: Component {
        Pill {
          text: "UP " + card.widget.formatUptime(card.widget.uptimeSeconds)
          tint: Commons.Color.accent
        }
      }
    }

    PanelSeparator { foreground: Commons.Color.popups.text }
    PanelSectionHeader {
      foreground: Commons.Color.popups.text
      text: "CPU · " + Math.round(card.widget.cpuTotal) + "%"
    }
    MeterRow {
      text: "All"
      first: card.widget.cpuTotal / 100
      firstColor: card.widget.levelColor(card.widget.cpuTotal)
      value: card.widget.cpuTotal.toFixed(1) + "%"
    }
    // One meter per core, in two columns as htop draws them.
    Grid {
      id: coreGrid
      width: parent.width
      columns: 2
      columnSpacing: Style.space(20)
      rowSpacing: Style.space(6)
      readonly property real cellWidth: (width - columnSpacing) / 2
      Repeater {
        model: card.widget.cores
        MeterRow {
          required property var modelData
          required property int index
          width: coreGrid.cellWidth
          labelWidth: Style.space(28)
          valueWidth: Style.space(48)
          text: String(index)
          first: modelData / 100
          firstColor: card.widget.levelColor(modelData)
          value: modelData.toFixed(1) + "%"
        }
      }
    }

    PanelSeparator { foreground: Commons.Color.popups.text }
    PanelSectionHeader {
      foreground: Commons.Color.popups.text
      text: "MEMORY · " + Math.round(card.widget.memPercent) + "%"
    }
    MeterRow {
      text: "Mem"
      first: card.widget.memTotal > 0 ? card.widget.memUsed / card.widget.memTotal : 0
      firstColor: card.widget.levelColor(card.widget.memPercent)
      second: card.widget.memTotal > 0 ? card.widget.memCache / card.widget.memTotal : 0
      secondColor: Commons.Color.warning
      value: card.widget.formatKib(card.widget.memUsed) + " / " + card.widget.formatKib(card.widget.memTotal)
    }
    MeterRow {
      text: "Swp"
      first: card.widget.swapTotal > 0 ? card.widget.swapUsed / card.widget.swapTotal : 0
      firstColor: card.widget.bad
      value: card.widget.swapTotal > 0
        ? card.widget.formatKib(card.widget.swapUsed) + " / " + card.widget.formatKib(card.widget.swapTotal)
        : "no swap"
    }
    Row {
      spacing: Style.space(16)
      leftPadding: Style.space(44)
      Label {
        text: "■ used"
        color: card.widget.levelColor(card.widget.memPercent)
        font.pixelSize: Style.font.caption
      }
      Label {
        text: "■ buffers / cache " + card.widget.formatKib(card.widget.memCache)
        color: Commons.Color.warning
        font.pixelSize: Style.font.caption
      }
    }

    PanelSeparator { foreground: Commons.Color.popups.text }
    PanelSectionHeader {
      foreground: Commons.Color.popups.text
      text: "LOAD AVERAGE · TASKS"
    }
    // One bar per average, filled to the load per core: a full bar is a load
    // equal to the number of cores.
    Repeater {
      model: [
        { title: "1 min", value: card.widget.load1 },
        { title: "5 min", value: card.widget.load5 },
        { title: "15 min", value: card.widget.load15 }
      ]
      MeterRow {
        required property var modelData
        labelWidth: Style.space(56)
        text: modelData.title
        first: card.coreCount > 0 ? modelData.value / card.coreCount : 0
        firstColor: card.widget.levelColor(card.coreCount > 0 ? modelData.value / card.coreCount * 100 : 0)
        value: modelData.value.toFixed(2) + " of " + card.coreCount
      }
    }
    Row {
      spacing: Style.space(28)
      Figure { title: "TASKS"; value: Commons.I18n.formatNumber(card.widget.tasksTotal) }
      Figure { title: "RUNNING"; value: Commons.I18n.formatNumber(card.widget.tasksRunning) }
    }
  }
}
