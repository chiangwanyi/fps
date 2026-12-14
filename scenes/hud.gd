extends CanvasLayer
# HUD：左上角操作提示 + 命中计数，中间准星。只提供 set_hits 给外部调用。

@onready var info: Label = $Info


func _ready() -> void:
	set_hits(0)


func set_hits(n: int) -> void:
	info.text = "WASD 移动 · 空格 跳 · 左键 射击 · Esc 释放鼠标\n击中木箱: %d" % n
