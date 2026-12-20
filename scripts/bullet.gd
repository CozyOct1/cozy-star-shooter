class_name Bullet
extends Area2D
## 玩家子弹：直线 / 激光全穿透 / 追踪导弹三种模式，damage 由武器决定。
## pierce_count：可穿透的额外目标数（0=碰一个销毁，2=碰三个销毁，99=全穿透）

enum Mode { NORMAL, LASER, MISSILE }

var direction: Vector2 = Vector2.UP
var speed: float = 700.0
var damage: int = 1
var mode: Mode = Mode.NORMAL
## 穿透计数：>0 时不立即销毁，每命中一个目标减 1
var pierce_count: int = 0
## 已命中目标（避免同一目标重复结算）
var _hit_targets: Array = []


func _ready() -> void:
	if mode == Mode.LASER:
		# 激光束：拉长的视觉与碰撞，高速穿透
		$Sprite.scale = Vector2(0.6, 9.0)
		speed = 1300.0
		var rect := RectangleShape2D.new()
		rect.size = Vector2(14.0, 130.0)
		$Collision.shape = rect


func _physics_process(delta: float) -> void:
	if mode == Mode.MISSILE:
		var target_enemy := _find_nearest_enemy()
		if target_enemy != null:
			var desired := (target_enemy.global_position - global_position).normalized() * speed
			var angle_diff := direction.angle_to(desired)
			direction = direction.rotated(clampf(angle_diff, -4.0 * delta, 4.0 * delta))
	position += direction * speed * delta
	if mode == Mode.MISSILE:
		rotation = direction.angle() + PI / 2.0
	if not get_viewport_rect().grow(64.0).has_point(global_position):
		queue_free()


func _find_nearest_enemy() -> Node2D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var enemies := scene.get_node_or_null("Enemies")
	if enemies == null:
		return null
	var best: Node2D = null
	var best_dist := 1e9
	for child in enemies.get_children():
		if child is Node2D and not child.is_queued_for_deletion():
			var d: float = global_position.distance_squared_to(child.global_position)
			if d < best_dist:
				best_dist = d
				best = child
	return best


## 敌人/Boss 调用：命中后是否应销毁子弹。
## pierce_count > 0 时返回 false（继续穿透），否则返回 true。
func consume_pierce() -> bool:
	pierce_count -= 1
	return pierce_count < 0


## 兼容旧逻辑：激光始终穿透
func is_laser() -> bool:
	return mode == Mode.LASER
