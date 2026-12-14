extends Node
# 自检：加载 main.tscn -> 点数 -> 落地站稳 -> 火柴人静止 -> 瞄准木箱开一枪
# 结构改成场景化后，这里走的是 main.tscn 的真实节点树，不再是代码生成的节点。

const CRATE := preload("res://scenes/crate.tscn")


func _ready() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout

	var p: CharacterBody3D = main.get("player")
	var statics: Array = []
	var crates: Array = []
	var dudes: Array = []
	_walk(main, statics, crates, dudes)
	var meshes := _count_meshes(dudes[0]) if not dudes.is_empty() else 0
	print("CHECK statics=%d crates=%d stickmen=%d stickman_meshes=%d cam=%s"
		% [statics.size(), crates.size(), dudes.size(), meshes, p.get("cam") != null])
	print("CHECK player_y=%.2f on_floor=%s" % [p.global_position.y, p.is_on_floor()])

	# 火柴人静止 2 秒不许自己倒
	await get_tree().create_timer(2.0).timeout
	var tilt := rad_to_deg(dudes[0].global_transform.basis.y.angle_to(Vector3.UP))
	print("CHECK stickman_tilt_deg=%.2f" % tilt)

	# 正前方摆个木箱，压低准星打一枪
	var level: Node3D = main.get_node("Level")
	var target: RigidBody3D = CRATE.instantiate()
	target.position = Vector3(0, 1, -2)
	level.add_child(target)
	p.global_position = Vector3(0, 1, 2)
	await get_tree().create_timer(0.5).timeout
	var cam: Camera3D = p.get("cam")
	p.set("pitch", -0.25)
	cam.rotation.x = -0.25
	await get_tree().physics_frame
	p.call("shoot")
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("CHECK crate_vel=%.2f hits=%d" % [target.linear_velocity.length(), p.get("hits")])
	# 顺带验证 signal -> HUD 这条新接线
	var hud: CanvasLayer = main.get_node("HUD")
	print("CHECK hud_text_has_hit=%s" % (hud.get_node("Info").text.ends_with(": 1")))
	get_tree().quit()


func _walk(n: Node, statics: Array, crates: Array, dudes: Array) -> void:
	for c in n.get_children():
		if c is StaticBody3D:
			statics.append(c)
		elif c is RigidBody3D:
			if c.is_in_group("stickman"):
				dudes.append(c)
			else:
				crates.append(c)
		_walk(c, statics, crates, dudes)


func _count_meshes(n: Node) -> int:
	var c := 0
	if n is MeshInstance3D: c += 1
	for k in n.get_children():
		c += _count_meshes(k)
	return c
