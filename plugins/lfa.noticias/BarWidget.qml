import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "lfa.noticias"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string helperPath: Quickshell.env("HOME") + "/.local/share/lfa-widgets/fetch-widgets.py"
  property bool popupOpen: false
  property bool loaded: false
  property bool failed: false
  property var items: []

  function close() {
    popupOpen = false
  }

  function openLink(url) {
    var s = String(url || "").trim()
    if (!/^https?:\/\//.test(s)) return
    root.popupOpen = false
    Quickshell.execDetached(["xdg-open", s])
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Process {
    id: newsProc
    command: ["python3", root.helperPath, "news"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var d = JSON.parse(String(this.text || ""))
          if (d && d.ok && Array.isArray(d.items)) {
            root.items = d.items.slice(0, 12)
            root.loaded = true
            root.failed = false
          } else {
            root.failed = !root.loaded
          }
        } catch (e) {
          root.failed = !root.loaded
        }
      }
    }
  }

  Timer {
    interval: 15 * 60 * 1000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!newsProc.running) newsProc.running = true
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{F0395}"
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (!newsProc.running) newsProc.running = true
      } else {
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(Style.space(380))

    Column {
      anchors.fill: parent
      spacing: Style.space(8)

      Item {
        width: parent.width
        height: Math.max(heading.implicitHeight, refIcon.implicitHeight)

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
          id: refIcon
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "\u{F0450}"
          color: refMouse.containsMouse ? "#ecd6a0" : "#c8d0d8"
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle

          MouseArea {
            id: refMouse
            anchors.fill: parent
            anchors.margins: -Style.space(4)
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (!newsProc.running) newsProc.running = true
          }
        }
      }

      Text {
        visible: root.items.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: root.failed ? strings.t("error") : strings.t("loading")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      ListView {
        visible: root.items.length > 0
        width: parent.width
        height: parent.height - heading.implicitHeight - Style.space(12)
        clip: true
        spacing: Style.space(6)
        model: root.items

        delegate: Rectangle {
          required property var modelData
          width: ListView.view.width
          height: rowCol.implicitHeight + Style.space(10)
          radius: Style.space(6)
          color: itemMouse.containsMouse ? "#553c464f" : "transparent"

          Column {
            id: rowCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(6)
            anchors.rightMargin: Style.space(6)
            spacing: Style.space(2)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: String(modelData.title || "")
              color: Commons.Color.popups.text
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
              color: "#d1b57b"
              font.family: Style.font.family
              font.pixelSize: Math.max(10, Style.font.body - 2)
              elide: Text.ElideRight
            }
          }

          MouseArea {
            id: itemMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openLink(modelData.link)
          }
        }
      }
    }
  }
}
