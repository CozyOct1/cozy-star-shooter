extends Node2D
## 主场景：标题画面、波次刷怪、Boss 调度、道具掉落、飘分、震屏、暂停、结算。

const EnemyScene: PackedScene = preload("res://scenes/enemy.tscn")
const BossScene: PackedScene = preload("res://scenes/boss.tscn")
const ExplosionScene: PackedScene = preload("res://scenes/explosion.tscn")
const PickupScene: PackedScene = preload("res://scenes/pickup.tscn")
const ScorePopupScene: PackedScene = preload("res://scenes/score_popup.tscn")

## 波次：每波敌机数量与间隔；波间 3 秒喘息
const WAVES: Array = [
	{"count": 6, "interval": 0.9},
	{"count": 9, "interval": 0.75},
	{"count": 12, "interval": 0.6},
	{"count": 16, "interval": 0.5},
]
const WAVE_REST_SEC: float = 3.0
const BOSS_EVERY_N_WAVES: int = 3
const VERSION_STRING: String = "v0.9.0"

const PICKUP_DROP_CHANCE: float = 0.12
const PICKUP_TYPES: Array[Variant] = [&"spread", &"shield", &"heal"]
const ELITE_CHANCE: float = 0.08  # 波次 3 起出现精英怪概率

## 升级三选一池：id -> {名称, 描述}
const UPGRADES: Dictionary = {
	&"up_damage": {"name": "强化弹头", "desc": "伤害 +35%"},
	&"up_fire_rate": {"name": "射速芯片", "desc": "射速 +20%"},
	&"up_speed": {"name": "推进器", "desc": "移速 +15%"},
	&"up_laser": {"name": "激光透镜", "desc": "穿透激光 12 秒（重复叠加伤害与时长）"},
	&"up_missile": {"name": "追踪弹舱", "desc": "追踪导弹 12 秒（重复叠加伤害与时长）"},
	&"up_spread": {"name": "散弹组件", "desc": "散弹 +1 级（或续时）"},
	&"up_magnet": {"name": "磁力场", "desc": "自动吸附道具（重复扩大范围）"},
}

var _score: int = 0
var _wave_index: int = 0
var _wave_spawn_left: int = 0
var _wave_spawn_timer: float = 0.0
var _rest_timer: float = 1.0  # 开局先歇 1 秒
var _state: int = State.TITLE
var _boss_active: bool = false
var _waves_since_boss: int = 0
var _shake_strength: float = 0.0
var _boss_round: int = 0
var _run_play_sec: float = 0.0
var _run_boss_kills: int = 0
var _run_kills: int = 0
var _max_combo: int = 0
var _prev_hp: int = 3
var _hitstop_until: int = 0
var _damage_flash: ColorRect = null
var _levelup_pending: bool = false
var _stage_num: int = 0

## 死亡回放：录制玩家轨迹，结算画面循环重播
const REPLAY_SAMPLE_SEC: float = 0.08
var _replay_samples: Array[Vector2] = []
var _replay_timer: float = 0.0
var _ghost: Sprite2D = null
var _ghost_t: float = 0.0

## 键位重映射界面
const KEYMAP_ACTIONS: Array = [
	["move_left", "左移"], ["move_right", "右移"], ["move_up", "上移"],
	["move_down", "下移"], ["shoot", "射击"], ["switch_weapon", "切换主炮"],
]
var _keymap_panel: Control = null
var _keymap_open: bool = false
var _awaiting_action: StringName = &""
var _keymap_rows: Dictionary = {}  # action -> Label
var _keymap_hint: Label = null

## 难度：影响敌机密度与 Boss 血量
const DIFFICULTIES: Dictionary = {
	&"easy": {"label": "简单", "spawn_mul": 1.25, "boss_hp_mul": 0.7, "enemy_hp_mul": 0.7},
	&"normal": {"label": "普通", "spawn_mul": 1.0, "boss_hp_mul": 1.0, "enemy_hp_mul": 1.0},
	&"hard": {"label": "困难", "spawn_mul": 0.75, "boss_hp_mul": 1.4, "enemy_hp_mul": 1.5},
}
const DIFFICULTY_ORDER: Array = [&"easy", &"normal", &"hard"]

var _combo: int = 0
var _muted: bool = false
var _muted_before_pause: bool = false
var _difficulty: int = 1  # DIFFICULTY_ORDER 索引
var _boss_no_hit_damage: bool = true  # 本轮 Boss 战是否未受伤
var _rng := RandomNumberGenerator.new()

enum State { TITLE, PLAYING, GAME_OVER }
enum Difficulty { EASY, NORMAL, HARD }

