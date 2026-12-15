pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.mdenavac.sysload"
  implicitWidth: grid.implicitWidth + Style.space(17)
  implicitHeight: vertical ? grid.implicitHeight + Style.space(12) : barSize

  // One sample every 2 s, paused while a fullscreen window hides the bar.
  readonly property bool sampling: !root.underFullscreen
  readonly property int intervalMs: 2000
  // Gauge scale for download speed: log from 10 KB/s to this many bytes/s.
  readonly property real netMax: root.setting("netMaxBytes", 125e6)

  // Markers come from ~/.config/omarchy/sysload.conf, created with these defaults when missing.
  readonly property var allMarkers: ["NET", "CPU", "GPU", "RAM", "SSD"]
  readonly property string configPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/sysload.conf"
  readonly property string defaultConfig: "# Minimal System Load: markers shown in the bar, left to right.\n# Delete or comment out a line to hide it, reorder lines to reorder.\n# SSD takes an optional mount point (default /). Delete this file to restore defaults.\nNET\nCPU\nGPU\nRAM\nSSD /\n"
  property var markers: allMarkers
  property string ssdPath: "/"

  property real netRate: 0
  property real netLastBytes: -1
  property real netLastTime: 0
  property real cpuLoad: 0        // 0..1
  property real cpuLastBusy: -1
  property real cpuLastTotal: 0
  property real vramUsed: 0   // MiB
  property real vramTotal: 0
  // "nvidia", an amdgpu sysfs device directory, or "" when neither is found.
  property string gpuSource: ""
  readonly property bool amdGpu: gpuSource.startsWith("/")
  property real ramUsed: 0    // KiB
  property real ramTotal: 0
  property real ssdUsed: 0        // bytes
  property real ssdTotal: 0

  readonly property color fg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color hot: root.bar ? root.bar.urgent : Commons.Color.urgent

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function shows(name) { return root.markers.indexOf(name) >= 0 }

  function formatRate(b) {
    if (b < 1e6) return Commons.I18n.formatNumber(b / 1e3, 0) + " " + strings.t("unit.kb")
    if (b < 1e9) return Commons.I18n.formatNumber(b / 1e6, 1) + " " + strings.t("unit.mb")
    return Commons.I18n.formatNumber(b / 1e9, 2) + " " + strings.t("unit.gb")
  }
  function pct(f) { return Commons.I18n.formatNumber(Math.round(f * 100), 0) + "%" }
  function gib(v, perGib) { return Commons.I18n.formatNumber(v / perGib, 1) }

  function parseConfig(text) {
    const found = []
    let path = "/"
    const lines = text.split("\n")
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i].replace(/#.*/, "").trim()
      if (line === "") continue
      const parts = line.split(/\s+/)
      const name = parts[0].toUpperCase()
      // Unknown and duplicate lines are ignored.
      if (root.allMarkers.indexOf(name) < 0 || found.indexOf(name) >= 0) continue
      found.push(name)
      if (name === "SSD" && parts.length > 1 && parts[1].startsWith("/")) path = parts[1]
    }
    // A file with no valid marker shows them all, so the widget never vanishes.
    root.markers = found.length > 0 ? found : root.allMarkers
    root.ssdPath = path
  }

  // Physical traffic only: virtual links (containers, bridges, VPNs) repeat it.
  readonly property var virtualIface: /^(lo|veth|docker|br-|virbr|vnet|tailscale|tun|tap|wg|podman|cni)/

  function parseNet(text) {
    var total = 0
    var lines = text.split("\n")
    for (let i = 2; i < lines.length; i++) {
      const m = lines[i].match(/^\s*([^:\s]+):\s*(\d+)/)
      if (m && !virtualIface.test(m[1])) total += Number(m[2])
    }
    var now = Date.now()
    if (root.netLastBytes >= 0 && now > root.netLastTime && total >= root.netLastBytes)
      root.netRate = (total - root.netLastBytes) * 1000 / (now - root.netLastTime)
    root.netLastBytes = total
    root.netLastTime = now
  }

  function parseCpu(text) {
    // user nice system idle iowait irq softirq steal (guest is already inside user)
    const f = text.split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number)
    if (f.length < 8 || f.some(isNaN)) return
    const total = f.reduce(function(a, b) { return a + b }, 0)
    const busy = total - f[3] - f[4]
    if (root.cpuLastBusy >= 0 && total > root.cpuLastTotal)
      root.cpuLoad = (busy - root.cpuLastBusy) / (total - root.cpuLastTotal)
    root.cpuLastBusy = busy
    root.cpuLastTotal = total
  }

  function parseMem(text) {
    var total = text.match(/MemTotal:\s+(\d+)/)
    var avail = text.match(/MemAvailable:\s+(\d+)/)
    if (!total || !avail) return
    root.ramTotal = Number(total[1])
    root.ramUsed = root.ramTotal - Number(avail[1])
  }

  function parseDf(text) {
    const lines = text.trim().split("\n")
    if (lines.length < 2) return
    const p = lines[1].trim().split(/\s+/).map(Number)
    if (p.length < 2 || isNaN(p[0]) || !(p[1] > 0)) return
    root.ssdUsed = p[0]
    root.ssdTotal = p[1]
  }

  function fractionOf(name) {
    switch (name) {
    case "NET": return root.netRate <= 1e4 ? 0 : Math.log(root.netRate / 1e4) / Math.log(root.netMax / 1e4)
    case "CPU": return root.cpuLoad
    case "GPU": return root.vramTotal > 0 ? root.vramUsed / root.vramTotal : 0
    case "RAM": return root.ramTotal > 0 ? root.ramUsed / root.ramTotal : 0
    case "SSD": return root.ssdTotal > 0 ? root.ssdUsed / root.ssdTotal : 0
    }
    return 0
  }

  function tooltipLine(name) {
    switch (name) {
    case "NET": return strings.t("tooltip.net").arg(root.formatRate(root.netRate))
    case "CPU": return strings.t("tooltip.cpu").arg(root.pct(root.cpuLoad))
    case "GPU": return root.vramTotal > 0 ? strings.t("tooltip.vram").arg(root.gib(root.vramUsed, 1024)).arg(root.gib(root.vramTotal, 1024)).arg(root.pct(root.vramUsed / root.vramTotal)) : ""
    case "RAM": return root.ramTotal > 0 ? strings.t("tooltip.ram").arg(root.gib(root.ramUsed, 1048576)).arg(root.gib(root.ramTotal, 1048576)).arg(root.pct(root.ramUsed / root.ramTotal)) : ""
    case "SSD": return root.ssdTotal > 0 ? strings.t("tooltip.ssd").arg(root.gib(root.ssdUsed, 1073741824)).arg(root.gib(root.ssdTotal, 1073741824)).arg(root.pct(root.ssdUsed / root.ssdTotal)) : ""
    }
    return ""
  }

  // Lives outside the plugin folder: `omarchy plugin update` fast-forwards the checkout, and a local edit would block it.
  FileView {
    id: configFile
    path: root.configPath
    watchChanges: true
    printErrors: false
    onLoaded: root.parseConfig(text())
    onFileChanged: reload()
    onLoadFailed: function(error) {
      // Create the file only when it's missing; never write over an unreadable one.
      if (error === FileViewError.FileNotFound) setText(root.defaultConfig)
      root.parseConfig(root.defaultConfig)
    }
  }

  FileView { id: netFile; path: "/proc/net/dev"; printErrors: false; onLoaded: root.parseNet(text()) }
  FileView { id: memFile; path: "/proc/meminfo"; printErrors: false; onLoaded: root.parseMem(text()) }
  FileView { id: statFile; path: "/proc/stat"; printErrors: false; onLoaded: root.parseCpu(text()) }

  // AMD: the kernel reports VRAM in bytes; total never changes, so it is read once.
  function bytesToMib(text) { const n = Number(text.trim()); return isFinite(n) && n >= 0 ? n / 1048576 : -1 }
  FileView {
    id: vramTotalFile
    path: root.amdGpu ? root.gpuSource + "/mem_info_vram_total" : ""
    printErrors: false
    onLoaded: { const v = root.bytesToMib(text()); if (v > 0) root.vramTotal = v }
  }
  FileView {
    id: vramUsedFile
    path: root.amdGpu ? root.gpuSource + "/mem_info_vram_used" : ""
    printErrors: false
    onLoaded: { const v = root.bytesToMib(text()); if (v >= 0) root.vramUsed = v }
  }

  // Pick the GPU once: nvidia-smi when installed, else the first amdgpu card.
  // shortcut: first amdgpu card only; pick by size if multi-AMD-GPU users ask.
  Process {
    id: gpuDetect
    command: ["sh", "-c", "command -v nvidia-smi >/dev/null && { echo nvidia; exit; }; for f in /sys/class/drm/card[0-9]*/device/mem_info_vram_total; do [ -r \"$f\" ] && { echo \"${f%/*}\"; exit; }; done"]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.gpuSource = text.trim() }
  }
  Component.onCompleted: gpuDetect.running = true

  Timer {
    interval: root.intervalMs
    running: root.sampling
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (root.shows("NET")) netFile.reload()
      if (root.shows("RAM")) memFile.reload()
      if (root.shows("CPU")) statFile.reload()
      if (root.shows("GPU") && root.amdGpu) vramUsedFile.reload()
    }
  }
  // A paused gap would read as one slow sample; start the rates over instead.
  onSamplingChanged: { netLastBytes = -1; netRate = 0; cpuLastBusy = -1; cpuLoad = 0 }

  // One long-lived nvidia-smi looping itself is far cheaper than spawning it per sample.
  Process {
    running: root.sampling && root.shows("GPU") && root.gpuSource === "nvidia"
    command: ["nvidia-smi", "--query-gpu=memory.used,memory.total", "--format=csv,noheader,nounits", "-lms", String(root.intervalMs)]
    stdout: SplitParser {
      onRead: function(line) {
        var p = line.split(",")
        if (p.length < 2 || !isFinite(Number(p[0])) || !(Number(p[1]) > 0)) return
        root.vramUsed = Number(p[0])
        root.vramTotal = Number(p[1])
      }
    }
  }

  // Disk fill changes slowly: one df per minute, killed after 10 s so a hung mount can't stall it.
  Process {
    id: dfProc
    command: ["timeout", "10", "df", "-B1", "--output=used,size", "--", root.ssdPath]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.parseDf(text) }
  }
  Timer {
    interval: 60000
    running: root.sampling && root.shows("SSD")
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!dfProc.running) dfProc.running = true
  }
  onSsdPathChanged: if (root.sampling && root.shows("SSD") && !dfProc.running) dfProc.running = true

  // The word is the gauge: a dim copy, with a bright copy filling its letters from the bottom.
  component Segment: Item {
    id: seg
    property string label
    property real fraction: 0
    readonly property real level: Math.max(0, Math.min(1, fraction))
    implicitWidth: base.implicitWidth
    implicitHeight: base.implicitHeight

    Text {
      id: base
      textFormat: Text.PlainText
      text: seg.label
      color: root.fg
      opacity: 0.3
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
      font.bold: true
      font.letterSpacing: 0.5
    }
    TextMetrics { id: ink; font: base.font; text: seg.label }
    // Fill only the letters' ink, from baseline to cap height, so 10% looks like 10%.
    Item {
      readonly property real inkTop: base.baselineOffset + ink.tightBoundingRect.y
      readonly property real inkHeight: ink.tightBoundingRect.height
      y: inkTop + inkHeight * (1 - seg.level)
      width: base.width
      height: inkHeight * seg.level
      clip: true
      Text {
        y: -parent.y
        textFormat: Text.PlainText
        text: seg.label
        color: seg.level >= 0.9 ? root.hot : root.fg
        font: base.font
      }
    }
  }

  Grid {
    id: grid
    anchors.centerIn: parent
    columns: root.vertical ? 1 : Math.max(1, root.markers.length)
    columnSpacing: Style.space(10)
    rowSpacing: Style.space(8)
    verticalItemAlignment: Grid.AlignVCenter

    Repeater {
      model: root.markers
      Segment {
        required property string modelData
        visible: modelData !== "GPU" || root.vramTotal > 0
        label: modelData
        fraction: root.fractionOf(modelData)
      }
    }
  }

  // Invisible label: the button only lends the bar's hover tooltip and click handling.
  WidgetButton {
    anchors.fill: parent
    bar: root.bar
    text: " "
    labelVisible: false
    pressFeedbackButtons: Qt.NoButton
    tooltipText: root.markers.map(function(m) { return root.tooltipLine(m) })
      .filter(function(s) { return s !== "" })
      .concat([strings.t("tooltip.open")])
      .join("\n")
    onPressed: if (root.bar) root.bar.run("omarchy-launch-or-focus-tui btop")
  }
}
