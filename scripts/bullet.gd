class_name Bullet
extends Area2D
## 子弹：直线飞行，飞出屏幕自动回收。damage 由武器类型决定。

var direction: Vector2 = Vector2.UP
var speed: float = 700.0
var damage: int = 1


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	if not get_viewport_rect().grow(64.0).has_point(global_position):
		queue_free()
