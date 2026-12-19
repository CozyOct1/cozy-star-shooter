class_name Boss
extends Area2D
## Boss：入场后左右大幅移动，循环三种弹幕（扇形 / 环形 / 瞄准连射），血条挂顶部 UI。

signal damaged(current_hp: int, max_hp: int)
signal defeated(score_value: int, at: Vector2, boss_variant: StringName)

const EnemyBulletScene: PackedScene = preload("res://scenes/enemy_bullet.tscn")
const PICKUP_SCENE: PackedScene = preload("res://scenes/pickup.tscn")
const UFO_TEX: Texture2D = preload("res://assets/sprites/boss_ufo.png")

const PHASE_DURATION: float = 3.0  # 每种弹幕持续秒数
const PHASE_COUNT: int = 6  # 相位总数（弹幕池轮转）

## 形态：mothership（弹幕母舰：全弹幕池） / hunter（追踪猎手：瞄准+追踪为主，移速快）
const VARIANTS: Dictionary = {
	&"mothership": {
		"color": Color(0.75, 0.25, 0.5),
		"hp_mul": 1.0,
		"speed_mul": 1.0,
		"phases": [0, 1, 2, 3, 4, 5],  # 全部弹幕
	},
	&"hunter": {
		"color": Color(0.95, 0.55, 0.2),
		"hp_mul": 0.7,
		"speed_mul": 1.8,
		"phases": [2, 4, 2, 1, 4, 0],  # 偏瞄准与追踪
	},
}

var max_hp: int = 60
var hp: int = 60
var score_value: int = 500
var round_num: int = 1  # 第几次 Boss 战（1 起）
var variant: StringName = &"mothership"
var target: Node2D = null

var _phase: int = 0
var _phase_timer: float = PHASE_DURATION
var _fire_timer: float = 0.0
var _time: float = 0.0
var _entering: bool = true
var _base_x: float = 640.0
var _dead: bool = false
var _flash_tween: Tween
## 成长系数：血量与弹幕密度随轮次提升
var _density: float = 1.0
var _move_speed: float = 0.9

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	var cfg: Dictionary = VARIANTS.get(variant, VARIANTS[&"mothership"])
	# 成长：每轮 +30 血上限，弹幕密度 +15%；再乘形态系数
	max_hp = int((60 + 30 * (round_num - 1)) * float(cfg["hp_mul"]))
	hp = max_hp
	_density = (1.0 + 0.15 * (round_num - 1)) * float(cfg["speed_mul"])
	_move_speed = 0.9 * float(cfg["speed_mul"])
	score_value = 500 + 200 * (round_num - 1)
	area_entered.connect(_on_area_entered)
	_fire_timer = 0.8
	$Sprite.texture = UFO_TEX
	$Sprite.scale = Vector2(0.85, 0.85)
	_add_armor_detail(cfg["color"])


