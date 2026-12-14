extends SceneTree
# 一次性工具：把 Walking.fbx 里的 mixamo_com 动画抽成独立 Animation 资源，
# 供 npc.tscn 静态引用（运行时就不用再依赖 Walking.fbx 的 AnimationPlayer）。
# 跑法：godot --headless --path . -s tools_extract_walk.gd

const SRC := "res://actors/npc/walking.fbx"
const DST := "res://actors/npc/walk.res"


func _init() -> void:
	var root: Node = load(SRC).instantiate()
	var ap: AnimationPlayer = null
	for c in root.get_children():
		if c is AnimationPlayer:
			ap = c
	if ap == null:
		push_error("no AnimationPlayer in " + SRC)
		quit(1)
	var a: Animation = ap.get_animation("mixamo_com")
	print("src anim len=%.3f tracks=%d loop=%d" % [a.length, a.get_track_count(), a.loop_mode])
	var copy := a.duplicate(true)
	copy.resource_name = "walk"
	copy.loop_mode = Animation.LOOP_LINEAR
	var err := ResourceSaver.save(copy, DST)
	print("save -> %s err=%d" % [DST, err])
	# 校验：从磁盘读回来，确认轨道数与长度一致
	var back: Animation = load(DST)
	print("reload len=%.3f tracks=%d loop=%d" % [back.length, back.get_track_count(), back.loop_mode])
	for i in back.get_track_count():
		print("  %s keys=%d" % [back.track_get_path(i), back.track_get_key_count(i)])
	root.free()
	quit()