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
var elite: bool = false  # 精英怪：2 倍血、发光轮廓、必掉道具
var wave_level: int = 1  # 由 main 设置；grunt 在 4 波后才开始偶尔开火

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


## 机型细节：机身高光 + 座舱暗点，代码创建（不改场景）
func _add_detail() -> void:
	var light := Polygon2D.new()
	light.name = "DetailLight"
	light.color = _sprite.color.lightened(0.35)
	light.position = Vector2(0.0, -4.0)
	var core := Polygon2D.new()
	core.name = "DetailCore"
	core.color = Color(0.05, 0.05, 0.1, 0.9)
	core.position = Vector2(0.0, 0.0)
	match type:
		&"grunt":
			light.polygon = PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(0, 4)])
			core.polygon = PackedVector2Array([Vector2(-3, 8), Vector2(3, 8), Vector2(0, 16)])
		&"weaver":
			light.polygon = PackedVector2Array([Vector2(-10, -6), Vector2(0, -12), Vector2(10, -6), Vector2(0, 0)])
			core.polygon = PackedVector2Array([Vector2(-4, 6), Vector2(4, 6), Vector2(0, 14)])
		&"heavy":
			light.polygon = PackedVector2Array([Vector2(-16, -10), Vector2(16, -10), Vector2(10, 0), Vector2(-10, 0)])
			core.polygon = PackedVector2Array([Vector2(-6, 6), Vector2(6, 6), Vector2(6, 16), Vector2(-6, 16)])
	add_child(light)
	add_child(core)


func _ready() -> void:
	_base_x = global_position.x
	_time = randf() * TAU
	_amplitude = randf_range(40.0, 90.0)
	_frequency = randf_range(1.2, 2.4)
	_fire_timer = fire_interval if fire_interval > 0.0 else randf_range(2.0, 3.5)
	_sprite.color = COLORS.get(type, Color.WHITE)
	_add_detail()
	if elite:
		hp *= 2
		score_value *= 3
		# 发光轮廓
		var glow := Line2D.new()
		glow.name = "EliteGlow"
		glow.width = 2.5
		glow.default_color = Color(1.0, 0.85, 0.3, 0.9)
		var pts := PackedVector2Array()
		for i: int in 33:
			pts.append(Vector2.from_angle(TAU * i / 32.0) * 34.0)
		glow.points = pts
		add_child(glow)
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

	if target != null:
		if fire_interval > 0.0:
			# heavy：瞄准玩家
			_fire_timer -= delta
			if _fire_timer <= 0.0:
				_fire_timer = fire_interval
				_fire_at_player()
		elif type == &"weaver":
			# weaver：定期向下散 3 发
			_fire_timer -= delta
			if _fire_timer <= 0.0:
				_fire_timer = randf_range(2.4, 3.6)
				_fire_scatter(3, 0.5)
		elif type == &"grunt" and wave_level >= 4:
			# grunt：4 波后偶尔一发直线弹
			_fire_timer -= delta
			if _fire_timer <= 0.0:
				_fire_timer = randf_range(4.5, 7.5)
				_fire_scatter(1, 0.0)

	if position.y > get_viewport_rect().size.y + 60.0:
		queue_free()


func _fire_scatter(count: int, total_spread: float) -> void:
	if target == null or _dead:
		return
	for i: int in count:
		var angle := PI / 2.0  # 朝下
		if count > 1:
			angle += lerpf(-total_spread, total_spread, float(i) / float(count - 1))
		var bullet: EnemyBullet = EnemyBulletScene.instantiate()
		bullet.velocity = Vector2.from_angle(angle) * 190.0
		bullet.global_position = global_position + Vector2(0.0, 24.0)
		get_tree().current_scene.get_node("EnemyBullets").add_child(bullet)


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
