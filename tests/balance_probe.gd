extends SceneTree

# Executes the actual game loop at 60 simulation frames/s with no wall-clock wait.
# This is a deterministic comparison aid, not a replacement for human playtesting.
const MAIN := preload("res://scenes/Main.tscn")
const SEEDS := [7, 42, 2026]
const SCENARIOS := [
	{"id": "wave_1_new", "wave": 0, "xp": 0, "upgrades": {}, "required_clear": true},
	{"id": "wave_2_no_evolution", "wave": 1, "xp": 112, "upgrades": {}},
	{"id": "wave_2_evolved", "wave": 1, "xp": 112, "upgrades": {"fogo_multiplo": 1, "fogo_queimadura": 1}, "required_clear": true},
	{"id": "wave_3_no_evolution", "wave": 2, "xp": 272, "upgrades": {}},
	{"id": "wave_3_evolved", "wave": 2, "xp": 272, "upgrades": {"fogo_multiplo": 1, "fogo_queimadura": 1}, "required_clear": true},
	{"id": "wave_5_no_evolution", "wave": 4, "xp": 400, "upgrades": {}},
	{"id": "wave_5_evolved", "wave": 4, "xp": 1000, "upgrades": {"fogo_multiplo": 2, "fogo_queimadura": 2, "fogo_explosao": 1, "geral_alcance": 1, "geral_recarga": 1}},
]

var results: Array[Dictionary] = []
var failed_expectations: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if OS.get_environment("ELEMENTAL_TEST_RUN") != "1" or not OS.get_user_data_dir().contains("elemental-idle-tests-"):
		push_error("Refusing to run against a real save. Use python tests/run_tests.py --balance.")
		quit(2)
		return
	for scenario in SCENARIOS:
		for random_seed in SEEDS:
			var result: Dictionary = await simulate(scenario, random_seed)
			results.append(result)
			print("BALANCE_SCENARIO " + JSON.stringify(result))
			if scenario.get("required_clear", false) and result["outcome"] != "cleared":
				failed_expectations.append("%s / seed %d did not clear" % [scenario["id"], random_seed])
	print("BALANCE_RESULT " + JSON.stringify({"scenarios": results, "failed_expectations": failed_expectations, "passed": failed_expectations.is_empty()}))
	quit(0 if failed_expectations.is_empty() else 1)

func simulate(scenario: Dictionary, random_seed: int) -> Dictionary:
	paused = false
	Engine.time_scale = 1.0
	if FileAccess.file_exists("user://progress.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress.cfg"))
	var game: Node2D = MAIN.instantiate()
	root.add_child(game)
	current_scene = game
	game.tutorial_panel.complete()
	game.spawn_rng.seed = random_seed
	seed(random_seed)
	var initial_xp: int = scenario["xp"]
	if initial_xp > 0:
		game.player.grant_experience("Fogo", initial_xp)
	var upgrades: Dictionary = scenario["upgrades"]
	for upgrade_id in upgrades:
		for _level in int(upgrades[upgrade_id]):
			if not game.player.purchase(upgrade_id):
				failed_expectations.append("Invalid budget for %s: %s" % [scenario["id"], upgrade_id])
	var starting_wave: int = scenario["wave"]
	game.highest_unlocked_wave = maxi(game.highest_unlocked_wave, starting_wave)
	game.selected_start_wave = starting_wave
	game.farm_current_wave = false
	game.begin_campaign()
	var frames := 0
	var lowest_hp: int = game.player.health
	var damage_events: Array[int] = [0]
	var previous_hp: Array[int] = [game.player.health]
	game.player.health_changed.connect(func(health: int, _maximum: int) -> void:
		if health < previous_hp[0]:
			damage_events[0] += 1
		previous_hp[0] = health
	)
	# Never collect E or activate Q: compare automatic base combat only.
	while frames < 60 * 180 and game.current_wave == starting_wave and not game.game_over:
		await process_frame
		frames += 1
		lowest_hp = mini(lowest_hp, game.player.health)
	var outcome := "timeout"
	if game.game_over:
		outcome = "defeated"
	elif game.current_wave > starting_wave:
		outcome = "cleared"
	var result := {
		"id": scenario["id"],
		"seed": random_seed,
		"wave": starting_wave + 1,
		"outcome": outcome,
		"simulation_seconds": snappedf(frames / 60.0, 0.01),
		"lowest_hp": lowest_hp,
		"contact_hits": damage_events[0],
		"kills": game.defeated_count,
		"level": game.player.level,
		"initial_xp": initial_xp,
		"ending_elemental_xp": game.player.get_total_element_xp(),
		"upgrades": game.player.upgrade_levels.duplicate(),
	}
	paused = false
	game.free()
	await process_frame
	return result
