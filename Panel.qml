import QtQuick
import Quickshell
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "nargothrondir.omarchy-call-recorder"
  manageIpc: false

  readonly property var service: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
  readonly property string configuredMicrophone: String(setting("microphone", "") || "")
  readonly property string configuredDesktopOutput: String(setting("desktopOutput", "") || "")
  readonly property bool configuredRecordDesktop: setting("recordDesktop", false) === true
  readonly property bool busy: !!service && (service.starting || service.stopping || service.finalizing)
  readonly property bool recording: !!service && service.recording
  readonly property color foreground: bar ? bar.foreground : Color.foreground
  readonly property color urgent: bar ? bar.urgent : Color.urgent
  readonly property color dim: Qt.darker(foreground, 1.45)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  Binding {
    target: root.service
    property: "preferredMicrophone"
    value: root.configuredMicrophone
    when: root.service !== null
  }

  Binding {
    target: root.service
    property: "preferredDesktopOutput"
    value: root.configuredDesktopOutput
    when: root.service !== null
  }

  Binding {
    target: root.service
    property: "recordDesktop"
    value: root.configuredRecordDesktop
    when: root.service !== null
  }

  function toggleRecordDesktop() {
    var next = Object.assign({}, settings, { recordDesktop: !configuredRecordDesktop })
    settings = next
    if (bar && bar.shell) bar.shell.updateEntryInline(moduleName, next)
  }

  function selectMicrophone(name) {
    var next = Object.assign({}, settings, { microphone: String(name || "") })
    settings = next
    if (bar && bar.shell) bar.shell.updateEntryInline(moduleName, next)
    if (service) service.setMicrophone(name)
  }

  function togglePause() {
    if (service) service.togglePause()
  }

  function selectDesktopOutput(name) {
    var next = Object.assign({}, settings, { desktopOutput: String(name || "") })
    settings = next
    if (bar && bar.shell) bar.shell.updateEntryInline(moduleName, next)
    if (service) service.setDesktopOutput(name)
  }

  function toggleMicrophoneMute() {
    if (service) service.setMicrophoneMuted(!service.microphoneMuted)
  }

  function toggleDesktopMute() {
    if (service) service.setDesktopMuted(!service.desktopMuted)
  }

  onOpenedChanged: {
    if (opened && service) service.refreshDevices()
  }

  onVisibleChanged: {
    if (!visible && opened) close()
  }

  visible: true
  implicitWidth: visible ? button.implicitWidth : 0
  implicitHeight: visible ? button.implicitHeight : 0

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.service && root.service.paused ? "" : root.busy ? "󰔟" : root.recording ? "" : "󰧔"
    active: root.recording || root.busy
    labelText: root.recording && root.service ? root.service.formatElapsed(root.service.elapsedSeconds) : ""
    tooltipText: !root.service ? "Recorder unavailable" : root.busy ? "Starting or saving recording"
      : root.recording ? "Stop and save · Right-click for controls" : "Start recording · Right-click for settings"
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.toggle()
      else if (mouseButton === Qt.LeftButton && root.service) root.service.toggleRecording()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened && root.visible
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(390))
    contentHeight: panel.fittedContentHeight(content.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onTextKey: function(text) {
        if (text === "p" || text === "P") root.togglePause()
        else if (text === "m" || text === "M") root.toggleMicrophoneMute()
        else if (text === "d" || text === "D") root.toggleDesktopMute()
        else if ((text === "s" || text === "S") && root.service) root.service.stopRecording()
      }

      Column {
        id: content
        width: parent.width
        spacing: Style.space(13)

        Item {
          id: heroHost
          width: parent.width
          implicitHeight: hero.implicitHeight
          readonly property color iconColor: root.recording || root.busy ? root.urgent : root.dim

          PanelHero {
            id: hero
            width: parent.width
            title: "Voice Recorder"
            meta: {
              if (!root.service) return "Recorder unavailable"
              if (root.service.finalizing) return "Preparing MP3 (" + root.service.exportProgress + "%)"
              if (root.service.stopping) return "Saving recording"
              if (root.service.paused) return "Paused"
              if (root.service.starting) return "Starting"
              if (!root.recording) return root.configuredRecordDesktop ? "Ready · Mic + desktop" : "Ready · Microphone only"
              return root.service.desktopMuted ? "Microphone only" : "Microphone + desktop audio"
            }
            detail: root.service ? root.service.formatElapsed(root.service.elapsedSeconds) : "00:00"
            foreground: root.foreground
            fontFamily: root.fontFamily
            iconComponent: Component {
              Text {
                textFormat: Text.PlainText
                text: root.service && root.service.paused ? "" : root.recording ? "" : "󰧔"
                color: heroHost.iconColor
                font.family: root.fontFamily
                font.pixelSize: Style.font.display
                font.bold: true
              }
            }
          }
        }

        PanelSeparator { foreground: root.foreground }

        Dropdown {
          id: microphonePicker
          width: parent.width
          label: "Microphone"
          value: root.service ? (root.recording ? root.service.currentMicrophone : root.configuredMicrophone) : ""
          options: root.service ? (root.recording ? root.service.microphones : [{value: "", label: "Default microphone"}].concat(root.service.microphones)) : []
          foreground: root.foreground
          fontFamily: root.fontFamily
          onChanged: function(value) { root.selectMicrophone(value) }
        }

        Dropdown {
          id: desktopPicker
          width: parent.width
          label: "Desktop output"
          value: root.configuredDesktopOutput
          options: root.service ? root.service.desktopOutputOptions : []
          foreground: root.foreground
          fontFamily: root.fontFamily
          onChanged: function(value) { root.selectDesktopOutput(value) }
        }

        Text {
          width: parent.width
          text: root.service ? root.service.desktopStatus : ""
          textFormat: Text.PlainText
          color: root.service && !root.service.desktopHealthy ? root.urgent : root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        PanelSeparator { foreground: root.foreground }

        Button {
          width: parent.width
          visible: !root.recording && !root.busy
          text: root.configuredRecordDesktop ? "Desktop audio: included" : "Desktop audio: off"
          selected: root.configuredRecordDesktop
          bordered: true
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.toggleRecordDesktop()
        }

        PanelSectionHeader {
          visible: root.recording
          text: "RECORDED LEVELS"
          foreground: root.foreground
          fontFamily: root.fontFamily
        }

        LevelMeter {
          visible: root.recording
          label: "Microphone"
          level: root.service ? root.service.microphoneLevel : 0
          muted: root.service ? root.service.microphoneMuted : false
          paused: root.service ? root.service.paused : false
          foreground: root.foreground
          urgent: root.urgent
          fontFamily: root.fontFamily
        }

        LevelMeter {
          visible: root.recording
          label: "Desktop audio"
          level: root.service ? root.service.desktopLevel : 0
          muted: root.service ? root.service.desktopMuted : false
          paused: root.service ? root.service.paused : false
          foreground: root.foreground
          urgent: root.urgent
          fontFamily: root.fontFamily
        }

        PanelSeparator { foreground: root.foreground }

        Row {
          visible: root.recording && !root.busy
          width: parent.width
          spacing: Style.space(8)

          Button {
            width: (parent.width - parent.spacing) / 2
            text: root.service && root.service.paused ? "Resume" : "Pause"
            iconText: root.service && root.service.paused ? "" : ""
            bordered: true
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.togglePause()
          }

          Button {
            width: (parent.width - parent.spacing) / 2
            text: root.service && root.service.microphoneMuted ? "Unmute mic" : "Mute mic"
            iconText: root.service && root.service.microphoneMuted ? "" : ""
            selected: root.service ? root.service.microphoneMuted : false
            bordered: true
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.toggleMicrophoneMute()
          }
        }

        Row {
          width: parent.width
          spacing: Style.space(8)

          Button {
            visible: root.recording && !root.busy
            width: (parent.width - parent.spacing) / 2
            text: root.service && root.service.desktopMuted ? "Unmute desktop" : "Mute desktop"
            iconText: root.service && root.service.desktopMuted ? "󰖁" : "󰕾"
            selected: root.service ? root.service.desktopMuted : false
            bordered: true
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.toggleDesktopMute()
          }

          Button {
            width: root.recording ? (parent.width - parent.spacing) / 2 : parent.width
            text: root.busy ? "Please wait" : root.recording ? "Stop and save" : "Start recording"
            iconText: root.recording ? "" : "󰧔"
            bordered: true
            foreground: root.urgent
            fontFamily: root.fontFamily
            onClicked: if (root.service && !root.busy) root.service.toggleRecording()
          }
        }

        Text {
          width: parent.width
          visible: root.service && root.service.outputPath !== ""
          text: root.service ? root.service.outputPath : ""
          textFormat: Text.PlainText
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          elide: Text.ElideMiddle
        }

        Text {
          width: parent.width
          visible: root.service && root.service.recording
          text: "Separate FLAC tracks are saved while recording. The MP3 is prepared after stopping."
          textFormat: Text.PlainText
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Text {
          width: parent.width
          visible: root.service && root.service.errorText !== ""
          text: root.service ? root.service.errorText : ""
          textFormat: Text.PlainText
          color: root.urgent
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        Text {
          width: parent.width
          text: root.recording ? "p pause · m microphone · d desktop · s stop" : "Left-click record · Right-click settings"
          textFormat: Text.PlainText
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.caption
          horizontalAlignment: Text.AlignHCenter
        }
      }
    }
  }
}
