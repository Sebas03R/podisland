import QtQuick
import qs.Commons
import qs.Ui
import "../s0mb.common"

// Ambxst-style look on top of the stock Omarchy 4.5 bar (bar background
// "none"), without replacing the bar: this zero-size widget walks its own
// parent chain to the bar's section containers (LeftModules, the center
// sections, RightModules; matched by QML type name) and paints, behind the
// stock widgets:
//   - one rounded chip per widget in the left and right sections
//     (ModuleSlot children, spaced apart), like Ambxst's bar buttons;
//   - the center "notch": flush with the top edge, square on top, rounded
//     below, with two inverted corners carving it out of the screen edge.
// The notch's global rect goes on IslandBus so overlays grow out of it.
//
// Instances: main one first in `left`; {"role": "edge"} last in `right`
// (both are blank spacers that keep the chips off the screen edges).
// Right-section extras (tray, layout, agents, monitor) only show while the
// pointer is over the right side.
BarWidget {
  id: root
  moduleName: "s0mb.islands"

  readonly property bool isEdge: settings && settings.role === "edge"
  readonly property int edgeGap: Style.space(10)
  implicitWidth: edgeGap
  implicitHeight: barSize
  visible: true

  readonly property int chipGap: Style.space(5)
  readonly property int chipPadX: Style.space(3)
  readonly property int gapY: Style.space(3)
  readonly property int notchPadX: Style.space(14)
  readonly property int notchCorner: Math.min(Style.space(14), barSize)
  readonly property color surface: Color.bar.background

  property Item barRoot: null
  property Item leftBox: null
  property Item rightBox: null
  property var centerParts: []
  property var chips: []          // [{x, y, w, h}] in barRoot coords
  property rect notch: Qt.rect(0, 0, 0, 0)

  readonly property var extraIds: ["omarchy.tray", "omarchy.keyboard-layout", "omarchy.agents", "omarchy.monitor"]
  property var rightHover: null
  property bool extrasOpen: false
  Timer { id: collapseTimer; interval: 700; onTriggered: root.extrasOpen = false }
  onExtrasOpenChanged: applyExtras()

  function typeOf(item) { return String(item) }

  function findBarRoot() {
    var p = root.parent
    while (p) {
      var hasLeft = false, hasRight = false
      for (var i = 0; i < p.children.length; i++) {
        var t = typeOf(p.children[i])
        if (t.indexOf("LeftModules") === 0) hasLeft = true
        if (t.indexOf("RightModules") === 0) hasRight = true
      }
      if (hasLeft && hasRight) return p
      p = p.parent
    }
    return null
  }

  function bind() {
    var r = findBarRoot()
    if (!r) return false
    var left = null, right = null, center = null
    for (var i = 0; i < r.children.length; i++) {
      var c = r.children[i], t = typeOf(c)
      if (t.indexOf("LeftModules") === 0) left = c
      else if (t.indexOf("RightModules") === 0) right = c
      else if (t.indexOf("CenterModules") === 0) center = c
    }
    var parts = []
    if (center) {
      for (var j = 0; j < center.children.length; j++) {
        var s = center.children[j]
        if (typeOf(s).indexOf("CenterSections") !== 0) continue
        for (var k = 0; k < s.children.length; k++) parts.push(s.children[k])
      }
    }
    barRoot = r; leftBox = left; rightBox = right; centerParts = parts
    // room between chips (ModuleList is a GridLayout)
    if (left && left.columnSpacing !== undefined) left.columnSpacing = chipGap
    if (right && right.columnSpacing !== undefined) right.columnSpacing = chipGap
    if (right && !rightHover) {
      rightHover = Qt.createQmlObject('import QtQuick; HoverHandler {}', right, "islandsRightHover")
      rightHover.hoveredChanged.connect(function() {
        if (rightHover.hovered) { collapseTimer.stop(); root.extrasOpen = true }
        else collapseTimer.restart()
      })
    }
    applyExtras()
    return true
  }

  // With a clear bar the stock bar picks its text colour from the wallpaper
  // (dark text on a light wallpaper), which vanishes on the dark chips. Find
  // the bar object through any stock widget's `bar` and keep the theme text.
  property var barObj: null
  function findBarObj(it, depth) {
    if (!it || depth > 6 || barObj) return
    if (it.bar && it.bar.useTransparentForeground !== undefined) { barObj = it.bar; return }
    for (var i = 0; i < it.children.length; i++) findBarObj(it.children[i], depth + 1)
  }
  function pinForeground() {
    if (!barObj && rightBox) findBarObj(rightBox, 0)
    if (barObj && barObj.useTransparentForeground) barObj.useTransparentForeground = false
    // A clear bar stays opaque (solid black strip) until omarchy-bar-text-color
    // samples the wallpaper (~0.4 s, longer at startup). The islands pin the
    // theme text anyway, so go clear right away.
    if (barObj && barObj.requestedTransparent === true && barObj.transparent === false) barObj.transparent = true
  }

  function applyExtras() {
    if (!rightBox || isEdge) return
    for (var i = 0; i < rightBox.children.length; i++) {
      var slot = rightBox.children[i]
      if (slot.moduleName === undefined || extraIds.indexOf(String(slot.moduleName)) === -1) continue
      if (extrasOpen) {
        slot.opacity = 0
        slot.visible = true
        fadeIn.createObject(root, { target: slot }).start()
      } else {
        slot.visible = false
      }
    }
  }
  Component {
    id: fadeIn
    NumberAnimation {
      property: "opacity"; to: 1
      duration: Style.duration(220); easing.type: Easing.OutCubic
      onFinished: destroy()
    }
  }

  function slotRects(box, out) {
    if (!box) return
    for (var i = 0; i < box.children.length; i++) {
      var s = box.children[i]
      if (s.moduleName === undefined || !s.visible || s.width < 2) continue
      var id = String(s.moduleName)
      if (id === "s0mb.islands" || id === "omarchy.spacer" || id === "s0mb.workspaces") continue
      var p = s.mapToItem(barRoot, 0, 0)
      out.push({ x: p.x - chipPadX, w: s.width + chipPadX * 2, o: s.opacity })
    }
  }

  function centerRect() {
    var x0 = 1e9, x1 = -1e9
    for (var i = 0; i < centerParts.length; i++) {
      var it = centerParts[i]
      if (!it || !it.visible || it.width < 2) continue
      var p = it.mapToItem(barRoot, 0, 0)
      x0 = Math.min(x0, p.x); x1 = Math.max(x1, p.x + it.width)
    }
    return x1 > x0 ? { x: x0, w: x1 - x0 } : null
  }

  // The bar rebuilds its section tree when its size or position changes;
  // rebind whenever this widget no longer hangs under the bound root.
  function stillBound() {
    for (var p = root.parent; p; p = p.parent) if (p === barRoot) return true
    return false
  }

  function sync() {
    if (isEdge) return
    if (barRoot && !stillBound()) { barRoot = null; barObj = null }
    if (!barRoot && !bind()) return
    pinForeground()
    var h = barRoot.height
    var list = []
    slotRects(leftBox, list)
    slotRects(rightBox, list)
    chips = list
    var c = centerRect()
    // Ambxst keeps a notch even when nothing sits in it
    var minW = Style.space(150)
    if (!c) c = { x: barRoot.width / 2, w: 0 }
    if (c.w + notchPadX * 2 < minW) { var grow = (minW - notchPadX * 2 - c.w) / 2; c = { x: c.x - grow, w: c.w + grow * 2 } }
    if (c) {
      notch = Qt.rect(c.x - notchPadX, 0, c.w + notchPadX * 2, h - gapY)
      var g = barRoot.mapToGlobal(notch.x, 0)
      IslandBus.setCenter(g.x, g.y, notch.width, notch.height)
    }
  }

  Timer {
    interval: 120
    repeat: true
    running: !root.isEdge
    triggeredOnStart: true
    onTriggered: root.sync()
  }

  // ── chips (fixed pool, so 120 ms updates never recreate items) ──────────
  // one layer parented into the bar; the pooled chips live inside it
  Item {
    id: chipLayer
    parent: root.isEdge ? null : root.barRoot
    z: -100
    visible: parent !== null
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0

  Repeater {
    model: root.isEdge ? 0 : 24
    delegate: Rectangle {
      required property int index
      readonly property var c: index < root.chips.length ? root.chips[index] : null
      visible: c !== null
      x: c ? c.x : 0
      y: root.gapY
      width: c ? c.w : 0
      height: root.barRoot ? root.barRoot.height - root.gapY * 2 : 0
      radius: height / 2
      color: root.surface
      opacity: c ? c.o : 0
      Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    }
  }
  }

  // ── notch ──────────────────────────────────────────────────────────────
  Item {
    id: notchItem
    parent: root.isEdge ? null : root.barRoot
    z: -100
    visible: parent !== null && root.notch.width > 0
    // whole pixels: a fractional edge antialiases into a light hairline
    x: Math.round(root.notch.x); y: 0
    width: Math.round(root.notch.width); height: Math.round(root.notch.height)
    Behavior on x { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

    NotchShape {
      anchors.fill: parent
      color: root.surface
      cornerSize: root.notchCorner
      bottomRadius: Math.min(height / 2, root.notchCorner + 4)
    }

  }

  // Click the notch's padding (either side of the clock) → dashboard. These
  // strips sit above the bar's own gesture area; the clock keeps its clicks.
  Repeater {
    model: root.isEdge ? 0 : 2
    delegate: MouseArea {
      required property int index
      parent: root.barRoot
      z: 100
      x: index === 0 ? notchItem.x : notchItem.x + notchItem.width - width
      y: 0
      width: root.notchPadX
      height: notchItem.height
      cursorShape: Qt.PointingHandCursor
      onClicked: IslandBus.toggleDashboard()
    }
  }
}
