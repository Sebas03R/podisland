import QtQuick
import Quickshell
import Quickshell.Wayland
import "airpods"
import "clips.js" as Clips

// Offline renderer: steps every clip frame by frame and saves PNGs.
ShellRoot {
  PanelWindow {
    id: win
    anchors { top: true; left: true }
    margins { top: 20; left: 20 }
    implicitWidth: 720; implicitHeight: 560
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // below every window: renders behind his work instead of on top of it
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "s0mb-airpods-render"
    AirPodsScene { id: scene; anchors.fill: parent; open: 0; leftLift: 0; rightLift: 0; spin: 4; textureWidth: 2304; textureHeight: 1792 }

    property int ci: 0
    property int fi: 0
    property string only: Quickshell.env("ONLY") || ""
    function step() {
      while (ci < Clips.clips.length && only !== "" && Clips.clips[ci].key !== only) ci++
      if (ci >= Clips.clips.length) { console.log("RENDER_DONE"); Qt.quit(); return }
      var c = Clips.clips[ci]
      var n = Math.round(c.dur * Clips.FPS)
      if (fi >= n) { ci++; fi = 0; Qt.callLater(step); return }
      var p = c.pose(fi / Clips.FPS)
      scene.open = p.open; scene.leftLift = p.left; scene.rightLift = p.right; scene.spin = p.spin
      var path = Quickshell.env("OUT") + "/" + c.key + "/" + ("0000" + fi).slice(-4) + ".png"
      var key = c.key
      settle.restart()
    }
    Timer { id: settle; interval: 40; onTriggered: win.grab() }
    function grab() {
      var c = Clips.clips[ci]
      var path = Quickshell.env("OUT") + "/" + c.key + "/" + ("0000" + fi).slice(-4) + ".png"
      scene.grabToImage(function(r) { r.saveToFile(path); win.fi++; win.step() }, Qt.size(1440, 1120))
    }
    Component.onCompleted: startT.start()
    Timer { id: startT; interval: 2500; onTriggered: win.step() }
  }
}
