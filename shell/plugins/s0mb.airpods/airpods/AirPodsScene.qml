import QtQuick
import QtQuick3D
import QtQuick3D.Helpers
import "gen"

// AirPods Pro 3 case + buds. Model: "AirPods Pro 3" by Apple User on Sketchfab
// (Sketchfab Standard licence, see model/license.txt), converted with balsam and
// made animatable by patch-scene.py.
//   open    0..1  lid angle
//   leftLift/rightLift  0..1  each bud rising out of the case
//   spin    yaw in degrees
Item {
  id: root

  property real open: 1
  property real leftLift: 1
  property real rightLift: 1
  property real spin: 0
  property real tilt: 0
  // offline renderer: render the 3D texture at an explicit (bigger) size
  property int textureWidth: 0
  property int textureHeight: 0

  View3D {
    anchors.fill: parent
    explicitTextureWidth: root.textureWidth
    explicitTextureHeight: root.textureHeight

    // "Product shot" look: HDR studio probe (two bright softboxes, studio.hdr)
    // for glossy white plastic, soft ambient occlusion in the cavities and
    // seams. (Sharpening/dithering post passes are off: they drop the alpha and
    // paint an opaque block behind the model.)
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
      aoEnabled: true
      aoStrength: 55
      aoDistance: 4
      aoSoftness: 60
      aoSampleRate: 3
      ditheringEnabled: false
      sharpnessAmount: 0
    }

    PerspectiveCamera {
      position: Qt.vector3d(0, 30, 178)
      eulerRotation.x: -11
      fieldOfView: 30
      clipNear: 10
      clipFar: 2000
    }

    DirectionalLight { eulerRotation: Qt.vector3d(-45, -25, 0); brightness: 0.7 }
    DirectionalLight { eulerRotation: Qt.vector3d(-15, 160, 0); brightness: 0.25; color: "#f0f4ff" }

    Node {
      y: -2
      eulerRotation.y: root.spin
      eulerRotation.x: root.tilt
      // soft contact shadow under the case
      Model {
        source: "#Rectangle"
        y: -35.5
        eulerRotation.x: -90
        scale: Qt.vector3d(0.95, 0.55, 1)
        materials: DefaultMaterial {
          lighting: DefaultMaterial.NoLighting
          diffuseMap: Texture { source: "shadow.png" }
          blendMode: DefaultMaterial.SourceOver
          depthDrawMode: Material.NeverDepthDraw
        }
      }
      Scene {
        scale: Qt.vector3d(1000, 1000, 1000) // model is in metres; work in mm
        lidOpen: root.open
        leftOut: root.leftLift
        rightOut: root.rightLift
      }
    }
  }
}
