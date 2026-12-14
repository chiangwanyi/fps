"""低多边形树：纯 Blender 脚本生成，不手捏。
用法: blender.exe -b -P art_src/tree.py
产出: actors/props/tree.glb (树根在原点) + art_src/tree.blend

结构约定（Godot 侧靠它挂材质，改了要同步 actors/props/tree.tscn）:
  material slot 0 = Bark  (树干+枝)
  material slot 1 = Leaves (树冠)

注意：材质按「独立 object 各带一份材质，最后 object.join」来分面槽。
早先在一个 bmesh 里按面索引区间打 material_index，会有零星树冠三角面
留在木槽里，渲染成树冠上突兀的棕色楔形（已踩过）。

2026-12 补丁（树阴影/描边不干净的根因）：
  1. 树干是 3 段锥体、树冠是 5 个球，原先只是摆在同一个 bmesh 里，
     面与面互相穿插、没有削掉内部面。内部面贴着外表面一两个像素，
     描边壳往外顶 0.025 就从旁边那块面里钻出来，屏幕上是「一片点状麻点」。
     → 现在每部分都用 EXACT 布尔求并，只留外表面。
  2. 树冠是硬边法线（每个面一份法线）。反向壳描边沿 NORMAL 外扩时，
     同一条棱上的两个面各走各的，壳在每条棱上裂开，剪影处就断成虚线。
     → 现在额外算一份「角度加权平均法线」写进顶点色 COLOR，
       只给描边用；着色仍然用原来的硬边法线，低多边形味道不变。
"""
import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIDES = 9          # 树干横截面边数：低多边形硬转折
SEED = 7

BARK_COLOR = (0.46, 0.33, 0.22, 1.0)
LEAF_COLOR = (0.36, 0.70, 0.29, 1.0)

# 树冠球（x, y, z, 半径, z 压扁）
BLOBS = [
    (0.10, 0.00, 3.30, 1.30, 0.80),
    (0.90, 0.40, 2.95, 0.90, 0.90),
    (-0.75, -0.40, 3.05, 0.85, 0.90),
    (0.10, -0.80, 2.75, 0.70, 0.90),
    (0.05, 0.15, 4.10, 0.88, 0.86),
]

# 枝（起点, 终点, 根部半径, 梢部半径）
# 梢部必须埋在中央树冠球里：树冠是几个球的并集，枝伸到球缝里就会
# 从绿面里戳出一块棕色楔形。
BRANCHES = [
    ((0.05, 0.00, 2.20), (0.55, 0.20, 2.85), 0.17, 0.07),
    ((0.00, 0.05, 2.45), (-0.45, -0.25, 2.95), 0.15, 0.06),
    ((0.08, 0.00, 2.62), (0.15, -0.50, 2.90), 0.13, 0.05),
]

# 树干逐段变细并轻微弯，别一根直棍
TRUNK = [(0.00, 0.42, 0.00),
         (1.10, 0.34, 0.05),
         (2.10, 0.28, 0.10),
         (2.95, 0.22, 0.14)]


def add_cone(bm, a, b, r1, r2, segments=SIDES):
    """在 a->b 之间放一段锥体。"""
    a, b = Vector(a), Vector(b)
    d = b - a
    m = Matrix.Translation((a + b) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=r1, radius2=r2, depth=d.length, matrix=m)


def add_blob(bm, loc, radius, zscale, subs=2, jitter=0.09):
    """低多边形球 + 顶点抖动，避免一看就是球。"""
    before_v = len(bm.verts)
    m = Matrix.Translation(loc) @ Matrix.Diagonal((1.0, 1.0, zscale, 1.0))
    try:
        bmesh.ops.create_icosphere(bm, subdivisions=subs, radius=radius, matrix=m)
    except TypeError:  # 老版本参数名
        bmesh.ops.create_icosphere(bm, subdivisions=subs, diameter=radius * 2, matrix=m)
    bm.verts.ensure_lookup_table()
    for i in range(before_v, len(bm.verts)):
        v = bm.verts[i]
        v.co += Vector((random.uniform(-jitter, jitter) for _ in range(3))) * radius


def make_material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = 0.9
    return mat


def to_object(bm, name, mat):
    me = bpy.data.meshes.new(name + "Mesh")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    return ob


