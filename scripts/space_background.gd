class_name SpaceBackground
extends ColorRect
## 深邃太空渐变背景：CanvasItem 自绘垂直渐变（深蓝→近黑），铺满视口。

func _ready() -> void:
	# 铺满并置底（星空 z_index=-10 在其上）
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0, 0, 0, 0)
	z_index = -20
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var size := get_viewport_rect().size
	var top := Color(0.035, 0.05, 0.11)
	var mid := Color(0.02, 0.025, 0.06)
	var bottom := Color(0.005, 0.006, 0.015)
	# 三段渐变，每段 120 步
	var steps := 48
	for i: int in steps:
		var t := float(i) / float(steps - 1)
		var c: Color
		if t < 0.6:
			c = top.lerp(mid, t / 0.6)
		else:
			c = mid.lerp(bottom, (t - 0.6) / 0.4)
		var y0 := size.y * float(i) / float(steps)
		var y1 := size.y * float(i + 1) / float(steps)
		draw_rect(Rect2(0, y0, size.x, y1 - y0 + 1.0), c)
