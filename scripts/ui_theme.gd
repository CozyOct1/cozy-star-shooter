class_name UITheme
extends RefCounted
## 统一 UI 主题工具：霓虹太空风。提供发光文字、面板底框、按钮风格的代码化样式。

const CYAN := Color(0.35, 0.85, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const RED := Color(1.0, 0.4, 0.5)
const GREEN := Color(0.4, 1.0, 0.65)
const PURPLE := Color(0.75, 0.5, 1.0)
const PANEL_BG := Color(0.02, 0.04, 0.09, 0.72)
const PANEL_BORDER := Color(0.3, 0.6, 1.0, 0.45)


## 给 Label 加霓虹描边+阴影（视觉发光的最简可靠手段）
static func glow_label(label: Label, color: Color, size: int = 20) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(color.r * 0.3, color.g * 0.3, color.b * 0.35, 0.9))
	label.add_theme_constant_override("outline_size", maxi(4, size / 5))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)


## 面板样式：暗底 + 霓虹描边 + 圆角
static func panel_style(bg: Color = PANEL_BG, border: Color = PANEL_BORDER, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = border
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_right = 14.0
	sb.content_margin_bottom = 10.0
	return sb


## 主按钮样式
static func button_style(accent: Color = CYAN) -> Dictionary:
	var normal := panel_style(Color(0.03, 0.06, 0.12, 0.85), Color(accent.r, accent.g, accent.b, 0.5), 8)
	var hover := panel_style(Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.2, 0.9), accent, 8)
	var pressed := panel_style(Color(accent.r * 0.1, accent.g * 0.1, accent.b * 0.1, 0.95), accent.darkened(0.3), 8)
	return {"normal": normal, "hover": hover, "pressed": pressed}


static func apply_button(btn: Button, accent: Color = CYAN) -> void:
	var styles := button_style(accent)
	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", accent)
