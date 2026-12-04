extends SceneTree

# Integration tests use the actual scenes and public gameplay methods.
# Run through run_tests.py: the guard prevents all access to a player's save.
const MAIN := preload("res://scenes/Main.tscn")
const PROJECTILE_SCRIPT := preload("res://scripts/projectile.gd")
const TORNADO := preload("res://scenes/Tornado.tscn")
const CATALOG := preload("res://scripts/upgrade_catalog.gd")

var checks := 0
var failures: Array[String] = []
var game: Node2D

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		push_error("FAIL: " + message)

func safe_test_directory() -> bool:
	return OS.get_environment("ELEMENTAL_TEST_RUN") == "1" and OS.get_user_data_dir().contains("elemental-idle-tests-")

func fresh_game() -> void:
	paused = false
	if is_instance_valid(game):
		game.free()
	if FileAccess.file_exists("user://progress.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress.cfg"))
	game = MAIN.instantiate()
	root.add_child(game)
	current_scene = game
	game.tutorial_panel.complete()
	game.begin_campaign()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	game.spawn_rng.seed = 2026
	seed(2026)
	await process_frame

func run() -> void:
	if not safe_test_directory():
		push_error("Refusing to run against a real save. Use python tests/run_tests.py.")
		quit(2)
		return
	await fresh_game()
	test_navigation()
	await test_progression_and_persistence()
	await test_collect_and_bonus()
	await test_projectiles()
	await test_attack_cadence()
	await test_status_effects()
	test_difficulty_feedback()
	test_pause_and_cards()
	await test_layout()
	await test_death_and_reset()
	test_legacy_save_and_cycles()
	await test_scene_teardown()
	paused = false
	if is_instance_valid(game):
		game.free()
	print("REGRESSION_RESULT " + JSON.stringify({"checks": checks, "failures": failures, "passed": failures.is_empty()}))
	quit(0 if failures.is_empty() else 1)

func test_navigation() -> void:
	expect(game.current_wave == 0, "Fresh game starts at Wave 1")
	expect(not game.can_navigate_wave(-1), "Previous is blocked at Wave 1")
	expect(not game.can_navigate_wave(1), "Next is blocked until Wave 2 is unlocked")
	game.navigate_wave(-1)
	game.select_start_wave(99)
	expect(game.current_wave == 0, "Invalid navigation never changes wave")
	game.unlock_phase(1)
	expect(game.can_navigate_wave(1), "Cleared Wave 1 unlocks adjacent Wave 2")
	game.navigate_wave(1)
	expect(game.current_wave == 1, "Next enters the unlocked wave")
	game.navigate_wave(-1)
	expect(game.current_wave == 0 and game.farm_current_wave, "Previous enters farm mode on the earlier wave")
	expect(game.wave_defeated_count == 0, "Changing wave resets only its progress")
	game.farm_current_wave = false
	game.wave_spawned_count = game.get_current_wave_total()
	game.wave_defeated_count = game.get_current_wave_total()
	game.check_wave_completion()
	expect(game.current_wave == 1, "Completing a wave advances exactly once")
	game.check_wave_completion()
	expect(game.current_wave == 1, "New wave cannot complete using the old counters")
	game.start_wave(0)

