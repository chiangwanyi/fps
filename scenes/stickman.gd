extends RigidBody3D
# 火柴人：模型是 scenes/stickman.tscn 里的 glb 实例，这里只负责整体刷上黑板材质和描边。
# 不把材质写进 glb 的 import 设置，是为了保留原始导入文件可复用性。

const DARK := preload("res://materials/toon_dark.tres")


func _ready() -> void:
	_paint(self)


func _paint(n: Node) -> void:
	if n is MeshInstance3D:
		n.material_override = DARK
	for c in n.get_children():
		_paint(c)
