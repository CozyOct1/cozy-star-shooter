class_name Enemy
extends Area2D
## 敌机基类。三种类型由 main.gd 设置 type：
## grunt（小兵，直落摆动）/ weaver（蛇行，更快）/ heavy（重装机，3血，向玩家开火）

signal destroyed(type: StringName, score_value: int, at: Vector2)

const EnemyBulletScene: PackedScene = preload("res://scenes/enemy_bullet.tscn")

const COLORS: Dictionary = {
	&"grunt": Color(0.9, 0.3, 0.35),
	&"weaver": Color(0.85, 0.45, 0.9),
	&"heavy": Color(0.95, 0.6, 0.25),
}

var type: StringName = &"grunt"
var score_value: int = 10
var speed: float = 140.0
var hp: int = 1
var fire_interval: float = 0.0  # >0 才会开火
var target: Node2D = null

var _time: float = 0.0
var _base_x: float = 0.0
var _amplitude: float = 60.0
var _frequency: float = 2.0
var _fire_timer: float = 0.0
var _dead: bool = false
var _flash_tween: Tween

@onready var _sprite: Polygon2D = $Sprite


func setup(enemy_type: StringName) -> void:
	type = enemy_type
	match type:
		&"grunt":
			score_value = 10
			speed = randf_range(120.0, 160.0)
			hp = 1
			fire_interval = 0.0
		&"weaver":
			score_value = 20
			speed = randf_range(180.0, 220.0)
			hp = 1
			fire_interval = 0.0
		&"heavy":
			score_value = 50
			speed = randf_range(60.0, 80.0)
			hp = 3
			fire_interval = randf_range(1.2, 2.0)


func _ready() -> void:
	_base_x = global_position.x
	_time = randf() * TAU
	_amplitude = randf_range(40.0, 90.0)
	_frequency = randf_range(1.2, 2.4)
	_fire_timer = fire_interval
	_sprite.color = COLORS.get(type, Color.WHITE)
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	position.y += speed * delta
	# weaver 蛇行幅度更大频率更高
	var amp := _amplitude * (2.2 if type == &"weaver" else 1.0)
	var freq := _frequency * (2.5 if type == &"weaver" else 1.0)
	position.x = _base_x + sin(_time * freq) * amp

	if fire_interval > 0.0 and target != null:
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = fire_interval
			_fire_at_player()

	if position.y > get_viewport_rect().size.y + 60.0:
		queue_free()


func _fire_at_player() -> void:
	if target == null or _dead:
		return
	var bullet: EnemyBullet = EnemyBulletScene.instantiate()
	var dir := (target.global_position - global_position).normalized()
	bullet.velocity = dir * 240.0
	bullet.global_position = global_position + dir * 30.0
	get_tree().current_scene.get_node("EnemyBullets").add_child(bullet)


func take_hit(damage: int = 1) -> void:
	if _dead:
		return
	hp -= damage
	if hp <= 0:
		_die_scored()
	else:
		# 受击闪白
		if _flash_tween:
			_flash_tween.kill()
		_sprite.modulate = Color(3.0, 3.0, 3.0)
		_flash_tween = create_tween()
		_flash_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.15)


func _die_scored() -> void:
	_dead = true
	destroyed.emit(type, score_value, global_position)
	queue_free()


func _die_crash() -> void:
	_dead = true
	destroyed.emit(type, 0, global_position)  # 撞机不给分
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area is Bullet:
		take_hit(area.damage)
		area.queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.take_damage(1)
		_die_crash()
