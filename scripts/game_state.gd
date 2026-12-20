extends Node
## GameState —— 存档 autoload（user://）。版本化结构：新字段对旧档兼容，未知字段保留。
## v1: high_score, unlocked；v2: + stats_total, key_binds；v3: + audio 音量设置

const SAVE_VERSION: int = 3
const SAVE_PATH: String = "user://highscore.save"
## 当前存档路径（测试可改写以隔离真实存档）
var save_path: String = SAVE_PATH

## 成就定义：id -> {名称, 描述}
const ACHIEVEMENTS: Dictionary = {
	&"first_boss": {"name": "初斩巨舰", "desc": "首次击败 Boss"},
	&"boss_no_hit": {"name": "完美猎杀", "desc": "无伤击败一个 Boss"},
	&"combo_50": {"name": "连杀大师", "desc": "Combo 达到 50"},
	&"wave_10": {"name": "深入敌阵", "desc": "抵达第 10 波"},
	&"score_2000": {"name": "王牌飞行员", "desc": "单局得分超过 2000"},
	&"weapon_master": {"name": "全能火力", "desc": "一局内切换两种主炮并各击落 10 架敌机"},
	&"upgrade_10": {"name": "改造狂人", "desc": "一局内完成 10 次升级"},
}

var high_score: int = 0
var unlocked: Dictionary = {}  # &"id" -> true

## 全局累计统计（统计页展示）
var total_kills: int = 0
var total_boss_kills: int = 0
var total_play_sec: float = 0.0
var total_runs: int = 0

## 键位重映射：action -> 物理键码（0 表示未重映射，用默认）
var key_binds: Dictionary = {}  # StringName -> int

## 重开时跳过标题画面（由结算界面 R 键设置）
var skip_title_once: bool = false

## 音量设置（dB）：BGM / SFX 总线
var bgm_volume_db: float = 0.0
var sfx_volume_db: float = 0.0

## 单局统计（成就判定用）
var stats: Dictionary = {
	"kills_rapid": 0,
	"kills_heavy": 0,
	"upgrades_taken": 0,
}


func _ready() -> void:
	_load()
	_apply_key_binds()


func set_audio_volume(bus_name: String, db: float) -> void:
	if bus_name == "BGM":
		bgm_volume_db = db
	else:
		sfx_volume_db = db
	_save()


func reset_run_stats() -> void:
	stats = {"kills_rapid": 0, "kills_heavy": 0, "upgrades_taken": 0}


func record_kill(weapon: StringName) -> void:
	total_kills += 1
	if weapon == &"heavy":
		stats["kills_heavy"] += 1
	else:
		stats["kills_rapid"] += 1


func record_run_end(play_sec: float, boss_kills: int) -> void:
	total_play_sec += play_sec
	total_boss_kills += boss_kills
	total_runs += 1
	_save()


## 键位重映射：写 ProjectSettings 输入映射（运行时生效）
func set_key_bind(action: StringName, physical_keycode: int) -> void:
	key_binds[action] = physical_keycode
	_apply_key_binds()
	_save()


func _apply_key_binds() -> void:
	for action: StringName in key_binds:
		var keycode: int = key_binds[action]
		if keycode <= 0 or not InputMap.has_action(action):
			continue
		# 只替换键盘事件，保留手柄绑定
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		var new_ev := InputEventKey.new()
		new_ev.physical_keycode = keycode as Key
		InputMap.action_add_event(action, new_ev)


func check_combat_achievements() -> Array[StringName]:
	var newly: Array[StringName] = []
	if stats["kills_rapid"] >= 10 and stats["kills_heavy"] >= 10:
		if grant(&"weapon_master"):
			newly.append(&"weapon_master")
	return newly


func grant(id: StringName) -> bool:
	if not ACHIEVEMENTS.has(id) or unlocked.has(id):
		return false
	unlocked[id] = true
	_save()
	return true


func submit_score(score: int) -> bool:
	if score > high_score:
		high_score = score
		_save()
		return true
	return false


## 兼容读取：未知字段保留、缺省字段给默认值
func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return
	var raw: Variant = file.get_var()
	if not (raw is Dictionary):
		return  # 存档损坏或类型不对，安全跳过
	var data: Dictionary = raw
	var version: int = int(data.get("version", 1))
	high_score = int(data.get("high_score", 0))
	var saved_unlocked: Dictionary = data.get("unlocked", {})
	for id: Variant in saved_unlocked.keys():
		if ACHIEVEMENTS.has(id):
			unlocked[id] = true
	if version >= 2:
		var st: Dictionary = data.get("stats_total", {})
		total_kills = int(st.get("kills", 0))
		total_boss_kills = int(st.get("boss_kills", 0))
		total_play_sec = float(st.get("play_sec", 0.0))
		total_runs = int(st.get("runs", 0))
		var binds: Dictionary = data.get("key_binds", {})
		for a: Variant in binds.keys():
			key_binds[StringName(a)] = int(binds[a])
	if version >= 3:
		var audio: Dictionary = data.get("audio", {})
		bgm_volume_db = float(audio.get("bgm_db", 0.0))
		sfx_volume_db = float(audio.get("sfx_db", 0.0))


func _save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_var({
			"version": SAVE_VERSION,
			"high_score": high_score,
			"unlocked": unlocked,
			"stats_total": {
				"kills": total_kills,
				"boss_kills": total_boss_kills,
				"play_sec": total_play_sec,
				"runs": total_runs,
			},
			"key_binds": key_binds,
			"audio": {"bgm_db": bgm_volume_db, "sfx_db": sfx_volume_db},
		})
