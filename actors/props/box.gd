@tool
extends StaticBody3D
# 可变尺寸的静态方块：地面、围墙、掩体都用它拼。
# size 同时驱动碰撞体和网格；材质从外部传（.tres），方便在编辑器里换色。
# 注意：scene 里的 BoxShape3D / BoxMesh 必须 resource_local_to_scene，
# 否则所有实例共用同一份 shape，改一个尺寸全都变。

@export var size := Vector3.ONE:
	set(value):
		size = value
		_apply()
@export var material: Material:
	set(value):
		material = value
		_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	var box_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if box_shape and box_shape.shape is BoxShape3D:
		box_shape.shape.size = size
	var mesh_node := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh_node:
		mesh_node.material_override = material
		if mesh_node.mesh is BoxMesh:
			mesh_node.mesh.size = size
