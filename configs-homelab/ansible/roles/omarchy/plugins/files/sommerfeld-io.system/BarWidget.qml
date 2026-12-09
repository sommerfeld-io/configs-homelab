import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar widget: CPU and memory usage, load average and uptime of this machine, the
// header of htop without its process list. Everything is read from /proc, no
// process is started. The bar shows the CPU icon and the total CPU usage; a left
// click opens a card with a meter
// per core, memory and swap, the load average and the uptime.
// Managed by Ansible (role omarchy/plugins).
BarWidget {
  id: root
  moduleName: "sommerfeld-io.system"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Sampled more often while the card is open, so its meters move like htop's.
  readonly property int barIntervalMs: 3000
  readonly property int cardIntervalMs: 1500
  readonly property real alarmPercent: 90

  property string hostname: ""
  property real cpuTotal: 0           // percent, all cores
  property var cores: []              // percent per core
  property real memTotal: 0           // KiB
  property real memUsed: 0            // KiB, without free memory, buffers and cache
  property real memCache: 0           // KiB, buffers and cache
  property real swapTotal: 0          // KiB
  property real swapUsed: 0           // KiB
  property real load1: 0
  property real load5: 0
  property real load15: 0
  property int tasksRunning: 0
  property int tasksTotal: 0
  property real uptimeSeconds: 0

  readonly property real memPercent: memTotal > 0 ? memUsed / memTotal * 100 : 0

  // The previous /proc/stat reading per cpu line ("cpu", "cpu0", ...), as
  // { busy, total } jiffies; usage is the change between two readings.
  property var previous: ({})

  property bool popupOpen: false

  function close() { popupOpen = false }

  function sample() {
    statFile.reload()
    memFile.reload()
    loadFile.reload()
    uptimeFile.reload()
  }

  function parseStat(text) {
    const lines = String(text || "").split("\n")
    const next = {}
    const coreValues = []
    let total = root.cpuTotal
    for (let i = 0; i < lines.length; i++) {
      const parts = lines[i].trim().split(/\s+/)
      if (!/^cpu\d*$/.test(parts[0])) continue
      // user nice system idle iowait irq softirq steal
      const v = parts.slice(1, 9).map(Number)
      if (v.length < 8 || v.some(function(n) { return !Number.isFinite(n) })) continue
      const all = v.reduce(function(a, b) { return a + b }, 0)
      const idle = v[3] + v[4]
      const reading = { busy: all - idle, total: all }
      next[parts[0]] = reading
      const before = root.previous[parts[0]]
      const dTotal = before ? reading.total - before.total : 0
      const pct = dTotal > 0 ? Math.max(0, Math.min(100, (reading.busy - before.busy) / dTotal * 100)) : 0
      if (parts[0] === "cpu") total = pct
      else coreValues.push(pct)
    }
    root.previous = next
    root.cpuTotal = total
    root.cores = coreValues
  }

  function parseMem(text) {
    const m = {}
    String(text || "").split("\n").forEach(function(line) {
      const match = line.match(/^(\w+(?:\(\w+\))?):\s+(\d+)/)
      if (match) m[match[1]] = Number(match[2])
    })
    if (!m.MemTotal) return
    // Cache is Cached + SReclaimable - Shmem (htop's cache segment), and "used"
    // is what is left without free memory, buffers and that cache, so shared
    // memory (tmpfs) counts as used. This is not `free`'s "used" (total minus
    // available).
    const cache = (m.Cached || 0) + (m.SReclaimable || 0) - (m.Shmem || 0)
    const buffers = m.Buffers || 0
    root.memTotal = m.MemTotal
    root.memCache = Math.max(0, buffers + cache)
    root.memUsed = Math.max(0, m.MemTotal - (m.MemFree || 0) - buffers - cache)
    root.swapTotal = m.SwapTotal || 0
    root.swapUsed = Math.max(0, (m.SwapTotal || 0) - (m.SwapFree || 0) - (m.SwapCached || 0))
  }

  function parseLoad(text) {
    // "1.69 1.70 1.63 1/1745 414546"
    const parts = String(text || "").trim().split(/\s+/)
    if (parts.length < 4) return
    root.load1 = Number(parts[0]) || 0
    root.load5 = Number(parts[1]) || 0
    root.load15 = Number(parts[2]) || 0
    const tasks = parts[3].split("/")
    root.tasksRunning = Number(tasks[0]) || 0
    root.tasksTotal = Number(tasks[1]) || 0
  }

  function parseUptime(text) {
    const seconds = Number(String(text || "").trim().split(/\s+/)[0])
    if (Number.isFinite(seconds)) root.uptimeSeconds = seconds
  }

  // "2 days, 04:14:22" or "04:14:22", as htop writes it.
  function formatUptime(seconds) {
    const s = Math.floor(seconds)
    const days = Math.floor(s / 86400)
    const pad = function(n) { return n < 10 ? "0" + n : String(n) }
    const clock = pad(Math.floor(s % 86400 / 3600)) + ":" + pad(Math.floor(s % 3600 / 60)) + ":" + pad(s % 60)
    return days > 0 ? days + (days === 1 ? " day, " : " days, ") + clock : clock
  }

  // KiB to "12.4G" / "512M", as htop writes sizes.
  function formatKib(kib) {
    if (kib >= 1048576) return (kib / 1048576).toFixed(1) + "G"
    if (kib >= 1024) return Math.round(kib / 1024) + "M"
    return Math.round(kib) + "K"
  }

  FileView { id: statFile; path: "/proc/stat"; printErrors: false; onLoaded: root.parseStat(text()) }
  FileView { id: memFile; path: "/proc/meminfo"; printErrors: false; onLoaded: root.parseMem(text()) }
  FileView { id: loadFile; path: "/proc/loadavg"; printErrors: false; onLoaded: root.parseLoad(text()) }
  FileView { id: uptimeFile; path: "/proc/uptime"; printErrors: false; onLoaded: root.parseUptime(text()) }
  FileView {
    path: "/proc/sys/kernel/hostname"
    printErrors: false
    onLoaded: root.hostname = String(text() || "").trim().slice(0, 64)
  }

  Timer {
    interval: root.popupOpen ? root.cardIntervalMs : root.barIntervalMs
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.sample()
  }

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

  // Green below 70%, yellow below 90%, red from there.
  function levelColor(percent) {
    return percent >= root.alarmPercent ? root.bad : percent >= 70 ? root.caution : root.good
  }

  readonly property string cpuGlyph: "\u{F0EE0}" // md-cpu_64_bit

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // The icon is drawn here and the percentage is never `active`, so both keep the
    // bar's text color whatever the state.
    iconComponent: Component {
      Text {
        textFormat: Text.PlainText
        text: root.cpuGlyph
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
      }
    }
    labelText: Math.round(root.cpuTotal) + "%"
    tooltipText: "CPU " + Math.round(root.cpuTotal) + "%, memory " + Math.round(root.memPercent) + "%, load "
      + root.load1.toFixed(2) + ", up " + root.formatUptime(root.uptimeSeconds)
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.sample()
      else root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(520))
    contentHeight: popup.fittedContentHeight(card.implicitHeight)

    Card {
      id: card
      width: parent.width
      widget: root
    }
  }
}