func test_progression_and_persistence() -> void:
	var player: Node2D = game.player
	var level_xp_before: int = player.xp
	var elemental_before: int = player.get_element_xp("Fogo")
	game.grant_kill_xp(Vector2.ZERO, "Fogo")
	var earned: int = player.get_element_xp("Fogo") - elemental_before
	expect(earned > 0 and player.xp == level_xp_before + earned, "Kill grants identical level and elemental XP")
	var saved := ConfigFile.new()
	expect(saved.load("user://progress.cfg") == OK, "XP event writes a readable save")
	var saved_elements: Dictionary = saved.get_value("player", "element_xp", {})
	expect(int(saved_elements.get("Fogo", -1)) == player.get_element_xp("Fogo"), "Save includes the same kill's elemental XP")
	player.grant_experience("Fogo", 1000)
	expect(player.is_max_level(), "Large XP award unlocks all earned levels")
	var max_level_xp: int = player.xp
	var before_max_award: int = player.get_element_xp("Fogo")
	game.grant_kill_xp(Vector2.ZERO, "Fogo")
	expect(player.get_element_xp("Fogo") > before_max_award, "Elemental XP continues at maximum level")
	saved.load("user://progress.cfg")
	saved_elements = saved.get_value("player", "element_xp", {})
	expect(int(saved_elements.get("Fogo", -1)) == player.get_element_xp("Fogo"), "Maximum-level elemental XP is persisted immediately")
	var available_before: int = player.get_element_xp("Fogo")
	var cost: int = player.get_upgrade_cost("fogo_queimadura")
	expect(player.purchase("fogo_queimadura"), "Affordable elemental upgrade applies")
	expect(player.get_element_xp("Fogo") == available_before - cost, "Elemental upgrade charges exact XP once")
	expect(player.xp == max_level_xp and player.is_max_level(), "Evolution never removes level progression")
	var pooled_before: int = player.get_total_element_xp()
	var pooled_cost: int = player.get_upgrade_cost("geral_alcance")
	expect(player.purchase("geral_alcance"), "General evolution accepts pooled elemental XP")
	expect(player.get_total_element_xp() == pooled_before - pooled_cost, "General evolution charges exactly its displayed total")
	expect(not player.purchase("unknown_upgrade"), "Unknown upgrade cannot spend XP")
	var expected_xp: int = player.xp
	var expected_elements: Dictionary = player.element_xp.duplicate()
	var expected_upgrades: Dictionary = player.upgrade_levels.duplicate()
	game.save_progress()
	# Tamper with memory only, then load the written save through the real loader.
	player.xp = 0
	player.level = 1
	player.element_xp["Fogo"] = 0
	player.upgrade_levels.clear()
	game.load_progress()
	game.update_hud()
	expect(player.xp == expected_xp, "Save round trip restores level XP")
	expect(player.element_xp == expected_elements and player.upgrade_levels == expected_upgrades, "Save round trip restores XP balances and evolution levels")
	game.start_wave(1)
	expect(player.xp == expected_xp and player.element_xp == expected_elements, "Changing wave preserves both XP records")
	expect(game.wave_progress.value == 0, "Wave HUD resets independently of XP")
	expect(game.xp_bar.value == game.xp_bar.max_value, "Maximum-level XP HUD remains full after transition")
	await process_frame

func test_collect_and_bonus() -> void:
	game.clear_runtime_entities()
	game.essence_count = 0
	game.player.damage_bonus = false
	game.bonus_timer = 0.0
	game.spawn_essence()
	var essence: Node2D = get_nodes_in_group("essences")[0]
	essence.global_position = game.player.global_position + Vector2(200, 0)
	var collect := InputEventKey.new()
	collect.keycode = KEY_E
	collect.pressed = true
	game._unhandled_input(collect)
	expect(game.essence_count == 0, "E cannot collect a distant essence")
	essence.global_position = game.player.global_position + Vector2(0, -60)
	game._unhandled_input(collect)
	game._unhandled_input(collect)
	expect(game.essence_count == 1, "Two E presses in one frame collect an essence only once")
	await process_frame
	var bonus := InputEventKey.new()
	bonus.keycode = KEY_Q
	bonus.pressed = true
	game._unhandled_input(bonus)
	expect(not game.player.damage_bonus and game.essence_count == 1, "Q requires three collected essences")
	game.essence_count = 4
	game._unhandled_input(bonus)
	expect(game.player.damage_bonus and game.essence_count == 1, "Q consumes exactly three essences")
	expect(is_equal_approx(game.bonus_timer, 5.0), "Bonus lasts five simulation seconds")
	game._unhandled_input(bonus)
	expect(game.essence_count == 1, "Q while active never consumes another charge")
	game.enemy_timer = 100.0
	game.essence_timer = 100.0
	game._process(5.1)
	expect(not game.player.damage_bonus and is_zero_approx(game.bonus_timer), "Bonus and HUD state expire together")

