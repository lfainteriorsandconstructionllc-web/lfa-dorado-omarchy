import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Original LFA AI OS right-side desktop widget column:
//   1. Clima (New York, NY — Open-Meteo)
//   2. Sistema (org.lfa.sistema — CPU/Memoria/Disco/Temperatura bars)
//   3. Últimas noticias (org.lfa.noticias — Google News RSS es-419)
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string helperPath: Quickshell.env("HOME") + "/.local/share/lfa-widgets/fetch-widgets.py"
  readonly property color gold: "#d1b57b"
  readonly property color brightGold: "#ecd6a0"
  readonly property color cardBg: "#cc1e242a"
  readonly property color cardBorder: "#99d1b57b"
  readonly property color trackBg: "#2a333c"
  readonly property color textMain: "#e8e4da"
  readonly property color textMuted: "#c8d0d8"

  // System stats state
  property int cpuPct: 0
  property int ramPct: 0
  property int diskPct: 0
  property int tempC: 0
  property string ramDetail: ""
  property string diskDetail: ""

  // Weather state
  property bool weatherLoaded: false
  property bool weatherFailed: false
  property string weatherCity: "New York, NY"
  property string weatherTemp: "--"
  property string weatherTempAlt: ""
  property string weatherFeels: "--"
  property string weatherHumidity: "--"
  property string weatherWind: "--"
  property string weatherCondition: ""
  property string weatherIcon: "\u{F0595}"
  property var weatherDays: []

  // News state
  property bool newsLoaded: false
  property bool newsFailed: false
  property var newsItems: []

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function openNewsLink(url) {
    var s = String(url || "").trim()
    if (!/^https?:\/\//.test(s)) return
    Quickshell.execDetached(["xdg-open", s])
  }

  Process {
    id: statsProc
    command: ["python3", root.helperPath, "stats"]
    stdout: SplitParser {
      onRead: function(line) {
        try {
          var d = JSON.parse(String(line || ""))
          root.cpuPct = Math.max(0, Math.min(100, parseInt(d.cpu, 10) || 0))
          root.ramPct = Math.max(0, Math.min(100, parseInt(d.ram, 10) || 0))
          root.diskPct = Math.max(0, Math.min(100, parseInt(d.disk, 10) || 0))
          root.tempC = Math.max(0, Math.min(120, parseInt(d.temp, 10) || 0))
          root.ramDetail = String(d.ramDetail || "").slice(0, 28)
          root.diskDetail = String(d.diskDetail || "").slice(0, 28)
        } catch (e) {}
      }
    }
  }

  Process {
    id: weatherProc
    command: ["python3", root.helperPath, "weather"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(this.text || ""))
          if (d && d.ok) {
            root.weatherCity = String(d.city || "New York, NY").slice(0, 50)
            root.weatherTemp = String(d.temp || "--").slice(0, 12)
            root.weatherTempAlt = String(d.tempAlt || "").slice(0, 12)
            root.weatherFeels = String(d.feels || "--").slice(0, 12)
            root.weatherHumidity = String(d.humidity || "--").slice(0, 10)
            root.weatherWind = String(d.wind || "--").slice(0, 16)
            root.weatherCondition = String(d.condition || "").slice(0, 40)
            root.weatherIcon = String(d.icon || "\u{F0595}").slice(0, 4)
            root.weatherDays = Array.isArray(d.days) ? d.days.slice(0, 4) : []
            root.weatherLoaded = true
            root.weatherFailed = false
          } else {
            root.weatherFailed = !root.weatherLoaded
          }
        } catch (e) {
          root.weatherFailed = !root.weatherLoaded
        }
      }
    }
  }

  Process {
    id: newsProc
    command: ["python3", root.helperPath, "news"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(this.text || ""))
          if (d && d.ok && Array.isArray(d.items)) {
            root.newsItems = d.items.slice(0, 14)
            root.newsLoaded = true
            root.newsFailed = false
          } else {
            root.newsFailed = !root.newsLoaded
          }
        } catch (e) {
          root.newsFailed = !root.newsLoaded
        }
      }
    }
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!statsProc.running) statsProc.running = true
  }

  Timer {
    interval: 15 * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: {
      if (!weatherProc.running) weatherProc.running = true
      if (!newsProc.running) newsProc.running = true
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
        color: root.textMain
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
        color: root.textMuted
        font.family: Style.font.family
        font.pixelSize: Math.max(10, Style.font.body - 1)
      }
    }

    Rectangle {
      width: parent.width
      height: Style.space(8)
      radius: Style.space(4)
      color: root.trackBg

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

  Variants {
    model: Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []

    PanelWindow {
      id: panel
      required property var modelData

      screen: modelData
      color: "transparent"
      exclusionMode: ExclusionMode.Normal
      exclusiveZone: 0
      anchors { top: true; bottom: true; right: true }
      margins { top: Style.space(12); bottom: Style.space(16); right: Style.space(16) }
      implicitWidth: Style.space(330)
      WlrLayershell.namespace: "lfa-desktop-widgets"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      mask: Region { item: col }

      ColumnLayout {
        id: col
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: Style.space(12)

        // 1. Widget de Clima (arriba a la derecha)
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: weatherContent.implicitHeight + Style.space(28)
          radius: Style.space(12)
          color: root.cardBg
          border.color: root.cardBorder
          border.width: 1

          Column {
            id: weatherContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(14)
            spacing: Style.space(10)

            Item {
              width: parent.width
              height: Math.max(wCity.implicitHeight, wRefresh.implicitHeight)

              Text {
                id: wCity
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.weatherCity
                color: root.gold
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }

              Text {
                id: wRefresh
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "\u{F0450}"
                color: wRefreshMouse.containsMouse ? root.brightGold : root.textMuted
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle

                MouseArea {
                  id: wRefreshMouse
                  anchors.fill: parent
                  anchors.margins: -Style.space(4)
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (!weatherProc.running) weatherProc.running = true
                }
              }
            }

            RowLayout {
              width: parent.width
              spacing: Style.space(12)

              Text {
                textFormat: Text.PlainText
                text: root.weatherIcon
                color: root.gold
                font.family: Style.font.family
                font.pixelSize: Style.space(34)
              }

              Column {
                Layout.fillWidth: true
                spacing: Style.space(2)

                Row {
                  spacing: Style.space(8)
                  Text {
                    textFormat: Text.PlainText
                    text: root.weatherTemp
                    color: root.textMain
                    font.family: Style.font.family
                    font.pixelSize: Style.space(24)
                    font.bold: true
                  }
                  Text {
                    visible: root.weatherTempAlt !== ""
                    anchors.baseline: parent.children[0].baseline
                    textFormat: Text.PlainText
                    text: "(" + root.weatherTempAlt + ")"
                    color: root.textMuted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                  }
                }

                Text {
                  width: parent.width
                  textFormat: Text.PlainText
                  text: root.weatherLoaded
                    ? root.weatherCondition
                    : (root.weatherFailed ? strings.t("weatherError") : strings.t("loading"))
                  color: root.textMuted
                  font.family: Style.font.family
                  font.pixelSize: Style.font.body
                  elide: Text.ElideRight
                }
              }
            }

            RowLayout {
              visible: root.weatherLoaded
              width: parent.width
              spacing: Style.space(10)

              Text {
                textFormat: Text.PlainText
                text: strings.t("feels") + " " + root.weatherFeels
                color: root.textMuted
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.body - 1)
              }
              Text {
                textFormat: Text.PlainText
                text: "·"
                color: root.gold
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.body - 1)
              }
              Text {
                textFormat: Text.PlainText
                text: strings.t("humidity") + " " + root.weatherHumidity
                color: root.textMuted
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.body - 1)
              }
              Text {
                textFormat: Text.PlainText
                text: "·"
                color: root.gold
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.body - 1)
              }
              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.weatherWind
                color: root.textMuted
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.body - 1)
                elide: Text.ElideRight
              }
            }

            RowLayout {
              visible: root.weatherDays.length > 0
              width: parent.width
              spacing: Style.space(6)

              Repeater {
                model: root.weatherDays
                Rectangle {
                  required property var modelData
                  Layout.fillWidth: true
                  implicitHeight: dayCol.implicitHeight + Style.space(10)
                  radius: Style.space(8)
                  color: "#44282f36"

                  Column {
                    id: dayCol
                    anchors.centerIn: parent
                    spacing: Style.space(2)

                    Text {
                      anchors.horizontalCenter: parent.horizontalCenter
                      textFormat: Text.PlainText
                      text: String(modelData.day || "")
                      color: root.gold
                      font.family: Style.font.family
                      font.pixelSize: Math.max(10, Style.font.body - 1)
                      font.bold: true
                    }
                    Text {
                      anchors.horizontalCenter: parent.horizontalCenter
                      textFormat: Text.PlainText
                      text: String(modelData.icon || "")
                      color: root.textMain
                      font.family: Style.font.family
                      font.pixelSize: Style.font.subtitle
                    }
                    Text {
                      anchors.horizontalCenter: parent.horizontalCenter
                      textFormat: Text.PlainText
                      text: String(modelData.hi || "") + " / " + String(modelData.lo || "")
                      color: root.textMuted
                      font.family: Style.font.family
                      font.pixelSize: Math.max(10, Style.font.body - 2)
                    }
                  }
                }
              }
            }
          }
        }

        // 2. Monitor de Sistema nativo LFA ("Sistema" — org.lfa.sistema)
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: sysContent.implicitHeight + Style.space(28)
          radius: Style.space(12)
          color: root.cardBg
          border.color: root.cardBorder
          border.width: 1

          Column {
            id: sysContent
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(14)
            spacing: Style.space(10)

            Item {
              width: parent.width
              height: Math.max(sTitle.implicitHeight, sTemp.implicitHeight)

              Text {
                id: sTitle
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: strings.t("system")
                color: root.gold
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }

              Text {
                id: sTemp
                visible: root.tempC > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: Commons.I18n.formatNumber(root.tempC) + " °C"
                color: root.brightGold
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

        // 3. Widget de Noticias LFA ("Últimas noticias" — org.lfa.noticias)
        Rectangle {
          Layout.fillWidth: true
          Layout.fillHeight: true
          Layout.minimumHeight: Style.space(220)
          radius: Style.space(12)
          color: root.cardBg
          border.color: root.cardBorder
          border.width: 1

          ColumnLayout {
            anchors.fill: parent
            anchors.margins: Style.space(14)
            spacing: Style.space(8)

            RowLayout {
              Layout.fillWidth: true

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: strings.t("news")
                color: root.gold
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle
                font.bold: true
              }

              Text {
                textFormat: Text.PlainText
                text: "\u{F0450}"
                color: nRefreshMouse.containsMouse ? root.brightGold : root.textMuted
                font.family: Style.font.family
                font.pixelSize: Style.font.subtitle

                MouseArea {
                  id: nRefreshMouse
                  anchors.fill: parent
                  anchors.margins: -Style.space(4)
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (!newsProc.running) newsProc.running = true
                }
              }
            }

            Item {
              Layout.fillWidth: true
              Layout.fillHeight: true

              Text {
                visible: root.newsItems.length === 0
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.newsFailed ? strings.t("newsError") : strings.t("loading")
                color: root.textMuted
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              ListView {
                visible: root.newsItems.length > 0
                anchors.fill: parent
                clip: true
                spacing: Style.space(8)
                model: root.newsItems

                delegate: Rectangle {
                  required property var modelData
                  width: ListView.view.width
                  height: newsRow.implicitHeight + Style.space(10)
                  radius: Style.space(8)
                  color: newsMouse.containsMouse ? "#553c464f" : "#22282f36"

                  Column {
                    id: newsRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(8)
                    spacing: Style.space(3)

                    Text {
                      width: parent.width
                      textFormat: Text.PlainText
                      text: String(modelData.title || "")
                      color: root.textMain
                      font.family: Style.font.family
                      font.pixelSize: Style.font.body
                      font.weight: Font.DemiBold
                      wrapMode: Text.Wrap
                      maximumLineCount: 3
                      elide: Text.ElideRight
                    }

                    Text {
                      width: parent.width
                      textFormat: Text.PlainText
                      text: String(modelData.meta || "")
                      color: root.gold
                      font.family: Style.font.family
                      font.pixelSize: Math.max(10, Style.font.body - 2)
                      elide: Text.ElideRight
                    }
                  }

                  MouseArea {
                    id: newsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openNewsLink(modelData.link)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
