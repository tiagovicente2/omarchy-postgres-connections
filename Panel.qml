import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root
  moduleName: "postgres.connections"
  ipcTarget: "postgres.connections"
  manageIpc: false

  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
  readonly property string connectionsPath: configHome + "/omarchy/postgres-connections.json"
  readonly property var enabledConnections: connections.filter(function(connection) { return connection.enabled })

  property var connections: []
  property string storageError: ""
  property string launchError: ""

  function loadConnections(raw) {
    var parsed = Model.parseDocument(raw)
    connections = parsed.connections
    storageError = parsed.error
  }

  function saveConnections(next) {
    connections = next
    connectionsFile.setText(JSON.stringify(Model.documentFor(next), null, 2) + "\n")
  }

  function connectionById(id) {
    for (var i = 0; i < connections.length; i++)
      if (connections[i].id === id) return connections[i]
    return null
  }

  function toggleConnection(id) {
    var next = []
    for (var i = 0; i < connections.length; i++) {
      var connection = connections[i]
      next.push(connection.id === id
        ? Object.assign({}, connection, { enabled: !connection.enabled })
        : connection)
    }
    saveConnections(next)
  }

  function openManager(connectionId) {
    root.close()
    if (connectionId) managerWindow.openEditor(connectionId)
    else managerWindow.opened = true
  }

  function connect(connection) {
    if (!connection || !connection.enabled || launchProcess.running) return
    launchError = ""
    launchProcess.command = ["omarchy-launch-terminal"].concat(Model.psqlArguments(connection))
    launchProcess.running = true
  }

  FileView {
    id: connectionsFile
    path: root.connectionsPath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadConnections(text())
    onLoadFailed: root.loadConnections("{\"connections\":[]}")
    onFileChanged: reload()
  }

  Process {
    id: launchProcess
    running: false
    stderr: StdioCollector { id: launchStderr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode !== 0) root.launchError = launchStderr.text.trim() || "Could not launch psql"
    }
  }

  IpcHandler {
    target: root.ipcTarget
    function open() { root.open() }
    function close() { root.close() }
    function show() { root.open() }
    function hide() { root.close() }
    function toggle() { root.toggle() }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󱤢"
    active: root.enabledConnections.length > 0
    tooltipText: root.enabledConnections.length > 0
      ? root.enabledConnections.length + " PostgreSQL connection" + (root.enabledConnections.length === 1 ? " ready" : "s ready")
      : "PostgreSQL connections"
    onPressed: root.toggle()
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(content.implicitHeight, Style.space(600))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height

        Column {
          id: content
          width: flick.width
          spacing: Style.space(12)

          Item {
            width: parent.width
            implicitHeight: Math.max(titleBlock.implicitHeight, manageButton.implicitHeight)

            Column {
              id: titleBlock
              anchors.left: parent.left
              anchors.right: manageButton.left
              anchors.rightMargin: Style.space(12)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              Text {
                width: parent.width
                text: "PostgreSQL"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                font.bold: true
                elide: Text.ElideRight
              }
              Text {
                width: parent.width
                text: root.enabledConnections.length + " ready connection" + (root.enabledConnections.length === 1 ? "" : "s")
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            ActionButton {
              id: manageButton
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              label: "Manage"
              onClicked: root.openManager("")
            }
          }

          Text {
            visible: root.storageError !== ""
            width: parent.width
            text: root.storageError
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Text {
            visible: root.connections.length === 0 && root.storageError === ""
            width: parent.width
            topPadding: Style.space(18)
            bottomPadding: Style.space(18)
            text: "No connections saved yet.\nChoose Manage to add one."
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
          }

          Repeater {
            model: root.connections
            ConnectionRow {
              required property var modelData
              width: content.width
              connection: modelData
              onConnectRequested: root.connect(connection)
              onToggleRequested: root.toggleConnection(connection.id)
              onEditRequested: root.openManager(connection.id)
            }
          }

          Text {
            visible: root.launchError !== ""
            width: parent.width
            text: root.launchError
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Text {
            visible: root.connections.length > 0
            width: parent.width
            topPadding: Style.space(4)
            text: "Connection URLs are stored locally. Use ~/.pgpass if you do not want to save a password."
            color: root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }
      }

    }
  }

  component ActionButton: Rectangle {
    id: action
    property string label: ""
    signal clicked()

    implicitWidth: actionLabel.implicitWidth + Style.space(16)
    implicitHeight: actionLabel.implicitHeight + Style.space(8)
    radius: Style.cornerRadius
    color: hovered.hovered ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14) : "transparent"
    border.width: Style.spacing.hairline
    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.35)

    HoverHandler { id: hovered }
    TapHandler { onTapped: action.clicked() }
    Text {
      id: actionLabel
      anchors.centerIn: parent
      text: action.label
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
    }
  }

  component ConnectionRow: Rectangle {
    id: row
    property var connection: null
    signal connectRequested()
    signal toggleRequested()
    signal editRequested()

    readonly property bool ready: connection && connection.enabled
    width: parent ? parent.width : 0
    implicitHeight: rowContent.implicitHeight + Style.space(16)
    radius: Style.cornerRadius
    color: ready ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.08) : "transparent"
    border.width: Style.spacing.hairline
    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, ready ? 0.28 : 0.14)

    Row {
      id: rowContent
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.margins: Style.space(8)
      spacing: Style.space(8)

      Rectangle {
        id: statusDot
        width: Style.space(10)
        height: width
        anchors.verticalCenter: parent.verticalCenter
        radius: width / 2
        color: row.ready ? root.foreground : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.22)
      }

      Column {
        width: rowContent.width - statusDot.width - controls.width - rowContent.spacing * 2
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Text {
          width: parent.width
          text: row.connection ? Model.connectionLabel(row.connection) : ""
          color: row.ready ? root.foreground : root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          text: row.connection ? Model.connectionDetail(row.connection) : ""
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }
      }

      Item {
        id: controls
        implicitWidth: controlRow.implicitWidth
        implicitHeight: readyToggle.implicitHeight
        anchors.verticalCenter: parent.verticalCenter

        Row {
          id: controlRow
          anchors.centerIn: parent
          height: readyToggle.implicitHeight
          spacing: Style.space(10)

          IconButton {
            id: editButton
            implicitWidth: readyToggle.implicitHeight
            implicitHeight: readyToggle.implicitHeight
            width: readyToggle.implicitHeight
            height: readyToggle.implicitHeight
            icon: "󰏫"
            tooltip: "Edit connection"
            onClicked: row.editRequested()
          }

          ToggleSwitch {
            id: readyToggle
            anchors.verticalCenter: parent.verticalCenter
            checked: row.ready
            cursorRing: false
            foreground: root.foreground
            accent: root.foreground
            onToggled: row.toggleRequested()

            PanelToolTip {
              visible: readyToggle.containsMouse
              text: row.ready ? "Ready — click to turn off" : "Off — click to make ready"
              fontFamily: root.fontFamily
            }
          }
        }
      }
    }
  }

  component IconButton: Rectangle {
    id: iconButton
    property string icon: ""
    property string tooltip: ""
    signal clicked()

    implicitWidth: Style.space(28)
    implicitHeight: Style.space(28)
    radius: Style.cornerRadius
    color: iconHover.hovered ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14) : "transparent"
    border.width: Style.spacing.hairline
    border.color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.35)

    HoverHandler { id: iconHover }
    TapHandler { onTapped: iconButton.clicked() }
    Text {
      anchors.centerIn: parent
      text: iconButton.icon
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
    PanelToolTip {
      visible: iconHover.hovered && iconButton.tooltip !== ""
      text: iconButton.tooltip
      fontFamily: root.fontFamily
    }
  }

  ConnectionManagerWindow {
    id: managerWindow
    foreground: root.foreground
    fontFamily: root.fontFamily
    connections: root.connections
    onConnectionsSaved: function(next) { root.saveConnections(next) }
  }
}