func projectiles() -> Array[Node]:
	var found: Array[Node] = []
	for child in game.get_children():
		if child.get_script() == PROJECTILE_SCRIPT:
			found.append(child)
	return found

func test_projectiles() -> void:
	game.clear_runtime_entities()
	game.player.reset_progress()
	game.player.reset()
	game.spawn_enemy("Agua", false, game.player.global_position + Vector2(160, 0))
	var enemy: Node2D = get_nodes_in_group("enemies")[0]
	enemy.max_health = 1000
	enemy.health = 1000
	game.automatic_attack()
	game.automatic_attack()
	expect(projectiles().size() == 1, "One automatic attack consumes cooldown before another shot")
	var projectile: Node2D = projectiles()[0]
	var impact_count: Array[int] = [0]
	projectile.impacted.connect(func(_shot: Node2D) -> void: impact_count[0] += 1)
	projectile._process(1.0)
	var after_impact: int = enemy.health
	projectile._process(1.0)
	expect(impact_count[0] == 1 and enemy.health == after_impact and after_impact < 1000, "Long frame hits without overshooting and impact is idempotent")
	await process_frame
	game.player.upgrade_levels["fogo_multiplo"] = 3
	game.player.reset()
	game.automatic_attack()
	expect(projectiles().size() == 1, "Multishot cannot pile multiple projectiles onto the same available target")
	game.clear_runtime_entities()
	for index in 3:
		game.spawn_enemy("Agua", false, game.player.global_position + Vector2(140 + index * 40, 0))
	game.player.reset()
	game.automatic_attack()
	var multishot_targets: Array[int] = []
	for shot in projectiles():
		multishot_targets.append(shot.target.get_instance_id())
	expect(multishot_targets.size() == 3 and multishot_targets[0] != multishot_targets[1] and multishot_targets[1] != multishot_targets[2] and multishot_targets[0] != multishot_targets[2], "Multishot distributes shots across distinct live targets")
	game.clear_runtime_entities()
	expect(get_nodes_in_group("enemies").is_empty() and projectiles().is_empty(), "Clearing runtime removes enemy and projectile references immediately")
	game.spawn_enemy("Agua", false, game.player.global_position + Vector2(120, 0))
	enemy = get_nodes_in_group("enemies")[0]
	game.spawn_projectile(game.player.global_position, enemy, 20, "Fogo", true)
	projectile = projectiles()[0]
	var dead_target_impacts: Array[int] = [0]
	projectile.impacted.connect(func(_shot: Node2D) -> void: dead_target_impacts[0] += 1)
	enemy.die(false)
	projectile._process(1.0)
	expect(dead_target_impacts[0] == 0, "Projectile cannot hit an already defeated target")
	game.clear_runtime_entities()
	game.wave_spawned_count = 1
	game.wave_defeated_count = 0
	game.spawn_enemy("Agua", true, game.player.global_position)
	game.move_entities_and_resolve_contacts()
	expect(game.wave_defeated_count == 0, "Enemy contact does not count as a kill or advance the wave")
	expect(game.wave_spawned_count == 0, "Escaped enemy is replaced so the required kill count remains reachable")
	game.clear_runtime_entities()
	await process_frame

