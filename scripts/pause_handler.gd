extends Node
## 暂停/静音/标题输入与窗口焦点转发：PROCESS_MODE_ALWAYS，游戏世界暂停时也能收到。

signal pause_toggled(event: InputEvent)
signal mute_toggled(event: InputEvent)
signal any_key(event: InputEvent)
signal window_focus_changed(focused: bool)


func _ready() -> void:
	get_window().focus_entered.connect(func() -> void: window_focus_changed.emit(true))
	get_window().focus_exited.connect(func() -> void: window_focus_changed.emit(false))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		pause_toggled.emit(event)
	elif event.is_action_pressed(&"mute"):
		mute_toggled.emit(event)
	any_key.emit(event)
