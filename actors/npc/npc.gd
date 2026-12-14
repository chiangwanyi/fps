extends CharacterBody3D
# NPC：T-Pose 模型 + Walking 动作，用 NavigationAgent3D 在关卡里随机游走。
# 只有「走向目标点 → 到了就换一个」两态，不做原地停顿：一停就得拿走路动作
# 假装站着，反而一直走更省事，也更像真在巡逻。

const SPEED := 1.5        # 走路动画 1.033s 一循环，1.5m/s 配步幅基本不打滑
const TURN := 8.0         # 转身插值速度，太快像原地抽帧
const GRAVITY := 20.0
const ARRIVE := 0.6
const NEAR := 6.0         # 目标最近距离。取小了会「刚选完就到」→ 每帧重选 → 原地抽搐
const FAR := 16.0         # 场地 40x40，留 4m 别贴墙磨
const PICK_TRIES := 10

@onready var agent: NavigationAgent3D = $NavAgent
@onready var anim: AnimationPlayer = $Model/AnimationPlayer

var _target := Vector3.ZERO
var _has_target := false
var _knock := Vector3.ZERO
var _stuck := 0.0


func _ready() -> void:
	anim.play(&"walk")
	# 导航图在兄弟节点 NavigationRegion3D 里烘，NPC 的 _ready 未必更晚；
	# 而 map 第一次同步之前，任何 NavigationServer 查询都会失败并返回零向量。
	# 必须等 iteration_id > 0 再要目标，否则 _target 会拿到 (0,0,0)，NPC 永久定住。
	var map := agent.get_navigation_map()
	while NavigationServer3D.map_get_iteration_id(map) == 0:
		await get_tree().physics_frame
	_pick_target()


func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= GRAVITY * delta

	var dir := Vector3.ZERO
	if _has_target:
		var want := _target - global_position
		want.y = 0.0
		if want.length() < ARRIVE:
			_pick_target()
			want = _target - global_position
			want.y = 0.0

		# 用自己记的 _target 判到点，不用 agent.is_navigation_finished()：
		# 路径还没算出来的那几帧它也返回 true，会每帧重选目标，NPC 原地抽搐。
		var to := agent.get_next_path_position() - global_position
		to.y = 0.0
		if to.length() > 0.05:
			dir = to.normalized() * SPEED
		else:
			# 路径还没算出来（刚换目标 / 被撞开）：先朝目标直着走，别干站着
			dir = want.normalized() * SPEED

	_knock = _knock.move_toward(Vector3.ZERO, 14.0 * delta)
	velocity.x = dir.x + _knock.x
	velocity.z = dir.z + _knock.z

	# 朝向跟实际水平速度走：贴墙滑行时不会原地打转
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), TURN * delta)

	move_and_slide()

	# 顶住了（撞玩家、撞另一个 NPC、挤在墙角）时 move_and_slide 会把速度吃掉，
	# 看起来在走实则原地踏步。攒够 1 秒没有实际位移就硬换一个反向目标脱困。
	var real := Vector3(get_real_velocity().x, 0.0, get_real_velocity().z).length()
	if _has_target and real < 0.15 and dir.length() > 0.1:
		_stuck += delta
		if _stuck > 1.0:
			_stuck = 0.0
			_escape()
	else:
		_stuck = 0.0


## 被子弹打中时给一脚，dir 是子弹飞行方向
func knockback(dir: Vector3, power: float) -> void:
	_knock += dir * power


func _pick_target() -> void:
	var map := agent.get_navigation_map()
	var last := global_position + Vector3.FORWARD
	# 随机点可能落在掩体里、墙外、或树桩上：贴到可行走点再验一次有路，验不过就重抽
	for i in PICK_TRIES:
		var a := randf() * TAU
		var r := lerpf(NEAR, FAR, randf())
		var p := Vector3(cos(a) * r, global_position.y + 0.2, sin(a) * r)
		var snap := NavigationServer3D.map_get_closest_point(map, p)
		if snap.is_zero_approx():
			continue
		last = snap
		if NavigationServer3D.map_get_path(map, global_position, snap, true).size() >= 2:
			_aim(snap)
			return
	# 一个都验不过（比如刚被推到角落）：先朝场地中心走，下一轮自然会换
	_aim(last)


func _aim(p: Vector3) -> void:
	_target = p
	_has_target = true
	_stuck = 0.0
	agent.target_position = p


## 顶住了之后往场地中心方向找个落脚点，别再死磕前面那堵人墙
func _escape() -> void:
	var away := (Vector3.ZERO - global_position)
	away.y = 0.0
	if away.length() < 1.0:
		away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	away = away.normalized()
	var map := agent.get_navigation_map()
	# 先往后撤 3m，再往侧向偏一点，避开正面那个挡路的
	for i in 6:
		var side := away.rotated(Vector3.UP, randf_range(-1.0, 1.0)) * randf_range(3.0, 8.0)
		var p := global_position + side
		p.y = global_position.y + 0.2
		var snap := NavigationServer3D.map_get_closest_point(map, p)
		if snap.is_zero_approx():
			continue
		if NavigationServer3D.map_get_path(map, global_position, snap, true).size() >= 2:
			_aim(snap)
			return
	_aim_near_center()


func _aim_near_center() -> void:
	var map := agent.get_navigation_map()
	for i in 6:
		var a := randf() * TAU
		var p := Vector3(cos(a) * 6.0, global_position.y + 0.2, sin(a) * 6.0)
		var snap := NavigationServer3D.map_get_closest_point(map, p)
		if not snap.is_zero_approx():
			_aim(snap)
			return
	_pick_target()