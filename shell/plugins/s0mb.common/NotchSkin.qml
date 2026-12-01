import QtQuick
import qs.Commons

// Makes a stock KeyboardPanel (in a cloned center widget: clock, world clock,
// weather) read as the notch growing down, Ambxst style: the card is
// bar-colored, centred, starts at the screen edge, has a square top with
// inverted flank corners and rounded bottom corners.
// Usage inside the cloned panel file, next to its KeyboardPanel:
//   KeyboardPanel { id: panel; centerOnBar: true; margin: 0; gap: -panel.barThickness
//                   borderSpec: Border.flat("transparent", 0) ... }
//   NotchSkin { panel: panel }
Item {
  id: skin
  property var panel: null
  property Item card: null
  readonly property real flank: Style.space(14)
  readonly property real bottomRadius: Style.space(26)

  // KeyboardPanel's own `contentItem` is an alias to its content list, so
  // walk the window's data list for the BorderSurface card instead.
  function findCard() {
    if (!panel || !panel.data) return
    var kids = panel.data
    for (var i = 0; i < kids.length; i++)
      if (String(kids[i]).indexOf("BorderSurface") === 0) { card = kids[i]; return }
  }
  Timer { interval: 200; repeat: true; running: skin.card === null; onTriggered: skin.findCard() }

  onCardChanged: {
    if (!card) return
    card.color = Qt.binding(function() { return Color.bar.background })
    card.radius = Qt.binding(function() { return skin.bottomRadius })
    squareTop.createObject(card, { side: "left" })
    squareTop.createObject(card, { side: "right" })
    flankCorner.createObject(card, { side: "left" })
    flankCorner.createObject(card, { side: "right" })
  }

  // covers the card's rounded top corners → square top edge
  Component {
    id: squareTop
    Rectangle {
      property string side: "left"
      z: -1
      width: skin.bottomRadius; height: skin.bottomRadius
      x: side === "left" ? 0 : parent.width - width
      y: 0
      color: Color.bar.background
    }
  }

  // inverted corners carving the card out of the screen's top edge
  Component {
    id: flankCorner
    Canvas {
      property string side: "left"
      width: skin.flank; height: skin.flank
      x: side === "left" ? -width : parent.width
      y: 0
      antialiasing: true
      readonly property color fill: Color.bar.background
      onFillChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d"), r = width
        ctx.reset(); ctx.beginPath()
        if (side === "left") { ctx.moveTo(r, 0); ctx.lineTo(0, 0); ctx.arc(0, r, r, 1.5 * Math.PI, 2 * Math.PI) }
        else { ctx.moveTo(0, 0); ctx.lineTo(r, 0); ctx.arc(r, r, r, 1.5 * Math.PI, Math.PI, true) }
        ctx.closePath(); ctx.fillStyle = fill; ctx.fill()
      }
    }
  }
}
