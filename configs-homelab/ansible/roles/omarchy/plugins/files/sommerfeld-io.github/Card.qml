import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The card the GitHub bar widget opens: everything it shows comes from `widget`
// (the BarWidget), so the card can also be drawn on its own for a preview.
Item {
  id: card
  required property var widget
  implicitHeight: column.implicitHeight

  readonly property string prGlyph: "\u{F04C2}" // md-source_pull
  readonly property string issueGlyph: "" // oct-issue_opened
  readonly property string doneGlyph: "\u{F05E0}" // md-check_circle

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

  // "Assigned to you  ━━━━━━──────  9 / 15": a rounded track filled to the share
  // of `total` that `value` is, like the agents widget's allowance meters.
  component MeterRow: Item {
    id: meterRow
    property string text: ""
    property int value: 0
    property int total: 0
    property color fill: Commons.Color.popups.text
    readonly property color foreground: Commons.Color.popups.text
    width: parent ? parent.width : 0
    implicitHeight: Math.max(meterText.implicitHeight, meterValue.implicitHeight)

    Label {
      id: meterText
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width * 0.36
      text: meterRow.text
      opacity: 0.75
      font.pixelSize: Style.font.bodySmall
    }
    Rectangle {
      id: track
      anchors.left: meterText.right
      anchors.right: meterValue.left
      anchors.rightMargin: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter
      height: Math.max(Style.space(4), Math.round(Style.spacing.controlHeight * 0.14))
      radius: height / 2
      color: Style.selectedFillFor(meterRow.foreground, Commons.Color.accent)

      Rectangle {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        radius: parent.radius
        width: meterRow.total > 0 ? parent.width * Math.min(1, meterRow.value / meterRow.total) : 0
        color: meterRow.fill
        Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
      }
    }
    Label {
      id: meterValue
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      horizontalAlignment: Text.AlignRight
      text: Commons.I18n.formatNumber(meterRow.value) + " / " + Commons.I18n.formatNumber(meterRow.total)
      opacity: 0.6
      font.pixelSize: Style.font.bodySmall
    }
  }

  // Pull requests, each with the green pull-request glyph.
  component PrList: Column {
    id: prList
    property var model: []
    property bool numberFirst: false
    property string glyph: ""
    property color glyphColor: Commons.Color.popups.text
    width: parent ? parent.width : 0
    spacing: Style.space(6)
    Repeater {
      model: prList.model
      StatusRow {
        required property var modelData
        glyph: prList.glyph
        glyphColor: prList.glyphColor
        text: prList.numberFirst ? "#" + modelData.number + "  " + modelData.title : modelData.title
        trailing: prList.numberFirst ? modelData.repo : modelData.repo + " #" + modelData.number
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
      title: "GitHub"
      meta: card.widget.authState === "in" ? card.widget.org + " · " + card.widget.login
        : card.widget.authState === "out" ? "Not logged in"
        : card.widget.authState === "error" ? "Refresh failed"
        : "Checking…"
      foreground: Commons.Color.popups.text
      iconComponent: Component {
        Label {
          text: card.widget.githubGlyph
          font.pixelSize: Style.font.display
        }
      }
      trailingControl: Component {
        Pill {
          visible: card.widget.authState === "in" && card.widget.myPrTotal > 0
          text: card.widget.myPrTotal + " ASSIGNED"
          tint: card.widget.good
        }
      }
    }

    Label {
      visible: card.widget.authState === "error"
      width: parent.width
      wrapMode: Text.Wrap
      color: Commons.Color.urgent
      text: card.widget.errorText
    }

    Button {
      visible: card.widget.authState === "out"
      bordered: true
      iconText: "\u{F0342}" // md-login
      text: "Log in with gh auth login"
      onClicked: card.widget.runLogin()
    }

    Column {
      visible: card.widget.authState === "in"
      width: parent.width
      spacing: Style.space(10)

      PanelSeparator { foreground: Commons.Color.popups.text }
      PanelSectionHeader {
        foreground: Commons.Color.popups.text
        text: "OPEN PULL REQUESTS · " + Commons.I18n.formatNumber(card.widget.orgPrTotal)
      }
      StatusRow {
        visible: card.widget.orgPrTotal === 0
        glyph: card.doneGlyph
        glyphColor: card.widget.good
        text: "No open pull requests"
        opacity: 0.7
      }
      PrList { model: card.widget.orgPrs; glyph: card.prGlyph; glyphColor: card.widget.good }

      PanelSeparator { foreground: Commons.Color.popups.text }
      PanelSectionHeader {
        foreground: Commons.Color.popups.text
        text: "ASSIGNED TO YOU · " + Commons.I18n.formatNumber(card.widget.myPrTotal)
      }
      MeterRow {
        text: "Of all open PRs"
        value: card.widget.myPrTotal
        total: card.widget.orgPrTotal
        fill: card.widget.good
      }
      StatusRow {
        visible: card.widget.myPrTotal === 0
        glyph: card.doneGlyph
        glyphColor: card.widget.good
        text: "No pull requests assigned to you"
        opacity: 0.7
      }
      PrList { model: card.widget.myPrs; numberFirst: true; glyph: card.prGlyph; glyphColor: card.widget.good }

      PanelSeparator { foreground: Commons.Color.popups.text }
      PanelSectionHeader {
        foreground: Commons.Color.popups.text
        text: "OPEN ISSUES · " + Commons.I18n.formatNumber(card.widget.orgIssueTotal)
      }
      StatusRow {
        glyph: card.issueGlyph
        glyphColor: card.widget.good
        text: "Open in " + card.widget.org
        trailing: Commons.I18n.formatNumber(card.widget.orgIssueTotal)
      }
      StatusRow {
        glyph: card.issueGlyph
        glyphColor: card.widget.good
        text: "Assigned to you"
        trailing: Commons.I18n.formatNumber(card.widget.myIssueTotal)
      }
      MeterRow {
        text: "Of all open issues"
        value: card.widget.myIssueTotal
        total: card.widget.orgIssueTotal
        fill: card.widget.good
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
