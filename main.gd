extends Node3D
# 关卡组装已经全部落在 main.tscn 里，这里只管把玩家和 HUD 连起来。
# 场景实体不再由代码生成，改布局直接在编辑器里拖。

@onready var player: CharacterBody3D = $Player
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.hit_rigidbody.connect(hud.set_hits)
