class_name Bullet
extends Area2D
## 玩家子弹：直线 / 激光穿透 / 追踪导弹三种模式，damage 由武器决定。

enum Mode { NORMAL, LASER, MISSILE }

var direction: Vector2 = Vector2.UP
var speed: float = 700.0
var damage: int = 1
var mode: Mode = Mode.NORMAL
## 激光：本帧已命中的敌人集合，穿透不重复结算
var _pierced: Array = []
var _target: Node2D = null


func _ready() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		_target = scene.get_node_or_null("Player")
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
	# 旋转导弹头朝向飞行方向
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


## 激光穿透：由 main 统一结算；普通/导弹碰一个就由敌方 queue_free 处理
func is_laser() -> bool:
	return mode == Mode.LASER
