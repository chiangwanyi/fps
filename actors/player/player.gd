extends CharacterBody3D
# 玩家：移动、鼠标视角、射线射击。命中刚体时发信号，HUD 只管显示。
# 键位直接读键盘，不建 InputMap，少一份配置。

signal hit_rigidbody(total: int)

const SENS := 0.0025
const SPEED := 6.0
const JUMP := 7.0
const GRAVITY := 20.0

@onready var cam: Camera3D = $Camera3D

var pitch := 0.0
var hits := 0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * SENS)
		pitch = clampf(pitch - event.relative.y * SENS, -1.5, 1.5)
		cam.rotation.x = pitch
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			shoot()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	var b := global_transform.basis
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= b.z
	if Input.is_key_pressed(KEY_S): dir += b.z
	if Input.is_key_pressed(KEY_A): dir -= b.x
	if Input.is_key_pressed(KEY_D): dir += b.x
	dir.y = 0.0
	dir = dir.normalized() * SPEED

	if is_on_floor():
		velocity.y = JUMP if Input.is_key_pressed(KEY_SPACE) else -0.1
	else:
		velocity.y -= GRAVITY * delta
	velocity.x = dir.x
	velocity.z = dir.z
	move_and_slide()


func shoot() -> void:
	var forward := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + forward * 100.0)
	# 射线起点在胶囊体内部，必须先排除自己，否则第一枪打在自己身上
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var body: Object = hit.collider
	if body is RigidBody3D:
		body.apply_impulse(forward * 8.0, hit.position - body.global_position)
	elif body.has_method(&"knockback"):
		# NPC 是 CharacterBody3D，推不动，只能给一次位移冲量让它踉跄一下。
		# 用 has_method 挡一下：打墙打树时 collider 是 StaticBody3D，硬 call 会报错。
		body.call(&"knockback", forward, 3.0)
	else:
		# 打中墙面/树：不算命中，也不该有反馈
		return
	hits += 1
	hit_rigidbody.emit(hits)
