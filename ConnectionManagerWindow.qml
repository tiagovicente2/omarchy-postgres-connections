import QtQuick
import QtQuick.Controls
import Quickshell
import qs.Commons
import qs.Ui

FloatingWindow {
  id: root

  property bool opened: false
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family
  property var connections: []

  signal connectionsSaved(var next)

  function openEditor(connectionId) {
    opened = true
    Qt.callLater(function() { editor.openFor(connectionId) })
  }

  title: "PostgreSQL Connections"
  color: Color.background
  implicitWidth: Style.space(560)
  implicitHeight: Style.space(650)
  minimumSize: Qt.size(Style.space(440), Style.space(520))
  visible: opened

  onVisibleChanged: if (!visible && opened) opened = false

  FocusScope {
    id: content
    anchors.fill: parent
    focus: root.opened

    ScrollView {
      id: scroll
      anchors.fill: parent
      anchors.margins: Style.space(18)
      clip: true
      contentWidth: availableWidth
      ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
      ScrollBar.vertical.policy: ScrollBar.AsNeeded

      SettingsView {
        id: manager
        width: scroll.availableWidth
        foreground: root.foreground
        fontFamily: root.fontFamily
        connections: root.connections
        onAddRequested: editor.openFor("")
        onEditRequested: function(connectionId) { editor.openFor(connectionId) }
        onClosed: root.opened = false
      }
    }

    ConnectionDialog {
      id: editor
      anchors.fill: parent
      foreground: root.foreground
      fontFamily: root.fontFamily
      connections: root.connections
      onConnectionsSaved: function(next) { root.connectionsSaved(next) }
    }
  }
}