def union_all(objs, name):
    """把一堆互相穿插的壳体用 EXACT 布尔求并成一个闭合面。

    这一步是「树冠上那片点状麻点」的解药：留着内部面的话，描边壳
    往外顶 0.025 就会从隔壁那块面里钻出来，形成点状漏光。
    """
    base = objs[0]
    for o in objs[1:]:
        mod = base.modifiers.new("union", 'BOOLEAN')
        mod.operation = 'UNION'
        mod.solver = 'EXACT'
        mod.object = o
        bpy.context.view_layer.objects.active = base
        bpy.ops.object.modifier_apply(modifier=mod.name)
        bpy.data.objects.remove(o, do_unlink=True)
    base.name = name
    base.data.name = name + "Mesh"
    # 布尔会在交线处留下 ngon / 细碎面，先焊接再补一遍法线朝外
    bm = bmesh.new()
    bm.from_mesh(base.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(base.data)
    bm.free()
    base.data.update()
    return base


def build_bark():
    mat = make_material("Bark", BARK_COLOR)
    parts = []
    for (z1, r1, x1), (z2, r2, x2) in zip(TRUNK, TRUNK[1:]):
        bm = bmesh.new()
        add_cone(bm, (x1, 0, z1), (x2, 0, z2), r1, r2)
        parts.append(to_object(bm, "trunk_seg", mat))
    for a, b, r1, r2 in BRANCHES:
        bm = bmesh.new()
        add_cone(bm, a, b, r1, r2, segments=7)
        parts.append(to_object(bm, "branch", mat))
    ob = union_all(parts, "Bark")
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def build_leaves():
    random.seed(SEED)
    mat = make_material("Leaves", LEAF_COLOR)
    parts = []
    for x, y, z, r, zs in BLOBS:
        bm = bmesh.new()
        add_blob(bm, (x, y, z), r, zs)
        parts.append(to_object(bm, "blob", mat))
    ob = union_all(parts, "Leaves")
    for p in ob.data.polygons:
        p.use_smooth = False   # 硬转折，低多边形感
    return ob


def _corner_angle(face, vert):
    """面在顶点处的夹角，用作平均法线的权重。"""
    loops = list(face.loops)
    prev_v = next_v = None
    for i, l in enumerate(loops):
        if l.vert is vert:
            prev_v = loops[i - 1].vert
            next_v = loops[(i + 1) % len(loops)].vert
            break
    if prev_v is None or next_v is None:
        return 0.0
    a = prev_v.co - vert.co
    b = next_v.co - vert.co
    if a.length < 1e-9 or b.length < 1e-9:
        return 0.0
    return a.angle(b)


def bake_smooth_normals(ob):
    """把角度加权平均法线写进顶点色 COLOR（映射到 0..1）。

    描边着色器读它做外扩方向：同一条棱上的重复顶点拿到同一个方向，
    壳就不会再裂开。着色器仍然用 NORMAL（硬边），所以面片色阶不变。
    """
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    smooth = {}
    for v in bm.verts:
        n = Vector((0.0, 0.0, 0.0))
        for f in v.link_faces:
            n += f.normal * _corner_angle(f, v)
        smooth[v.index] = n.normalized() if n.length > 1e-9 else v.normal.copy()
    bm.free()

    attr = me.color_attributes.get("SmoothNormal")
    if attr is None:
        attr = me.color_attributes.new(name="SmoothNormal", type='FLOAT_COLOR', domain='POINT')
    for i, n in smooth.items():
        attr.data[i].color = (n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0)
    me.color_attributes.active_color = attr


def build():
    bark = build_bark()
    leaves = build_leaves()

    bpy.ops.object.select_all(action='DESELECT')
    bark.select_set(True)
    leaves.select_set(True)
    bpy.context.view_layer.objects.active = bark   # 活动对象在前，槽序才稳
    bpy.ops.object.join()
    tree = bpy.context.object
    tree.name = "Tree"
    tree.data.name = "TreeMesh"

    # 斜着的树干有一段截面垂下去扎进地里，整体抬平到最低点 z=0
    zmin = min(v.co.z for v in tree.data.vertices)
    for v in tree.data.vertices:
        v.co.z -= zmin
    tree.data.update()

    bake_smooth_normals(tree)
    return tree


bpy.ops.wm.read_factory_settings(use_empty=True)
tree = build()

OUT_DIR = os.path.join(ROOT, "actors", "props")
os.makedirs(OUT_DIR, exist_ok=True)
glb = os.path.join(OUT_DIR, "tree.glb")
try:
    bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB',
                              export_vertex_color='ACTIVE')
except TypeError:
    # 老版本没有 export_vertex_color
    bpy.ops.export_scene.gltf(filepath=glb, export_format='GLB')
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art_src", "tree.blend"))

for i, m in enumerate(tree.data.materials):
    zs = [tree.data.vertices[v].co.z
          for p in tree.data.polygons if p.material_index == i for v in p.vertices]
    print("SLOT %d %s faces=%d z=[%.2f, %.2f]"
          % (i, m.name, sum(1 for p in tree.data.polygons if p.material_index == i),
             min(zs), max(zs)))
print("COLOR_ATTR %s" % [a.name for a in tree.data.color_attributes])
print("DONE tris=%d slots=%d glb=%s"
      % (len(tree.data.polygons), len(tree.data.materials), glb))
