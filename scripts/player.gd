class_name Player
extends CharacterBody2D
## 玩家飞船：3 点血，受击闪白 + 短暂无敌，空格连发。

signal fired(bullet: Node)
signal health_changed(hp: int)
signal died
signal buff_changed(spread_left: float, spread_level: int)  # spread_left<0 表示无散弹
signal weapon_changed(weapon: StringName)

const SPEED: float = 420.0
const MARGIN: float = 24.0
const MAX_HP: int = 3
const INVINCIBLE_TIME: float = 1.0

const BulletScene: PackedScene = preload("res://scenes/bullet.tscn")

## 主炮：rapid 速射（0.16s 单发）/ heavy 重炮（0.5s 大弹，2 伤害）
const WEAPONS: Dictionary = {
	&"rapid": {"interval": 0.16, "damage": 1, "scale": 1.0},
	&"heavy": {"interval": 0.5, "damage": 2, "scale": 2.2},
}
const SPREAD_DURATION: float = 10.0
const SPREAD_MAX_LEVEL: int = 2
const SHIELD_COLOR: Color = Color(0.35, 0.7, 1.0, 0.5)

var hp: int = MAX_HP
var has_shield: bool = false
var weapon: StringName = &"rapid"
var spread_level: int = 0  # 0=无 1=三向 2=五向
var _spread_timer: float = 0.0

var _fire_cooldown: float = 0.0
var _invincible_timer: float = 0.0
var _arena: Rect2

@onready var _sprite: Polygon2D = $Sprite


func _ready() -> void:
	var viewport_size := get_viewport_rect().size
	_arena = Rect2(Vector2.ZERO, viewport_size).grow(-MARGIN)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = direction * SPEED
	move_and_slide()
	position = position.clamp(_arena.position, _arena.end)

	if _invincible_timer > 0.0:
		_invincible_timer -= delta
		# 无敌期间闪烁
		_sprite.visible = fmod(_invincible_timer, 0.15) > 0.06
	else:
		_sprite.visible = true

	if _spread_timer > 0.0:
		_spread_timer -= delta
		if _spread_timer <= 0.0:
			spread_level = 0
		elif int(_spread_timer) % 2 == 0 and int(_spread_timer + delta) % 2 != 0:
			buff_changed.emit(_spread_timer, spread_level)
		else:
			buff_changed.emit(_spread_timer, spread_level)

	_fire_cooldown -= delta
	if Input.is_action_just_pressed(&"switch_weapon"):
		weapon = &"heavy" if weapon == &"rapid" else &"rapid"
		weapon_changed.emit(weapon)
		Sfx.play(&"start", 0.1)
	if Input.is_action_pressed(&"shoot") and _fire_cooldown <= 0.0:
		_shoot()


func _shoot() -> void:
	_fire_cooldown = float(WEAPONS[weapon]["interval"])
	var dirs: Array
	if spread_level >= 2:
		dirs = [-0.42, -0.21, 0.0, 0.21, 0.42]
	elif spread_level == 1:
		dirs = [-0.26, 0.0, 0.26]
	else:
		dirs = [0.0]
	for angle: Variant in dirs:
		var bullet := BulletScene.instantiate()
		bullet.direction = Vector2.UP.rotated(angle)
		bullet.damage = int(WEAPONS[weapon]["damage"])
		bullet.scale = Vector2.ONE * float(WEAPONS[weapon]["scale"])
		fired.emit(bullet)


func apply_pickup(type: StringName) -> void:
	Sfx.play(&"start", 0.05)
	match type:
		&"spread":
			if _spread_timer > 0.0 and spread_level < SPREAD_MAX_LEVEL:
				spread_level += 1  # 续吃同类：升级
			else:
				spread_level = maxi(spread_level, 1)
			_spread_timer = SPREAD_DURATION
			buff_changed.emit(_spread_timer, spread_level)
		&"shield":
			has_shield = true
			_update_shield_visual()
		&"heal":
			hp = mini(hp + 1, MAX_HP)
			health_changed.emit(hp)


func _update_shield_visual() -> void:
	if has_shield:
		var ring := _get_or_create_shield_ring()
		ring.visible = true
	else:
		var ring := _get_or_create_shield_ring()
		ring.visible = false


func _get_or_create_shield_ring() -> Line2D:
	var ring: Line2D = get_node_or_null("ShieldRing")
	if ring == null:
		ring = Line2D.new()
		ring.name = "ShieldRing"
		ring.width = 3.0
		ring.default_color = SHIELD_COLOR
		var points := PackedVector2Array()
		for i: int in 33:
			points.append(Vector2.from_angle(TAU * i / 32.0) * 30.0)
		ring.points = points
		add_child(ring)
	return ring


func take_damage(amount: int) -> void:
	if _invincible_timer > 0.0 or hp <= 0:
		return
	# 护盾抵挡一次伤害
	if has_shield:
		has_shield = false
		_update_shield_visual()
		_invincible_timer = 0.6
		Sfx.play(&"hit", 0.05)
		return
	hp -= amount
	health_changed.emit(hp)
	buff_changed.emit(-1.0, spread_level)  # 受击清 combo 由 main 处理；此行刷新 buff UI
	if hp <= 0:
		died.emit()
		queue_free()
	else:
		_invincible_timer = INVINCIBLE_TIME
		Sfx.play(&"player_hit", 0.05)
		# 受击闪白
		_sprite.modulate = Color(3.0, 3.0, 3.0)
		var tween := create_tween()
		tween.tween_property(_sprite, "modulate", Color.WHITE, 0.2)


func heal_full() -> void:
	hp = MAX_HP
	spread_level = 0
	_spread_timer = 0.0
	has_shield = false
	_update_shield_visual()
	health_changed.emit(hp)
	buff_changed.emit(-1.0, 0)
