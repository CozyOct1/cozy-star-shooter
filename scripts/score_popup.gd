class_name ScorePopup
extends Node2D
## 击杀飘分：+N 从爆炸点上飘并淡出，0.7 秒后自动回收。

var _label: Label
var _text: String = ""
var _tween: Tween


func _ready() -> void:
	z_index = 20
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.6))
	_label.text = _text
	# 让文字以自身中心对齐锚点
	_label.position = Vector2(-30.0, -14.0)
	_label.size = Vector2(60.0, 28.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


func setup(text: String) -> void:
	_text = text
	if _label != null:
		_label.text = text


func play() -> void:
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "position:y", position.y - 36.0, 0.7).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(queue_free)
