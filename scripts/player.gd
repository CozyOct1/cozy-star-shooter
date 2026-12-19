class_name Player
extends CharacterBody2D
## 玩家飞船：3 点血，受击闪白 + 短暂无敌，空格连发。

signal fired(bullet: Node)
signal health_changed(hp: int)
signal died
signal buff_changed(spread_left: float, spread_level: int)  # spread_left<0 表示无散弹
signal weapon_changed(weapon: StringName)
signal temp_weapon_changed(weapon: StringName, left: float)  # left<0 表示临时武器结束

const BASE_SPEED: float = 420.0
const MARGIN: float = 24.0
const MAX_HP: int = 3
const INVINCIBLE_TIME: float = 1.0

const BulletScene: PackedScene = preload("res://scenes/bullet.tscn")

## 永久主炮：rapid 速射 / heavy 重炮
const WEAPONS: Dictionary = {
	&"rapid": {"interval": 0.16, "damage": 1, "scale": 1.0},
	&"heavy": {"interval": 0.5, "damage": 2, "scale": 2.2},
}
## 临时武器（升级三选一可获得）：laser 穿透激光 / missile 追踪导弹
const TEMP_WEAPONS: Dictionary = {
	&"laser": {"interval": 0.3, "damage": 1, "scale": 1.0, "mode": 1},
	&"missile": {"interval": 0.35, "damage": 3, "scale": 1.4, "mode": 2},
}
const TEMP_WEAPON_DURATION: float = 12.0
const SPREAD_DURATION: float = 10.0
const SPREAD_MAX_LEVEL: int = 2
const SHIELD_COLOR: Color = Color(0.35, 0.7, 1.0, 0.5)
## 局内成长系数（升级面板加成）
const MAGNET_RADIUS: float = 170.0

var hp: int = MAX_HP
var has_shield: bool = false
var weapon: StringName = &"rapid"
var spread_level: int = 0  # 0=无 1=三向 2=五向
var damage_mul: float = 1.0
var fire_rate_mul: float = 1.0
var speed_mul: float = 1.0
var magnet: bool = false
var _spread_timer: float = 0.0
var _temp_weapon: StringName = &""
var _temp_weapon_timer: float = 0.0

var _fire_cooldown: float = 0.0
var _invincible_timer: float = 0.0
var _arena: Rect2

@onready var _sprite: Polygon2D = $Sprite


func _ready() -> void:
	var viewport_size := get_viewport_rect().size
	_arena = Rect2(Vector2.ZERO, viewport_size).grow(-MARGIN)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	velocity = direction * BASE_SPEED * speed_mul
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
		buff_changed.emit(maxf(_spread_timer, -1.0), spread_level)

	# 临时武器倒计时
	if _temp_weapon_timer > 0.0:
		_temp_weapon_timer -= delta
		temp_weapon_changed.emit(_temp_weapon, _temp_weapon_timer)
		if _temp_weapon_timer <= 0.0:
			_temp_weapon = &""
			temp_weapon_changed.emit(&"", -1.0)

	_fire_cooldown -= delta
	if Input.is_action_just_pressed(&"switch_weapon"):
		weapon = &"heavy" if weapon == &"rapid" else &"rapid"
		weapon_changed.emit(weapon)
		Sfx.play(&"start", 0.1)
	if Input.is_action_pressed(&"shoot") and _fire_cooldown <= 0.0:
		_shoot()


func _shoot() -> void:
	var active: StringName = _temp_weapon if _temp_weapon != &"" else weapon
	var cfg: Dictionary = TEMP_WEAPONS[active] if TEMP_WEAPONS.has(active) else WEAPONS[weapon]
	_fire_cooldown = float(cfg["interval"]) / fire_rate_mul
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
		bullet.damage = int(ceili(float(cfg["damage"]) * damage_mul))
		bullet.scale = Vector2.ONE * float(cfg["scale"])
		if TEMP_WEAPONS.has(active):
			bullet.mode = cfg["mode"]
		fired.emit(bullet)


## 升级面板调用
func apply_upgrade(id: StringName) -> void:
	match id:
		&"up_damage":
			damage_mul += 0.35
		&"up_fire_rate":
			fire_rate_mul += 0.2
		&"up_speed":
			speed_mul += 0.15
		&"up_laser":
			_temp_weapon = &"laser"
			_temp_weapon_timer = TEMP_WEAPON_DURATION
			temp_weapon_changed.emit(_temp_weapon, _temp_weapon_timer)
		&"up_missile":
			_temp_weapon = &"missile"
			_temp_weapon_timer = TEMP_WEAPON_DURATION
			temp_weapon_changed.emit(_temp_weapon, _temp_weapon_timer)
		&"up_spread":
			if spread_level < SPREAD_MAX_LEVEL:
				spread_level += 1
				_spread_timer = maxf(_spread_timer, SPREAD_DURATION)
				buff_changed.emit(_spread_timer, spread_level)
		&"up_magnet":
			magnet = true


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
	damage_mul = 1.0
	fire_rate_mul = 1.0
	speed_mul = 1.0
	magnet = false
	_temp_weapon = &""
	_temp_weapon_timer = 0.0
	weapon = &"rapid"
	weapon_changed.emit(weapon)
	temp_weapon_changed.emit(&"", -1.0)
	_update_shield_visual()
	health_changed.emit(hp)
	buff_changed.emit(-1.0, 0)
