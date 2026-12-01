import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons

// A card that grows out of the center island pill (IslandBus center rect)
// and shrinks back into it. Used by the OSD, notifications, media and AirPods
// overlays so they all read as the same dynamic island.
//
// Smoothness rules (he wants one continuous motion, never "in parts"):
//  - the layer stays mapped all the time (empty input mask while idle), so no
//    frame is lost to mapping when it opens;
//  - ONE progress value drives x, width, height and radius together, so the
//    shape never grows on one axis before the other;
//  - at progress 0 the card is pixel-identical to the pill under it, so the
//    island itself appears to stretch; content fades with the same progress.
//
//   shown        grow (true) / collapse (false)
//   targetW/H    size of the expanded card (changes while open are eased)
//   interactive  take pointer input while shown (else click-through)
//   progress     0 = pill, 1 = full card (read-only for content timing)
PanelWindow {
  id: win

  property bool shown: false
  // name used for IslandBus handoff (defaults to the layer name)
  property string busName: layerName
  // grow only once any other island card has folded away
  // Grow only once the layer is really on screen (mapped) and any other
  // island card has folded away — so no frame of the growth is lost.
  readonly property bool growing: shown && backingWindowVisible && !IslandBus.othersDrawn(busName)
  property real targetW: 320
  property real targetH: 80
  property bool interactive: false
  property string layerName: "s0mb-island"
  property real cardRadius: Style.space(30)
  property int growMs: 560
  property int shrinkMs: 340
  // progress at which the content starts to fade in (0.45 = second half)
  property real contentFrom: 0.45
  // Render the content once, invisibly, so heavy content (the 3D AirPods)
  // has its GPU pipeline ready before the first real open — no empty island.
  property bool prewarm: false
  // pin to one output (notifications run one surface per screen); default = focused
  property var screenOverride: null
  property int focusMode: WlrKeyboardFocus.None
  default property alias content: holder.data
  readonly property alias card: shape
  readonly property real progress: p
  readonly property bool settled: growing && p >= 0.999

  property real p: growing ? 1 : 0
  onPChanged: IslandBus.setDrawn(busName, p > 0.001)
  Behavior on p {
    NumberAnimation {
      duration: win.growing ? Style.duration(win.growMs) : Style.duration(win.shrinkMs)
      easing.type: Easing.Bezier
      // grow: quick start, long soft settle; shrink: gentle in and out
      easing.bezierCurve: win.growing ? [0.22, 1.0, 0.36, 1.0, 1, 1] : [0.45, 0.0, 0.3, 1.0, 1, 1]
    }
  }

  // Size changes while open (a second notification, longer OSD text) glide.
  property real tw: targetW
  property real th: targetH
  Behavior on tw { NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic } }
  Behavior on th { NumberAnimation { duration: Style.duration(240); easing.type: Easing.OutCubic } }

  readonly property var focusedScreen: {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    var list = Quickshell.screens
    for (var i = 0; i < list.length; i++) if (list[i].name === name) return list[i]
    return list.length > 0 ? list[0] : null
  }
  screen: screenOverride ? screenOverride : focusedScreen

  WlrLayershell.namespace: layerName
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: focusMode
  exclusionMode: ExclusionMode.Ignore
  // Only as wide as the card (centred by the compositor when neither left nor
  // right is anchored): small layers are cheap to keep and to composite.
  anchors { top: true }
  implicitWidth: Math.ceil(Math.max(targetW, IslandBus.centerW)) + 2 * Style.space(14) + 16
  // Fixed per card (resizing a live layer surface blanks it for a frame), and
  // only as tall as the card needs: big transparent layers cost compositing.
  property int fixedHeight: 0
  implicitHeight: fixedHeight > 0 ? fixedHeight : Math.ceil(targetH) + 48
  color: "transparent"
  // Mapped only while needed: idle overlay layers are blended by the
  // compositor on every frame, which made the whole desktop feel laggy.
  // keepMapped: stay mapped (invisible) for heavy content — re-creating a
  // View3D's renderer after an unmap crashes Qt Quick 3D (QSSGRenderRoot::reindex).
  property bool keepMapped: false
  visible: shown || p > 0.001 || prewarm || keepMapped
  mask: Region { item: win.interactive && win.growing ? shape : null }

  // window is centred on its screen; convert the global pill x into it
  readonly property real winLeft: screen ? (screen.width - width) / 2 : 0
  readonly property real pillX: IslandBus.hasCenter ? IslandBus.centerX - (screen ? screen.x : 0) - winLeft : (width - 200) / 2
  readonly property real pillY: IslandBus.hasCenter ? IslandBus.centerY - (screen ? screen.y : 0) : 3
  readonly property real pillW: IslandBus.hasCenter ? IslandBus.centerW : 200
  readonly property real pillH: IslandBus.hasCenter ? IslandBus.centerH : 28

  function lerp(a, b, t) { return a + (b - a) * t }

  // Notch silhouette (square top flush with the screen edge, inverted top
  // corners, rounded bottom) that grows from the bar's notch.
  Item {
    id: shape
    readonly property real cx: win.pillX + win.pillW / 2
    width: win.lerp(win.pillW, Math.max(win.pillW, win.tw), win.p)
    height: win.lerp(win.pillH, Math.max(win.pillH, win.th), win.p)
    x: cx - width / 2
    y: win.pillY
    // Identical to the bar notch at p = 0, so hiding it there is invisible.
    visible: win.p > 0.001 || win.prewarm
    readonly property real closedR: Math.min(win.pillH / 2, Style.space(18))

    NotchShape {
      anchors.fill: parent
      // never drawn while idle/prewarming: it would cover the bar's notch
      visible: win.p > 0.001
      color: Color.bar.background
      cornerSize: Math.min(Style.space(14), win.pillH)
      bottomRadius: win.lerp(shape.closedR, win.cardRadius, win.p)
    }

    Item {
      id: holder
      anchors.fill: parent
      clip: true
      // content fades in with the growth (from contentFrom), leaves first
      opacity: Math.max(win.prewarm ? 0.004 : 0, Math.min(1, (win.p - win.contentFrom) / Math.max(0.1, 0.9 - win.contentFrom)))
      visible: opacity > 0.001
    }
  }
}
