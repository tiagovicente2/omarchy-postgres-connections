import QtQuick
import QtQuick.Controls
import QtQuick.Controls as QQC
import Quickshell.Io
import qs.Commons
import qs.Ui
import qs.Ui as Ui
import "Model.js" as Model

FocusScope {
  id: root

  property bool opened: false
  property color foreground: "white"
  property string fontFamily: ""
  property var connections: []
  property string editingId: ""
  property string editorMode: "params"
  property bool passwordVisible: false
  property string formError: ""
  property string testState: ""
  property string testDetail: ""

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

  function paramsInput() {
    return {
      host: hostField.text,
      port: portField.text,
      user: userField.text,
      password: passwordField.text,
      database: databaseField.text,
      sslmode: sslModeField.value,
      sslkey: sslKeyField.text,
      sslcert: sslCertField.text,
      sslrootcert: sslRootCertField.text
    }
  }

  function currentUrl() {
    return editorMode === "params" ? Model.buildUrl(paramsInput()) : urlField.text
  }

  function fillParams(url) {
    var params = Model.connectionParams(url)
    hostField.text = params.host
    portField.text = params.port
    userField.text = params.user
    passwordField.text = params.password
    databaseField.text = params.database
    sslModeField.value = params.sslmode
    sslKeyField.text = params.sslkey
    sslCertField.text = params.sslcert
    sslRootCertField.text = params.sslrootcert
  }

  function openFor(id) {
    editingId = id || ""
    editorMode = "params"
    formError = ""
    testState = ""
    testDetail = ""
    opened = true
    Qt.callLater(function() {
      var connection = editingId === "" ? {} : findConnection(editingId)
      var url = connection ? String(connection.url || "") : ""
      nameField.text = connection ? String(connection.name || "") : ""
      urlField.text = url
      fillParams(url)
      nameField.forceActiveFocus()
    })
  }

  function switchMode(mode) {
    if (mode === editorMode) return
    if (mode === "url") urlField.text = Model.buildUrl(paramsInput())
    else fillParams(urlField.text)
    editorMode = mode
    formError = ""
    testState = ""
    testDetail = ""
  }

  function closeDialog() {
    opened = false
    editingId = ""
    formError = ""
    testState = ""
    testDetail = ""
    closed()
  }

  function draft() {
    return { name: nameField.text, url: currentUrl() }
  }

  function saveForm() {
    var raw = draft()
    var error = Model.validateConnection(raw)
    if (error !== "") {
      formError = error
      return
    }
    var existing = editingId === "" ? null : findConnection(editingId)
    var id = existing ? existing.id : Model.connectionId(Date.now(), Math.random())
    var connection = Model.normalizeConnection({ id: id, name: raw.name, url: raw.url, enabled: existing ? existing.enabled : true })
    var next = []
    var replaced = false
    for (var i = 0; i < connections.length; i++) {
      if (connections[i].id === id) { next.push(connection); replaced = true }
      else next.push(connections[i])
    }
    if (!replaced) next.push(connection)
    connectionsSaved(next)
    closeDialog()
  }

  function testConnection() {
    if (testProcess.running) return
    var raw = draft()
    var error = Model.validateConnection(raw)
    if (error !== "") { formError = error; return }
    formError = ""
    testState = "testing"
    testDetail = "Testing connection…"
    testProcess.command = ["psql", "--no-password", "--no-psqlrc", "--set", "ON_ERROR_STOP=1", "--command", "SELECT 1;", raw.url]
    testProcess.running = true
  }

  Process {
    id: testProcess
    running: false
    stdout: StdioCollector { id: testStdout; waitForEnd: true }
    stderr: StdioCollector { id: testStderr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.testState = "success"
        root.testDetail = "Connection successful"
      } else {
        root.testState = "failure"
        root.testDetail = testStderr.text.trim() || testStdout.text.trim() || "Connection failed"
      }
    }
  }

  Keys.onEscapePressed: root.closeDialog()

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Color.background.r, Color.background.g, Color.background.b, 0.72)
    MouseArea { anchors.fill: parent; onClicked: root.closeDialog() }
  }

  Rectangle {
    id: card
    width: Math.min(parent.width - Style.space(32), Style.space(620))
    height: Math.min(parent.height - Style.space(32), dialogContent.implicitHeight + Style.space(32))
    anchors.centerIn: parent
    radius: Style.cornerRadius
    color: Color.popups.background
    border.width: Math.max(1, Style.normalBorderWidth)
    border.color: Color.accent

    MouseArea { anchors.fill: parent }

    ScrollView {
      id: dialogScroll
      anchors.fill: parent
      anchors.margins: Style.space(16)
      contentWidth: availableWidth
      ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
      ScrollBar.vertical.policy: ScrollBar.AsNeeded

      Column {
        id: dialogContent
        width: dialogScroll.availableWidth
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
              text: "Connection details are stored locally."
              color: Qt.darker(root.foreground, 1.55)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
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
          Ui.TextField {
            id: nameField
            width: parent.width
            placeholderText: "Development database"
            foreground: root.foreground
            font.family: root.fontFamily
          }
        }

        Rectangle {
          width: parent.width
          implicitHeight: tabRow.implicitHeight + Style.space(8)
          radius: Style.cornerRadius
          color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.06)
          Row {
            id: tabRow
            anchors.centerIn: parent
            spacing: Style.space(3)
            TabButton { label: "Connection Params"; active: root.editorMode === "params"; onClicked: root.switchMode("params") }
            TabButton { label: "Connection URL"; active: root.editorMode === "url"; onClicked: root.switchMode("url") }
          }
        }

        Column {
          visible: root.editorMode === "params"
          width: parent.width
          spacing: Style.space(9)

          Row {
            width: parent.width
            spacing: Style.space(10)
            Field {
              width: parent.width - Style.space(80) - parent.spacing
              label: "Host"
              Ui.TextField { id: hostField; width: parent.width; placeholderText: "db.example.com"; foreground: root.foreground; font.family: root.fontFamily }
            }
            Field {
              width: Style.space(80)
              label: "Port"
              Ui.TextField { id: portField; width: parent.width; text: "5432"; foreground: root.foreground; font.family: root.fontFamily; inputMethodHints: Qt.ImhDigitsOnly }
            }
          }

          Field {
            label: "User"
            Ui.TextField { id: userField; width: parent.width; placeholderText: "postgres"; foreground: root.foreground; font.family: root.fontFamily }
          }

          Field {
            label: "Password"
            Item {
              width: parent.width
              implicitHeight: passwordField.implicitHeight
              Ui.TextField {
                id: passwordField
                anchors.left: parent.left
                anchors.right: passwordEye.left
                anchors.rightMargin: Style.space(4)
                echoMode: root.passwordVisible ? TextInput.Normal : TextInput.Password
                foreground: root.foreground
                font.family: root.fontFamily
              }
              IconButton {
                id: passwordEye
                width: passwordField.implicitHeight
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                icon: root.passwordVisible ? "󰈉" : "󰈈"
                tooltip: root.passwordVisible ? "Hide password" : "Show password"
                onClicked: root.passwordVisible = !root.passwordVisible
              }
            }
          }

          Field {
            label: "Database"
            Ui.TextField { id: databaseField; width: parent.width; placeholderText: "app"; foreground: root.foreground; font.family: root.fontFamily }
          }

          Field {
            label: "SSL mode"
            Ui.Dropdown { id: sslModeField; width: parent.width; showLabel: false; options: Model.SSL_MODES; value: "none"; foreground: root.foreground; accent: root.foreground; fontFamily: root.fontFamily }
          }

          Row {
            visible: sslModeField.value !== "none"
            width: parent.width
            spacing: Style.space(8)
            Field { width: (parent.width - parent.spacing * 2) / 3; label: "SSL key"; Ui.TextField { id: sslKeyField; width: parent.width; placeholderText: "Key path"; foreground: root.foreground; font.family: root.fontFamily } }
            Field { width: (parent.width - parent.spacing * 2) / 3; label: "SSL cert"; Ui.TextField { id: sslCertField; width: parent.width; placeholderText: "Cert path"; foreground: root.foreground; font.family: root.fontFamily } }
            Field { width: (parent.width - parent.spacing * 2) / 3; label: "SSL CA"; Ui.TextField { id: sslRootCertField; width: parent.width; placeholderText: "CA path"; foreground: root.foreground; font.family: root.fontFamily } }
          }
        }

        Column {
          visible: root.editorMode === "url"
          width: parent.width
          spacing: Style.space(4)
          Text { text: "URL"; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.caption; font.bold: true }
          StyledTextArea {
            id: urlField
            width: parent.width
            implicitHeight: Style.space(92)
            placeholderText: "postgresql://user:YOUR_PASSWORD@db.example.com:5432/app?sslmode=require"
            foreground: root.foreground
            font.family: root.fontFamily
            wrapMode: TextEdit.WrapAnywhere
            selectByMouse: true
          }
          Text { width: parent.width; text: "Tip: add sslmode=require to enable SSL."; color: Qt.darker(root.foreground, 1.55); font.family: root.fontFamily; font.pixelSize: Style.font.caption }
        }

        Text {
          visible: root.formError !== "" || root.testState !== ""
          width: parent.width
          text: root.formError !== "" ? root.formError : root.testDetail
          color: root.testState === "success" ? root.foreground : (root.testState === "failure" ? Color.urgent : root.foreground)
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WrapAnywhere
        }

        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(8)
          DialogButton { label: root.testState === "testing" ? "Testing…" : "Test connection"; enabled: !testProcess.running; onClicked: root.testConnection() }
          DialogButton { label: root.editingId === "" ? "Save connection" : "Save changes"; onClicked: root.saveForm() }
          DialogButton { visible: root.editingId !== ""; label: "Remove"; destructive: true; onClicked: root.removeCurrent() }
        }
      }
    }
  }

  component StyledTextArea: QQC.TextArea {
    id: area
    property color foreground: Color.foreground
    property color accent: Color.accent
    property color selectionTint: Style.selectionFillFor(foreground, accent)

    color: foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    selectionColor: selectionTint
    selectedTextColor: foreground
    placeholderTextColor: Qt.darker(foreground, 1.6)
    leftPadding: Style.spacing.controlPaddingX
    rightPadding: Style.spacing.controlPaddingX
    topPadding: Style.spacing.inputPaddingY
    bottomPadding: Style.spacing.inputPaddingY
    background: BorderSurface {
      readonly property bool hot: area.activeFocus || area.hovered
      color: Style.controlFill(area.activeFocus, hot, area.foreground, area.accent)
      borderSpec: Border.controlSpec(area.activeFocus ? "focus" : (hot ? "hover-cursor" : "normal"), area.foreground, area.accent)
      radius: Style.cornerRadius
    }
  }

  component Field: Column {
    width: parent ? parent.width : implicitWidth
    property string label: ""
    spacing: Style.space(4)
    Text { width: parent.width; text: parent.label; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.caption; font.bold: true }
  }

  component TabButton: Rectangle {
    id: tab
    property string label: ""
    property bool active: false
    signal clicked()
    implicitWidth: tabText.implicitWidth + Style.space(20)
    implicitHeight: tabText.implicitHeight + Style.space(10)
    radius: Style.cornerRadius
    color: tab.active ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14) : "transparent"
    HoverHandler { id: tabHover }
    TapHandler { onTapped: tab.clicked() }
    Text { id: tabText; anchors.centerIn: parent; text: tab.label; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.bodySmall; font.bold: tab.active }
  }

  component IconButton: Rectangle {
    id: iconButton
    property string icon: ""
    property string tooltip: ""
    signal clicked()
    implicitWidth: Style.space(28)
    implicitHeight: Style.space(28)
    radius: Style.cornerRadius
    color: eyeHover.hovered ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14) : "transparent"
    border.width: Style.spacing.hairline
    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.35)
    HoverHandler { id: eyeHover }
    TapHandler { onTapped: iconButton.clicked() }
    Text { anchors.centerIn: parent; text: iconButton.icon; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.body }
    PanelToolTip { visible: eyeHover.hovered && iconButton.tooltip !== ""; text: iconButton.tooltip; fontFamily: root.fontFamily }
  }

  component DialogButton: Rectangle {
    id: button
    property string label: ""
    property bool destructive: false
    property bool enabled: true
    signal clicked()
    implicitWidth: buttonText.implicitWidth + Style.space(18)
    implicitHeight: buttonText.implicitHeight + Style.space(10)
    radius: Style.cornerRadius
    opacity: enabled ? 1 : 0.55
    color: buttonHover.hovered && enabled ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14) : "transparent"
    border.width: Style.spacing.hairline
    border.color: button.destructive ? Color.urgent : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.45)
    HoverHandler { id: buttonHover }
    TapHandler { enabled: button.enabled; onTapped: button.clicked() }
    Text { id: buttonText; anchors.centerIn: parent; text: button.label; color: button.destructive ? Color.urgent : root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.caption; font.bold: true }
  }
}
