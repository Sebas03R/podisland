import QtQuick

// Audio handoff strip for the island: the buds on the left, a wave of dots
// flowing toward the device that now has the audio, the device, and a label.
//   dir "phone": the iPhone whips in (clips3d/phone-in.webp), screen wakes
//   dir "pc":    the phone spins away (phone-out.webp), then his laptop (lid
//                closed, red light bar) swings in (laptop-in.webp)
// Call play() once the island has started growing.
Item {
  id: root

  property string dir: "phone"
  property string podsName: ""
  property color fg: "white"
  property string fontFamily: ""

  readonly property string clipDir: Qt.resolvedUrl("clips3d/")
  readonly property string budsArt: Qt.resolvedUrl("renders/worn-LR.png")

  function play() {
    clip.playing = false
    clip.source = ""
    clip.source = clipDir + (dir === "phone" ? "phone-in.webp" : "phone-out.webp")
    laptopClip.shown = false
    laptopClip.source = ""
    flow.restart()
  }

  // ── buds ───────────────────────────────────────────────────────────────
  Image {
    id: buds
    anchors.left: parent.left
    anchors.leftMargin: 6
    anchors.verticalCenter: parent.verticalCenter
    height: parent.height * 0.62
    fillMode: Image.PreserveAspectFit
    source: root.budsArt
    mipmap: true
    smooth: true
  }

  // ── dots: a wave running from the buds to the device ──────────────────
  Row {
    id: dots
    anchors.left: buds.right
    anchors.leftMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    spacing: 7
    property real t: 0
    NumberAnimation on t { id: flow; from: 0; to: 3; duration: 2400; running: false }
    Repeater {
      model: 4
      delegate: Rectangle {
        required property int index
        // each dot peaks as the wave front passes it (0.35 s apart)
        readonly property real k: {
          var x = dots.t * 2.2 - index * 0.38
          var f = x - Math.floor(x)
          return x < 0 ? 0 : Math.pow(Math.sin(Math.PI * f), 2)
        }
        width: 6; height: 6; radius: 3
        anchors.verticalCenter: parent.verticalCenter
        color: root.fg
        opacity: 0.18 + 0.82 * k
        scale: 0.7 + 0.55 * k
      }
    }
  }

  // ── device slot ────────────────────────────────────────────────────────
  // phone: portrait clip; laptop (his MSI, lid closed, red light bar): wide
  // clip that takes over the slot once the phone has spun away.
  Item {
    id: slot
    anchors.left: dots.right
    anchors.leftMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    height: parent.height - 4
    width: laptopClip.shown ? height * 0.72 * 310 / 200 : height * 140 / 300
    Behavior on width { enabled: laptopClip.shown; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    AnimatedImage {
      id: clip
      anchors.centerIn: parent
      height: parent.height
      width: height * 140 / 300
      fillMode: Image.PreserveAspectFit
      cache: false
      mipmap: true
      smooth: true
      playing: false
      opacity: laptopClip.shown ? 0 : 1
      Behavior on opacity { NumberAnimation { duration: 140 } }
      onStatusChanged: if (status === Image.Ready) { currentFrame = 0; playing = true }
      // play once: hold the last frame; the phone leaving hands over to the laptop
      onCurrentFrameChanged: if (frameCount > 1 && currentFrame === frameCount - 1) {
        playing = false
        if (root.dir === "pc") laptopClip.start()
      }
    }

    AnimatedImage {
      id: laptopClip
      property bool shown: false
      function start() {
        shown = true
        source = ""
        source = root.clipDir + "laptop-in.webp"
      }
      anchors.centerIn: parent
      height: parent.height * 0.72
      width: height * 310 / 200
      fillMode: Image.PreserveAspectFit
      cache: false
      mipmap: true
      smooth: true
      playing: false
      visible: shown
      onStatusChanged: if (status === Image.Ready) { currentFrame = 0; playing = true }
      onCurrentFrameChanged: if (frameCount > 1 && currentFrame === frameCount - 1) playing = false
    }
  }

  // ── label ──────────────────────────────────────────────────────────────
  Column {
    anchors.left: slot.right
    anchors.leftMargin: 12
    anchors.right: parent.right
    anchors.rightMargin: 8
    anchors.verticalCenter: parent.verticalCenter
    spacing: 1
    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: root.dir === "phone" ? "En el iPhone" : "En la PC"
      color: root.fg
      font.family: root.fontFamily
      font.pixelSize: 15
      font.weight: Font.DemiBold
      elide: Text.ElideRight
    }
    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: root.podsName !== "" ? root.podsName : "AirPods"
      color: Qt.alpha(root.fg, 0.6)
      font.family: root.fontFamily
      font.pixelSize: 12
      elide: Text.ElideRight
    }
  }
}
