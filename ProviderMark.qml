import QtQuick

Item {
  id: mark

  required property string provider
  property int size: 16
  readonly property var icons: ({
    gemini: "gemini", anthropic: "claude", openai: "openai",
    xai: "grok", qwen: "qwen", opencode: "opencode"
  })

  width: size
  height: size

  Rectangle {
    anchors.fill: parent
    radius: width / 4
    color: "#f4f4f4"
  }

  Image {
    anchors.fill: parent
    anchors.margins: 2
    source: mark.icons[mark.provider]
      ? Qt.resolvedUrl("brand/providers/" + mark.icons[mark.provider] + ".svg") : ""
    fillMode: Image.PreserveAspectFit
    sourceSize.width: mark.size * 2
    sourceSize.height: mark.size * 2
  }

  Text {
    visible: !mark.icons[mark.provider]
    anchors.centerIn: parent
    text: mark.provider === "local" ? "⌂" : "◇"
    color: "#171717"
    font.pixelSize: mark.size * 0.82
  }
}
