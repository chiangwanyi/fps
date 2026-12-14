extends Node3D
# 入口场景（装配层）：只管把「关卡 + 玩家 + HUD」装到一起，再把 HUD 接到玩家信号上。
# 关卡内容在 world/level_01.tscn 里编辑，不要往这里塞箱子、树、NPC。

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.hit_rigidbody.connect(hud.set_hits)
