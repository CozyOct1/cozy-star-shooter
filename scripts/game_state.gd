extends Node
## GameState —— 最高分存档 autoload（user:// 存档，不依赖 res://）。

const SAVE_PATH: String = "user://highscore.save"

var high_score: int = 0


func _ready() -> void:
	_load()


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


func _save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_var({"high_score": high_score})
