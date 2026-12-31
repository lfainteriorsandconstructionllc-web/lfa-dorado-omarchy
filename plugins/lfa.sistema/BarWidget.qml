import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "lfa.sistema"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property int cpuPct: 0
  property int ramPct: 0
  property int diskPct: 0
  property int tempC: 0
  property string ramDetail: ""
  property string diskDetail: ""
  property bool popupOpen: false

  function close() {
    popupOpen = false
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: probe
    command: [
      "python3", "-c",
      "import os,shutil,time; " +
      "r=lambda:(lambda p:(sum(p)-p[3]-p[4],sum(p)))(list(map(int,open('/proc/stat').readline().split()[1:8]))); " +
      "a1,t1=r(); time.sleep(0.15); a2,t2=r(); cpu=min(100,max(0,round(100*(a2-a1)/max(1,t2-t1)))); " +
      "mi={l.split(':')[0]:int(l.split(':')[1].split()[0]) for l in open('/proc/meminfo') if ':' in l}; " +
      "mt=mi['MemTotal']; mu=mt-mi.get('MemAvailable',mi['MemFree']); ram=min(100,max(0,round(100*mu/max(1,mt)))); " +
      "du=shutil.disk_usage('/'); disk=min(100,max(0,round(100*du.used/max(1,du.total)))); " +
      "ts=[int(open(f'/sys/class/thermal/thermal_zone{i}/temp').read().strip())//1000 for i in range(12) if os.path.exists(f'/sys/class/thermal/thermal_zone{i}/temp')]; " +
      "ts=[v for v in ts if 15<v<115]; temp=max(ts) if ts else 0; " +
      "print(f'{cpu}|{ram}|{disk}|{temp}|{mu/1048576:.1f}/{mt/1048576:.1f} GB|{du.used/1073741824:.0f}/{du.total/1073741824:.0f} GB')"
    ]
    stdout: SplitParser {
      onRead: function(line) {
        var parts = String(line || "").trim().split("|")
        if (parts.length < 6) return
        root.cpuPct = Math.max(0, Math.min(100, parseInt(parts[0], 10) || 0))
        root.ramPct = Math.max(0, Math.min(100, parseInt(parts[1], 10) || 0))
        root.diskPct = Math.max(0, Math.min(100, parseInt(parts[2], 10) || 0))
        root.tempC = Math.max(0, Math.min(120, parseInt(parts[3], 10) || 0))
        root.ramDetail = String(parts[4] || "").slice(0, 24)
        root.diskDetail = String(parts[5] || "").slice(0, 24)
      }
    }
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (!probe.running) probe.running = true
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: vertical
      ? (Commons.I18n.formatNumber(root.cpuPct) + "%")
      : ("\u{F035B} " + Commons.I18n.formatNumber(root.cpuPct) + "% · " + Commons.I18n.formatNumber(root.ramPct) + "%")
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (!probe.running) probe.running = true
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  component MetricBar: Column {
    id: barItem
    property string label: ""
    property string valueText: ""
    property real ratio: 0
    property color barColor: "#d1b57b"

    width: parent.width
    spacing: Style.space(4)

    Item {
      width: parent.width
      height: Math.max(lbl.implicitHeight, val.implicitHeight)

      Text {
        id: lbl
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: barItem.label
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.weight: Font.Medium
      }

      Text {
        id: val
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: barItem.valueText
        color: "#c8d0d8"
        font.family: Style.font.family
        font.pixelSize: Math.max(10, Style.font.body - 1)
      }
    }

    Rectangle {
      width: parent.width
      height: Style.space(8)
      radius: Style.space(4)
      color: "#2a333c"

      Rectangle {
        width: Math.max(Style.space(4), parent.width * Math.min(1, Math.max(0, barItem.ratio)))
        height: parent.height
        radius: parent.radius
        color: barItem.barColor

        Behavior on width {
          NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic }
        }
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(260))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Item {
        width: parent.width
        height: Math.max(heading.implicitHeight, tempBadge.implicitHeight)

        Text {
          id: heading
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: strings.t("title")
          color: "#d1b57b"
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Text {
          id: tempBadge
          visible: root.tempC > 0
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(root.tempC) + " °C"
          color: "#ecd6a0"
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }
      }

      MetricBar {
        label: strings.t("cpu")
        valueText: Commons.I18n.formatNumber(root.cpuPct) + "%"
        ratio: root.cpuPct / 100.0
        barColor: "#d1b57b"
      }

      MetricBar {
        label: strings.t("memory")
        valueText: root.ramDetail
          ? (Commons.I18n.formatNumber(root.ramPct) + "% · " + root.ramDetail)
          : (Commons.I18n.formatNumber(root.ramPct) + "%")
        ratio: root.ramPct / 100.0
        barColor: "#d68c64"
      }

      MetricBar {
        label: strings.t("disk")
        valueText: root.diskDetail
          ? (Commons.I18n.formatNumber(root.diskPct) + "% · " + root.diskDetail)
          : (Commons.I18n.formatNumber(root.diskPct) + "%")
        ratio: root.diskPct / 100.0
        barColor: "#a0aa64"
      }

      MetricBar {
        visible: root.tempC > 0
        label: strings.t("temperature")
        valueText: Commons.I18n.formatNumber(root.tempC) + " °C"
        ratio: Math.min(1.0, root.tempC / 100.0)
        barColor: "#ecd6a0"
      }
    }
  }
}
