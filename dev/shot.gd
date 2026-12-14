extends Node
# 临时截图：渲染几帧后存 PNG，用来肉眼确认美术风格。
# 存到 user://（不是 res://）：往项目目录写文件会触发资源重导入，
# 以前就是它在编辑器里制造"资源加载中被改写"一类怪错。

func _ready() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(0.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p: CharacterBody3D = main.get("player")
	p.global_position = Vector3(2.6, 1.0, -3.6)
	p.rotation_degrees.y = 8
	var cam: Camera3D = p.get("cam")
	cam.rotation.x = -0.06
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out := "user://shot.png"
	img.save_png(out)
	print("SHOT ", img.get_size(), " -> ", ProjectSettings.globalize_path(out))
	get_tree().quit()
