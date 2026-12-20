class_name EnemyBullet
extends Area2D
## 敌方子弹：直线或追踪飞行，飞出屏幕回收。

var velocity: Vector2 = Vector2.DOWN * 260.0
var homing: float = 0.0  # >0 时每秒向玩家转向该弧度
var _target: Node2D = null


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var scene := get_tree().current_scene
	if scene != null:
		_target = scene.get_node_or_null("Player")
	# 贴图默认朝下（尾焰朝上），按速度方向旋转
	$Sprite.rotation = velocity.angle() - PI * 0.5


func _physics_process(delta: float) -> void:
	if homing > 0.0 and is_instance_valid(_target):
		var desired := (_target.global_position - global_position).normalized() * velocity.length()
		var angle_diff := velocity.angle_to(desired)
		velocity = velocity.rotated(clampf(angle_diff, -homing * delta, homing * delta))
		$Sprite.rotation = velocity.angle() - PI * 0.5
	position += velocity * delta
	if not get_viewport_rect().grow(64.0).has_point(global_position):
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.take_damage(1)
		queue_free()