func test_attack_cadence() -> void:
	game.clear_runtime_entities()
	game.player.reset_progress()
	game.player.grant_experience("Fogo", 400)
	game.player.reset()
	game.spawn_enemy("Agua", false, game.player.global_position + Vector2(160, 0))
	game.automatic_attack()
	game.player.select_element("Agua")
	game.automatic_attack()
	expect(projectiles().size() == 1 and is_equal_approx(game.player.get_cooldown_remaining("Agua"), 1.8), "Swapping to Water does not bypass Fire's active attack cadence")
	game.player.select_element("Ar")
	game.automatic_attack()
	expect(projectiles().size() == 1, "Swapping through multiple elements cannot fire again in the same frame")
	game.player._process(1.81)
	game.automatic_attack()
	expect(projectiles().size() == 2, "Selected element attacks once the shared cadence expires")
	var base_push: float = game.player.get_air_push_distance()
	var base_air_cooldown: float = game.player.air_cooldown
	game.player.upgrade_levels["geral_recarga"] = 3
	game.player.reset()
	game.player.register_attack()
	var fast_cooldown: float = game.player.get_cooldown_remaining("Ar")
	var fast_push: float = game.player.get_air_push_distance()
	expect(is_equal_approx(fast_cooldown, 0.325) and is_equal_approx(fast_push, 9.0), "Maximum recharge evolution scales Air push with its faster cadence")
	expect(is_equal_approx(base_push / base_air_cooldown, fast_push / fast_cooldown), "Recharge evolution cannot create unlimited average Air knockback")
	game.player.reset()
	expect(is_zero_approx(game.player.action_timer), "Retry reset clears the shared attack cadence")
	game.clear_runtime_entities()
	await process_frame

func test_pause_and_cards() -> void:
	paused = false
	game.open_shop()
	expect(game.shop_panel.visible and paused, "Evolution panel opens and pauses combat")
	game.shop_panel.close()
	expect(not game.shop_panel.visible and not paused, "Closing evolution restores running state")
	paused = true
	game.open_shop()
	game.shop_panel.close()
	expect(paused, "Closing evolution preserves a pre-existing pause")
	paused = false
	game.open_shop()
	game.shop_panel.refresh()
	expect(game.shop_panel.upgrade_buttons.size() == CATALOG.UPGRADES.size(), "Every evolution has a clickable card")
	game.shop_panel.close()

func test_status_effects() -> void:
	game.clear_runtime_entities()
	game.spawn_enemy("Agua", false, Vector2(450, 430))
	var enemy: Node2D = get_nodes_in_group("enemies")[0]
	enemy.damage_modifier = Callable()
	enemy.max_health = 100
	enemy.health = 100
	enemy.apply_burn(4, 2.0)
	enemy.process_damage_over_time(3.0)
	expect(enemy.health == 84, "A long frame applies all four burn ticks inside its two-second duration")
	enemy.process_damage_over_time(3.0)
	expect(enemy.health == 84, "Expired burn never applies extra ticks")
	game.spawn_enemy("Agua", false, Vector2(750, 430))
	var tornado: Node2D = TORNADO.instantiate()
	tornado.position = Vector2(220, 430)
	tornado.setup(10, 650)
	game.add_child(tornado)
	tornado.add_to_group("runtime_entity")
	var struck: Array[int] = []
	tornado.hit_enemy.connect(func(target: Node2D, _damage: int) -> void: struck.append(target.get_instance_id()))
	tornado._process(2.0)
	tornado._process(2.0)
	expect(struck.size() == 1 and struck.has(enemy.get_instance_id()), "Tornado hits crossed targets once and cannot hit beyond its final range")
	game.clear_runtime_entities()
	await process_frame

