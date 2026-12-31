import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "lfa.menu"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function press(mouseButton) {
    if (!root.bar) return
    if (mouseButton === Qt.RightButton) {
      root.bar.run("xdg-terminal-exec")
    } else if (!root.bar.shell || typeof root.bar.shell.toggle !== "function" || !root.bar.shell.toggle("omarchy.menu", JSON.stringify({ menu: "root" }))) {
      root.bar.run("omarchy-shell shell toggle omarchy.menu '{\"menu\":\"root\"}'")
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: ""
    labelVisible: false
    hasVisualContent: true
    fixedWidth: vertical ? -1 : Style.bar.iconSlot + Style.space(6)
    fixedHeight: vertical ? Style.bar.iconSlot + Style.space(6) : -1
    tooltipText: strings.t("tooltip")
    onPressed: function(mouseButton) { root.press(mouseButton) }

    Image {
      anchors.centerIn: parent
      width: Math.min(parent.width - Style.space(4), parent.height - Style.space(2), Style.space(24))
      height: width
      source: Qt.resolvedUrl("lfa-boton.png")
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
      scale: button.pressScale
    }
  }
}
