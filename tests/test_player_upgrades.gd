extends GdUnitTestSuite
## Player 局内成长逻辑单元测试（升级叠加、道具、护盾、死亡信号）

var _player: Player


func before_test() -> void:
	_player = Player.new()
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	_player.add_child(sprite)
	add_child(_player)


func after_test() -> void:
	if is_instance_valid(_player) and not _player.is_queued_for_deletion():
		_player.free()


func test_initial_state() -> void:
	assert_int(_player.hp).is_equal(Player.MAX_HP)
	assert_float(_player.damage_mul).is_equal_approx(1.0, 0.001)
	assert_float(_player.fire_rate_mul).is_equal_approx(1.0, 0.001)
	assert_float(_player.speed_mul).is_equal_approx(1.0, 0.001)
	assert_bool(_player.magnet).is_false()
	assert_int(_player.spread_level).is_equal(0)


func test_damage_upgrade_increases_multiplier() -> void:
	_player.apply_upgrade(&"up_damage")
	assert_float(_player.damage_mul).is_equal_approx(1.35, 0.001)


func test_fire_rate_and_speed_upgrades() -> void:
	_player.apply_upgrade(&"up_fire_rate")
	_player.apply_upgrade(&"up_speed")
	assert_float(_player.fire_rate_mul).is_equal_approx(1.2, 0.001)
	assert_float(_player.speed_mul).is_equal_approx(1.15, 0.001)


func test_spread_upgrade_caps_at_max_level() -> void:
	_player.apply_upgrade(&"up_spread")
	_player.apply_upgrade(&"up_spread")
	_player.apply_upgrade(&"up_spread")
	assert_int(_player.spread_level).is_equal(Player.SPREAD_MAX_LEVEL)


func test_laser_upgrade_stacks_level_and_duration() -> void:
	monitor_signals(_player)
	_player.apply_upgrade(&"up_laser")
	assert_int(_player.laser_level).is_equal(1)
	await assert_signal(_player).is_emitted("temp_weapon_changed", &"laser", 12.0)
	_player.apply_upgrade(&"up_laser")
	assert_int(_player.laser_level).is_equal(2)
	# 第二级时长 +6 秒
	await assert_signal(_player).is_emitted("temp_weapon_changed", &"laser", 18.0)


func test_magnet_radius_grows_with_level() -> void:
	assert_float(_player.magnet_radius()).is_equal_approx(170.0, 0.01)
	_player.apply_upgrade(&"up_magnet")
	assert_bool(_player.magnet).is_true()
	assert_float(_player.magnet_radius()).is_equal_approx(170.0, 0.01)
	_player.apply_upgrade(&"up_magnet")
	assert_float(_player.magnet_radius()).is_equal_approx(229.5, 0.01)


func test_heal_full_resets_upgrades() -> void:
	_player.apply_upgrade(&"up_damage")
	_player.apply_upgrade(&"up_speed")
	_player.apply_upgrade(&"up_spread")
	_player.apply_upgrade(&"up_laser")
	_player.apply_upgrade(&"up_magnet")
	_player.heal_full()
	assert_int(_player.hp).is_equal(Player.MAX_HP)
	assert_float(_player.damage_mul).is_equal_approx(1.0, 0.001)
	assert_float(_player.speed_mul).is_equal_approx(1.0, 0.001)
	assert_int(_player.spread_level).is_equal(0)
	assert_int(_player.laser_level).is_equal(0)
	assert_bool(_player.magnet).is_false()
	assert_str(String(_player.weapon)).is_equal("rapid")


func test_shield_absorbs_one_hit() -> void:
	_player.apply_pickup(&"shield")
	assert_bool(_player.has_shield).is_true()
	_player.take_damage(1)
	assert_int(_player.hp).is_equal(Player.MAX_HP)
	assert_bool(_player.has_shield).is_false()


func test_heal_pickup_caps_at_max_hp() -> void:
	_player.hp = 1
	_player.apply_pickup(&"heal")
	assert_int(_player.hp).is_equal(2)
	_player.apply_pickup(&"heal")
	assert_int(_player.hp).is_equal(Player.MAX_HP)
	_player.apply_pickup(&"heal")
	assert_int(_player.hp).is_equal(Player.MAX_HP)


func test_take_damage_emits_health_changed() -> void:
	monitor_signals(_player)
	_player.take_damage(1)
	assert_int(_player.hp).is_equal(Player.MAX_HP - 1)
	await assert_signal(_player).is_emitted("health_changed", Player.MAX_HP - 1)


func test_death_at_zero_hp_emits_died() -> void:
	# 注意：玩家死亡时 take_damage 内部会 queue_free，节点会在下一帧释放，
	# 因此用同步回调捕获信号，而不是 await assert_signal
	var died_count := [0]
	_player.died.connect(func() -> void: died_count[0] += 1)
	_player.hp = 1
	_player.take_damage(1)
	assert_int(_player.hp).is_equal(0)
	assert_int(died_count[0]).is_equal(1)
