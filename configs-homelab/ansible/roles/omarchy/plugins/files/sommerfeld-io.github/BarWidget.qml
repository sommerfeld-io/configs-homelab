import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar widget: open pull requests and issues in a GitHub organization, read with
// the gh CLI. The bar shows the GitHub icon and the number of open pull requests
// assigned to the logged-in user; a left click opens a card with the details and,
// when gh is not logged in, a button that runs `gh auth login` in a terminal.
// A right click refreshes. Managed by Ansible (role omarchy/plugins).
BarWidget {
  id: root
  moduleName: "sommerfeld-io.github"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string org: "sommerfeld-io"
  readonly property int refreshMinutes: 5
  readonly property int maxItems: 10
  readonly property int maxTitleLength: 80

  // "unknown" until the first check ends, then "in", "out" or "error".
  property string authState: "unknown"
  property string login: ""
  property string errorText: ""
  property int orgPrTotal: 0
  property int myPrTotal: 0
  property int orgIssueTotal: 0
  property int myIssueTotal: 0
  property var orgPrs: []
  property var myPrs: []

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

  function count(value) {
    const n = Number(value)
    return Number.isFinite(n) && n >= 0 ? Math.floor(n) : 0
  }

  // Keeps only bounded, plain values from a search result.
  function items(result) {
    const list = result && Array.isArray(result.items) ? result.items : []
    return list.slice(0, root.maxItems).map(function(item) {
      return {
        repo: root.clip(item && item.repo, 60),
        number: root.count(item && item.number),
        title: root.clip(item && item.title, root.maxTitleLength)
      }
    })
  }

  function apply(text) {
    let data
    try {
      data = JSON.parse(text)
    } catch (e) {
      root.authState = "error"
      root.errorText = "gh returned output that is not JSON"
      return
    }
    if (!data || data.loggedIn !== true) {
      root.authState = "out"
      root.login = ""
      return
    }
    root.authState = "in"
    root.errorText = ""
    root.login = root.clip(data.login, 40)
    root.orgPrTotal = root.count(data.orgPrs && data.orgPrs.total)
    root.myPrTotal = root.count(data.myPrs && data.myPrs.total)
    root.orgIssueTotal = root.count(data.orgIssues && data.orgIssues.total)
    root.myIssueTotal = root.count(data.myIssues && data.myIssues.total)
    root.orgPrs = root.items(data.orgPrs)
    root.myPrs = root.items(data.myPrs)
  }

  function runLogin() {
    root.popupOpen = false
    if (root.bar) root.bar.run("omarchy-launch-floating-terminal-with-presentation gh auth login")
  }

  // A fixed script; the organization is passed as an argument ($1), never
  // spliced into the script text. Prints one JSON object, or {"loggedIn":false}.
  readonly property string script: [
    'org="$1"',
    'if ! gh auth status >/dev/null 2>&1; then echo \'{"loggedIn":false}\'; exit 0; fi',
    's() { gh api -X GET search/issues -f q="$1" -f per_page=' + root.maxItems
      + ' --jq \'{total: .total_count, items: [.items[] | {number, title, repo: (.repository_url | split("/") | last)}]}\'; }',
    'login=$(gh api user --jq .login) || exit 2',
    'a=$(s "org:$org is:pr is:open") || exit 2',
    'b=$(s "org:$org is:pr is:open assignee:@me") || exit 2',
    'c=$(s "org:$org is:issue is:open") || exit 2',
    'd=$(s "org:$org is:issue is:open assignee:@me") || exit 2',
    'jq -cn --arg login "$login" --argjson a "$a" --argjson b "$b" --argjson c "$c" --argjson d "$d" \'{loggedIn: true, login: $login, orgPrs: $a, myPrs: $b, orgIssues: $c, myIssues: $d}\''
  ].join("\n")

  Process {
    id: fetchProc
    command: ["sh", "-c", root.script, "sh", root.org]
    stdout: StdioCollector { id: fetchOut; waitForEnd: true }
    stderr: StdioCollector { id: fetchErr; waitForEnd: true }
    onExited: function(exitCode) {
      root.lastChecked = Date.now()
      if (exitCode === 0) {
        root.apply(fetchOut.text)
      } else {
        root.authState = "error"
        root.errorText = root.clip((fetchErr.text || "").trim().split("\n")[0] || ("gh failed with exit code " + exitCode), 160)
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

  // Opening the card shows the last result and checks nothing, so it costs no
  // GitHub API calls (the search API allows 30 requests a minute, and a check
  // makes four of them plus one core API call). GitHub is asked only by the timer
  // and a right click. Only while gh is
  // not logged in (or the last check failed) does opening the card check again,
  // to pick up a login.
  onPopupOpenChanged: if (popupOpen && authState !== "in") refresh()

  // The theme's green, read from its colors.toml (the shell itself keeps only red
  // and yellow). Re-read when the theme changes; GitHub green until it loads.
  property color good: "#3fb950"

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

  readonly property string githubGlyph: "\u{F02A4}" // md-github

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.githubGlyph
    labelText: root.authState === "in" && root.myPrTotal > 0 ? Commons.I18n.formatNumber(root.myPrTotal) : ""
    dimmed: root.authState === "out" || root.authState === "error"
    tooltipText: root.authState === "out" ? "GitHub: gh is not logged in"
      : root.authState === "error" ? "GitHub: " + root.errorText
      : root.authState === "in" ? "GitHub: " + root.myPrTotal + root.plural(root.myPrTotal, " pull request", " pull requests") + " assigned to you"
      : "GitHub"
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
    contentWidth: popup.fittedContentWidth(Style.space(440))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Card {
      id: card
      width: parent.width
      widget: root
    }
  }
}
