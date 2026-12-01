import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import QtQuick.Shapes
import qs.Commons
import qs.Ui
import "../s0mb.common"

// The center island's "ears" (Omarchy 4.5 port of the old s0mb.island top
// line). Two instances, one per side of the clock:
//   {"id": "s0mb.ears", "side": "left"}   last in centerBegin
//     recording dot + timer (click = stop) · else album art while playing (click = player card)
//   {"id": "s0mb.ears", "side": "right"}  first in centerEnd
//     dictation mic (voxtype) · else equalizer while playing · else low battery
// Empty ears take no room; their width eases so the island breathes.
//
// AirPods "pods": while the AirPods are connected, each ear also carries the
// bud that is actually in that ear at its OUTER edge (left bud on the left,
// right bud on the right), like ears on a head. Connected with neither bud in
// an ear: a mini case on the left. Hover = battery %, click = AirPods controls,
// thin red ring <= 20 %.
// Data: $XDG_RUNTIME_DIR/librepods/state.json (patched LibrePods).
// Art: s0mb.airpods/airpods/renders/ (worn-L/R.png, case-closed[-charging].png).
BarWidget {
  id: root
  moduleName: "s0mb.ears"

  readonly property string side: settings && settings.side === "right" ? "right" : "left"
  readonly property color fg: bar ? bar.foreground : Color.bar.text
  readonly property int h: barSize

  // ── sources ───────────────────────────────────────────────────────────
  readonly property var player: IslandBus.pickPlayer(Mpris.players ? Mpris.players.values : [], true)
  readonly property bool playing: player !== null
  readonly property string art: player ? String(player.trackArtUrl || "") : ""

  property bool recording: false
  property real recordStart: 0
  property string elapsed: "0:00"
  onRecordingChanged: if (recording) { recordStart = Date.now(); elapsed = "0:00" }
  Process {
    id: recProc
    command: ["pgrep", "--quiet", "-f", "^gpu-screen-recorder"]
    onExited: function(code) { root.recording = code === 0 }
  }
  Timer {
    interval: 2000; repeat: true; triggeredOnStart: true
    running: root.side === "left"
    onTriggered: if (!recProc.running) recProc.running = true
  }
  Timer {
    interval: 1000; repeat: true
    running: root.recording
    onTriggered: {
      var s = Math.floor((Date.now() - root.recordStart) / 1000)
      root.elapsed = Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
  }

  property string dictation: "idle"
  Process {
    command: ["bash", "-c", "exec omarchy-voxtype-status"]
    running: root.side === "right"
    stdout: SplitParser {
      onRead: function(line) {
        try { var d = JSON.parse(line); root.dictation = String(d.alt || d["class"] || "idle") } catch (e) {}
      }
    }
  }
  readonly property bool dictating: dictation === "recording" || dictation === "transcribing"

  readonly property var battery: UPower.displayDevice
  readonly property real batteryPct: battery && battery.ready ? battery.percentage : 1
  readonly property bool batteryLow: UPower.onBattery && batteryPct <= 0.2

  readonly property string mode: side === "left"
    ? (recording ? "rec" : (playing ? "media" : ""))
    : (dictating ? "dictation" : (playing ? "eq" : (batteryLow ? "battery" : "")))

  // ── layout ────────────────────────────────────────────────────────────
  readonly property real contentW: mode === "rec" ? recRow.implicitWidth
    : mode === "media" ? artBox.width
    : mode === "dictation" ? dictGlyph.implicitWidth
    : mode === "eq" ? eqRow.width
    : mode === "battery" ? batText.implicitWidth : 0
  readonly property real contentPart: mode === "" ? 0 : contentW + Style.space(8)
  readonly property real podPart: pod.kind === "" ? 0
    : pod.slotW + (mode === "" ? Style.space(8) : Style.space(5))
  property real podPartA: podPart
  Behavior on podPartA { NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic } }
  property real shownW: contentPart + podPart
  Behavior on shownW { NumberAnimation { duration: Style.duration(320); easing.type: Easing.OutCubic } }

  implicitWidth: shownW
  implicitHeight: h
  visible: shownW > 0.5
  clip: true

  Item {
    id: inner
    width: root.contentW
    height: root.h
    x: root.side === "left" ? root.podPartA : root.shownW - root.podPartA - width
    opacity: root.mode === "" ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

    Row {
      id: recRow
      visible: root.mode === "rec"
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(6)
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(8); height: width; radius: width / 2
        color: Color.urgent
        SequentialAnimation on opacity {
          running: root.mode === "rec"
          loops: Animation.Infinite
          NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
          NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
        }
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: root.elapsed
        color: Color.urgent
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
      }
    }

    ClippingRectangle {
      id: artBox
      visible: root.mode === "media"
      anchors.verticalCenter: parent.verticalCenter
      width: root.h - Style.space(10)
      height: width
      radius: Style.space(4)
      color: Qt.alpha(root.fg, 0.15)
      Image {
        id: artImg
        anchors.fill: parent
        source: root.art
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 64; sourceSize.height: 64
      }
      Text {
        anchors.centerIn: parent
        visible: artImg.status !== Image.Ready
        textFormat: Text.PlainText
        text: "󰝚"
        color: root.fg
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
      }
    }

    Text {
      id: dictGlyph
      visible: root.mode === "dictation"
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.dictation === "transcribing" ? "󰔟" : "󰍬"
      color: root.dictation === "recording" ? Color.urgent : root.fg
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body + 1
    }

    Row {
      id: eqRow
      visible: root.mode === "eq"
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)
      height: root.h - Style.space(12)
      width: 4 * Style.space(3) + 3 * Style.space(2)
      Repeater {
        model: [520, 380, 640, 450]
        delegate: Rectangle {
          required property int modelData
          required property int index
          anchors.bottom: parent.bottom
          width: Style.space(3)
          radius: width / 2
          color: Color.accent
          height: eqRow.height * 0.3
          SequentialAnimation on height {
            running: root.mode === "eq"
            loops: Animation.Infinite
            NumberAnimation { to: eqRow.height * (0.55 + 0.1 * index); duration: modelData; easing.type: Easing.InOutSine }
            NumberAnimation { to: eqRow.height * 0.2; duration: modelData * 0.8; easing.type: Easing.InOutSine }
          }
        }
      }
    }

    Text {
      id: batText
      visible: root.mode === "battery"
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: "󰁺 " + Math.round(root.batteryPct * 100) + "%"
      color: Color.urgent
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        if (root.mode === "rec") Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"])
        else if (root.mode === "media" || root.mode === "eq") Quickshell.execDetached(["omarchy-shell", "island", "media"])
      }
    }
  }

  // ── AirPods pod (bud in this ear / mini case) ────────────────────────
  Item {
    id: pod

    // raw LibrePods state, committed after a short debounce (insertion
    // flips in-ear for a moment)
    property var st: ({})
    property bool connected: false
    property bool wornL: false
    property bool wornR: false

    // target kind: "L" | "R" | "case" | ""
    // nearby: disconnected but the (closed) case is still advertising close by
    property bool nearby: false
    readonly property string kind: !connected ? (root.side === "left" && nearby ? "case" : "")
      : root.side === "left" ? (wornL ? "L" : (!wornR ? "case" : ""))
      : (wornR ? "R" : "")
    // what is drawn (stays during the exit animation)
    property string shownKind: ""

    onKindChanged: {
      if (kind !== "") { shownKind = kind; exitAnim.stop(); enterAnim.restart() }
      else if (shownKind !== "") { enterAnim.stop(); exitAnim.restart() }
    }

    readonly property var budState: shownKind === "L" ? st.left
      : shownKind === "R" ? st.right : shownKind === "case" ? st["case"] : null
    readonly property int level: budState && budState.available && budState.level >= 0 ? budState.level : -1
    readonly property bool low: level >= 0 && level <= 20

    // ── art (trimmed ProxCard stills exported by s0mb.airpods) ──
    readonly property string artDir: "file://" + Quickshell.env("HOME") + "/.config/omarchy/plugins/s0mb.airpods/airpods/renders/"
    readonly property string artFile: shownKind === "" ? ""
      : shownKind === "case" ? artDir + (st["case"] && st["case"].charging ? "case-closed-charging.png" : "case-closed.png")
      : artDir + "worn-" + shownKind + ".png"

    // ── geometry ──
    readonly property real spriteH: shownKind === "case" ? root.h - Style.space(14) : root.h - Style.space(8)
    readonly property real aspect: img.implicitHeight > 0 ? img.implicitWidth / img.implicitHeight
      : (shownKind === "case" ? 1.31 : 0.64)
    readonly property real spriteW: spriteH * aspect
    readonly property real ringD: root.h - Style.space(6)
    // fixed slot: hovering never resizes the ear (that clipped the bud)
    readonly property real boxW: Math.max(low ? Math.max(spriteW, ringD) : spriteW + Style.space(2),
                                          level >= 0 ? pct.implicitWidth + Style.space(2) : 0)
    readonly property real slotW: boxW

    width: slotW
    height: root.h
    x: root.side === "left" ? 0 : root.shownW - width
    visible: shownKind !== ""

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: Quickshell.execDetached(["omarchy-shell", "airpods", "controls"]) }

    Text {
      id: pct
      anchors.verticalCenter: parent.verticalCenter
      anchors.horizontalCenter: parent.horizontalCenter
      z: 2
      opacity: hover.hovered && pod.level >= 0 ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      textFormat: Text.PlainText
      text: pod.level + "%"
      color: pod.low ? Color.urgent : root.fg
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body - 1
    }

    Item {
      id: box
      width: pod.boxW
      height: parent.height
      x: root.side === "left" ? parent.width - width : 0
      transform: Translate { id: slide }

      // battery ring (only when low)
      Shape {
        visible: pod.low
        anchors.centerIn: parent
        width: pod.ringD; height: width
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeColor: Qt.alpha(Color.urgent, 0.35)
          strokeWidth: 2
          fillColor: "transparent"
          PathAngleArc { centerX: pod.ringD / 2; centerY: pod.ringD / 2; radiusX: pod.ringD / 2 - 1; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
          strokeColor: Color.urgent
          strokeWidth: 2
          fillColor: "transparent"
          capStyle: ShapePath.RoundCap
          PathAngleArc { centerX: pod.ringD / 2; centerY: pod.ringD / 2; radiusX: pod.ringD / 2 - 1; radiusY: radiusX; startAngle: -90; sweepAngle: Math.max(8, pod.level * 3.6) }
        }
      }

      Image {
        id: img
        anchors.centerIn: parent
        width: pod.spriteW
        height: pod.spriteH
        source: pod.artFile
        sourceSize.height: Math.ceil(pod.spriteH * 2)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
        opacity: hover.hovered && pod.level >= 0 ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      }
    }

    ParallelAnimation {
      id: enterAnim
      NumberAnimation { target: box; property: "scale"; from: 0.55; to: 1; duration: Style.duration(420); easing.type: Easing.OutBack; easing.overshoot: 2.2 }
      NumberAnimation { target: box; property: "opacity"; from: 0; to: 1; duration: Style.duration(200); easing.type: Easing.OutCubic }
      NumberAnimation { target: slide; property: "x"; from: root.side === "left" ? 8 : -8; to: 0; duration: Style.duration(420); easing.type: Easing.OutBack }
    }
    SequentialAnimation {
      id: exitAnim
      ParallelAnimation {
        NumberAnimation { target: box; property: "scale"; to: 0.6; duration: Style.duration(220); easing.type: Easing.InCubic }
        NumberAnimation { target: box; property: "opacity"; to: 0; duration: Style.duration(200); easing.type: Easing.InCubic }
        NumberAnimation { target: slide; property: "x"; to: root.side === "left" ? 8 : -8; duration: Style.duration(220); easing.type: Easing.InCubic }
      }
      ScriptAction { script: if (pod.kind === "") pod.shownKind = "" }
    }

    // ── data ──
    property var pending: null
    function ingest(text) {
      var s
      try { s = JSON.parse(text) } catch (e) { return }
      if (!s) return
      st = s
      pending = s
      debounce.restart()
    }
    Timer {
      id: debounce
      interval: 400
      onTriggered: {
        var s = pod.pending
        if (!s) return
        pod.connected = s.connected === true
        // LibrePods refreshes bleSeenMs at least every 10 s while adverts arrive
        pod.nearby = !pod.connected && s.bleSeenMs > 0 && Date.now() - s.bleSeenMs < 30000
        pod.wornL = s.leftInEar === true
        pod.wornR = s.rightInEar === true
      }
    }
    FileView {
      id: podState
      path: Quickshell.env("XDG_RUNTIME_DIR") + "/librepods/state.json"
      watchChanges: true
      printErrors: false
      onFileChanged: reload()
      onLoaded: pod.ingest(text())
    }
    // inotify can miss a file LibrePods recreates
    Timer { interval: 2000; repeat: true; running: true; onTriggered: podState.reload() }

  }
}