## Boss 精细化：上层装甲板 + 中央发光核心（弱点的暗示）
func _add_armor_detail(base_color: Color) -> void:
	var plate := Polygon2D.new()
	plate.name = "ArmorPlate"
	plate.color = base_color.lightened(0.25)
	plate.polygon = PackedVector2Array([
		Vector2(-40, -18), Vector2(-15, -30), Vector2(0, -22),
		Vector2(15, -30), Vector2(40, -18), Vector2(28, -6), Vector2(-28, -6),
	])
	add_child(plate)
	plate.z_index = 1

	var core := Polygon2D.new()
	core.name = "Core"
	core.color = Color(1.0, 0.75, 0.35, 0.95)
	core.polygon = PackedVector2Array([
		Vector2(-10, 0), Vector2(0, -8), Vector2(10, 0), Vector2(0, 8),
	])
	add_child(core)
	core.z_index = 2
	# 核心脉动
	var tween := create_tween().set_loops()
	tween.tween_property(core, "scale", Vector2(1.25, 1.25), 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_property(core, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta

	if _entering:
		# 入场：从顶部滑到 y=180
		position.y = move_toward(position.y, 180.0, 120.0 * delta)
		if position.y <= 180.0:
			_entering = false
		return

	# 大幅值横移；轮次越高移动越快（hunter 更快）
	position.x = _base_x + sin(_time * _move_speed) * 420.0
	position.y = 180.0 + sin(_time * 1.7) * 40.0

	# 弹幕相位切换（按形态自己的弹幕池轮转）
	_phase_timer -= delta
	if _phase_timer <= 0.0:
		_phase_timer = PHASE_DURATION
		_phase = (_phase + 1) % PHASE_COUNT

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = _pattern_interval()
		_fire_pattern()


func _pattern_interval() -> float:
	return 0.45 / _density


func _fire_pattern() -> void:
	if target == null:
		return
	var cfg: Dictionary = VARIANTS.get(variant, VARIANTS[&"mothership"])
	var pool: Array = cfg["phases"]
	match int(pool[_phase % pool.size()]):
		0:  # 扇形 5 发（高轮次 7 发）
			var arms: int = 5 if round_num < 3 else 7
			for i: int in arms:
				var t := float(i) / float(arms - 1)  # 0..1
				var angle := lerpf(-0.5, 0.5, t)
				_spawn_bullet(Vector2(angle, 1.0).normalized() * 220.0)
		1:  # 环形（基础 12 发，每轮 +4）
			var count := 12 + 4 * (round_num - 1)
			for i: int in count:
				_spawn_bullet(Vector2.from_angle(TAU * i / count) * 180.0)
		2:  # 瞄准 3 连发
			if is_instance_valid(target):
				var dir := (target.global_position - global_position).normalized()
				for i: int in 3:
					var spread := Vector2.from_angle(dir.angle() + (i - 1) * 0.12)
					_spawn_bullet(spread * 280.0)
		3:  # 弹幕墙：一排竖弹下落，随机留一个缺口
			var gap := randi_range(1, 7)
			for i: int in 9:
				if i == gap or i == gap + 1:
					continue
				var x := lerpf(-180.0, 180.0, float(i) / 8.0)
				_spawn_bullet(Vector2(0, 1) * 210.0, Vector2(x, 20.0))
		4:  # 追踪弹：3 发缓慢追踪玩家
			if is_instance_valid(target):
				for i: int in 3:
					var bullet: EnemyBullet = EnemyBulletScene.instantiate()
					bullet.velocity = (target.global_position - global_position).normalized() * 140.0
					bullet.homing = 1.6  # 转向强度
					bullet.global_position = global_position + Vector2(randf_range(-40, 40), randf_range(-20, 20))
					get_tree().current_scene.get_node("EnemyBullets").add_child(bullet)
		5:  # 旋转螺旋弹：双臂旋转喷射
			for arm: int in 2:
				var base_angle := _time * 3.0 + PI * arm
				for k: int in 2:
					_spawn_bullet(Vector2.from_angle(base_angle + k * PI * 0.25) * 170.0)


func _spawn_bullet(velocity: Vector2, offset: Vector2 = Vector2.ZERO) -> void:
	var bullet: EnemyBullet = EnemyBulletScene.instantiate()
	bullet.velocity = velocity
	bullet.global_position = global_position + offset if offset != Vector2.ZERO else global_position + velocity.normalized() * 40.0
	get_tree().current_scene.get_node("EnemyBullets").add_child(bullet)


func take_hit(damage: int = 1) -> void:
	if _dead or _entering:
		return
	hp -= damage
	damaged.emit(hp, max_hp)
	if hp <= 0:
		_defeated()
	else:
		if _flash_tween:
			_flash_tween.kill()
		_sprite.modulate = Color(3.0, 3.0, 3.0)
		_flash_tween = create_tween()
		_flash_tween.tween_property(_sprite, "modulate", Color.WHITE, 0.1)


func _defeated() -> void:
	_dead = true
	# 掉落保底道具：护盾 + 回血各一
	for type: StringName in [&"shield", &"heal"]:
		var pickup: Pickup = PICKUP_SCENE.instantiate()
		pickup.type = type
		pickup.global_position = global_position + Vector2(randf_range(-40, 40), 0)
		get_tree().current_scene.get_node("Effects").add_child(pickup)
	defeated.emit(score_value, global_position, variant)
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area is Bullet:
		take_hit(area.damage)
		area.queue_free()
