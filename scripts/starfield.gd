class_name Starfield
extends Node2D
## 两层视差滚动星空：远层慢而暗、近层快而亮，全部用 _draw 画点，零节点开销。

const LAYER_SPEEDS: Vector2 = Vector2(40.0, 110.0)
const STAR_COLORS: Array[Color] = [
	Color(0.7, 0.8, 1.0, 0.35),
	Color(0.9, 0.95, 1.0, 0.75),
]
## 亮星点缀色（少量彩色星星增加层次）
const ACCENT_COLORS: Array[Color] = [
	Color(1.0, 0.75, 0.6, 0.9),
	Color(0.6, 0.9, 1.0, 0.9),
	Color(0.85, 0.7, 1.0, 0.85),
]

var _far: PackedVector2Array = PackedVector2Array()
var _near: PackedVector2Array = PackedVector2Array()
var _accents: Array = []  # [pos, color, twinkle_phase]
var _viewport: Vector2
var _time: float = 0.0


func _ready() -> void:
	_viewport = get_viewport_rect().size
	z_index = -10
	for i: int in 70:
		_far.append(Vector2(randf() * _viewport.x, randf() * _viewport.y))
	for i: int in 35:
		_near.append(Vector2(randf() * _viewport.x, randf() * _viewport.y))
	for i: int in 8:
		_accents.append([
			Vector2(randf() * _viewport.x, randf() * _viewport.y),
			ACCENT_COLORS[i % ACCENT_COLORS.size()],
			randf() * TAU,
		])


func _process(delta: float) -> void:
	_time += delta
	_scroll(_far, LAYER_SPEEDS.x * delta)
	_scroll(_near, LAYER_SPEEDS.y * delta)
	for a: Array in _accents:
		a[0].y = fmod(a[0].y + LAYER_SPEEDS.y * 0.6 * delta, _viewport.y)
	queue_redraw()


func _scroll(stars: PackedVector2Array, dist: float) -> void:
	for i: int in stars.size():
		var y := stars[i].y + dist
		stars[i] = Vector2(stars[i].x, fmod(y, _viewport.y))


func _draw() -> void:
	for star: Vector2 in _far:
		draw_circle(star, 1.2, STAR_COLORS[0])
	for star: Vector2 in _near:
		draw_circle(star, 2.0, STAR_COLORS[1])
	# 亮星：十字光斑 + 闪烁
	for a: Array in _accents:
		var pos: Vector2 = a[0]
		var c: Color = a[1]
		var twinkle := 0.6 + 0.4 * sin(_time * 2.0 + a[2])
		draw_line(pos + Vector2(-6, 0), pos + Vector2(6, 0), Color(c.r, c.g, c.b, 0.35 * twinkle), 1.0)
		draw_line(pos + Vector2(0, -6), pos + Vector2(0, 6), Color(c.r, c.g, c.b, 0.35 * twinkle), 1.0)
		draw_circle(pos, 2.2, Color(c.r, c.g, c.b, twinkle))
