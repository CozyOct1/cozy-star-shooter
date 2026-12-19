extends Node
## GameState —— 最高分、成就存档 autoload（user:// 存档，不依赖 res://）。
## 成就 unlocked 存 Dictionary（achievement_id -> 时间戳），新增成就对旧存档兼容。

const SAVE_PATH: String = "user://highscore.save"

## 成就定义：id -> {名称, 描述}
const ACHIEVEMENTS: Dictionary = {
	&"first_boss": {"name": "初斩巨舰", "desc": "首次击败 Boss"},
	&"boss_no_hit": {"name": "完美猎杀", "desc": "无伤击败一个 Boss"},
	&"combo_50": {"name": "连杀大师", "desc": "Combo 达到 50"},
	&"wave_10": {"name": "深入敌阵", "desc": "抵达第 10 波"},
	&"score_2000": {"name": "王牌飞行员", "desc": "单局得分超过 2000"},
	&"weapon_master": {"name": "全能火力", "desc": "一局内切换两种主炮并各击落 10 架敌机"},
}

var high_score: int = 0
var unlocked: Dictionary = {}  # &"id" -> true

## 单局统计（成就判定用，_ready 时重置）
var stats: Dictionary = {
	"kills_rapid": 0,
	"kills_heavy": 0,
	"boss_damage_taken": 0,
}


func _ready() -> void:
	_load()


func reset_run_stats() -> void:
	stats = {"kills_rapid": 0, "kills_heavy": 0, "boss_damage_taken": 0}


func record_kill(weapon: StringName) -> void:
	if weapon == &"heavy":
		stats["kills_heavy"] += 1
	else:
		stats["kills_rapid"] += 1


func check_combat_achievements() -> Array[StringName]:
	var newly: Array[StringName] = []
	if stats["kills_rapid"] >= 10 and stats["kills_heavy"] >= 10:
		newly.append(_grant(&"weapon_master"))
	return newly


func grant(id: StringName) -> bool:
	if not ACHIEVEMENTS.has(id) or unlocked.has(id):
		return false
	unlocked[id] = Time.get_unix_time_from_system()
	_save()
	return true


func _grant(id: StringName) -> StringName:
	if grant(id):
		return id
	return &""


func submit_score(score: int) -> bool:
	if score > high_score:
		high_score = score
		_save()
		return true
	return false


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var data: Dictionary = file.get_var()
		high_score = int(data.get("high_score", 0))
		var saved_unlocked: Dictionary = data.get("unlocked", {})
		for id: Variant in saved_unlocked.keys():
			if ACHIEVEMENTS.has(id):
				unlocked[id] = true


func _save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var({"high_score": high_score, "unlocked": unlocked})
