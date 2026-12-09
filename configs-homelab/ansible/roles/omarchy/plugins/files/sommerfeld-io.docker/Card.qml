import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The card the Docker bar widget opens: everything it shows comes from `widget`
// (the BarWidget), so the card can also be drawn on its own for a preview. The
// header stays put; the container table scrolls when it is taller than the screen.
Item {
  id: card
  required property var widget
  implicitHeight: hero.implicitHeight + Style.space(12) + table.implicitHeight

  readonly property string runningGlyph: "\u{F040C}" // md-play_circle
  readonly property string stoppedGlyph: "\u{F0666}" // md-stop_circle

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  component HeaderRow: Row {
    id: headerRow
    // Column widths: the state glyph, then shares of the rest of the row. Keep
    // HeaderRow and ContainerRow in step.
    readonly property real glyphWidth: Style.space(22)
    readonly property var shares: ({ name: 0.25, image: 0.28, health: 0.09, status: 0.21, ports: 0.17 })
    width: parent ? parent.width : 0
    readonly property real rest: width - glyphWidth
    Item { width: headerRow.glyphWidth; height: 1 }
    Repeater {
      model: [
        { title: "NAME", share: headerRow.shares.name },
        { title: "IMAGE", share: headerRow.shares.image },
        { title: "HEALTH", share: headerRow.shares.health },
        { title: "STATUS", share: headerRow.shares.status },
        { title: "PORTS", share: headerRow.shares.ports }
      ]
      Label {
        required property var modelData
        width: headerRow.rest * modelData.share
        text: modelData.title
        opacity: 0.5
        font.pixelSize: Style.font.caption
        font.bold: true
      }
    }
  }

  // One container: the state glyph in its color, then name, image and tag,
  // health (colored), Docker's status text, and the ports.
  component ContainerRow: Row {
    id: containerRow
    property var container: ({})
    property string glyph: ""
    property color glyphColor: Commons.Color.popups.text
    property color good: Commons.Color.popups.text
    property color bad: Commons.Color.urgent
    property color caution: Commons.Color.warning
    // A stopped container keeps the health of its last check; it is shown dimmed
    // and uncolored there, since it no longer says anything.
    property bool live: true
    // Column widths: the state glyph, then shares of the rest of the row. Keep
    // HeaderRow and ContainerRow in step.
    readonly property real glyphWidth: Style.space(22)
    readonly property var shares: ({ name: 0.25, image: 0.28, health: 0.09, status: 0.21, ports: 0.17 })
    width: parent ? parent.width : 0
    readonly property real rest: width - glyphWidth
    readonly property string health: container.health || "none"

    Label {
      width: containerRow.glyphWidth
      text: containerRow.glyph
      color: containerRow.glyphColor
      font.pixelSize: Style.font.title
    }
    Label {
      width: containerRow.rest * containerRow.shares.name
      rightPadding: Style.space(8)
      text: containerRow.container.name || ""
      font.bold: true
    }
    Label {
      width: containerRow.rest * containerRow.shares.image
      rightPadding: Style.space(8)
      text: containerRow.container.image || ""
      opacity: 0.8
      elide: Text.ElideMiddle
    }
    Label {
      width: containerRow.rest * containerRow.shares.health
      text: containerRow.health === "none" ? "—" : containerRow.health
      color: !containerRow.live ? Commons.Color.popups.text
        : containerRow.health === "healthy" ? containerRow.good
        : containerRow.health === "unhealthy" ? containerRow.bad
        : containerRow.health === "starting" ? containerRow.caution
        : Commons.Color.popups.text
      opacity: containerRow.health === "none" || !containerRow.live ? 0.4 : 1
    }
    Label {
      width: containerRow.rest * containerRow.shares.status
      rightPadding: Style.space(8)
      text: containerRow.container.status || ""
      opacity: 0.6
    }
    Label {
      width: containerRow.rest * containerRow.shares.ports
      text: containerRow.container.ports || "—"
      opacity: containerRow.container.ports ? 0.8 : 0.4
      font.pixelSize: Style.font.bodySmall
      // Every mapping stays readable: long lists wrap instead of being cut.
      wrapMode: Text.Wrap
    }
  }

  component ContainerList: Column {
    id: containerList
    property var model: []
    property string glyph: ""
    property color glyphColor: Commons.Color.popups.text
    property color good: Commons.Color.popups.text
    property color bad: Commons.Color.urgent
    property color caution: Commons.Color.warning
    property bool live: true
    width: parent ? parent.width : 0
    spacing: Style.space(6)
    Repeater {
      model: containerList.model
      ContainerRow {
        required property var modelData
        width: containerList.width
        container: modelData
        glyph: containerList.glyph
        glyphColor: containerList.glyphColor
        good: containerList.good
        bad: containerList.bad
        caution: containerList.caution
        live: containerList.live
      }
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

  PanelHero {
    id: hero
    anchors.top: parent.top
    width: parent.width
    title: "Docker containers"
    meta: card.widget.dockerState === "ok"
      ? card.widget.runningTotal + " running · " + card.widget.stoppedTotal + " stopped · checked "
        + new Date(card.widget.lastChecked).toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), "HH:mm:ss")
      : card.widget.dockerState === "error" ? "Docker not reachable"
      : "Checking…"
    foreground: Commons.Color.popups.text
    iconComponent: Component {
      Label {
        text: card.widget.dockerGlyph
        font.pixelSize: Style.font.display
        color: card.widget.dockerState !== "ok" ? Commons.Color.popups.text
          : card.widget.unhealthyTotal > 0 ? card.widget.bad : card.widget.good
      }
    }
    trailingControl: Component {
      Pill {
        visible: card.widget.dockerState === "ok" && card.widget.runningTotal > 0
        text: card.widget.unhealthyTotal > 0 ? card.widget.unhealthyTotal + " UNHEALTHY" : "ALL HEALTHY"
        tint: card.widget.unhealthyTotal > 0 ? card.widget.bad : card.widget.good
      }
    }
  }

  Flickable {
    id: flick
    anchors.top: hero.bottom
    anchors.topMargin: Style.space(12)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    contentWidth: width
    contentHeight: table.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    Column {
      id: table
      width: flick.width - (flick.interactive ? Style.space(12) : 0)
      spacing: Style.space(10)

      Label {
        visible: card.widget.dockerState === "error"
        width: parent.width
        wrapMode: Text.Wrap
        color: card.widget.bad
        text: card.widget.errorText
      }

      Column {
        visible: card.widget.dockerState === "ok"
        width: parent.width
        spacing: Style.space(10)

        PanelSeparator { foreground: Commons.Color.popups.text }
        PanelSectionHeader {
          foreground: Commons.Color.popups.text
          text: "RUNNING · " + Commons.I18n.formatNumber(card.widget.runningTotal)
        }
        HeaderRow { visible: card.widget.runningTotal > 0 }
        Label {
          visible: card.widget.runningTotal === 0
          text: "No containers running"
          opacity: 0.6
        }
        ContainerList {
          model: card.widget.running
          glyph: card.runningGlyph
          glyphColor: card.widget.good
          good: card.widget.good
          bad: card.widget.bad
          caution: card.widget.caution
        }

        PanelSeparator { foreground: Commons.Color.popups.text }
        PanelSectionHeader {
          foreground: Commons.Color.popups.text
          text: "STOPPED · " + Commons.I18n.formatNumber(card.widget.stoppedTotal)
        }
        HeaderRow { visible: card.widget.stoppedTotal > 0 }
        Label {
          visible: card.widget.stoppedTotal === 0
          text: "No stopped containers"
          opacity: 0.6
        }
        ContainerList {
          model: card.widget.stopped
          glyph: card.stoppedGlyph
          glyphColor: card.widget.bad
          live: false
          good: card.widget.good
          bad: card.widget.bad
          caution: card.widget.caution
        }
      }
    }
  }
}
