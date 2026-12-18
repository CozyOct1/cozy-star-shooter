class_name Pickup
extends Area2D
## 道具：缓慢下落，玩家碰到生效。type：spread（散弹）/ shield（护盾）/ heal（回血）

const COLORS: Dictionary = {
	&"spread": Color(0.3, 0.9, 0.5),
	&"shield": Color(0.35, 0.7, 1.0),
	&"heal": Color(1.0, 0.4, 0.5),
}
const SHAPES: Dictionary = {
	&"spread": [Vector2(-12, -12), Vector2(12, -12), Vector2(12, 12), Vector2(-12, 12)],
	&"shield": [Vector2(0, -14), Vector2(12, 0), Vector2(0, 14), Vector2(-12, 0)],
	&"heal": [Vector2(-5, -14), Vector2(5, -14), Vector2(5, -5), Vector2(14, -5), Vector2(14, 5), Vector2(5, 5), Vector2(5, 14), Vector2(-5, 14), Vector2(-5, 5), Vector2(-14, 5), Vector2(-14, -5), Vector2(-5, -5)],
}

var type: StringName = &"spread"
var speed: float = 120.0

@onready var _sprite: Polygon2D = $Sprite


func _ready() -> void:
	_sprite.color = COLORS.get(type, Color.WHITE)
	_sprite.polygon = PackedVector2Array(SHAPES.get(type, SHAPES[&"spread"]))
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	position.y += speed * delta
	if position.y > get_viewport_rect().size.y + 40.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.apply_pickup(type)
		queue_free()
