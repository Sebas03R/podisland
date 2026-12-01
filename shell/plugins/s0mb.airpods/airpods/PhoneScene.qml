import QtQuick
import QtQuick3D
import QtQuick3D.Helpers
import "phone/gen" as PhoneGen
import "laptop/gen" as LaptopGen

// iPhone 11 Pro Max for the audio-handoff clips. Model: "iPhone 11 Pro Max" by
// Spellmansp on Sketchfab, CC-BY-4.0 (phone/model/license.txt), converted with
// balsam. Same studio lighting as AirPodsScene so both read as one set.
// device "laptop": the closed lid of his MSI (laptop/gen/Lid.qml, "Laptop and
// mouse" by Nick Broad, CC-BY-4.0), light bar recoloured red; `glow` lights it.
//   yaw / tilt / roll  degrees      pop  uniform scale (1 = rest)
//   lift  vertical offset (scene units)   screen  0 off .. 1 lit
Item {
  id: root

  property real yaw: 0
  property real tilt: 0
  property real roll: 0
  property real pop: 1
  property real lift: 0
  property real screen: 1
  property real glow: 1
  property string device: "phone"
  property real modelScale: 1
  property vector3d center: Qt.vector3d(0, 0, 0)
  property vector3d camPos: Qt.vector3d(0, 0, 400)
  property int textureWidth: 0
  property int textureHeight: 0

  View3D {
    anchors.fill: parent
    explicitTextureWidth: root.textureWidth
    explicitTextureHeight: root.textureHeight

    environment: ExtendedSceneEnvironment {
      backgroundMode: SceneEnvironment.Transparent
      antialiasingMode: SceneEnvironment.MSAA
      antialiasingQuality: SceneEnvironment.VeryHigh
      temporalAAEnabled: true
      temporalAAStrength: 0.6
      specularAAEnabled: true
      tonemapMode: SceneEnvironment.TonemapModeFilmic
      exposure: 1.25
      lightProbe: Texture { source: "studio.hdr"; mappingMode: Texture.LightProbe }
      probeExposure: 1.6
      probeOrientation: Qt.vector3d(0, 200, 0)
      ditheringEnabled: false
      sharpnessAmount: 0
    }

    PerspectiveCamera {
      position: root.camPos
      fieldOfView: 30
      clipNear: 10
      clipFar: 5000
    }

    DirectionalLight { eulerRotation: Qt.vector3d(-45, -25, 0); brightness: 0.7 }
    DirectionalLight { eulerRotation: Qt.vector3d(-15, 160, 0); brightness: 0.25; color: "#f0f4ff" }

    Node {
      y: root.lift
      scale: Qt.vector3d(root.pop, root.pop, root.pop)
      eulerRotation: Qt.vector3d(root.tilt, root.yaw, root.roll)
      Node {
        // recentre the model on the origin so it spins in place
        position: root.center.times(-root.modelScale)
        scale: Qt.vector3d(root.modelScale, root.modelScale, root.modelScale)
        PhoneGen.Scene { visible: root.device === "phone"; screen: root.screen }
        LaptopGen.Lid { visible: root.device === "laptop"; glow: root.glow }
      }
    }
  }
}
