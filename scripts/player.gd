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

## 永久主炮：rapid 速射（高频低伤）/ heavy 重炮（低频高伤+穿透2目标）
const WEAPONS: Dictionary = {
	&"rapid": {"interval": 0.16, "damage": 1, "scale": 1.0, "pierce": 0},
	&"heavy": {"interval": 0.55, "damage": 4, "scale": 2.6, "pierce": 2},
}
## 临时武器（升级三选一可获得）：laser 穿透激光 / missile 追踪导弹
const TEMP_WEAPONS: Dictionary = {
	&"laser": {"interval": 0.3, "damage": 1, "scale": 1.0, "mode": 1, "pierce": 99},
	&"missile": {"interval": 0.35, "damage": 3, "scale": 1.4, "mode": 2, "pierce": 0},
}
const TEMP_WEAPON_DURATION: float = 12.0
const SPREAD_DURATION: float = 10.0
const SPREAD_MAX_LEVEL: int = 2
const SHIELD_COLOR: Color = Color(0.35, 0.7, 1.0, 0.5)
## 局内成长系数（升级面板加成）
const MAGNET_RADIUS: float = 170.0
## 升级软上限：同类 3 级后收益按 0.6^(N-3) 几何衰减
const STACK_FULL_LEVELS: int = 3
const STACK_DECAY: float = 0.6

## 升级已叠加次数（按 id 计数）
var upgrade_stacks: Dictionary = {}

var hp: int = MAX_HP
var has_shield: bool = false
var weapon: StringName = &"rapid"
var spread_level: int = 0  # 0=无 1=三向 2=五向
var damage_mul: float = 1.0
var fire_rate_mul: float = 1.0
var speed_mul: float = 1.0
var magnet: bool = false
var magnet_level: int = 0
var laser_level: int = 0
var missile_level: int = 0
var _spread_timer: float = 0.0
var _temp_weapon: StringName = &""
var _temp_weapon_timer: float = 0.0

var _fire_cooldown: float = 0.0
var _invincible_timer: float = 0.0
var _arena: Rect2

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	var viewport_size := get_viewport_rect().size
	_arena = Rect2(Vector2.ZERO, viewport_size).grow(-MARGIN)
	_create_engine_flame()


## 引擎尾焰：CPUParticles2D 向下喷射，移动时更旺
func _create_engine_flame() -> void:
	var flame := CPUParticles2D.new()
	flame.name = "EngineFlame"
	flame.position = Vector2(0.0, 22.0)
	flame.texture = preload("res://assets/ai/engine_flame.png")
	flame.amount = 20
	flame.lifetime = 0.32
	flame.direction = Vector2(0.0, 1.0)
	flame.spread = 18.0
	flame.initial_velocity_min = 50.0
	flame.initial_velocity_max = 110.0
	flame.gravity = Vector2(0.0, 180.0)
	flame.scale_amount_min = 0.7
	flame.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 0.95))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	flame.color_ramp = ramp
	flame.emitting = true
	add_child(flame)
	flame.z_index = -1


## 子弹可视发光：由 main 处理，这里只挂机尾光点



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
		bullet.damage = int(ceili(float(cfg["damage"]) * damage_mul * _temp_damage_mult(active)))
		bullet.scale = Vector2.ONE * float(cfg["scale"])
		bullet.pierce_count = int(cfg.get("pierce", 0))
		if TEMP_WEAPONS.has(active):
			bullet.mode = cfg["mode"]
		fired.emit(bullet)


## 临时武器重复强化：每级 +50% 伤害
func _temp_damage_mult(active: StringName) -> float:
	if active == &"laser":
		return 1.0 + 0.5 * maxi(laser_level - 1, 0)
	elif active == &"missile":
		return 1.0 + 0.5 * maxi(missile_level - 1, 0)
	return 1.0


## 磁力场有效半径（等级越高范围越大）
func magnet_radius() -> float:
	return MAGNET_RADIUS * (1.0 + 0.35 * maxi(magnet_level - 1, 0))


## 升级面板调用
## 升级软上限系数：前3级全额，第4级起按 0.6^(N-3) 衰减
func _stack_factor(id: StringName) -> float:
	var n: int = int(upgrade_stacks.get(id, 0))
	if n < STACK_FULL_LEVELS:
		return 1.0
	return pow(STACK_DECAY, float(n - STACK_FULL_LEVELS + 1))


func apply_upgrade(id: StringName) -> void:
	upgrade_stacks[id] = int(upgrade_stacks.get(id, 0)) + 1
	var f := _stack_factor(id)  # 衰减系数
	match id:
		&"up_damage":
			damage_mul += 0.35 * f
		&"up_fire_rate":
			fire_rate_mul += 0.2 * f
		&"up_speed":
			speed_mul += 0.15 * f
		&"up_laser":
			laser_level += 1
			_temp_weapon = &"laser"
			_temp_weapon_timer = TEMP_WEAPON_DURATION + 6.0 * (laser_level - 1) * f
			temp_weapon_changed.emit(_temp_weapon, _temp_weapon_timer)
		&"up_missile":
			missile_level += 1
			_temp_weapon = &"missile"
			_temp_weapon_timer = TEMP_WEAPON_DURATION + 6.0 * (missile_level - 1) * f
			temp_weapon_changed.emit(_temp_weapon, _temp_weapon_timer)
		&"up_spread":
			if spread_level < SPREAD_MAX_LEVEL:
				spread_level += 1
			_spread_timer = maxf(_spread_timer, SPREAD_DURATION)
			buff_changed.emit(_spread_timer, spread_level)
		&"up_magnet":
			magnet = true
			magnet_level += 1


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
	magnet_level = 0
	laser_level = 0
	missile_level = 0
	upgrade_stacks = {}
	_temp_weapon = &""
	_temp_weapon_timer = 0.0
	weapon = &"rapid"
	weapon_changed.emit(weapon)
	temp_weapon_changed.emit(&"", -1.0)
	_update_shield_visual()
	health_changed.emit(hp)
	buff_changed.emit(-1.0, 0)
