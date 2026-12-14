"""火柴人：纯 Blender 脚本生成，不手捏。
用法: blender.exe -b -P art/stickman.py
产出: models/stickman.glb (脚底在原点) + art/stickman.blend
"""
import bpy
import os
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def limb(a, b, r):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=r, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.object
    ob.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    return ob


def build():
    objs = []
    # 躯干 + 肩胯横杆
    objs.append(limb((0, 0, 0.92), (0, 0, 1.45), 0.055))
    objs.append(limb((-0.18, 0, 1.42), (0.18, 0, 1.42), 0.04))
    objs.append(limb((-0.11, 0, 0.92), (0.11, 0, 0.92), 0.045))
    # 四肢
    objs.append(limb((-0.18, 0, 1.42), (-0.32, -0.04, 1.02), 0.038))
    objs.append(limb((0.18, 0, 1.42), (0.32, -0.04, 1.02), 0.038))
    objs.append(limb((-0.11, 0, 0.92), (-0.14, 0, 0.02), 0.045))
    objs.append(limb((0.11, 0, 0.92), (0.14, 0, 0.02), 0.045))
    # 头
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.17, location=(0, 0, 1.63))
    objs.append(bpy.context.object)

    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "Stickman"

    bpy.ops.object.shade_smooth()
    # 原点挪到脚底，Godot 里好摆
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')

    mat = bpy.data.materials.new("StickmanInk")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.045, 0.045, 0.05, 1)
    bsdf.inputs["Roughness"].default_value = 0.9
    body.data.materials.append(mat)
    return body


bpy.ops.wm.read_factory_settings(use_empty=True)
build()

os.makedirs(os.path.join(ROOT, "models"), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "models", "stickman.glb"), export_format='GLB')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art", "stickman.blend"))
print("DONE glb:", os.path.join(ROOT, "models", "stickman.glb"))
