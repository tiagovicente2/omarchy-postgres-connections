import QtQuick
import qs.Commons
import qs.Ui
import "Model.js" as Model

Column {
  id: root

  property color foreground: "white"
  property string fontFamily: ""
  property var connections: []

  signal addRequested()
  signal editRequested(string connectionId)
  signal closed()

  width: parent ? parent.width : implicitWidth
  spacing: Style.space(12)

  Item {
    width: parent.width
    implicitHeight: Math.max(header.implicitHeight, doneButton.implicitHeight)

    Column {
      id: header
      anchors.left: parent.left
      anchors.right: doneButton.left
      anchors.rightMargin: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)

      Text {
        width: parent.width
        text: "PostgreSQL settings"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.title
        font.bold: true
        elide: Text.ElideRight
      }
      Text {
        width: parent.width
        text: "CONNECTIONS · Ready connections appear in the bar panel."
        color: Qt.darker(root.foreground, 1.55)
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }

    SmallButton {
      id: doneButton
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      label: "Done"
      onClicked: root.closed()
    }
  }

  SmallButton {
    width: parent.width
    label: "+ Add connection"
    onClicked: root.addRequested()
  }

  Text {
    visible: root.connections.length === 0
    width: parent.width
    topPadding: Style.space(16)
    bottomPadding: Style.space(16)
    text: "No saved connections."
    horizontalAlignment: Text.AlignHCenter
    color: Qt.darker(root.foreground, 1.55)
    font.family: root.fontFamily
    font.pixelSize: Style.font.body
  }

  Repeater {
    model: root.connections
    delegate: Rectangle {
      required property var modelData
      width: parent.width
      implicitHeight: savedLabels.implicitHeight + Style.space(14)
      radius: Style.cornerRadius
      color: savedHover.hovered
        ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.1)
        : "transparent"
      border.width: Style.spacing.hairline
      border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)

      HoverHandler { id: savedHover }
      TapHandler { onTapped: root.editRequested(modelData.id) }

      Column {
        id: savedLabels
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(7)
        spacing: Style.space(2)
        Text {
          width: parent.width
          text: Model.connectionLabel(modelData)
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          text: Model.connectionDetail(modelData) + (modelData.enabled ? " · ready" : " · off")
          color: Qt.darker(root.foreground, 1.55)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }
    }
  }

  component SmallButton: Rectangle {
    id: button
    property string label: ""
    signal clicked()

    implicitWidth: buttonText.implicitWidth + Style.space(18)
    implicitHeight: buttonText.implicitHeight + Style.space(10)
    radius: Style.cornerRadius
    color: buttonHover.hovered
      ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)
      : "transparent"
    border.width: Style.spacing.hairline
    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.35)

    HoverHandler { id: buttonHover }
    TapHandler { onTapped: button.clicked() }
    Text {
      id: buttonText
      anchors.centerIn: parent
      text: button.label
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }
  }
}