@onready var _player: Player = $Player
@onready var _bullets: Node2D = $Bullets
@onready var _enemies: Node2D = $Enemies
@onready var _enemy_bullets: Node2D = $EnemyBullets
@onready var _effects: Node2D = $Effects
@onready var _camera: Camera2D = $Camera
@onready var _score_label: Label = %ScoreLabel
@onready var _hp_label: Label = %HPLabel
@onready var _high_label: Label = %HighLabel
@onready var _pause_label: Label = %PauseLabel
@onready var _wave_label: Label = %WaveLabel
@onready var _combo_label: Label = %ComboLabel
@onready var _buff_label: Label = %BuffLabel
@onready var _low_hp_rect: ColorRect = %LowHPRect
@onready var _boss_bar: ProgressBar = %BossBar
@onready var _boss_bar_label: Label = %BossBarLabel
@onready var _title_panel: Control = %TitlePanel
@onready var _difficulty_label: Label = %DifficultyLabel
@onready var _weapon_label: Label = %WeaponLabel
@onready var _game_over_panel: Control = %GameOverPanel
@onready var _final_score_label: Label = %FinalScoreLabel
@onready var _new_record_label: Label = %NewRecordLabel
@onready var _achievements_label: Label = %AchievementsLabel
@onready var _levelup_panel: Control = %LevelUpPanel
@onready var _levelup_choices: VBoxContainer = $UI/LevelUpPanel/Center/Box/Choices
@onready var _stats_label: Label = %StatsLabel
@onready var _version_label: Label = %VersionLabel
@onready var _temp_weapon_label: Label = %TempWeaponLabel


## 统一霓虹 HUD 主题（代码应用，避免场景内样式碎片化）
func _apply_hud_theme() -> void:
	UITheme.glow_label(_score_label, UITheme.CYAN, 30)
	UITheme.glow_label(_hp_label, UITheme.RED, 26)
	UITheme.glow_label(_wave_label, Color(0.65, 0.8, 1.0), 22)
	UITheme.glow_label(_combo_label, Color(1.0, 0.62, 0.3), 26)
	UITheme.glow_label(_buff_label, UITheme.GREEN, 21)
	UITheme.glow_label(_weapon_label, Color(0.72, 0.78, 0.9), 19)
	UITheme.glow_label(_high_label, UITheme.GOLD, 22)
	UITheme.glow_label(_temp_weapon_label, Color(0.6, 0.9, 1.0), 21)
	UITheme.glow_label(_achievements_label, UITheme.GOLD, 22)
	UITheme.glow_label(_version_label, Color(1.0, 1.0, 1.0, 0.45), 14)
	UITheme.glow_label(_stats_label, Color(0.75, 0.8, 0.9, 0.85), 16)
	# Boss 血条装饰样式
	var sb := UITheme.panel_style(Color(0.1, 0.02, 0.06, 0.8), UITheme.RED, 6)
	_boss_bar.add_theme_stylebox_override("background", UITheme.panel_style(Color(0.05, 0.01, 0.03, 0.9), Color(0.4, 0.15, 0.2), 6))
	_boss_bar.add_theme_stylebox_override("fill", sb)
	UITheme.glow_label(_boss_bar_label, UITheme.RED, 18)


func _ready() -> void:
	_rng.randomize()
	Engine.time_scale = 1.0  # 防止上次场景重载残留顿帧
	# 受击红闪层（放在 UI 层最底，位于 HUD 之下）
	_damage_flash = ColorRect.new()
	_damage_flash.name = "DamageFlash"
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.color = Color(1.0, 0.15, 0.2, 0.0)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(_damage_flash)
	$UI.move_child(_damage_flash, 0)
	# 应用存档里的音量设置
	_apply_saved_audio()
	_player.fired.connect(_on_player_fired)
	_player.died.connect(_on_player_died)
	_player.health_changed.connect(_on_player_health_changed)
	_player.buff_changed.connect(_on_buff_changed)
	_player.weapon_changed.connect(_on_weapon_changed)
	_player.temp_weapon_changed.connect(_on_temp_weapon_changed)
	$PauseHandler.process_mode = Node.PROCESS_MODE_ALWAYS
	$PauseHandler.pause_toggled.connect(_on_pause_input)
	$PauseHandler.mute_toggled.connect(_on_mute_input)
	$PauseHandler.any_key.connect(_on_any_key)
	$PauseHandler.window_focus_changed.connect(_on_window_focus_changed)
	# 标题状态：暂停游戏世界，隐藏 HUD
	get_tree().paused = true
	_player.visible = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_title_panel.visible = true
	_game_over_panel.visible = false
	# 升级面板统一风格
	var lv_dim: ColorRect = _levelup_panel.get_node("Dim")
	lv_dim.color = Color(0.01, 0.02, 0.05, 0.82)
	var lv_title: Label = _levelup_panel.get_node("Center/Box/Title")
	UITheme.glow_label(lv_title, UITheme.GREEN, 36)
	_pause_label.visible = false
	_boss_bar.visible = false
	_boss_bar_label.visible = false
	_score_label.visible = false
	_hp_label.visible = false
	_wave_label.visible = false
	_high_label.text = "最高分 %d" % GameState.high_score
	_high_label.visible = GameState.high_score > 0
	$UI/TitlePanel/Center/Box/HighScore.text = \
		"最高分 %d" % GameState.high_score if GameState.high_score > 0 else "首次挑战"
	_version_label.text = VERSION_STRING
	_pause_label.text = "已暂停 — 按 Esc 继续