func test_difficulty_feedback() -> void:
	game.start_wave(1)
	game.farm_hint_cooldown_remaining = 0.0
	game.wave_elapsed = 10.0
	game.player.take_damage(45)
	game.update_difficulty_hint(0.1)
	game.update_hud()
	expect(game.farm_hint_remaining > 0.0 and game.farm_hint_panel.visible, "Rapid HP loss shows a farm suggestion")
	expect(not paused and game.current_wave == 1, "Farm suggestion is non-blocking and never moves the player automatically")
	var original_hint: String = game.farm_hint_label.text
	game.show_farm_hint("tempo")
	expect(game.farm_hint_label.text == original_hint, "Hint cooldown prevents repeated warnings from replacing feedback")
	game.update_difficulty_hint(15.0)
	game.update_hud()
	expect(not game.farm_hint_panel.visible, "Farm suggestion dismisses after its display duration")
	game.start_wave(1)
	game.farm_hint_cooldown_remaining = 0.0
	game.wave_elapsed = 23.0
	game.time_since_kill = 23.0
	game.update_difficulty_hint(0.1)
	expect(is_zero_approx(game.farm_hint_remaining), "Waiting between enemy groups is not mistaken for difficulty")
	game.spawn_enemy("Terra", true, Vector2(800, 430))
	game.update_difficulty_hint(0.1)
	expect(game.farm_hint_remaining > 0.0, "Stalled kills with active enemies show the farm suggestion")
	game.follow_farm_hint()
	expect(game.current_wave == 0 and game.farm_current_wave, "Farm suggestion action returns to the previous wave in farm mode")
	game.start_wave(1)
	game.failures_by_wave.clear()
	game.farm_hint_cooldown_remaining = 0.0
	game.player.take_damage(game.player.max_health)
	game.retry_current_wave()
	game.player.take_damage(game.player.max_health)
	expect(int(game.failures_by_wave.get(1, 0)) == 2 and game.farm_hint_remaining > 0.0, "Two defeats in the same wave trigger recovery guidance")
	game.retry_current_wave()

func test_layout() -> void:
	game.update_hud()
	await process_frame
	await process_frame
	var bounds := Rect2(Vector2.ZERO, Vector2(960, 540))
	var panels: Array[Control] = [game.progress_panel, game.wave_panel, game.essence_counter, game.bonus_indicator, game.element_bar]
	for panel in panels:
		expect(bounds.encloses(panel.get_global_rect()), "%s fits the 960x540 logical viewport" % panel.name)
		for label in find_labels(panel):
			expect(panel.get_global_rect().encloses(label.get_global_rect()), "%s keeps its label %s inside the panel" % [panel.name, label.text.left(24)])
	expect(not game.progress_panel.get_global_rect().intersects(game.wave_panel.get_global_rect()), "XP and wave panels never overlap")
	game.open_shop()
	await process_frame
	await process_frame
	expect(bounds.encloses(game.shop_panel.get_global_rect()), "Evolution panel fits the base logical viewport")
	for section in game.shop_panel.SECTIONS:
		game.shop_panel.select_section(section)
		await process_frame
		await process_frame
		for id in game.shop_panel.upgrade_buttons:
			var card: Button = game.shop_panel.upgrade_buttons[id]
			if card.visible:
				expect(card.size.x > 0.0 and card.size.y > 0.0, "Visible evolution card %s has usable bounds" % id)
				for label in find_labels(card):
					expect(card.get_global_rect().encloses(label.get_global_rect()), "Card %s contains its label %s" % [id, label.text.left(24)])
	game.shop_panel.close()
	var previous_window_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	expect(game.get_viewport_rect().size.is_equal_approx(Vector2(960, 540)), "Larger window preserves the logical arena and HUD dimensions")
	root.size = previous_window_size
	await process_frame

func find_labels(node: Node) -> Array[Label]:
	var labels: Array[Label] = []
	for child in node.get_children():
		if child is Label:
			labels.append(child)
		labels.append_array(find_labels(child))
	return labels

