pragma ComponentBehavior: Bound
import QtQuick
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

  property real netRate: 0
  property real netLastBytes: -1
  property real netLastTime: 0
  property real vramUsed: 0   // MiB
  property real vramTotal: 0
  property real ramUsed: 0    // KiB
  property real ramTotal: 0

  readonly property color fg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color hot: root.bar ? root.bar.urgent : Commons.Color.urgent

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function formatRate(b) {
    if (b < 1e6) return Commons.I18n.formatNumber(b / 1e3, 0) + " " + strings.t("unit.kb")
    if (b < 1e9) return Commons.I18n.formatNumber(b / 1e6, 1) + " " + strings.t("unit.mb")
    return Commons.I18n.formatNumber(b / 1e9, 2) + " " + strings.t("unit.gb")
  }
  function pct(f) { return Commons.I18n.formatNumber(Math.round(f * 100), 0) + "%" }
  function gib(v, perGib) { return Commons.I18n.formatNumber(v / perGib, 1) }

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

  function parseMem(text) {
    var total = text.match(/MemTotal:\s+(\d+)/)
    var avail = text.match(/MemAvailable:\s+(\d+)/)
    if (!total || !avail) return
    root.ramTotal = Number(total[1])
    root.ramUsed = root.ramTotal - Number(avail[1])
  }

  FileView { id: netFile; path: "/proc/net/dev"; printErrors: false; onLoaded: root.parseNet(text()) }
  FileView { id: memFile; path: "/proc/meminfo"; printErrors: false; onLoaded: root.parseMem(text()) }

  Timer {
    interval: root.intervalMs
    running: root.sampling
    repeat: true
    triggeredOnStart: true
    onTriggered: { netFile.reload(); memFile.reload() }
  }
  // A paused gap would read as one slow sample; start the rate over instead.
  onSamplingChanged: { netLastBytes = -1; netRate = 0 }

  // One long-lived nvidia-smi looping itself is far cheaper than spawning it per sample.
  Process {
    running: root.sampling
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
    columns: root.vertical ? 1 : 3
    columnSpacing: Style.space(10)
    rowSpacing: Style.space(8)
    verticalItemAlignment: Grid.AlignVCenter

    Segment {
      label: "NET"
      fraction: root.netRate <= 1e4 ? 0 : Math.log(root.netRate / 1e4) / Math.log(root.netMax / 1e4)
    }
    Segment {
      visible: root.vramTotal > 0
      label: "GPU"
      fraction: root.vramTotal > 0 ? root.vramUsed / root.vramTotal : 0
    }
    Segment {
      label: "RAM"
      fraction: root.ramTotal > 0 ? root.ramUsed / root.ramTotal : 0
    }
  }

  // Invisible label: the button only lends the bar's hover tooltip and click handling.
  WidgetButton {
    anchors.fill: parent
    bar: root.bar
    text: " "
    labelVisible: false
    pressFeedbackButtons: Qt.NoButton
    tooltipText: [
      strings.t("tooltip.net").arg(root.formatRate(root.netRate)),
      root.vramTotal > 0 ? strings.t("tooltip.vram").arg(root.gib(root.vramUsed, 1024)).arg(root.gib(root.vramTotal, 1024)).arg(root.pct(root.vramUsed / root.vramTotal)) : "",
      root.ramTotal > 0 ? strings.t("tooltip.ram").arg(root.gib(root.ramUsed, 1048576)).arg(root.gib(root.ramTotal, 1048576)).arg(root.pct(root.ramUsed / root.ramTotal)) : "",
      strings.t("tooltip.open")
    ].filter(function(s) { return s !== "" }).join("\n")
    onPressed: if (root.bar) root.bar.run("omarchy-launch-or-focus-tui btop")
  }
}
