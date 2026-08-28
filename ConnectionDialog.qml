import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Ui
import "Model.js" as Model

FocusScope {
  id: root

  property bool opened: false
  property color foreground: "white"
  property string fontFamily: ""
  property var connections: []
  property string editingId: ""
  property string formError: ""

  signal connectionsSaved(var next)
  signal closed()

  visible: opened
  focus: opened
  z: 10

  function findConnection(id) {
    for (var i = 0; i < connections.length; i++)
      if (connections[i].id === id) return connections[i]
    return null
  }

  function openFor(id) {
    editingId = id || ""
    formError = ""
    opened = true
    Qt.callLater(function() {
      var connection = editingId === "" ? {} : findConnection(editingId)
      nameField.text = connection ? String(connection.name || "") : ""
      urlField.text = connection ? String(connection.url || "") : ""
      nameField.forceActiveFocus()
    })
  }

  function closeDialog() {
    opened = false
    editingId = ""
    formError = ""
    closed()
  }

  function saveForm() {
    var raw = { name: nameField.text, url: urlField.text }
    var error = Model.validateConnection(raw)
    if (error !== "") {
      formError = error
      return
    }

    var existing = editingId === "" ? null : findConnection(editingId)
    var id = existing ? existing.id : Model.connectionId(Date.now(), Math.random())
    var connection = Model.normalizeConnection({
      id: id,
      name: raw.name,
      url: raw.url,
      enabled: existing ? existing.enabled : true
    })
    var next = []
    var replaced = false
    for (var i = 0; i < connections.length; i++) {
      if (connections[i].id === id) {
        next.push(connection)
        replaced = true
      } else {
        next.push(connections[i])
      }
    }
    if (!replaced) next.push(connection)
    connectionsSaved(next)
    closeDialog()
  }

  function removeCurrent() {
    if (editingId === "") return
    var next = []
    for (var i = 0; i < connections.length; i++)
      if (connections[i].id !== editingId) next.push(connections[i])
    connectionsSaved(next)
    closeDialog()
  }

  Keys.onEscapePressed: root.closeDialog()

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Color.background.r, Color.background.g, Color.background.b, 0.72)
    MouseArea { anchors.fill: parent; onClicked: root.closeDialog() }
  }

  Rectangle {
    id: card
    width: Math.min(parent.width - Style.space(32), Style.space(520))
    height: dialogContent.implicitHeight + Style.space(32)
    anchors.centerIn: parent
    radius: Style.cornerRadius
    color: Color.popups.background
    border.width: Math.max(1, Style.normalBorderWidth)
    border.color: Color.accent

    // Keep clicks on empty card space from dismissing the dialog, while the
    // following content stays above this handler and receives its own input.
    MouseArea { anchors.fill: parent }

    Column {
      id: dialogContent
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(16)
      spacing: Style.space(12)

      Item {
        width: parent.width
        implicitHeight: Math.max(titleBlock.implicitHeight, backButton.implicitHeight)

        Column {
          id: titleBlock
          anchors.left: parent.left
          anchors.right: backButton.left
          anchors.rightMargin: Style.space(12)
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(3)
          Text {
            width: parent.width
            text: root.editingId === "" ? "Add PostgreSQL connection" : "Edit PostgreSQL connection"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
            font.bold: true
            elide: Text.ElideRight
          }
          Text {
            width: parent.width
            text: "The URL is stored locally and may include its password."
            color: Qt.darker(root.foreground, 1.55)
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }
        DialogButton {
          id: backButton
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          label: "Back"
          onClicked: root.closeDialog()
        }
      }

      Field {
        label: "Name"
        TextField {
          id: nameField
          width: parent.width
          placeholderText: "Photo Pair production"
          foreground: root.foreground
          font.family: root.fontFamily
          onAccepted: urlField.forceActiveFocus()
        }
      }

      Field {
        label: "PostgreSQL URL"
        hint: "Example: postgresql://postgres:YOUR_PASSWORD@vps:5432/photo_pair?sslmode=require"
        TextField {
          id: urlField
          width: parent.width
          placeholderText: "postgresql://user@host:5432/database"
          foreground: root.foreground
          font.family: root.fontFamily
          selectByMouse: true
          onAccepted: root.saveForm()
        }
      }

      Text {
        visible: root.formError !== ""
        width: parent.width
        text: root.formError
        color: Color.urgent
        font.family: root.fontFamily
        font.pixelSize: Style.font.caption
        wrapMode: Text.WordWrap
      }

      Row {
        width: parent.width
        spacing: Style.space(8)
        DialogButton {
          width: root.editingId === "" ? parent.width : (parent.width - parent.spacing) / 2
          label: root.editingId === "" ? "Save connection" : "Save changes"
          onClicked: root.saveForm()
        }
        DialogButton {
          visible: root.editingId !== ""
          width: visible ? (parent.width - parent.spacing) / 2 : 0
          label: "Remove"
          destructive: true
          onClicked: root.removeCurrent()
        }
      }
    }
  }

  component Field: Column {
    width: parent ? parent.width : implicitWidth
    property string label: ""
    property string hint: ""
    spacing: Style.space(4)

    Text {
      width: parent.width
      text: parent.label
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }
    Text {
      visible: parent.hint !== ""
      width: parent.width
      text: parent.hint
      color: Qt.darker(root.foreground, 1.6)
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      wrapMode: Text.WrapAnywhere
    }
  }

  component DialogButton: Rectangle {
    id: button
    property string label: ""
    property bool destructive: false
    signal clicked()

    implicitWidth: buttonText.implicitWidth + Style.space(18)
    implicitHeight: buttonText.implicitHeight + Style.space(10)
    radius: Style.cornerRadius
    color: buttonHover.hovered
      ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)
      : "transparent"
    border.width: Style.spacing.hairline
    border.color: button.destructive ? Color.urgent : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.45)

    HoverHandler { id: buttonHover }
    TapHandler { onTapped: button.clicked() }
    Text {
      id: buttonText
      anchors.centerIn: parent
      text: button.label
      color: button.destructive ? Color.urgent : root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }
  }
}
