import QtQuick
import Quickshell
import Quickshell.Wayland
import "airpods"
import "phone-clips.js" as Clips

// Offline renderer for the handoff clips (phone + laptop) (see run-phone.sh).
ShellRoot {
  PanelWindow {
    id: win
    anchors { top: true; left: true }
    margins { top: 20; left: 20 }
    implicitWidth: 600; implicitHeight: 600
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    // below every window: renders behind his work instead of on top of it
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "s0mb-airpods-render"
    PhoneScene {
      id: scene
      width: 600; height: 600
      // per-device framing (phone model is offset; laptop lid is centred)
      center: device === "laptop" ? Qt.vector3d(0, 14, 0) : Qt.vector3d(10.26, 105.95, 6.64)
      camPos: Qt.vector3d(0, 0, device === "laptop" ? 120 : 250)
      textureWidth: 2400; textureHeight: 2400
    }

    property int ci: 0
    property int fi: 0
    function step() {
      if (ci >= Clips.clips.length) { console.log("RENDER_DONE"); Qt.quit(); return }
      var c = Clips.clips[ci]
      var n = Math.round(c.dur * Clips.FPS) + 1   // include the end pose
      if (fi >= n) { ci++; fi = 0; Qt.callLater(step); return }
      var p = c.pose(Math.min(c.dur, fi / Clips.FPS))
      // a device switch loads new meshes/textures: give it time before grabbing
      settle.interval = scene.device !== c.device ? 2000 : 40
      scene.device = c.device; scene.glow = p.glow === undefined ? 1 : p.glow
      scene.yaw = p.yaw; scene.tilt = p.tilt; scene.pop = p.pop; scene.lift = p.lift; scene.screen = p.screen
      settle.restart()
    }
    Timer { id: settle; interval: 40; onTriggered: win.grab() }
    function grab() {
      var c = Clips.clips[ci]
      var path = Quickshell.env("OUT") + "/" + c.key + "/" + ("0000" + fi).slice(-4) + ".png"
      scene.grabToImage(function(r) { r.saveToFile(path); win.fi++; win.step() }, Qt.size(1200, 1200))
    }
    Component.onCompleted: startT.start()
    Timer { id: startT; interval: 2500; onTriggered: win.step() }
  }
}
