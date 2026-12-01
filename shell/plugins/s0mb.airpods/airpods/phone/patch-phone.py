#!/usr/bin/env python3
"""Make balsam's phone/gen/Scene.qml usable: fix the quoted objectName balsam
emits for 'Back Camera "Plastic"', and add a `screen` 0..1 property that wakes
the display (dark glass at 0, lit lock screen at 1).
Regenerate with:
  /usr/lib/qt6/bin/balsam --outputPath phone/gen phone/model/scene.gltf && python3 phone/patch-phone.py
"""
import re
from pathlib import Path

p = Path(__file__).with_name("gen") / "Scene.qml"
s = p.read_text()
s = re.sub(r'(objectName: ".*?) "Plastic"', r'\1 Plastic', s)

if "property real screen" not in s:
    s = s.replace('''    id: root
    objectName: "Root"
''', '''    id: root
    objectName: "Root"

    // 0 = display off (black glass), 1 = lock screen lit
    property real screen: 1
''', 1)
    old = '''        baseColorMap: textures_Glass_Texture_baseColor_png_texture
'''
    assert old in s
    s = s.replace(old, old + '''        baseColor: Qt.rgba(root.screen, root.screen, root.screen, 1)
        emissiveMap: textures_Glass_Texture_baseColor_png_texture
        emissiveFactor: Qt.vector3d(0.55 * root.screen, 0.55 * root.screen, 0.55 * root.screen)
''', 1)
p.write_text(s)
print("phone Scene.qml patched")
