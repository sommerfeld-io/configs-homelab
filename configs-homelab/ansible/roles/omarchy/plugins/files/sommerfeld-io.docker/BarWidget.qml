import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar widget: the Docker containers on this machine, read with `docker ps --all`.
// The bar shows the Docker icon and the number of running containers; a left click opens a wide card with the running and
// the stopped containers (name, image, health, status, ports). A right click
// refreshes. Managed by Ansible (role omarchy/plugins).
BarWidget {
  id: root
  moduleName: "sommerfeld-io.docker"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property int refreshSeconds: 60
  readonly property int maxItems: 200

  // "unknown" until the first check ends, then "ok" or "error".
  property string dockerState: "unknown"
  property string errorText: ""
  property int runningTotal: 0
  property int stoppedTotal: 0
  property int unhealthyTotal: 0
  property var running: []
  property var stopped: []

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

  // Keeps only bounded, plain values from the containers.
  function items(list) {
    return (Array.isArray(list) ? list : []).slice(0, root.maxItems).map(function(c) {
      return {
        name: root.clip(c && c.name, 64),
        image: root.clip(c && c.image, 120),
        health: root.clip(c && c.health, 16),
        status: root.clip(c && c.status, 48),
        ports: root.clip(c && c.ports, 160).replace(/->/g, "→")
      }
    })
  }

  function apply(text) {
    let data
    try {
      data = JSON.parse(text)
    } catch (e) {
      root.dockerState = "error"
      root.errorText = "docker returned output that is not JSON"
      return
    }
    root.dockerState = "ok"
    root.errorText = ""
    root.runningTotal = Array.isArray(data.running) ? data.running.length : 0
    root.stoppedTotal = Array.isArray(data.stopped) ? data.stopped.length : 0
    root.running = root.items(data.running)
    root.stopped = root.items(data.stopped)
    root.unhealthyTotal = root.running.filter(function(c) { return c.health === "unhealthy" }).length
  }

  // A fixed script. Ports are listed once per mapping: the IPv4 and IPv6 copies
  // Docker prints for a published port collapse into one. Health is dropped from
  // the status text, which has a column of its own.
  readonly property string script: [
    "out=$(docker ps --all --format '{{json .}}') || exit 2",
    "printf '%s\\n' \"$out\" | jq -cs '"
      + "def ports: (.Ports // \"\") | if . == \"\" then [] else (split(\", \") | map(sub(\"^(0\\\\.0\\\\.0\\\\.0|\\\\[::\\\\]):\"; \"\")) | unique) end; "
      + "[ .[] | {name: (.Names // \"\"), image: (.Image // \"\"), state: (.State // \"\"), health: (.HealthStatus // \"none\"), "
      + "status: ((.Status // \"\") | sub(\" \\\\((healthy|unhealthy|health: starting)\\\\)$\"; \"\")), ports: (ports | join(\", \"))} ] "
      + "| sort_by(.name) | {running: map(select(.state == \"running\")), stopped: map(select(.state != \"running\"))}'"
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
        root.dockerState = "error"
        root.errorText = root.clip((fetchErr.text || "").trim().split("\n").pop() || ("docker failed with exit code " + exitCode), 160)
      }
      if (root.refreshPending) {
        root.refreshPending = false
        Qt.callLater(root.refresh)
      }
    }
  }

  Timer {
    interval: root.refreshSeconds * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  // The local Docker daemon has no rate limit, so opening the card checks again.
  onPopupOpenChanged: if (popupOpen) refresh()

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

  readonly property string dockerGlyph: "\u{F0868}" // md-docker

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // The icon is drawn here and the count is never `active`, so both keep the
    // bar's text color whatever the state.
    iconComponent: Component {
      Text {
        textFormat: Text.PlainText
        text: root.dockerGlyph
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
      }
    }
    labelText: root.dockerState === "ok" && root.runningTotal > 0 ? Commons.I18n.formatNumber(root.runningTotal) : ""
    dimmed: root.dockerState === "error"
    tooltipText: root.dockerState === "error" ? "Docker: " + root.errorText
      : root.dockerState === "ok" ? "Docker: " + root.runningTotal + " running, " + root.stoppedTotal + " stopped"
          + (root.unhealthyTotal > 0 ? ", " + root.unhealthyTotal + " unhealthy" : "")
      : "Docker containers"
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
    contentWidth: popup.fittedContentWidth(Style.space(860))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Card {
      id: card
      width: parent.width
      height: parent.height
      widget: root
    }
  }
}
