import QtQuick

// Ambxst "default" notch silhouette: square top edge (flush with the screen
// edge), rounded bottom corners, and two inverted corners on the top flanks
// so the notch looks carved out of the screen edge. Re-implemented from
// Ambxst's RoundCorner idea (Axenide/Ambxst, AGPL-3.0) — no files copied.
Item {
  id: shape
  property color color: "black"
  property real cornerSize: 14     // inverted flank corners
  property real bottomRadius: 18

  Rectangle {
    anchors.fill: parent
    color: shape.color
    topLeftRadius: 0
    topRightRadius: 0
    bottomLeftRadius: Math.min(shape.bottomRadius, height / 2, width / 2)
    bottomRightRadius: Math.min(shape.bottomRadius, height / 2, width / 2)
    antialiasing: true
  }

  // Each flank overlaps the body by `seam` px so antialiased edges never
  // leave a hairline of background between the corner and the notch.
  readonly property real seam: 1.5
  Flank { x: -shape.cornerSize; side: "left" }
  Flank { x: shape.width - shape.seam; side: "right" }

  component Flank: Canvas {
    id: flank
    property string side: "left"
    y: 0
    width: shape.cornerSize + shape.seam
    height: shape.cornerSize
    antialiasing: true
    readonly property color fill: shape.color
    onFillChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      var r = shape.cornerSize, sm = shape.seam
      ctx.reset()
      ctx.fillStyle = fill
      ctx.beginPath()
      if (side === "left") {
        // concave corner, plus a solid strip running under the notch's edge
        ctx.moveTo(r + sm, 0)
        ctx.lineTo(0, 0)
        ctx.arc(0, r, r, 1.5 * Math.PI, 2 * Math.PI)
        ctx.lineTo(r + sm, r)
      } else {
        ctx.moveTo(0, 0)
        ctx.lineTo(r + sm, 0)
        ctx.arc(r + sm, r, r, 1.5 * Math.PI, Math.PI, true)
        ctx.lineTo(0, r)
      }
      ctx.closePath()
      ctx.fill()
    }
  }
}
