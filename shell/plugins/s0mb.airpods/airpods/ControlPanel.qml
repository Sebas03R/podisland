import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons

// AirPods controls inside the island (Super+Alt+A, or a click on the AirPods
// card), styled after iOS' AirPods settings / Control Center module: Apple's
// ProxCard loop on the left with the batteries under it, noise control,
// adaptive level and the LibrePods options in the middle, and a tall
// Control-Center volume pill on the right. Commands go to LibrePods via
// `librepods-ctl` (local socket); state comes back through LibrePods'
// state.json (`pods`).
Item {
  id: panel

  property var pods: ({})
  property color fg: Color.bar ? Color.bar.text : "#e8e8ea"
  property color accent: Color.accent !== undefined ? Color.accent : "#cacccc"
  property string fontFamily: Style.font.family

  // Laid out at a fixed size (Service.qml's IslandMorph targetW/targetH) and
  // revealed by the growing island's clip, so nothing reflows while it grows.
  readonly property real designW: 588
  readonly property real designH: 262

  // SF Pro is not available; Inter is the closest (same grotesk skeleton).
  readonly property string ui: Qt.fontFamilies().indexOf("Inter") >= 0 ? "Inter" : fontFamily
  readonly property color bg: Color.bar ? Color.bar.background : "#121214"
  readonly property color tile: Qt.alpha(fg, 0.08)
  readonly property color tileHover: Qt.alpha(fg, 0.13)
  readonly property color green: "#34c759"
  readonly property color red: "#ff453a"
  readonly property bool connected: !!pods && pods.connected === true
  readonly property int mode: pods && pods.noiseMode !== undefined ? pods.noiseMode : -1

  function ctl(cmd) { Quickshell.execDetached(["librepods-ctl", cmd]) }

  function comp(name) {
    var c = pods ? pods[name] : null
    return c && c.available && c.level >= 0 ? c : null
  }

  // AirPods sink when it is the default output, else whatever is default
  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: [panel.sink] }
  readonly property bool sinkIsPods: !!sink && String(sink.name || "").indexOf("bluez") === 0

  // ── which ProxCard loop to show ─────────────────────────────────────────
  readonly property string clipName: {
    if (!connected) return "open-loop"
    var l = pods.leftInEar === true, r = pods.rightInEar === true
    if (l && !r) return "bud-L"
    if (r && !l) return "bud-R"
    var c = comp("case")
    if (l && r && !c) return "bud-LR"
    return c && c.charging ? "battery-charging" : "battery"
  }

  // ── SF-Symbols-like glyphs, authored on a 24 grid ───────────────────────
  // Each icon: `f` = filled path (odd-even), `s` = stroked path.
  function circ(cx, cy, r) {
    return "M" + (cx - r) + "," + cy + " a" + r + "," + r + " 0 1,0 " + (2 * r) + ",0 a" + r + "," + r + " 0 1,0 " + (-2 * r) + ",0 Z "
  }
  function rays(from, to, r0, r1, n) {
    var d = ""
    for (var i = 0; i < n; i++) {
      var a = (from + (to - from) * i / (n - 1)) * Math.PI / 180
      d += "M" + (12 + r0 * Math.cos(a)).toFixed(2) + "," + (12 + r0 * Math.sin(a)).toFixed(2)
         + " L" + (12 + r1 * Math.cos(a)).toFixed(2) + "," + (12 + r1 * Math.sin(a)).toFixed(2) + " "
    }
    return d
  }
  readonly property string personSmall: circ(12, 8.6, 2.5)
    + "M7.7,16.9 C7.7,14.2 9.6,12.6 12,12.6 C14.4,12.6 16.3,14.2 16.3,16.9 Q16.3,17.4 15.8,17.4 L8.2,17.4 Q7.7,17.4 7.7,16.9 Z"
  readonly property var icons: ({
    "off": {
      f: circ(12, 7.4, 3.7) + "M4.6,20.3 C4.6,15.7 7.9,13.3 12,13.3 C16.1,13.3 19.4,15.7 19.4,20.3 Q19.4,21.1 18.6,21.1 L5.4,21.1 Q4.6,21.1 4.6,20.3 Z",
      s: ""
    },
    "anc": { f: personSmall, s: circ(12, 12, 9.6) },
    "transparency": { f: personSmall, s: rays(0, 315, 8.4, 10.6, 8) },
    "adaptive": { f: personSmall, s: "M12,2.4 A9.6,9.6 0 0,0 12,21.6 " + rays(-60, 60, 8.4, 10.6, 3) },
    "airpods": {
      f: circ(6.9, 7.2, 3.4) + "M8.2,8.6 L10.2,8.6 L10.2,17.6 Q10.2,19 9.2,19 Q8.2,19 8.2,17.6 Z "
       + circ(17.1, 7.2, 3.4) + "M13.8,8.6 L15.8,8.6 L15.8,17.6 Q15.8,19 14.8,19 Q13.8,19 13.8,17.6 Z",
      s: ""
    },
    "bud": {
      f: circ(10.4, 7.4, 4.2) + "M11.9,9.4 L14.5,9.4 L14.5,19.6 Q14.5,21.2 13.2,21.2 Q11.9,21.2 11.9,19.6 Z",
      s: ""
    },
    "case": {
      f: "",
      s: "M7.6,5.6 L16.4,5.6 Q20.3,5.6 20.3,9.5 L20.3,14.6 Q20.3,19.2 15.7,19.2 L8.3,19.2 Q3.7,19.2 3.7,14.6 L3.7,9.5 Q3.7,5.6 7.6,5.6 Z M3.9,10.2 L20.1,10.2"
    },
    "speaker": {
      f: "M3.6,9 L6.7,9 L10.9,5.3 Q12,4.5 12,5.8 L12,18.2 Q12,19.5 10.9,18.7 L6.7,15 L3.6,15 Q2.8,15 2.8,14.2 L2.8,9.8 Q2.8,9 3.6,9 Z",
      s: "M15.3,9.2 A4,4 0 0,1 15.3,14.8 M17.9,6.6 A7.6,7.6 0 0,1 17.9,17.4"
    },
    "mute": {
      f: "M3.6,9 L6.7,9 L10.9,5.3 Q12,4.5 12,5.8 L12,18.2 Q12,19.5 10.9,18.7 L6.7,15 L3.6,15 Q2.8,15 2.8,14.2 L2.8,9.8 Q2.8,9 3.6,9 Z",
      s: "M15.6,9.4 L20.8,14.6 M20.8,9.4 L15.6,14.6"
    },
    "wave": { f: "", s: "M4,10.4 L4,13.6 M8,7.2 L8,16.8 M12,3.8 L12,20.2 M16,7.8 L16,16.2 M20,10.4 L20,13.6" },
    "pause": { f: "", s: circ(12, 12, 9.2) + "M10,8.8 L10,15.2 M14,8.8 L14,15.2" },
    "bolt": { f: "M13.4,2.2 L5.2,13.6 L11.1,13.6 L10.4,21.8 L18.8,10.2 L12.8,10.2 Z", s: "" }
  })

  // ── layout ──────────────────────────────────────────────────────────────
  Item {
    id: content
    width: panel.designW
    height: panel.designH
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.top: parent.top

    // left: name, ProxCard loop, batteries
    Item {
      id: leftCol
      x: 20; y: 16
      width: 196
      height: parent.height - 16 - 18

      Column {
        id: head
        width: parent.width
        spacing: 1
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: panel.pods && panel.pods.name ? panel.pods.name : "AirPods Pro"
          color: panel.fg
          font.family: panel.ui
          font.pixelSize: 15
          font.weight: Font.DemiBold
          font.letterSpacing: -0.2
          elide: Text.ElideRight
        }
        Text {
          textFormat: Text.PlainText
          text: panel.connected ? "Conectados" : "No conectados"
          color: Qt.alpha(panel.fg, 0.55)
          font.family: panel.ui
          font.pixelSize: 11
        }
      }

      // Apple's ProxCard loops. Two layers: the next clip loads underneath
      // and only takes over once its first frame is decoded (no blank frame).
      Item {
        id: hero
        anchors.top: head.bottom
        anchors.topMargin: 4
        anchors.bottom: batteries.top
        anchors.bottomMargin: 2
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width + 24

        property bool aFront: true
        property string pending: ""
        readonly property string want: Qt.resolvedUrl("clips/" + panel.clipName + ".webp")
        readonly property bool live: panel.visible && !!panel.Window.window && panel.Window.window.visible

        function show(u) {
          var cur = aFront ? clipA : clipB, nxt = aFront ? clipB : clipA
          if (String(cur.source) === u) { pending = ""; return }
          pending = u
          if (String(nxt.source) !== u) nxt.source = u
          settle()
        }
        function settle() {
          var nxt = aFront ? clipB : clipA
          if (pending !== "" && String(nxt.source) === pending && nxt.status === Image.Ready) {
            pending = ""
            aFront = !aFront
            dropBack.restart()
          }
        }
        onWantChanged: show(want)
        Component.onCompleted: clipA.source = want

        // free the faded-out layer
        Timer {
          id: dropBack
          interval: 320
          onTriggered: if (hero.pending === "") (hero.aFront ? clipB : clipA).source = ""
        }

        Clip { id: clipA; front: hero.aFront }
        Clip { id: clipB; front: !hero.aFront }
      }

      Row {
        id: batteries
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 6
        Battery { img: "prox-L.png"; batt: panel.comp("left") }
        Battery { img: "prox-R.png"; batt: panel.comp("right") }
        Battery { img: "prox-case.png"; imgCharging: "prox-case-charging.png"; batt: panel.comp("case") }
      }
    }

    // middle: noise control, adaptive level, options
    Column {
      id: mid
      x: leftCol.x + leftCol.width + 18
      y: 16
      width: vol.x - x - 14
      spacing: 0
      enabled: panel.connected
      opacity: panel.connected ? 1 : 0.4
      Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }

      Text {
        textFormat: Text.PlainText
        text: "Control de ruido"
        color: Qt.alpha(panel.fg, 0.55)
        font.family: panel.ui
        font.pixelSize: 11
        font.weight: Font.Medium
        bottomPadding: 8
      }

      Row {
        id: modes
        width: parent.width
        readonly property var items: [
          { m: 0, g: "off", t: "No" },
          { m: 2, g: "transparency", t: "Transparencia" },
          { m: 3, g: "adaptive", t: "Adaptativo" },
          { m: 1, g: "anc", t: "Cancelación" }
        ]
        Repeater {
          model: modes.items
          delegate: Item {
            id: md
            required property var modelData
            readonly property bool on: panel.mode === modelData.m
            width: modes.width / 4
            height: 64
            Rectangle {
              id: disc
              width: 42; height: 42; radius: 21
              anchors.horizontalCenter: parent.horizontalCenter
              color: md.on ? panel.fg : (mh.hovered ? panel.tileHover : panel.tile)
              Behavior on color { ColorAnimation { duration: Style.duration(180) } }
              scale: mt.pressed ? 0.92 : 1
              Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
              Glyph {
                anchors.centerIn: parent
                size: 22
                name: md.modelData.g
                color: md.on ? panel.bg : panel.fg
              }
            }
            Text {
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.top: disc.bottom
              anchors.topMargin: 5
              textFormat: Text.PlainText
              text: md.modelData.t
              color: md.on ? panel.fg : Qt.alpha(panel.fg, 0.6)
              Behavior on color { ColorAnimation { duration: Style.duration(180) } }
              font.family: panel.ui
              font.pixelSize: 10
              font.weight: md.on ? Font.DemiBold : Font.Normal
            }
            HoverHandler { id: mh; cursorShape: Qt.PointingHandCursor }
            TapHandler {
              id: mt
              onTapped: panel.ctl(["noise:off", "noise:anc", "noise:transparency", "noise:adaptive"][md.modelData.m])
            }
          }
        }
      }

      // adaptive level: always takes its slot (no jump), live only in Adaptive
      Item {
        width: parent.width
        height: 30
        enabled: panel.mode === 3
        opacity: enabled ? 1 : 0.32
        Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }
        Text {
          id: adLabel
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: "Adaptativo"
          color: Qt.alpha(panel.fg, 0.75)
          font.family: panel.ui
          font.pixelSize: 11
        }
        Text {
          id: adPct
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: 30
          horizontalAlignment: Text.AlignRight
          textFormat: Text.PlainText
          text: Math.round(adSlider.value * 100) + "%"
          color: Qt.alpha(panel.fg, 0.75)
          font.family: panel.ui
          font.pixelSize: 11
          font.features: { "tnum": 1 }
        }
        ThinSlider {
          id: adSlider
          anchors.left: adLabel.right
          anchors.leftMargin: 10
          anchors.right: adPct.left
          anchors.rightMargin: 6
          anchors.verticalCenter: parent.verticalCenter
          value: panel.pods && panel.pods.adaptiveLevel !== undefined ? panel.pods.adaptiveLevel / 100 : 0.5
          onMoved: function(v) { panel.ctl("adaptive:" + Math.round(v * 100)) }
        }
      }

      Item { width: 1; height: 8 }

      // options, as an iOS grouped list
      Rectangle {
        width: parent.width
        height: opts.height
        radius: 14
        color: panel.tile
        Column {
          id: opts
          width: parent.width
          Option {
            glyph: "wave"; label: "Detección de conversación"
            on: !!panel.pods && panel.pods.conversationalAwareness === true
            onToggle: panel.ctl(on ? "ca:off" : "ca:on")
          }
          Option {
            glyph: "bud"; label: "Cancelación con un AirPod"
            on: !!panel.pods && panel.pods.oneBudANC === true
            onToggle: panel.ctl(on ? "onebud:off" : "onebud:on")
          }
          Option {
            glyph: "pause"; label: "Pausar al quitarlos"; last: true
            on: !!panel.pods && panel.pods.earBehavior !== undefined && panel.pods.earBehavior !== 2
            onToggle: panel.ctl(on ? "ear:2" : "ear:0")
          }
        }
      }
    }

    // right: Control Center volume pill
    VolumePill {
      id: vol
      x: parent.width - width - 20
      y: 16
      width: 54
      height: parent.height - 16 - 18
    }
  }

  // ── components ──────────────────────────────────────────────────────────

  component Glyph: Item {
    id: g
    property string name: ""
    property color color: panel.fg
    property real size: 20
    property real weight: 1.75
    property bool mirror: false
    readonly property var spec: panel.icons[name] || { f: "", s: "" }
    width: size; height: size
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      transform: Scale { origin.x: g.size / 2; xScale: g.mirror ? -1 : 1 }
      ShapePath {
        scale: Qt.size(g.size / 24, g.size / 24)
        fillColor: g.color
        fillRule: ShapePath.OddEvenFill
        strokeColor: "transparent"
        strokeWidth: -1
        PathSvg { path: g.spec.f || "M0,0" }
      }
      ShapePath {
        scale: Qt.size(g.size / 24, g.size / 24)
        fillColor: "transparent"
        strokeColor: g.spec.s ? g.color : "transparent"
        strokeWidth: g.weight * g.size / 24
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathSvg { path: g.spec.s || "M0,0" }
      }
    }
  }

  component Clip: AnimatedImage {
    property bool front: false
    anchors.fill: parent
    cache: false
    asynchronous: false
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit
    opacity: front ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(260); easing.type: Easing.InOutQuad } }
    visible: opacity > 0.001 && source != ""
    playing: hero.live && visible
    onStatusChanged: if (status === Image.Ready) hero.settle()
  }

  component Battery: Column {
    id: bt
    property string img: ""
    property string imgCharging: ""
    property var batt: null
    readonly property int level: batt ? batt.level : -1
    readonly property bool charging: batt ? batt.charging === true : false
    readonly property color tint: charging ? panel.green : (level >= 0 && level <= 20 ? panel.red : panel.fg)
    width: 61
    spacing: 4
    // Apple's ProxCard stills for each part (case LED shows charging)
    Image {
      anchors.horizontalCenter: parent.horizontalCenter
      width: parent.width; height: 34
      source: Qt.resolvedUrl("clips/" + (bt.charging && bt.imgCharging ? bt.imgCharging : bt.img))
      sourceSize.height: 102
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
      opacity: bt.level < 0 ? 0.45 : 1
      Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }
    }
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 4
      // horizontal capsule, iOS battery style
      Item {
        anchors.verticalCenter: parent.verticalCenter
        width: 24; height: 12
        opacity: bt.level < 0 ? 0.45 : 1
        Rectangle {
          width: 22; height: 12; radius: 3.6
          color: "transparent"
          border.width: 1
          border.color: Qt.alpha(panel.fg, 0.38)
          Rectangle {
            x: 2; y: 2
            height: parent.height - 4
            width: Math.max(bt.level > 0 ? 2.5 : 0, (parent.width - 4) * Math.max(0, bt.level) / 100)
            radius: 1.8
            color: bt.tint
            Behavior on width { NumberAnimation { duration: Style.duration(300); easing.type: Easing.OutCubic } }
          }
        }
        Rectangle { x: 22.6; y: 4; width: 1.6; height: 4; radius: 0.8; color: Qt.alpha(panel.fg, 0.38) }
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: bt.level < 0 ? "—" : bt.level + "%"
        color: panel.fg
        font.family: panel.ui
        font.pixelSize: 11
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
      }
    }
    // charging bolt in a reserved slot under the capsule: nothing shifts
    Item {
      width: parent.width; height: 10
      Glyph {
        anchors.centerIn: parent
        name: "bolt"; size: 10
        color: panel.green
        opacity: bt.charging ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(200) } }
      }
    }
  }

  component ThinSlider: Item {
    id: ts
    property real value: 0
    signal moved(real v)
    height: 22
    readonly property real v: Math.max(0, Math.min(1, value))
    Rectangle {
      id: track
      anchors.verticalCenter: parent.verticalCenter
      x: 9; width: parent.width - 18; height: 4; radius: 2
      color: Qt.alpha(panel.fg, 0.16)
      Rectangle {
        width: track.width * ts.v; height: parent.height; radius: 2
        color: panel.fg
      }
    }
    Rectangle {
      width: 18; height: 18; radius: 9
      anchors.verticalCenter: parent.verticalCenter
      x: track.x + track.width * ts.v - 9
      color: "#ffffff"
      border.width: 0.5
      border.color: Qt.alpha("#000000", 0.12)
      Behavior on x { enabled: !sm.pressed; NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    MouseArea {
      id: sm
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      function at(x) { return Math.max(0, Math.min(1, (x - track.x) / track.width)) }
      onPressed: function(m) { ts.moved(at(m.x)) }
      onPositionChanged: function(m) { if (pressed) ts.moved(at(m.x)) }
      onWheel: function(w) { ts.moved(Math.max(0, Math.min(1, ts.value + (w.angleDelta.y > 0 ? 0.05 : -0.05)))) }
    }
  }

  component Switch: Rectangle {
    id: sw
    property bool on: false
    width: 38; height: 23; radius: 11.5
    color: on ? panel.green : Qt.alpha(panel.fg, 0.18)
    Behavior on color { ColorAnimation { duration: Style.duration(200) } }
    Rectangle {
      width: 19; height: 19; radius: 9.5
      y: 2
      x: sw.on ? sw.width - width - 2 : 2
      color: "#ffffff"
      Behavior on x { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
    }
  }

  component Option: Item {
    id: opt
    property string glyph: ""
    property string label: ""
    property bool on: false
    property bool last: false
    signal toggle()
    width: parent ? parent.width : 0
    height: 36
    Rectangle {
      anchors.fill: parent
      radius: 14
      color: oh.hovered ? Qt.alpha(panel.fg, 0.05) : "transparent"
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    }
    Glyph {
      id: og
      x: 12
      anchors.verticalCenter: parent.verticalCenter
      name: opt.glyph; size: 16
      color: Qt.alpha(panel.fg, 0.85)
    }
    Text {
      anchors.left: og.right
      anchors.leftMargin: 10
      anchors.right: osw.left
      anchors.rightMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: opt.label
      color: panel.fg
      font.family: panel.ui
      font.pixelSize: 12
      elide: Text.ElideRight
    }
    Switch {
      id: osw
      anchors.right: parent.right
      anchors.rightMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      on: opt.on
    }
    // hairline separator, inset past the icon like iOS
    Rectangle {
      visible: !opt.last
      x: 38; width: parent.width - x
      anchors.bottom: parent.bottom
      height: 1
      color: Qt.alpha(panel.fg, 0.08)
    }
    HoverHandler { id: oh; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: opt.toggle() }
  }

  component VolumePill: Item {
    id: vp
    readonly property var audio: panel.sink ? panel.sink.audio : null
    readonly property bool muted: !!audio && audio.muted
    readonly property real value: audio ? Math.max(0, Math.min(1, audio.volume)) : 0
    readonly property real shown: muted ? 0 : value
    readonly property real iconZone: 46

    // shown value eases; drags track the finger directly
    property real fillH: height * shown
    Behavior on fillH { enabled: !va.dragging; NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

    Rectangle {
      anchors.fill: parent
      radius: 20
      color: va.containsMouse ? panel.tileHover : panel.tile
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    }
    // fill: a full-size pill revealed from the bottom (flat top edge)
    Item {
      anchors.bottom: parent.bottom
      width: parent.width
      height: vp.fillH
      clip: true
      Rectangle {
        anchors.bottom: parent.bottom
        width: vp.width; height: vp.height
        radius: 20
        color: panel.fg
      }
    }
    Glyph {
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: 15
      size: 22
      name: vp.muted ? "mute" : (panel.sinkIsPods ? "airpods" : "speaker")
      color: vp.fillH > 26 ? panel.bg : panel.fg
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      y: 10
      textFormat: Text.PlainText
      text: Math.round(vp.value * 100)
      color: vp.fillH > vp.height - 26 ? panel.bg : Qt.alpha(panel.fg, 0.8)
      font.family: panel.ui
      font.pixelSize: 11
      font.weight: Font.DemiBold
      font.features: { "tnum": 1 }
      opacity: va.containsMouse || va.pressed ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
    }
    MouseArea {
      id: va
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      property bool dragging: false
      property real y0: 0
      function at(y) { return Math.max(0, Math.min(1, 1 - y / vp.height)) }
      function set(v) { if (vp.audio) { if (vp.audio.muted && v > 0) vp.audio.muted = false; vp.audio.volume = v } }
      onPressed: function(m) { dragging = false; y0 = m.y }
      onPositionChanged: function(m) {
        if (!pressed) return
        if (!dragging && Math.abs(m.y - y0) > 3) dragging = true
        if (dragging) set(at(m.y))
      }
      onReleased: function(m) {
        if (!dragging) {
          // a tap on the icon mutes, anywhere else jumps there
          if (m.y > vp.height - vp.iconZone) { if (vp.audio) vp.audio.muted = !vp.audio.muted }
          else set(at(m.y))
        }
        dragging = false
      }
      onWheel: function(w) { set(Math.max(0, Math.min(1, vp.value + (w.angleDelta.y > 0 ? 0.05 : -0.05)))) }
    }
  }
}
