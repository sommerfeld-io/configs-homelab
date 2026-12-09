import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar widget: firing and pending Grafana alerts, read with the gcx CLI from its
// current context. The bar shows the Grafana icon and the number of firing
// alerts; a left click opens a card with the alerts and, when
// gcx is not logged in, a button that runs `gcx login` in a terminal. A right
// click refreshes. Managed by Ansible (role omarchy/plugins).
BarWidget {
  id: root
  moduleName: "sommerfeld-io.grafana-alerts"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property int refreshMinutes: 5
  readonly property int maxItems: 10

  // "unknown" until the first check ends, then "in", "out" or "error".
  property string authState: "unknown"
  property string context: ""
  property string errorText: ""
  property int firingTotal: 0
  property int pendingTotal: 0
  property var firing: []
  property var pending: []

  property bool popupOpen: false
  property bool refreshPending: false
  // When the last check ended (ms since epoch), 0 before the first one.
  property real lastChecked: 0

  function close() { popupOpen = false }

  function refresh() {
    if (fetchProc.running) refreshPending = true
    else fetchProc.running = true
  }

  function plural(n, one, other) { return n === 1 ? one : other }

  function clip(value, max) {
    const s = String(value === undefined || value === null ? "" : value)
    return s.length > max ? s.slice(0, max - 1) + "…" : s
  }

  // "12m", "3h", "2d" since an ISO timestamp; empty when it can't be read.
  function since(iso) {
    const t = Date.parse(iso)
    if (!Number.isFinite(t)) return ""
    const minutes = Math.max(0, Math.floor((Date.now() - t) / 60000))
    if (minutes < 60) return minutes + "m"
    if (minutes < 1440) return Math.floor(minutes / 60) + "h"
    return Math.floor(minutes / 1440) + "d"
  }

  // Keeps only bounded, plain values from the alert instances.
  function items(list) {
    return (Array.isArray(list) ? list : []).slice(0, root.maxItems).map(function(alert) {
      return {
        name: root.clip(alert && alert.name, 80),
        summary: root.clip(alert && alert.summary, 120),
        age: root.since(alert && alert.activeAt)
      }
    })
  }

  function apply(text) {
    let data
    try {
      data = JSON.parse(text)
    } catch (e) {
      root.authState = "error"
      root.errorText = "gcx returned output that is not JSON"
      return
    }
    if (!data || data.loggedIn !== true) {
      root.authState = "out"
      root.context = ""
      return
    }
    root.authState = "in"
    root.errorText = ""
    root.context = root.clip(data.context, 40)
    root.firingTotal = Array.isArray(data.firing) ? data.firing.length : 0
    root.pendingTotal = Array.isArray(data.pending) ? data.pending.length : 0
    root.firing = root.items(data.firing)
    root.pending = root.items(data.pending)
  }

  function runLogin() {
    root.popupOpen = false
    if (root.bar) root.bar.run("omarchy-launch-floating-terminal-with-presentation gcx login")
  }

  // A fixed script. `gcx config check` fails when there is no usable context or
  // the stack can't be reached with its credentials, which is reported as
  // "not logged in". Prints one JSON object, or {"loggedIn":false}.
  readonly property string script: [
    'if ! gcx config check >/dev/null 2>&1; then echo \'{"loggedIn":false}\'; exit 0; fi',
    'ctx=$(gcx config current-context 2>/dev/null)',
    'f=$(gcx alert instances list --state firing -o json --no-color) || exit 2',
    'p=$(gcx alert instances list --state pending -o json --no-color) || exit 2',
    'jq -cn --arg ctx "$ctx" --argjson f "${f:-null}" --argjson p "${p:-null}" \'def slim: [(. // [])[] | {name: (.labels.alertname // .ruleName // ""), summary: (.annotations.summary // ""), activeAt: (.activeAt // "")}]; {loggedIn: true, context: $ctx, firing: ($f | slim), pending: ($p | slim)}\''
  ].join("\n")

  Process {
    id: fetchProc
    command: ["sh", "-c", root.script]
    stdout: StdioCollector { id: fetchOut; waitForEnd: true }
    stderr: StdioCollector { id: fetchErr; waitForEnd: true }
    onExited: function(exitCode) {
      root.lastChecked = Date.now()
      if (exitCode === 0) {
        root.apply(fetchOut.text)
      } else {
        root.authState = "error"
        root.errorText = root.clip((fetchErr.text || "").trim().split("\n").pop() || ("gcx failed with exit code " + exitCode), 160)
      }
      if (root.refreshPending) {
        root.refreshPending = false
        Qt.callLater(root.refresh)
      }
    }
  }

  Timer {
    interval: root.refreshMinutes * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  // Opening the card shows the last result and checks nothing: Grafana is asked
  // only by the timer and a right click. Only while gcx is not logged in (or the
  // last check failed) does opening the card check again, to pick up a login.
  onPopupOpenChanged: if (popupOpen && authState !== "in") refresh()

  // The theme's green, read from its colors.toml (the shell itself keeps only red
  // and yellow). Re-read when the theme changes; GitHub green until it loads.
  property color good: "#3fb950"
  readonly property color bad: Commons.Color.urgent
  readonly property color caution: Commons.Color.warning

  function loadGreen(text) {
    const match = String(text || "").match(/^\s*(?:green|color2)\s*=\s*["']?(#[0-9A-Fa-f]{6})/m)
    if (match) root.good = match[1]
  }

  FileView {
    id: themeColors
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onLoaded: root.loadGreen(text())
    onFileChanged: reload()
  }

  Connections {
    target: Commons.Color
    function onAccentChanged() { themeColors.reload() }
    function onUrgentChanged() { themeColors.reload() }
  }

  readonly property string grafanaGlyph: "" // dev-grafana

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // The icon is drawn here and the count is never `active`, so both keep the
    // bar's text color whatever the state.
    iconComponent: Component {
      Text {
        textFormat: Text.PlainText
        text: root.grafanaGlyph
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
      }
    }
    labelText: root.authState === "in" && root.firingTotal > 0 ? Commons.I18n.formatNumber(root.firingTotal) : ""
    dimmed: root.authState === "out" || root.authState === "error"
    tooltipText: root.authState === "out" ? "Grafana: gcx is not logged in"
      : root.authState === "error" ? "Grafana: " + root.errorText
      : root.authState === "in" ? "Grafana: " + root.firingTotal + root.plural(root.firingTotal, " alert", " alerts") + " firing, "
          + root.pendingTotal + " pending"
      : "Grafana alerts"
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.refresh()
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(400))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Card {
      id: card
      width: parent.width
      widget: root
    }
  }
}