M 静音 · F11 全屏 · [ ] / - = 调音量"
	_update_difficulty_label()
	_update_stats_label()
	_apply_hud_theme()
	_build_keymap_ui()
	# 标题画面与结算面板风格化
	UITheme.glow_label(%DifficultyLabel, Color(0.7, 0.85, 1.0), 24)
	UITheme.glow_label(%GameOverPanel/Center/Box/Title as Label, UITheme.RED, 52)
	# 两个面板加底框
	var title_dim: ColorRect = $UI/TitlePanel/Dim
	title_dim.color = Color(0.01, 0.02, 0.06, 0.9)
	# 标题「按任意键开始」呼吸闪烁
	var start_hint: Label = $UI/TitlePanel/Center/Box/StartHint
	var breathe := create_tween().set_loops()
	breathe.tween_property(start_hint, "modulate:a", 0.35, 0.9).set_trans(Tween.TRANS_SINE)
	breathe.tween_property(start_hint, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	if GameState.skip_title_once:
		GameState.skip_title_once = false
		_start_game()


## 标题画面：左右键选难度，其余任意键开始；结算后 R 重开
func _unhandled_input(event: InputEvent) -> void:
	if _state == State.GAME_OVER and event.is_action_pressed(&"restart"):
		get_tree().paused = false
		GameState.skip_title_once = true  # 重开直接进游戏，不回标题
		get_tree().reload_current_scene()


## 标题的任意键开始：由 PauseHandler（ALWAYS）转发，标题态游戏世界是暂停的
func _on_any_key(event: InputEvent) -> void:
	if _handle_global_hotkeys(event):
		return
	if _state != State.TITLE:
		return
	# 键位设置打开时截获输入
	if _keymap_open:
		_handle_keymap_event(event)
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_O:
		_open_keymap()
		return
	if event.is_action_pressed(&"diff_left"):
		_difficulty = maxi(_difficulty - 1, 0)
		_update_difficulty_label()
		Sfx.play(&"shoot", 0.1)
	elif event.is_action_pressed(&"diff_right"):
		_difficulty = mini(_difficulty + 1, Difficulty.size() - 1)
		_update_difficulty_label()
		Sfx.play(&"shoot", 0.1)
	elif (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed):
		if not event.is_action_pressed(&"diff_left") and not event.is_action_pressed(&"diff_right"):
			_start_game()


## 键位重映射 UI：标题画面按 O 打开（点「改键」后按新键，Esc 关闭）
func _build_keymap_ui() -> void:
	_keymap_panel = Control.new()
	_keymap_panel.name = "KeymapPanel"
	_keymap_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_keymap_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_keymap_panel.visible = false
	$UI.add_child(_keymap_panel)
	# 半透明底
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.88)
	_keymap_panel.add_child(dim)
	# 面板底图
	var frame := TextureRect.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -215.0
	frame.offset_top = -300.0
	frame.offset_right = 215.0
	frame.offset_bottom = 300.0
	frame.texture = preload("res://assets/ai/ui_panel.png")
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_keymap_panel.add_child(frame)
	# 内容
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_keymap_panel.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	var title := Label.new()
	title.text = "按键设置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.glow_label(title, UITheme.CYAN, 26)
	box.add_child(title)
	for pair: Array in KEYMAP_ACTIONS:
		var action: StringName = pair[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_lbl := Label.new()
		name_lbl.text = pair[1]
		name_lbl.custom_minimum_size = Vector2(90.0, 0.0)
		UITheme.glow_label(name_lbl, Color(0.85, 0.9, 1.0), 19)
		row.add_child(name_lbl)
		var key_lbl := Label.new()
		key_lbl.text = _key_text_for(action)
		key_lbl.custom_minimum_size = Vector2(120.0, 0.0)
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.glow_label(key_lbl, UITheme.GOLD, 19)
		row.add_child(key_lbl)
		_keymap_rows[action] = key_lbl
		var btn := Button.new()
		btn.text = "改键"
		btn.custom_minimum_size = Vector2(80.0, 34.0)
		UITheme.apply_button(btn, UITheme.CYAN)
		btn.pressed.connect(_on_rebind_pressed.bind(action))
		row.add_child(btn)
		box.add_child(row)
	_keymap_hint = Label.new()
	_keymap_hint.text = "点击「改键」后按下新按键 · Esc 返回标题"
	_keymap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.glow_label(_keymap_hint, Color(1.0, 0.85, 0.5), 15)
	box.add_child(_keymap_hint)


func _key_text_for(action: StringName) -> String:
	if GameState.key_binds.has(action):
		return OS.get_keycode_string(GameState.key_binds[action] as Key)
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var ke := ev as InputEventKey
			return OS.get_keycode_string(ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode)
	return "?"


func _on_rebind_pressed(action: StringName) -> void:
	get_viewport().gui_release_focus()
	_awaiting_action = action
	_keymap_hint.text = "按下新按键…（Esc 取消）"
	Sfx.play(&"shoot", 0.1)


func _open_keymap() -> void:
	_keymap_open = true
	_awaiting_action = &""
	_keymap_hint.text = "点击「改键」后按下新按键 · Esc 返回标题"
	for action: StringName in _keymap_rows:
		(_keymap_rows[action] as Label).text = _key_text_for(action)
	_keymap_panel.visible = true


func _close_keymap() -> void:
	_keymap_open = false
	_awaiting_action = &""
	_keymap_panel.visible = false


func _handle_keymap_event(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if _awaiting_action != &"":
		if key.physical_keycode == KEY_ESCAPE:
			_awaiting_action = &""
			_keymap_hint.text = "已取消 · 点击「改键」后按下新按键"
			return
		if key.physical_keycode != 0:
			GameState.set_key_bind(_awaiting_action, key.physical_keycode)
			(_keymap_rows[_awaiting_action] as Label).text = _key_text_for(_awaiting_action)
			_awaiting_action = &""
			_keymap_hint.text = "已保存 · 点击「改键」可继续修改"
			Sfx.play(&"start", 0.05)
		return
	if key.physical_keycode == KEY_ESCAPE:
		_close_keymap()
		Sfx.play(&"shoot", 0.1)


func _update_difficulty_label() -> void:
	var order: Array = DIFFICULTY_ORDER
	var current: StringName = order[_difficulty]
	var parts: Array[String] = []
	for i: int in order.size():
		if i == _difficulty:
			parts.append("▶ %s ◀" % DIFFICULTIES[order[i]]["label"])
		else:
			parts.append(" %s " % DIFFICULTIES[order[i]]["label"])
	_difficulty_label.text = " ".join(parts)


func _start_game() -> void:
	_state = State.PLAYING
	get_tree().paused = false
	GameState.reset_run_stats()
	_run_kills = 0
	_max_combo = 0
	_prev_hp = 3
	Engine.time_scale = 1.0
	_player.visible = true
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_player.heal_full()
	_title_panel.visible = false
	_score_label.visible = true
	_hp_label.visible = true
	_wave_label.visible = true
	_weapon_label.visible = true
	Sfx.play(&"start")


func _process(delta: float) -> void:
	# 顿帧恢复（真实时间）
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _hitstop_until:
		Engine.time_scale = 1.0
	if _state == State.GAME_OVER:
		_process_replay(delta)
		return
	if _state != State.PLAYING:
		return

	# 死亡回放：采样记录玩家轨迹
	_replay_timer -= delta
	if _replay_timer <= 0.0:
		_replay_timer = REPLAY_SAMPLE_SEC
		if _replay_samples.size() < 2400:
			_replay_samples.append(_player.global_position)

	# 低血警报脉动
	if _player.hp == 1:
		var pulse := 0.22 + 0.13 * sin(Time.get_ticks_msec() / 180.0)
		_low_hp_rect.color = Color(1.0, 0.1, 0.15, pulse)
		if int(Time.get_ticks_msec() / 900.0) % 2 == 0 and _low_hp_rect.get_meta(&"beat", false) == false:
			_low_hp_rect.set_meta(&"beat", true)
			Sfx.play(&"boss_warn", 0.1)
		elif int(Time.get_ticks_msec() / 900.0) % 2 == 1:
			_low_hp_rect.set_meta(&"beat", false)
	else:
		_low_hp_rect.color = Color(1.0, 0.1, 0.15, 0.0)

	# 局内计时与震屏衰减：与波次/Boss 状态无关，始终推进
	_run_play_sec += delta
	if _shake_strength > 0.0:
		_shake_strength = maxf(_shake_strength - delta * 30.0, 0.0)
		_camera.offset = Vector2(
			_rng.randf_range(-_shake_strength, _shake_strength),
			_rng.randf_range(-_shake_strength, _shake_strength))
	else:
		_camera.offset = Vector2.ZERO

	# Boss 存在时不刷小怪，波次暂停
	if _boss_active:
		return

	# 升级面板打开时冻结刷怪
	if _levelup_pending:
		return

	if _wave_spawn_left > 0:
		_wave_spawn_timer -= delta
		if _wave_spawn_timer <= 0.0:
			_wave_spawn_timer = _current_wave()["interval"] * float(DIFFICULTIES[DIFFICULTY_ORDER[_difficulty]]["spawn_mul"])
			_wave_spawn_left -= 1
			_spawn_enemy()
	elif _wave_spawn_left == 0 and _enemies.get_child_count() == 0 and not _levelup_pending:
		# 真正清场（所有敌机被击毁或飞出）后才弹出升级面板
		_wave_spawn_left = -1  # 标记已弹出，避免重复触发
		_open_levelup()
	elif _rest_timer > 0.0:
		_rest_timer -= delta
		_wave_label.text = "WAVE %d — %.0f" % [_wave_index, ceilf(_rest_timer)]
		if _rest_timer <= 0.0:
			_begin_next_wave()


func _current_wave() -> Dictionary:
	var idx := clampi(_wave_index - 1, 0, WAVES.size() - 1)  # 第 1 波对应 WAVES[0]
	var base: Dictionary = WAVES[idx]
	var extra: int = maxi(_wave_index - WAVES.size(), 0)
	if extra <= 0:
		return base
	# 超出波次表后持续加压：每波 +2 架、间隔最多缩到 0.3 秒
	return {
		"count": int(base["count"]) + extra * 2,
		"interval": maxf(0.3, float(base["interval"]) - extra * 0.02),
	}


func _begin_next_wave() -> void:
	_wave_index += 1
	_waves_since_boss += 1
	_wave_label.text = "WAVE %d" % _wave_index
	if _wave_index >= 10 and GameState.grant(&"wave_10"):
		_announce_achievement(&"wave_10")
	# 每 3 波一个 Boss
	if _waves_since_boss >= BOSS_EVERY_N_WAVES:
		_waves_since_boss = 0
		_spawn_boss()
		return
	_announce_wave("WAVE %d" % _wave_index)
	_wave_spawn_left = _current_wave()["count"]
	_wave_spawn_timer = 0.0
	Sfx.play(&"start", 0.15)


## 居中大字播报（波次/Boss 提示）
func _announce_wave(text: String, color: Color = UITheme.CYAN) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.glow_label(lbl, color, 54)
	lbl.modulate = Color(1, 1, 1, 0)
	$UI.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.15)
	tw.tween_interval(0.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.5)
	tw.tween_callback(lbl.queue_free)


## 波末三选一升级面板：暂停世界，选完继续
func _open_levelup() -> void:
	_levelup_pending = true
	get_tree().paused = true
	for child: Node in _levelup_choices.get_children():
		child.queue_free()
	# 随机取 3 个不同升级
	var pool: Array = UPGRADES.keys()
	pool.shuffle()
	for i: int in 3:
		var id: StringName = pool[i]
		var info: Dictionary = UPGRADES[id]
		var btn := Button.new()
		btn.text = "%s\n%s" % [info["name"], info["desc"]]
		btn.custom_minimum_size = Vector2(300.0, 76.0)
		UITheme.apply_button(btn, UITheme.GREEN)
		btn.add_theme_font_size_override("font_size", 19)
		btn.pressed.connect(_on_upgrade_chosen.bind(id))
		# hover 放大反馈
		btn.mouse_entered.connect(func() -> void:
			btn.scale = Vector2(1.05, 1.05)
			btn.pivot_offset = btn.size / 2.0)
		btn.mouse_exited.connect(func() -> void: btn.scale = Vector2.ONE)
		_levelup_choices.add_child(btn)
	_levelup_panel.visible = true


func _on_upgrade_chosen(id: StringName) -> void:
	get_viewport().gui_release_focus()
	_player.apply_upgrade(id)
	GameState.stats["upgrades_taken"] += 1
	if GameState.stats["upgrades_taken"] >= 10 and GameState.grant(&"upgrade_10"):
		_announce_achievement(&"upgrade_10")
	_levelup_panel.visible = false
	_levelup_pending = false
	get_tree().paused = false
	_rest_timer = WAVE_REST_SEC  # 选完升级后开始倒计时进入下一波
	Sfx.play(&"start", 0.05)


## 统计页：标题画面下方一行
func _update_stats_label() -> void:
	var mins := int(GameState.total_play_sec / 60.0)
	var ach_total: int = GameState.ACHIEVEMENTS.size()
	var ach_got: int = GameState.unlocked.size()
	_stats_label.text = "总击杀 %d · Boss %d · 出击 %d 次 · %d 分钟 · 成就 %d/%d" % [
		GameState.total_kills, GameState.total_boss_kills,
		GameState.total_runs, mins, ach_got, ach_total,
	]
	_stats_label.visible = GameState.total_runs > 0


func _spawn_enemy() -> void:
	var enemy: Enemy = EnemyScene.instantiate()
	var viewport_width := get_viewport_rect().size.x
	enemy.global_position = Vector2(_rng.randf_range(60.0, viewport_width - 60.0), -60.0)
	enemy.target = _player
	# 波次越靠后，weaver/heavy 比例越高
	var weaver_chance: float = minf(0.25 + 0.05 * _wave_index, 0.6)
	var heavy_chance: float = 0.10 if _wave_index >= 2 else 0.0
	var roll := _rng.randf()
	var type := &"grunt"
	if roll < heavy_chance:
		type = &"heavy"
	elif roll < heavy_chance + weaver_chance:
		type = &"weaver"
	enemy.setup(type)
	enemy.wave_level = _wave_index
	# 精英怪：3 波起 8% 概率
	if _wave_index >= 4 and _rng.randf() < ELITE_CHANCE:
		enemy.elite = true
	enemy.hp = maxi(1, int(enemy.hp * float(DIFFICULTIES[DIFFICULTY_ORDER[_difficulty]]["enemy_hp_mul"])))
	enemy.destroyed.connect(_on_enemy_destroyed)
	_enemies.add_child(enemy)


func _spawn_boss() -> void:
	_boss_active = true
	_boss_round += 1
	_boss_no_hit_damage = true
	var difficulty: Dictionary = DIFFICULTIES[DIFFICULTY_ORDER[_difficulty]]
	var boss: Boss = BossScene.instantiate()
	boss.target = _player
	boss.round_num = _boss_round
	# 形态轮换：奇数轮母舰，偶数轮猎手
	boss.variant = &"hunter" if _boss_round % 2 == 0 else &"mothership"
	boss.hp_mult = float(difficulty["boss_hp_mul"])
	boss.global_position = Vector2(640.0, -120.0)
	boss.damaged.connect(_on_boss_damaged)
	boss.defeated.connect(_on_boss_defeated)
	_enemies.add_child(boss)
	_boss_bar.visible = true
	_boss_bar_label.visible = true
	var variant_label := "猎手" if boss.variant == &"hunter" else "母舰"
	_boss_bar_label.text = "⚠ BOSS ×%d %s（HP %d）" % [_boss_round, variant_label, boss.max_hp]
	_boss_bar.max_value = boss.max_hp
	_boss_bar.value = boss.max_hp
	Sfx.play(&"boss_warn")
	Bgm.set_boss_mode(true)
	_announce_wave("⚠ BOSS 来袭", UITheme.RED)


func _on_boss_damaged(current_hp: int, max_hp: int) -> void:
	_boss_bar.value = current_hp


func _on_boss_defeated(score_value: int, at: Vector2, boss_variant: StringName) -> void:
	_boss_active = false
	_boss_bar.visible = false
	_boss_bar_label.visible = false
	_score += score_value
	_score_label.text = "SCORE %d" % _score
	_spawn_explosion(at, true)
	Sfx.play(&"boss_down")
	_shake(12.0)
	_run_boss_kills += 1
	_spawn_popup(at, "+%d" % score_value, Color(1.0, 0.85, 0.4))
	_hit_stop(0.12)
	# Boss 保底掉落：护盾 + 回血各一（延迟到帧末，避免物理回调改树）
	_add_pickup.call_deferred(at + Vector2(-36.0, 0.0), &"shield")
	_add_pickup.call_deferred(at + Vector2(36.0, 0.0), &"heal")
	# 成就：首杀 Boss / 无伤击杀
	var newly: Array[StringName] = []
	if GameState.grant(&"first_boss"):
		newly.append(&"first_boss")
	if _boss_no_hit_damage and GameState.grant(&"boss_no_hit"):
		newly.append(&"boss_no_hit")
	for id: StringName in newly:
		_announce_achievement(id)
	_rest_timer = WAVE_REST_SEC
	Bgm.set_boss_mode(false)
	_stage_num += 1
	# Boss 击杀奖励：额外一次三选一升级
	_open_levelup()
	# 阶段播报（选完升级后显示）
	_announce_wave("进入第 %d 阶段" % _stage_num, UITheme.GOLD)


func _spawn_explosion(at: Vector2, big: bool = false) -> void:
	# 卡通爆炸闪光贴图：弹出放大 + 淡出
	var flash := Sprite2D.new()
	flash.texture = preload("res://assets/ai/explosion.png")
	flash.global_position = at
	flash.z_index = 8
	flash.scale = Vector2(0.7, 0.7) if not big else Vector2(1.1, 1.1)
	_effects.add_child(flash)
	var end_scale := Vector2(1.9, 1.9) if big else Vector2(1.3, 1.3)
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", end_scale, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(flash, "modulate:a", 0.0, 0.3).set_delay(0.12)
	tw.chain().tween_callback(flash.queue_free)

	var fx: GPUParticles2D = ExplosionScene.instantiate()
	fx.global_position = at
	if big:
		fx.amount = 28
		fx.scale = Vector2(1.5, 1.5)
	_effects.add_child(fx)


func _spawn_popup(at: Vector2, text: String, color: Color = Color(1.0, 0.95, 0.6)) -> void:
	var popup: ScorePopup = ScorePopupScene.instantiate()
	popup.global_position = at
	popup.setup(text)
	popup.modulate = color
	_effects.add_child(popup)
	popup.play()


func _maybe_drop_pickup(at: Vector2, force: bool = false) -> void:
	if force or _rng.randf() < PICKUP_DROP_CHANCE:
		# 碰撞回调期间不能直接改物理监控状态，推迟到帧末
		_add_pickup.call_deferred(at)


func _add_pickup(at: Vector2, forced_type: StringName = &"") -> void:
	var pickup: Pickup = PickupScene.instantiate()
	pickup.type = forced_type if forced_type != &"" else PICKUP_TYPES[_rng.randi() % PICKUP_TYPES.size()]
	pickup.global_position = at
	_effects.add_child(pickup)


func _shake(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)


func _on_player_fired(bullet: Node) -> void:
	bullet.global_position = _player.global_position + Vector2(0.0, -28.0)
	_bullets.add_child(bullet)
	Sfx.play(&"shoot", 0.08)


func _on_enemy_destroyed(type: StringName, score_value: int, at: Vector2, is_elite: bool = false) -> void:
	if score_value > 0:
		# Combo：连续击杀 +1，倍率 = 1 + combo/10（封顶 x5）；撞机不算击杀
		_combo += 1
		_run_kills += 1
		_max_combo = maxi(_max_combo, _combo)
		GameState.record_kill(_player.weapon)
	var multiplier := minf(1.0 + float(_combo) / 10.0, 5.0)
	var gained := int(round(float(score_value) * multiplier))
	_score += gained
	_score_label.text = "SCORE %d" % _score
	_combo_label.text = "COMBO ×%.1f" % multiplier if _combo >= 5 else ""
	Sfx.play(&"explosion", 0.1)
	_shake(4.0 if type == &"heavy" else 2.0)
	_spawn_explosion(at, type == &"heavy" or is_elite)
	if type == &"heavy" or is_elite:
		_hit_stop(0.05)  # 重型击杀顿帧
	# 成就：50 连杀
	if _combo >= 50 and GameState.grant(&"combo_50"):
		_announce_achievement(&"combo_50")
	if score_value > 0:
		_spawn_popup(at, "+%d" % gained, Color(1.0, 0.95, 0.6) if multiplier < 2.0 else Color(1.0, 0.6, 0.3))
		_maybe_drop_pickup(at, is_elite)  # 精英必掉


func _on_player_health_changed(hp: int) -> void:
	_hp_label.text = "❤".repeat(maxi(hp, 0))
	# 掉血时红闪 + 顿帧
	if hp < _prev_hp:
		_damage_flash.color = Color(1.0, 0.15, 0.2, 0.3)
		var tw := _damage_flash.create_tween()
		tw.tween_property(_damage_flash, "color:a", 0.0, 0.3)
		# Combo 减半（不清零）：×5→×2.5→×1.25→×1
		var mult := minf(1.0 + float(_combo) / 10.0, 5.0)
		var new_mult := maxf(1.0, mult * 0.5)
		_combo = roundi((new_mult - 1.0) * 10.0)
		var display_mult := minf(1.0 + float(_combo) / 10.0, 5.0)
		_combo_label.text = "COMBO ×%.1f" % display_mult if _combo >= 5 else ""
		# 受击时 Combo 标签闪烁提示
		if _combo > 0:
			_combo_label.modulate = Color(1.0, 0.4, 0.3)
			var ct := _combo_label.create_tween()
			ct.tween_property(_combo_label, "modulate", Color(1.0, 0.62, 0.3), 0.4)
	else:
		_combo_label.text = ""
	Sfx.play(&"hit", 0.05)
	_shake(6.0)
	_prev_hp = hp


## 顿帧：短暂放慢时间（真实时间计时恢复，避免计时器也被拖慢）
func _hit_stop(duration: float = 0.05) -> void:
	Engine.time_scale = 0.2
	_hitstop_until = Time.get_ticks_msec() + int(duration * 1000.0)


func _on_buff_changed(spread_left: float, spread_level: int) -> void:
	if spread_left < 0.0 or spread_level == 0:
		_buff_label.text = ""
	elif spread_level == 2:
		_buff_label.text = "五向散弹 %ds" % int(ceilf(spread_left))
	else:
		_buff_label.text = "散弹 %ds" % int(ceilf(spread_left))


func _on_window_focus_changed(focused: bool) -> void:
	# 失焦自动暂停（仅游玩中）；静音避免背景轰鸣
	if _state != State.PLAYING:
		return
	if not focused and not get_tree().paused:
		get_tree().paused = true
		_pause_label.visible = true
		_muted_before_pause = _muted
		_set_muted(true)
	# 回焦不自动恢复——玩家按 Esc 手动继续（顺便解除静音）
	if focused and get_tree().paused and _pause_label.visible:
		_set_muted(_muted_before_pause if _muted_before_pause else false)


func _set_muted(muted: bool) -> void:
	_muted = muted
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, muted)