func test_legacy_save_and_cycles() -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("campaign", "unlocked_phase_count", 5)
	legacy.set_value("campaign", "current_wave", 7)
	legacy.set_value("campaign", "selected_start_wave", 2)
	legacy.set_value("player", "xp", 250)
	legacy.set_value("player", "level", 5)
	legacy.set_value("player", "selected_element", "Ar")
	legacy.set_value("player", "element_xp", {"Fogo": -5, "Agua": 120})
	legacy.set_value("player", "upgrade_levels", {"fogo_multiplo": 99, "unknown_upgrade": 1})
	expect(legacy.save("user://progress.cfg") == OK, "Legacy migration fixture writes to the isolated save")
	game.load_progress()
	expect(game.highest_unlocked_wave == 7 and game.selected_start_wave == 7, "Legacy cycle progress migrates beyond the five regional selectors")
	expect(game.player.level == 3 and game.player.xp == 250, "Legacy inconsistent level is normalized from accumulated XP")
	expect(game.player.get_element_xp("Fogo") == 0 and game.player.get_element_xp("Agua") == 120, "Legacy balance normalization preserves valid XP and clamps negatives")
	expect(game.player.get_upgrade_level("fogo_multiplo") == 3 and not game.player.upgrade_levels.has("unknown_upgrade"), "Legacy upgrades are constrained to valid catalog levels")
	expect(game.player.selected_element == "Fogo", "Legacy locked selection falls back to an available element")
	game.begin_campaign()
	expect(game.current_wave == 7 and not game.can_navigate_wave(1) and game.can_navigate_wave(-1), "Navigation above Wave 5 still obeys unlock limits")
	game.start_wave(4)
	var health_wave_five: int = game.get_enemy_max_health()
	game.start_wave(5)
	expect(game.get_enemy_max_health() > health_wave_five, "Enemy health grows across the Wave 5 to Wave 6 cycle boundary")
	game.save_progress()
	game.highest_unlocked_wave = 0
	game.current_wave = 0
	game.selected_start_wave = 0
	game.load_progress()
	expect(game.highest_unlocked_wave == 7 and game.current_wave == 5 and game.selected_start_wave == 5, "Version 2 save round trip preserves highest unlocked wave and current selection")

func test_scene_teardown() -> void:
	var temporary: Node2D = MAIN.instantiate()
	root.add_child(temporary)
	temporary.tutorial_panel.complete()
	temporary.begin_campaign()
	temporary.process_mode = Node.PROCESS_MODE_DISABLED
	temporary.open_shop()
	expect(temporary.shop_panel.visible and paused, "Evolution can open immediately after scene creation")
	# Free while the two layout passes are still pending. Bound one-shot callbacks
	# must disconnect automatically; an await-based coroutine logs an engine error.
	await process_frame
	temporary.free()
	paused = false
	await process_frame
	await process_frame
	expect(not is_instance_valid(temporary), "Scene teardown releases pending layout callbacks safely")

func test_death_and_reset() -> void:
	game.clear_runtime_entities()
	game.player.grant_experience("Fogo", 150)
	var xp_before: int = game.player.xp
	var available_before: Dictionary = game.player.element_xp.duplicate()
	var upgrades_before: Dictionary = game.player.upgrade_levels.duplicate()
	game.essence_count = 5
	game.wave_start_essence_count = 99
	game.activate_bonus()
	game.player.take_damage(game.player.max_health)
	expect(game.game_over, "Lethal contact enters defeat state")
	expect(game.player.xp == xp_before and game.player.element_xp == available_before, "Death preserves accumulated and available XP")
	game.retry_current_wave()
	expect(game.essence_count == 2, "Retry does not refund spent bonus charges from a wave snapshot")
	expect(game.player.health == game.player.max_health and not game.player.dead, "Retry restores health and attack state")
	expect(game.player.upgrade_levels == upgrades_before, "Retry preserves evolution levels")
	expect(game.wave_defeated_count == 0 and game.wave_progress.value == 0, "Retry synchronizes wave counters and HUD")
	expect(not game.player.damage_bonus, "Retry clears the expired run's active bonus")
	expect(game.player.xp == xp_before and game.player.element_xp == available_before, "Retry preserves both XP records")
	game.reset_all_progress()
	expect(game.player.level == 1 and game.player.xp == 0 and game.player.get_total_element_xp() == 0, "Explicit reset clears progression")
	expect(game.player.upgrade_levels.is_empty() and game.current_wave == 0, "Explicit reset clears upgrades and wave selection")
	expect(not paused and not game.shop_panel.visible, "Reset cannot leave the game stuck paused")
	await process_frame
