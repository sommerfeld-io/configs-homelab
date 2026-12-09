import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The card the Grafana alerts bar widget opens: everything it shows comes from
// `widget` (the BarWidget), so the card can also be drawn on its own for a preview.
Item {
  id: card
  required property var widget
  implicitHeight: column.implicitHeight

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  // A colored state glyph, then a line of text, then an optional dim value on the
  // trailing edge.
  component StatusRow: Item {
    id: statusRow
    property string glyph: ""
    property color glyphColor: Commons.Color.popups.text
    property string text: ""
    property string trailing: ""
    property color textColor: Commons.Color.popups.text
    width: parent ? parent.width : 0
    implicitHeight: Math.max(rowGlyph.implicitHeight, rowText.implicitHeight)

    Label {
      id: rowGlyph
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(20)
      text: statusRow.glyph
      color: statusRow.glyphColor
      font.pixelSize: Style.font.title
    }
    Label {
      id: rowText
      anchors.left: rowGlyph.right
      anchors.right: rowTrailing.left
      anchors.rightMargin: rowTrailing.text !== "" ? Style.space(8) : 0
      anchors.verticalCenter: parent.verticalCenter
      text: statusRow.text
      color: statusRow.textColor
    }
    Label {
      id: rowTrailing
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: statusRow.trailing
      opacity: 0.6
      font.pixelSize: Style.font.bodySmall
    }
  }

  component AlertList: Column {
    id: alertList
    property var model: []
    property string glyph: ""
    property color glyphColor: Commons.Color.popups.text
    width: parent ? parent.width : 0
    spacing: Style.space(6)
    Repeater {
      model: alertList.model
      Column {
        required property var modelData
        width: alertList.width
        StatusRow {
          glyph: alertList.glyph
          glyphColor: alertList.glyphColor
          text: modelData.name
          trailing: modelData.age
        }
        Label {
          visible: modelData.summary !== ""
          x: Style.space(20)
          width: parent.width - x
          opacity: 0.6
          font.pixelSize: Style.font.bodySmall
          text: modelData.summary
        }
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

  Column {
    id: column
    width: card.width
    spacing: Style.space(12)

    PanelHero {
      width: parent.width
      title: "Grafana alerts"
      meta: card.widget.authState === "in" ? "gcx context " + card.widget.context
        : card.widget.authState === "out" ? "Not logged in"
        : card.widget.authState === "error" ? "Refresh failed"
        : "Checking…"
      foreground: Commons.Color.popups.text
      iconComponent: Component {
        Label {
          text: card.widget.grafanaGlyph
          font.pixelSize: Style.font.display
          color: card.widget.authState !== "in" ? Commons.Color.popups.text
            : card.widget.firingTotal > 0 ? card.widget.bad : card.widget.good
        }
      }
      trailingControl: Component {
        Pill {
          visible: card.widget.authState === "in"
          text: card.widget.firingTotal > 0 ? card.widget.firingTotal + " FIRING" : "ALL CLEAR"
          tint: card.widget.firingTotal > 0 ? card.widget.bad : card.widget.good
        }
      }
    }

    Label {
      visible: card.widget.authState === "error"
      width: parent.width
      wrapMode: Text.Wrap
      color: card.widget.bad
      text: card.widget.errorText
    }

    Button {
      visible: card.widget.authState === "out"
      bordered: true
      iconText: "\u{F0342}" // md-login
      text: "Log in with gcx login"
      onClicked: card.widget.runLogin()
    }

    Column {
      visible: card.widget.authState === "in"
      width: parent.width
      spacing: Style.space(10)

      PanelSeparator { foreground: Commons.Color.popups.text }
      PanelSectionHeader {
        foreground: Commons.Color.popups.text
        text: "FIRING · " + Commons.I18n.formatNumber(card.widget.firingTotal)
      }
      StatusRow {
        visible: card.widget.firingTotal === 0
        glyph: "\u{F05E0}" // md-check_circle
        glyphColor: card.widget.good
        textColor: card.widget.good
        text: "No alerts firing"
      }
      AlertList {
        model: card.widget.firing
        glyph: "\u{F0028}" // md-alert_circle
        glyphColor: card.widget.bad
      }

      PanelSeparator { foreground: Commons.Color.popups.text }
      PanelSectionHeader {
        foreground: Commons.Color.popups.text
        text: "PENDING · " + Commons.I18n.formatNumber(card.widget.pendingTotal)
      }
      StatusRow {
        visible: card.widget.pendingTotal === 0
        glyph: "\u{F05E0}" // md-check_circle
        glyphColor: card.widget.good
        text: "Nothing pending"
        opacity: 0.7
      }
      AlertList {
        model: card.widget.pending
        glyph: "\u{F05CE}" // md-clock_alert_outline
        glyphColor: card.widget.caution
      }
    }

    PanelSeparator { foreground: Commons.Color.popups.text }
    // When the data shown was fetched: opening the card does not fetch again.
    Label {
      width: parent.width
      opacity: 0.5
      font.pixelSize: Style.font.caption
      text: (card.widget.lastChecked > 0
          ? "Checked at " + new Date(card.widget.lastChecked).toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), "HH:mm")
          : "Not checked yet")
        + " · every " + card.widget.refreshMinutes + " minutes · right-click the icon to check now"
    }
  }
}