## 音量分离：M 切整体静音；[ ] 调 BGM 音量；- = 调音效音量（持久化到存档）
func _adjust_bus_volume(bus_name: String, delta_db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var new_db := clampf(AudioServer.get_bus_volume_db(idx) + delta_db, -40.0, 6.0)
	AudioServer.set_bus_volume_db(idx, new_db)
	AudioServer.set_bus_mute(idx, false)
	GameState.set_audio_volume(bus_name, new_db)


func _apply_saved_audio() -> void:
	var bgm_idx := AudioServer.get_bus_index("BGM")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if bgm_idx >= 0:
		AudioServer.set_bus_volume_db(bgm_idx, GameState.bgm_volume_db)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, GameState.sfx_volume_db)


## 全局热键（F11 全屏、[ ] 调 BGM、- = 调音效）：走 ALWAYS 节点转发，暂停时也可用
func _handle_global_hotkeys(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	match key.physical_keycode:
		KEY_F11:
			var win := get_window()
			if win.mode == Window.MODE_FULLSCREEN:
				win.mode = Window.MODE_WINDOWED
			else:
				win.mode = Window.MODE_FULLSCREEN
			return true
		KEY_BRACKETLEFT:
			_adjust_bus_volume("BGM", -2.0)
			return true
		KEY_BRACKETRIGHT:
			_adjust_bus_volume("BGM", 2.0)
			return true
		KEY_MINUS:
			_adjust_bus_volume("SFX", -2.0)
			return true
		KEY_EQUAL:
			_adjust_bus_volume("SFX", 2.0)
			return true
	return false


func _on_player_died() -> void:
	_state = State.GAME_OVER
	Engine.time_scale = 1.0
	_combo = 0
	_combo_label.text = ""
	_buff_label.text = ""
	_weapon_label.visible = false
	_low_hp_rect.color = Color(1.0, 0.1, 0.15, 0.0)
	_damage_flash.color = Color(1.0, 0.15, 0.2, 0.0)
	_spawn_explosion(_player.global_position, true)
	Sfx.play(&"explosion", 0.0)
	Sfx.play(&"game_over")
	_shake(10.0)
	Bgm.set_boss_mode(false)
	# 成就：分数 2000 / 双武器各 10 杀；波次 10 在 _begin_next_wave 判定
	var newly := GameState.check_combat_achievements()
	if _score > 2000 and GameState.grant(&"score_2000"):
		newly.append(&"score_2000")
	for id: StringName in newly:
		_announce_achievement(id)
	var is_record: bool = GameState.submit_score(_score)
	GameState.record_run_end(_run_play_sec, _run_boss_kills)
	_new_record_label.visible = is_record and _score > 0
	_final_score_label.text = "得分：%d（WAVE %d）\n击杀 %d · 最高连杀 %d · 升级 %d" % [
		_score, _wave_index, _run_kills, _max_combo, int(GameState.stats["upgrades_taken"]),
	]
	_high_label.text = "最高分 %d" % GameState.high_score
	_high_label.visible = true
	$UI/GameOverPanel/Center/Box/HighLabel.text = "最高分 %d" % GameState.high_score
	_game_over_panel.visible = true
	_start_replay()


## 死亡回放：结算画面循环重播玩家本局走位（半透明幽灵机）
func _start_replay() -> void:
	if _replay_samples.size() < 2:
		return
	_ghost = Sprite2D.new()
	_ghost.texture = preload("res://assets/ai/player_ship.png")
	_ghost.scale = Vector2(0.8, 0.8)
	_ghost.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_ghost.position = _replay_samples[0]
	$UI.add_child(_ghost)
	# 放到 GameOverPanel 之下（面板文字在上层）
	var panel_idx: int = _game_over_panel.get_index()
	$UI.move_child(_ghost, panel_idx)
	_ghost_t = 0.0


func _process_replay(delta: float) -> void:
	if _ghost == null:
		return
	_ghost_t += delta
	var total: float = (_replay_samples.size() - 1) * REPLAY_SAMPLE_SEC
	var loop_t: float = fmod(_ghost_t, maxf(total, 0.001))
	var f: float = loop_t / REPLAY_SAMPLE_SEC
	var idx: int = clampi(int(f), 0, _replay_samples.size() - 2)
	_ghost.position = _replay_samples[idx].lerp(_replay_samples[idx + 1], f - float(idx))


## 屏幕下方滚动播报新成就
func _announce_achievement(id: StringName) -> void:
	var info: Dictionary = GameState.ACHIEVEMENTS[id]
	_achievements_label.text = "🏆 成就解锁：%s — %s" % [info["name"], info["desc"]]
	_achievements_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	# kill 旧 tween，避免连续解锁时动画互相覆盖
	if _achievements_label.has_meta(&"tween"):
		var old: Tween = _achievements_label.get_meta(&"tween")
		if old is Tween and old.is_valid():
			old.kill()
	var tween := get_tree().create_tween()
	_achievements_label.set_meta(&"tween", tween)
	tween.tween_interval(3.0)
	tween.tween_property(_achievements_label, "modulate:a", 0.0, 1.0)


func _on_weapon_changed(weapon: StringName) -> void:
	_weapon_label.text = "主炮：速射 [Q切换]" if weapon == &"rapid" else "主炮：重炮 [Q切换]"


func _on_temp_weapon_changed(weapon: StringName, left: float) -> void:
	if weapon == &"" or left < 0.0:
		_temp_weapon_label.text = ""
	elif weapon == &"laser":
		_temp_weapon_label.text = "⚡ 穿透激光 %ds" % int(ceilf(left))
	else:
		_temp_weapon_label.text = "🚀 追踪导弹 %ds" % int(ceilf(left))


## 暂停切换：由 PauseHandler（PROCESS_MODE_ALWAYS）转发调用，暂停时也能收到 Esc
func _on_pause_input(event: InputEvent) -> void:
	if _state != State.PLAYING or _levelup_pending:
		return
	if event.is_action_pressed(&"pause"):
		var paused := not get_tree().paused
		get_tree().paused = paused
		_pause_label.visible = paused
		if not paused:
			_set_muted(false)  # 恢复声音


## M 静音：任何时候可用
func _on_mute_input(_event: InputEvent) -> void:
	_set_muted(not _muted)
