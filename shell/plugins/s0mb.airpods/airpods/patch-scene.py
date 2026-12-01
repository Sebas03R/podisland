#!/usr/bin/env python3
"""Make balsam's gen/Scene.qml animatable: lid hinge + each bud rising out of the case.
Regenerate with:  /usr/lib/qt6/bin/balsam --outputPath gen model/scene.gltf && python3 patch-scene.py
"""
from pathlib import Path

p = Path(__file__).with_name("gen") / "Scene.qml"
s = p.read_text()


def sub(old, new):
    global s
    if new in s:
        return
    assert old in s, old
    s = s.replace(old, new, 1)


sub('''    id: root
    objectName: "Root"
''', '''    id: root
    objectName: "Root"

    // 0 = lid closed, 1 = open as in the source model (115° about the hinge)
    property real lidOpen: 1
    // per bud: 0 = tucked inside the case, 1 = floating above it
    property real leftOut: 1
    property real rightOut: 1
    property real podsDrop: 0.040
    // hinge line of the lid, solved from the source model's open pose
    readonly property real lidHy: -0.99223
    readonly property real lidHz: -0.11514
    readonly property real lidA: -115 * lidOpen * Math.PI / 180
    // Path from the floating pose into the case cavities, in the buds' shared
    // parent frame (found by eye: +z sinks, -y pulls back into the cavities;
    // the frame is scaled 0.01, hence the size). Scaled by podsDrop.
    readonly property vector3d podsDir: Qt.vector3d(0, -42, 100)
''')

# lid: rotate about its hinge
sub('''                                            position: Qt.vector3d(0, -1.30723, -1.06305)
                                            rotation: Qt.quaternion(0.5373, -0.843391, 0, 0)''',
    '''                                            position: Qt.vector3d(0,
                                                (1 - Math.cos(root.lidA)) * root.lidHy + Math.sin(root.lidA) * root.lidHz,
                                                -Math.sin(root.lidA) * root.lidHy + (1 - Math.cos(root.lidA)) * root.lidHz)
                                            eulerRotation.x: -115 * root.lidOpen''')

# left bud (x < 0, stem marked L) and right bud slide down into the case
sub('''                                            position: Qt.vector3d(-1.419, 1.491, -3.403)''',
    '''                                            position: Qt.vector3d(-1.419, 1.491, -3.403).plus(root.podsDir.times(root.podsDrop * (1 - root.leftOut)))''')
sub('''                                            position: Qt.vector3d(1.41857, 1.49092, -3.40294)''',
    '''                                            position: Qt.vector3d(1.41857, 1.49092, -3.40294).plus(root.podsDir.times(root.podsDrop * (1 - root.rightOut)))''')

p.write_text(s)
print("Scene.qml patched")
