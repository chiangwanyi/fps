extends Node
# 自检：加载 main.tscn -> 点数 -> 落地站稳 -> NPC 走路动画真的在动 + 确实位移 -> 瞄准木箱开一枪
# 结构改成场景化后，这里走的是 main.tscn 的真实节点树，不再是代码生成的节点。

const CRATE := preload("res://actors/props/crate.tscn")


func _ready() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout

	var p: CharacterBody3D = main.get("player")
	var statics: Array = []
	var crates: Array = []
	var npcs: Array = []
	_walk(main, statics, crates, npcs)
	var meshes := _count_meshes(npcs[0]) if not npcs.is_empty() else 0
	print("CHECK statics=%d crates=%d npcs=%d npc_meshes=%d cam=%s"
		% [statics.size(), crates.size(), npcs.size(), meshes, p.get("cam") != null])
	print("CHECK player_y=%.2f on_floor=%s" % [p.global_position.y, p.is_on_floor()])

	if npcs.is_empty():
		print("CHECK FAIL no npc")
		get_tree().quit(1)
		return

	var npc: Node3D = npcs[0]
	var anim: AnimationPlayer = npc.get_node("Model/AnimationPlayer")
	var sk: Skeleton3D = npc.get_node("Model/Skeleton3D")
	var bone := sk.find_bone("mixamorig_LeftUpLeg")
	print("CHECK npc_anim=%s playing=%s bone=%d"
		% [anim.current_animation, anim.is_playing(), bone])

	# 走路必须真的在动：站住不动、或者动画没跑，两种都抓
	var p0 := npc.global_position
	var b0 := sk.get_bone_pose_rotation(bone)
	await get_tree().create_timer(2.0).timeout
	var p1 := npc.global_position
	var b1 := sk.get_bone_pose_rotation(bone)
	print("CHECK npc_moved=%.2f npc_bone_delta=%.4f npc_upright=%.2f"
		% [p0.distance_to(p1), b0.angle_to(b1), rad_to_deg(npc.global_transform.basis.y.angle_to(Vector3.UP))])
	print("CHECK npc_anim_time=%.2f" % anim.current_animation_position)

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
	# 顺带验证 signal -> HUD 这条接线
	var hud: CanvasLayer = main.get_node("HUD")
	print("CHECK hud_text_has_hit=%s" % (hud.get_node("Info").text.ends_with(": 1")))
	get_tree().quit()


func _walk(n: Node, statics: Array, crates: Array, npcs: Array) -> void:
	for c in n.get_children():
		if c is StaticBody3D:
			statics.append(c)
		elif c.is_in_group("npc"):
			npcs.append(c)
		elif c is RigidBody3D:
			crates.append(c)
		_walk(c, statics, crates, npcs)


func _count_meshes(n: Node) -> int:
	var c := 0
	if n is MeshInstance3D: c += 1
	for k in n.get_children():
		c += _count_meshes(k)
	return c