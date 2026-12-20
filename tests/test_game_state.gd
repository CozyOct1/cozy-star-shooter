extends GdUnitTestSuite
## GameState 存档/成就逻辑单元测试（使用独立临时存档文件，不触碰真实存档）

const TEST_SAVE := "user://test_highscore.save"

var _gs: Node


func before_test() -> void:
	_cleanup()
	_gs = _new_isolated_state()


func after_test() -> void:
	if is_instance_valid(_gs):
		_gs.queue_free()
	_cleanup()


func _cleanup() -> void:
	var abs_path := ProjectSettings.globalize_path(TEST_SAVE)
	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(abs_path)


## 用独立临时存档路径创建实例（add_child 时 _ready 会从该路径加载）
func _new_isolated_state() -> Node:
	var gs: Node = load("res://scripts/game_state.gd").new()
	gs.save_path = TEST_SAVE
	add_child(gs)
	return gs


func test_initial_state() -> void:
	assert_int(_gs.high_score).is_equal(0)
	assert_dict(_gs.unlocked).is_empty()
	assert_int(_gs.total_kills).is_equal(0)


func test_submit_score_only_updates_when_higher() -> void:
	assert_bool(_gs.submit_score(100)).is_true()
	assert_int(_gs.high_score).is_equal(100)
	assert_bool(_gs.submit_score(50)).is_false()
	assert_int(_gs.high_score).is_equal(100)
	assert_bool(_gs.submit_score(150)).is_true()
	assert_int(_gs.high_score).is_equal(150)


func test_grant_achievement_only_once() -> void:
	assert_bool(_gs.grant(&"first_boss")).is_true()
	assert_bool(_gs.grant(&"first_boss")).is_false()
	assert_dict(_gs.unlocked).contains_keys(&"first_boss")


func test_grant_unknown_achievement_rejected() -> void:
	assert_bool(_gs.grant(&"not_a_real_achievement")).is_false()
	assert_dict(_gs.unlocked).is_empty()


func test_weapon_master_requires_ten_kills_each() -> void:
	_gs.reset_run_stats()
	for i: int in 10:
		_gs.record_kill(&"rapid")
	assert_array(_gs.check_combat_achievements()).is_empty()
	for i: int in 9:
		_gs.record_kill(&"heavy")
	assert_array(_gs.check_combat_achievements()).is_empty()
	_gs.record_kill(&"heavy")
	assert_array(_gs.check_combat_achievements()).contains(&"weapon_master")


func test_record_run_end_accumulates_totals() -> void:
	_gs.record_run_end(60.0, 2)
	_gs.record_run_end(30.0, 1)
	assert_int(_gs.total_runs).is_equal(2)
	assert_float(_gs.total_play_sec).is_equal_approx(90.0, 0.001)
	assert_int(_gs.total_boss_kills).is_equal(3)


func test_save_and_reload_persists_state() -> void:
	_gs.submit_score(777)
	_gs.grant(&"combo_50")
	_gs.set_audio_volume("BGM", -4.0)
	_gs.set_audio_volume("SFX", -2.0)
	# 新建实例模拟重启，应从同一路径恢复
	var gs2 := _new_isolated_state()
	assert_int(gs2.high_score).is_equal(777)
	assert_dict(gs2.unlocked).contains_keys(&"combo_50")
	assert_float(gs2.bgm_volume_db).is_equal_approx(-4.0, 0.001)
	assert_float(gs2.sfx_volume_db).is_equal_approx(-2.0, 0.001)
	gs2.queue_free()


func test_old_save_without_version_loads_gracefully() -> void:
	# 模拟 v1 旧档（无 version 字段）
	var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_var({"high_score": 42, "unlocked": {&"first_boss": true}})
	file.close()
	var gs2 := _new_isolated_state()
	assert_int(gs2.high_score).is_equal(42)
	assert_dict(gs2.unlocked).contains_keys(&"first_boss")
	assert_float(gs2.bgm_volume_db).is_equal_approx(0.0, 0.001)
	gs2.queue_free()
