import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs.Commons
import "../s0mb.common"

// Now-playing live activity for the center island (Omarchy 4.5 port of the
// old s0mb.island media mode). Talks to MPRIS directly because 4.5 no longer
// lets one plugin reach another plugin's service.
//   track change → the island grows a little into a compact strip (art,
//                  title, artist, equalizer) for a few seconds, like iOS
//   hover / click on the strip → it expands into the full player card
//   `omarchy-shell island media` (ears click) → full card right away
// The resting "playing" state lives in the ears (s0mb.ears): art on the
// left of the clock, equalizer on the right.
Item {
  id: svc

  property var shell: null

  readonly property var player: IslandBus.pickPlayer(Mpris.players ? Mpris.players.values : [], false)
  readonly property string title: player ? String(player.trackTitle || "") : ""
  readonly property string artist: player ? String(player.trackArtist || "") : ""
  readonly property string art: player ? String(player.trackArtUrl || "") : ""
  readonly property bool playing: player ? player.isPlaying === true : false

  property bool open: false
  property bool expanded: false
  property bool hovered: false
  property string lastKey: ""

  function show(ms, full) {
    expanded = full === true
    open = true
    closeTimer.interval = ms || 3200
    closeTimer.restart()
  }

  // Only music pops it on its own (IslandBus.isMusic): a YouTube video in a
  // browser stays quiet; `island media` / `peek` still work for any player.
  // Track changes (not pause/resume) pop the compact strip. Spotify sends the
  // title before the art URL, so wait a beat for both to settle.
  function trackKey() { return title + "\u0001" + artist }
  onTitleChanged: pending.restart()
  onArtistChanged: pending.restart()
  Timer {
    id: pending
    interval: 350
    onTriggered: {
      var key = svc.trackKey()
      if (svc.title !== "" && key !== svc.lastKey && svc.lastKey !== "" && svc.playing
          && IslandBus.isMusic(svc.player)) {
        if (svc.open) { closeTimer.restart() }   // already up: just refresh
        else svc.show(3400, false)
      }
      if (svc.title !== "") svc.lastKey = key
      svc.lastPlaying = svc.playing
    }
  }

  // Pause / resume pops the strip too (bars drop flat on pause). Spotify
  // flips the state around track changes, so only act once it settles and
  // the track is the same one.
  property bool lastPlaying: false
  onPlayingChanged: playPending.restart()
  Timer {
    id: playPending
    interval: 450
    onTriggered: {
      if (svc.playing === svc.lastPlaying) return
      svc.lastPlaying = svc.playing
      if (svc.title === "" || svc.trackKey() !== svc.lastKey || pending.running) return
      if (!IslandBus.isMusic(svc.player)) return
      if (svc.open) closeTimer.restart()
      else svc.show(2600, false)
    }
  }
  Component.onCompleted: lastPlaying = playing

  onOpenChanged: { IslandBus.setOpen("media", open, 10); if (!open) expanded = false }

  Timer {
    id: closeTimer
    onTriggered: {
      if (svc.hovered) { interval = 1500; restart(); return }
      svc.open = false
    }
  }
  // hovering the strip expands it into the full card
  onHoveredChanged: if (hovered && open) { expanded = true; closeTimer.interval = 2500; closeTimer.restart() }

  // Keep the progress bar moving while the full card is up.
  Timer {
    interval: 1000
    repeat: true
    running: win.shown && svc.expanded && svc.player !== null
    onTriggered: if (svc.player) svc.player.positionChanged()
  }

  IpcHandler {
    target: "island"
    function media(): string { svc.show(6000, true); return svc.title }
    function peek(): string { svc.show(3400, false); return svc.title }
    function hide(): string { svc.open = false; return "ok" }
    function state(): string {
      return JSON.stringify({ owner: IslandBus.owner, requests: IslandBus.requests,
                              center: [IslandBus.centerX, IslandBus.centerY, IslandBus.centerW, IslandBus.centerH],
                              media: { title: svc.title, artist: svc.artist, playing: svc.playing,
                                       player: svc.player ? String(svc.player.identity) : "",
                                       music: IslandBus.isMusic(svc.player),
                                       open: svc.open, expanded: svc.expanded } })
    }
  }

  IslandMorph {
    id: win
    layerName: "s0mb-island-media"
    shown: svc.open && svc.player !== null && IslandBus.owner === "media"
    interactive: true
    targetW: svc.expanded ? Style.space(380) : Style.space(330)
    targetH: svc.expanded ? Style.space(104) : Style.space(58)
    // fixed layer height (resizing a live layer surface blanks a frame)
    fixedHeight: Math.ceil(Style.space(104)) + 48
    cardRadius: svc.expanded ? Style.space(30) : Style.space(22)

    HoverHandler { onHoveredChanged: svc.hovered = hovered }
    TapHandler { enabled: !svc.expanded; onTapped: { svc.expanded = true; closeTimer.interval = 4000; closeTimer.restart() } }

    // ── compact strip ───────────────────────────────────────────────────
    Item {
      id: compact
      anchors.fill: parent
      opacity: svc.expanded ? 0 : 1
      visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

      ClippingRectangle {
        id: smallArt
        x: Style.space(12)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(9)
        width: Style.space(34); height: width
        radius: Style.space(8)
        color: Qt.alpha(Color.bar.text, 0.08)
        Image {
          anchors.fill: parent
          source: svc.art
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          sourceSize.width: 96; sourceSize.height: 96
        }
      }

      Column {
        anchors.left: smallArt.right
        anchors.leftMargin: Style.space(10)
        anchors.right: eq.left
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: smallArt.verticalCenter
        spacing: 0
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: svc.title
          color: Color.bar.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: svc.artist
          color: Qt.alpha(Color.bar.text, 0.6)
          font.family: Style.font.family
          font.pixelSize: Style.font.body - 2
          elide: Text.ElideRight
        }
      }

      Row {
        id: eq
        anchors.right: parent.right
        anchors.rightMargin: Style.space(16)
        anchors.verticalCenter: smallArt.verticalCenter
        spacing: Style.space(2)
        height: Style.space(16)
        Repeater {
          model: [520, 380, 640, 450]
          delegate: Rectangle {
            id: bar
            required property int modelData
            required property int index
            anchors.bottom: parent.bottom
            width: Style.space(3)
            radius: width / 2
            color: Color.accent
            height: eq.height * 0.3
            SequentialAnimation on height {
              running: compact.visible && svc.playing
              loops: Animation.Infinite
              NumberAnimation { to: eq.height * (0.55 + 0.12 * index); duration: modelData; easing.type: Easing.InOutSine }
              NumberAnimation { to: eq.height * 0.2; duration: modelData * 0.8; easing.type: Easing.InOutSine }
            }
            // paused: settle into flat dots
            NumberAnimation { id: drop; target: bar; property: "height"; to: bar.width; duration: 320; easing.type: Easing.OutCubic }
            Connections { target: svc; function onPlayingChanged() { if (!svc.playing) drop.restart() } }
            Component.onCompleted: if (!svc.playing) height = width
            opacity: svc.playing ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: 320 } }
          }
        }
      }
    }

    // ── full card ───────────────────────────────────────────────────────
    Item {
      id: full
      anchors.fill: parent
      opacity: svc.expanded ? 1 : 0
      visible: opacity > 0.01
      Behavior on opacity { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

      ClippingRectangle {
        id: artBox
        x: Style.space(12); y: Style.space(12)
        width: parent.height - Style.space(24); height: width
        radius: Style.space(12)
        color: Qt.alpha(Color.bar.text, 0.08)
        Image {
          anchors.fill: parent
          source: svc.art
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
          sourceSize.width: 160; sourceSize.height: 160
        }
      }

      Column {
        anchors.left: artBox.right
        anchors.leftMargin: Style.space(12)
        anchors.right: parent.right
        anchors.rightMargin: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: svc.title
          color: Color.bar.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body + 1
          font.weight: Font.DemiBold
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: svc.artist
          color: Qt.alpha(Color.bar.text, 0.6)
          font.family: Style.font.family
          font.pixelSize: Style.font.body - 1
          elide: Text.ElideRight
        }

        // progress
        Rectangle {
          width: parent.width
          height: Style.space(4)
          radius: height / 2
          color: Qt.alpha(Color.bar.text, 0.15)
          visible: svc.player && svc.player.lengthSupported && svc.player.length > 0
          Rectangle {
            height: parent.height
            radius: height / 2
            color: Color.bar.text
            width: svc.player && svc.player.length > 0 ? parent.width * Math.min(1, svc.player.position / svc.player.length) : 0
          }
        }

        Row {
          spacing: Style.space(18)
          Ctl { glyph: "󰒮"; onClicked: if (svc.player) svc.player.previous() }
          Ctl { glyph: svc.playing ? "󰏤" : "󰐊"; onClicked: if (svc.player) svc.player.togglePlaying() }
          Ctl { glyph: "󰒭"; onClicked: if (svc.player) svc.player.next() }
        }
      }
    }
  }

  component Ctl: Text {
    id: ctl
    property string glyph: ""
    signal clicked()
    textFormat: Text.PlainText
    text: glyph
    color: Color.bar.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body + 4
    TapHandler { onTapped: ctl.clicked() }
  }
}
