extends NavigationRegion3D
# 导航网格在运行时从关卡几何体烘出来，而不是存一份 .tres 预制烘焙结果：
# 关卡就在 main.tscn 里随手改（加掩体、挪箱子），静态烘焙文件一定会过期，
# 过期后 NPC 会对着空气绕路，而且不报任何错，最难查。

# 默认取父节点：Navigation 和关卡几何体同挂在一个关卡根下，父节点就是全部几何。
# 换关卡场景不用改这里，只要保证 Navigation 是几何容器的兄弟。
@export var source_root: NodePath = ^".."


func _ready() -> void:
	var nm := NavigationMesh.new()
	# cell_size 必须和 NavigationServer 的 map cell_size 一致（默认 0.25），
	# 不一致 Godot 只在日志里嘀咕一句，然后连接边接不上，路径全是断的。
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	# agent_* 必须是 cell 的整数倍，否则 Godot 会 ceil/floor 到体素并警告精度损失。
	# 半径 0.5 = 2 格，身高 1.75 = 7 格，跨越 0.25 = 1 格。
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 45.0
	# 只吃静态碰撞体：木箱是 RigidBody3D 会被推开，不该烘进导航图
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN

	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, get_node(source_root))
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	navigation_mesh = nm
	print("NAV baked polygons=%d" % nm.get_polygon_count())