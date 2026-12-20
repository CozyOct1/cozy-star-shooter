extends GdUnitTestSuite
## 子弹场景集成测试：激光模式碰撞体/速度、敌方子弹朝向

const BulletScene := preload("res://scenes/bullet.tscn")
const EnemyBulletScene := preload("res://scenes/enemy_bullet.tscn")


func test_normal_bullet_defaults() -> void:
	var b: Bullet = auto_free(BulletScene.instantiate())
	add_child(b)
	assert_bool(b.is_laser()).is_false()
	assert_float(b.speed).is_equal_approx(700.0, 0.001)
	assert_int(b.damage).is_equal(1)


func test_laser_bullet_setup() -> void:
	var b: Bullet = auto_free(BulletScene.instantiate())
	b.mode = Bullet.Mode.LASER
	add_child(b)
	assert_bool(b.is_laser()).is_true()
	assert_float(b.speed).is_equal_approx(1300.0, 0.001)
	var shape := (b.get_node("Collision") as CollisionShape2D).shape
	assert_object(shape).is_instanceof(RectangleShape2D)
	assert_vector((shape as RectangleShape2D).size).is_equal(Vector2(14.0, 130.0))


func test_enemy_bullet_faces_velocity_direction() -> void:
	var down: EnemyBullet = auto_free(EnemyBulletScene.instantiate())
	down.velocity = Vector2.DOWN * 260.0
	add_child(down)
	assert_float((down.get_node("Sprite") as Sprite2D).rotation).is_equal_approx(0.0, 0.001)

	var right: EnemyBullet = auto_free(EnemyBulletScene.instantiate())
	right.velocity = Vector2.RIGHT * 260.0
	add_child(right)
	assert_float((right.get_node("Sprite") as Sprite2D).rotation).is_equal_approx(-PI * 0.5, 0.001)
