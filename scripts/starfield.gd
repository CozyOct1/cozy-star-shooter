class_name Starfield
extends Node2D
## 两层视差滚动星空：远层慢而暗、近层快而亮，全部用 _draw 画点，零节点开销。

const LAYER_SPEEDS: Vector2 = Vector2(40.0, 110.0)
const STAR_COLORS: Array[Color] = [
	Color(0.7, 0.8, 1.0, 0.35),
	Color(0.9, 0.95, 1.0, 0.75),
]

var _far: PackedVector2Array = PackedVector2Array()
var _near: PackedVector2Array = PackedVector2Array()
var _viewport: Vector2


func _ready() -> void:
	_viewport = get_viewport_rect().size
	z_index = -10
	for i: int in 70:
		_far.append(Vector2(randf() * _viewport.x, randf() * _viewport.y))
	for i: int in 35:
		_near.append(Vector2(randf() * _viewport.x, randf() * _viewport.y))


func _process(delta: float) -> void:
	_scroll(_far, LAYER_SPEEDS.x * delta)
	_scroll(_near, LAYER_SPEEDS.y * delta)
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
