class_name Pickup
extends Area2D
## 道具：缓慢下落，玩家碰到生效。type：spread（散弹）/ shield（护盾）/ heal（回血）

const COLORS: Dictionary = {
	&"spread": Color(0.3, 0.9, 0.5),
	&"shield": Color(0.35, 0.7, 1.0),
	&"heal": Color(1.0, 0.4, 0.5),
}

## Kenney 道具贴图
const TEXTURES: Dictionary = {
	&"spread": preload("res://assets/sprites/pickup_spread.png"),
	&"shield": preload("res://assets/sprites/pickup_shield.png"),
	&"heal": preload("res://assets/sprites/pickup_heal.png"),
}

var type: StringName = &"spread"
var speed: float = 120.0

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	if TEXTURES.has(type):
		_sprite.texture = TEXTURES[type]
		_sprite.scale = Vector2(0.8, 0.8)
	body_entered.connect(_on_body_entered)
	# 旋转 + 脉动动效
	var spin := create_tween().set_loops()
	spin.tween_property(_sprite, "rotation", TAU, 2.4).as_relative()
	var pulse := create_tween().set_loops()
	pulse.tween_property(_sprite, "scale", Vector2(1.18, 1.18), 0.5).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_sprite, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)


func _physics_process(delta: float) -> void:
	# 磁力升级生效时被玩家吸附
	var player := get_tree().current_scene.get_node_or_null("Player") as Player
	if player != null and player.magnet:
		var dist := global_position.distance_to(player.global_position)
		if dist < player.MAGNET_RADIUS:
			var pull := (player.global_position - global_position).normalized() * 420.0 * delta
			position += pull
			return
	position.y += speed * delta
	if position.y > get_viewport_rect().size.y + 40.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		body.apply_pickup(type)
		queue_free()
