import QtQuick
import QtQuick.Shapes

// Island card for AirPods: Apple ProxCard animation + battery rings.
// `pods` is LibrePods' exported state ($XDG_RUNTIME_DIR/librepods/state.json).
Item {
  id: card

  property var pods: ({})
  property bool active: false
  property string reason: ""          // "lid" | "connect" | "manual"
  property color fg: "white"
  property color accent: "#34c759"
  property string fontFamily: ""

  readonly property color good: "#34c759"
  readonly property color low: "#ff453a"

  function comp(name) {
    var c = pods && pods[name] ? pods[name] : null
    return c && c.available && c.level >= 0 ? c : null
  }

  readonly property string title: {
    var n = pods && pods.name ? String(pods.name) : ""
    return n !== "" ? n : "AirPods Pro"
  }
  // lid info is only trusted while BLE adverts are fresh; when closing
  // (exiting) the card says what is actually happening
  readonly property bool lidFresh: !!pods && pods.bleSeenMs > 0 && Date.now() - pods.bleSeenMs < 8000
  readonly property string subtitle: {
    if (!pods) return ""
    if (exiting) return pods.connected ? "Guardando…" : "Desconectados"
    if (reason === "nearby") return "Cerca · en el estuche"
    if (pods.lid === "open" && lidFresh && !pods.connected) return "Estuche abierto"
    var modes = ["Sin control de ruido", "Cancelación de ruido", "Transparencia", "Adaptativo"]
    var m = modes[pods.noiseMode] || ""
    return pods.connected ? (m !== "" ? "Conectados · " + m : "Conectados") : "Desconectados"
  }

  // ── animation: our 3D model, pre-rendered ─────────────────────────────
  // Same motion as the old live 3D card, rendered offline at 4x supersampling
  // with the product-shot lighting (clips3d/*.webp, 60 fps, transparent;
  // renderer: render3d/ next to this file — shell.qml + clips.js + run.sh).
  // States: in (both in the case), L, R, LR (which buds are out).
  //   intro → still-in             case turns in and opens
  //   still-X → X-to-Y → still-Y   a bud comes out / goes back
  //   close-X                      buds go back and the lid shuts
  // Every clip starts/ends on the same pose as the stills, so all swaps are
  // hard cuts between identical frames: one continuous motion.
  signal outroDone()
  signal settled()          // a bud transition finished and nothing else is pending
  property bool compact: false

  function inCase(side) {
    var c = pods ? pods[side] : null
    var ear = side === "left" ? (pods && pods.leftInEar) : (pods && pods.rightInEar)
    return !!(c && c.available && c.charging === true && !ear)
  }
  // debounced case membership from the service ("L", "R", "LR", "");
  // "?" = standalone use, read it from pods directly
  property string caseBuds: "?"
  readonly property bool leftIn: caseBuds === "?" ? inCase("left") : caseBuds.indexOf("L") >= 0
  readonly property bool rightIn: caseBuds === "?" ? inCase("right") : caseBuds.indexOf("R") >= 0
  readonly property bool connected: !!pods && pods.connected === true
  // buds count as "out" only while connected (stale in-case data otherwise)
  readonly property string want: {
    if (!connected) return "in"
    var k = (leftIn ? "" : "L") + (rightIn ? "" : "R")
    return k === "" ? "in" : k
  }

  property bool exiting: false
  property string at: "in"          // state the current/last clip ends in
  property string playingKey: ""

  // idle states are stills (the exact first/last frame of every transition),
  // so swapping clips never jumps; life comes from the float on `stage`.
  function clipUrl(key) {
    return Qt.resolvedUrl("clips3d/" + key + (key.indexOf("still-") === 0 ? ".png" : ".webp"))
  }

  Item {
    id: stage
    // compact: just the animation, centered (a bud put in / taken out)
    anchors.left: card.compact ? undefined : parent.left
    anchors.horizontalCenter: card.compact ? parent.horizontalCenter : undefined
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: Math.round(parent.height * 1.05)

    // gentle float on the whole picture: one endless motion, independent of
    // which clip is playing, so nothing ever "restarts"
    property real t: 0
    NumberAnimation on t { from: 0; to: Math.PI * 2; duration: 5200; loops: Animation.Infinite; running: card.visible && card.active }
    transform: Translate { y: 2.5 * Math.sin(stage.t) }

    property int front: 0
    function clipAt(i) { return i === 0 ? l0 : l1 }
    function frontLayer() { return clipAt(front) }

    // Hard swap to the next clip, but only once its first frame is decoded:
    // the old layer stays on screen until then, so no blank frame ever shows.
    property var pending: null
    function play(key, fade) {
      var next = clipAt(1 - front)
      next.key = key
      next.playing = false
      next.source = card.clipUrl(key)
      next.currentFrame = 0
      card.playingKey = key
      pending = next
      commit()
    }
    function commit() {
      if (!pending || pending.status !== Image.Ready) return
      var n = pending
      pending = null
      n.playing = n.frameCount > 1
      front = n === l0 ? 0 : 1
    }

    function frameTick(l) {
      if (l !== frontLayer() || l.frameCount < 2 || l.currentFrame !== l.frameCount - 1) return
      var k = l.key
      if (k.indexOf("close-") === 0) { l.playing = false; card.outroDone(); return }
      if (k === "intro") { card.at = "in"; card.advance(); return }
      if (k.indexOf("-to-") > 0) {
        card.at = k.split("-to-")[1]; card.advance()
        if (card.want === card.at) card.settled()
        return
      }
    }

    AnimatedImage {
      id: l0
      property string key: ""
      anchors.fill: parent
      fillMode: Image.PreserveAspectFit
      smooth: true; mipmap: true
      cache: false            // decode on the fly (cached frames would be hundreds of MB)
      playing: false
      opacity: stage.front === 0 ? 1 : 0
      onOpacityChanged: if (opacity === 0) playing = false
      onCurrentFrameChanged: stage.frameTick(l0)
      onStatusChanged: if (stage.pending === l0) stage.commit()
    }
    AnimatedImage {
      id: l1
      property string key: ""
      anchors.fill: parent
      fillMode: Image.PreserveAspectFit
      smooth: true; mipmap: true
      cache: false
      playing: false
      opacity: stage.front === 1 ? 1 : 0
      onOpacityChanged: if (opacity === 0) playing = false
      onCurrentFrameChanged: stage.frameTick(l1)
      onStatusChanged: if (stage.pending === l1) stage.commit()
    }
  }

  // Pick the next clip from where we are (`at`) toward what we want.
  // nearby notice: closed case, no motion
  function playNearby() { exiting = false; at = "closed"; stage.play("still-closed", false) }
  function advance() {
    if (at === "closed") return
    if (exiting) { stage.play("close-" + at, false); return }
    if (want !== at) stage.play(at + "-to-" + want, false)
    else stage.play("still-" + at, false)
  }

  // react to bud changes only while resting on a still; a running transition
  // finishes first and advance() then heads for the new target
  onWantChanged: if (active && playingKey.indexOf("still-") === 0) advance()

  // out-state key ("in", "L", "R", "LR") for a set of buds in the case
  function outKey(inCaseLetters) {
    var k = (inCaseLetters.indexOf("L") >= 0 ? "" : "L") + (inCaseLetters.indexOf("R") >= 0 ? "" : "R")
    return k === "" ? "in" : k
  }
  // case-opening clip only when both buds are in it; if one is already out
  // (in an ear) start straight on the real pose instead of making it "rise"
  function playIntro() {
    exiting = false
    if (want !== "in") { playFrom(want); return }
    at = "in"; stage.play("intro", false)
  }
  // start already open, in the pose the buds were in, and animate only the
  // change (a bud taken out of / put back into the case)
  function playFrom(key) { exiting = false; at = key; advance() }
  // disconnect / lid closed: the buds that are out go back, the lid shuts
  function playExit() {
    exiting = true
    if (playingKey === "") { at = want; advance(); return }
    if (playingKey.indexOf("still-") === 0) advance()
  }
  // plain dismiss: no clip, the island just collapses around the current pose
  function playOutro() { outroDone() }

  // ── text + batteries ───────────────────────────────────────────────────
  Column {
    id: info
    visible: !card.compact
    anchors.left: stage.right
    anchors.leftMargin: 4
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    spacing: 12

    Column {
      spacing: 2
      width: parent.width
      Text {
        width: parent.width
        text: card.title
        color: card.fg
        font.family: card.fontFamily
        font.pixelSize: 15
        font.weight: Font.DemiBold
        // long names ("AirPods Pro de Sebastian") wrap instead of cutting off
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
      }
      Text {
        width: parent.width
        text: card.subtitle
        color: Qt.alpha(card.fg, 0.6)
        font.family: card.fontFamily
        font.pixelSize: 11
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
      }
    }

    // only the batteries we actually know; no empty dials
    Row {
      spacing: 14
      visible: !!(card.comp("left") || card.comp("right") || card.comp("case"))
      Gauge { label: "Izq."; batt: card.comp("left"); delay: 450; active: card.active; fg: card.fg; fontFamily: card.fontFamily }
      Gauge { label: "Der."; batt: card.comp("right"); delay: 560; active: card.active; fg: card.fg; fontFamily: card.fontFamily }
      Gauge { label: "Estuche"; batt: card.comp("case"); delay: 670; active: card.active; fg: card.fg; fontFamily: card.fontFamily }
    }
  }

  component Gauge: Column {
    id: g
    property string label: ""
    property var batt: null
    property int delay: 0
    // inline components can't see the card's ids, so everything comes in here
    property bool active: false
    property color fg: "white"
    property color good: "#34c759"
    property color low: "#ff453a"
    property string fontFamily: ""
    readonly property int level: batt ? batt.level : -1
    visible: batt !== null
    readonly property bool charging: batt ? batt.charging === true : false
    readonly property color ringColor: level < 0 ? Qt.alpha(g.fg, 0.25)
      : charging ? g.good : (level <= 20 ? g.low : g.fg)
    property real shown: 0
    spacing: 4
    opacity: shown
    scale: 0.85 + 0.15 * shown

    onActiveChanged: {
      if (active) { shown = 0; pop.restart() } else { pop.stop() }
    }
    SequentialAnimation {
      id: pop
      PauseAnimation { duration: g.delay }
      NumberAnimation { target: g; property: "shown"; to: 1; duration: 420; easing.type: Easing.OutBack }
    }
    Component.onCompleted: if (active) pop.restart()

    Item {
      width: 50; height: 50
      x: (g.width - width) / 2
      // GPU arc (Shapes) instead of a Canvas: no CPU repaint every frame
      Shape {
        id: ring
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real frac: g.level < 0 ? 0 : g.level / 100 * g.shown
        readonly property real r: width / 2 - 3
        ShapePath {
          strokeColor: Qt.alpha(g.fg, 0.14); strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
          PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.r; radiusY: ring.r; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
          strokeColor: g.ringColor; strokeWidth: 4; fillColor: "transparent"; capStyle: ShapePath.RoundCap
          PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.r; radiusY: ring.r; startAngle: -90; sweepAngle: 360 * ring.frac }
        }
      }
      Text {
        anchors.centerIn: parent
        text: g.level < 0 ? "—" : g.level + (g.charging ? "" : "%")
        color: g.fg
        font.family: g.fontFamily
        font.pixelSize: g.charging ? 12 : 13
        font.weight: Font.DemiBold
      }
      Text {
        visible: g.charging
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 6
        text: "󱐋"
        color: g.good
        font.pixelSize: 10
      }
    }
    Text {
      x: (g.width - width) / 2
      text: g.label
      color: Qt.alpha(g.fg, 0.65)
      font.family: g.fontFamily
      font.pixelSize: 10
    }
  }
}
