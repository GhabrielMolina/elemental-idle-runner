extends Node2D

const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")
const PROJECTILE_SCENE := preload("res://scenes/Projectile.tscn")
const ESSENCE_SCENE := preload("res://scenes/Essence.tscn")
const DEBUG_SCENE := preload("res://scenes/DebugPanel.tscn")
const SHOP_SCENE := preload("res://scenes/ShopPanel.tscn")
const TUTORIAL_SCENE := preload("res://scenes/TutorialPanel.tscn")
const TORNADO_SCENE := preload("res://scenes/Tornado.tscn")
const MUD_PATCH_SCENE := preload("res://scenes/MudPatch.tscn")
const AREA_EFFECT := preload("res://scripts/area_effect.gd")
const MAP_BACKGROUNDS := {
	"water": preload("res://assets/environment/water/background.svg"),
	"earth": preload("res://assets/environment/earth/background.svg"),
	"fire": preload("res://assets/environment/fire/background.svg"),
	"air": preload("res://assets/environment/air/background.svg"),
	"equilibrium": preload("res://assets/environment/equilibrium/background.svg")
}
const MAP_GROUNDS := {
	"water": preload("res://assets/environment/water/ground.svg"),
	"earth": preload("res://assets/environment/earth/ground.svg"),
	"fire": preload("res://assets/environment/fire/ground.svg"),
	"air": preload("res://assets/environment/air/ground.svg"),
	"equilibrium": preload("res://assets/environment/equilibrium/ground.svg")
}
const REGION_NAMES := ["Floresta de Água", "Montanha de Terra", "Vulcão de Fogo", "Templo do Ar", "Santuário do Equilíbrio"]
const MAP_KEYS := ["water", "earth", "fire", "air", "equilibrium"]
const ELEMENT_TEXTURES := {
	"Fogo": preload("res://assets/elements/fire.svg"),
	"Agua": preload("res://assets/elements/water.svg"),
	"Terra": preload("res://assets/elements/earth.svg"),
	"Ar": preload("res://assets/elements/air.svg")
}
const SAVE_PATH := "user://progress.cfg"
const MENU_ART := preload("res://assets/ui/menu_art.svg")
const UITheme := preload("res://scripts/ui_theme.gd")
const UpgradeCatalog := preload("res://scripts/upgrade_catalog.gd")
const BONUS_COST := 3
const BONUS_DURATION := 5.0
const ESSENCE_RANGE := 86.0
const LEVEL_ICON := preload("res://assets/ui/level.svg")
const WAVE_ICON := preload("res://assets/ui/wave.svg")
const CYCLE_ICON := preload("res://assets/ui/cycle.svg")
const HELP_ICON := preload("res://assets/ui/help.svg")
const ESSENCE_ICON := preload("res://assets/items/essence.svg")

@onready var player: Node2D = $Player
@onready var background: Sprite2D = $Background

@export_group("Ritmo das waves")
@export var min_spawn_interval: float = 9.0
@export var max_spawn_interval: float = 10.0
@export var enemies_per_group: int = 4
@export var group_enemy_spacing: float = 150.0
@export var belt_speed: float = 56.0
@export var wave_enemy_counts: Array[int] = [8, 10, 12, 14, 16]
@export var wave_group_sizes: Array[int] = [2, 2, 3, 4, 4]
@export var wave_element_options: Array[String] = ["Agua", "Terra", "Fogo", "Ar", "Fogo,Agua,Terra,Ar"]
@export var wave_enemy_count_per_cycle: int = 2
# A Wave 1 tem a mesma dificuldade com ou sem tutorial; 0 usa wave_enemy_counts.
@export var tutorial_first_wave_enemy_count: int = 0
@export_group("Atributos e recompensas")
@export var wave_enemy_health: Array[int] = [44, 64, 100, 148, 205]
@export var wave_enemy_speeds: Array[float] = [40.0, 43.0, 46.0, 49.0, 52.0]
@export var wave_contact_damage: Array[int] = [8, 10, 12, 14, 16]
@export_range(0.0, 1.0, 0.05) var health_growth_per_cycle := 0.4
@export var min_xp_per_kill := 12
@export var max_xp_per_kill := 16
@export var essence_spawn_interval := 6.0
@export_group("Ajuda para farm")
@export var farm_hint_defeats := 2
@export var farm_hint_stall_seconds := 22.0
@export var farm_hint_damage_window := 8.0
@export_range(0.1, 1.0, 0.05) var farm_hint_damage_ratio := 0.45
@export var farm_hint_cooldown := 45.0

var enemy_timer := 0.0
var spawn_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var essence_timer := 0.0
var belt_offset := 0.0
var bonus_timer := 0.0
var defeated_count := 0
var essence_count := 0
var game_over := false
var campaign_started := false
var showing_instructions := false
var current_wave := 0
var selected_start_wave := 0
var unlocked_phase_count := 1
var highest_unlocked_wave := 0
var wave_escaped_count := 0
var wave_elapsed := 0.0
var time_since_kill := 0.0
var damage_samples: Array[Vector2] = []
var failures_by_wave: Dictionary[int, int] = {}
var farm_hint_remaining := 0.0
var farm_hint_cooldown_remaining := 0.0
var last_health := 100
var is_resetting_wave := false
var save_suspended := false
var farm_current_wave := false
var wave_spawned_count := 0
var wave_defeated_count := 0
var wave_start_essence_count := 0
var speed_index := 0
var speeds := [1.0, 2.0, 3.0]
var air_attack_counter := 0
# Definido pelo painel de debug; 0 usa a curva de vida das waves.
var enemy_health_override := 0

var health_bar: ProgressBar
var health_label: Label
var level_label: Label
var xp_bar: ProgressBar
var level_up_label: Label
var level_up_tween: Tween
var element_xp_label: Label
var stats_label: Label
var wave_label: Label
var region_label: Label
var wave_progress: ProgressBar
var element_label: Label
var cooldown_label: Label
var bonus_label: Label
var advantage_label: Label
var defeat_overlay: PanelContainer
var defeat_label: Label
var overlay_message: Label
var overlay_stats: Label
var wave_panel: PanelContainer
var previous_wave_button: Button
var next_wave_button: Button
var navigation_label: Label
var xp_detail_label: Label
var upgrade_hint_label: Label
var collect_button: Button
var bonus_button: Button
var farm_hint_panel: PanelContainer
var farm_hint_label: Label
var farm_hint_button: Button
var overlay_wave_label: Label
var overlay_previous_button: Button
var overlay_next_button: Button
var overlay_evolution_button: Button
var hud_root: Control
var modal_shade: ColorRect
var overlay_target_size := Vector2(510, 452)
var overlay_button: Button
var overlay_secondary_button: Button
var overlay_art: TextureRect
var overlay_scroll: ScrollContainer
var debug_panel: PanelContainer
var debug_layer: CanvasLayer
var debug_button: Button
var shop_panel: PanelContainer
var tutorial_panel: PanelContainer
var hud_layer: CanvasLayer
var progress_panel: PanelContainer
var actions_panel: PanelContainer
var element_xp_icon: TextureRect
var bonus_duration_bar: ProgressBar
var bonus_charge_bars: Array[ProgressBar] = []
var element_bar: PanelContainer
var transition_rect: ColorRect
var transition_tween: Tween
var wave_mode_button: Button
var essence_label: Label
var essence_counter: PanelContainer
var bonus_indicator: PanelContainer
var shop_button: Button
var interaction_label: Label
var last_selected_element := ""
var last_essence_count := 0
var last_bonus_active := false
var essence_tween: Tween
var selection_tween: Tween
var element_buttons: Array[Button] = []

func _ready() -> void:
	spawn_rng.randomize()
	# Criado antes do load_progress() para receber o estado salvo; entra na HUD depois do build_hud().
	tutorial_panel = TUTORIAL_SCENE.instantiate()
	load_progress()
	build_hud()
	# CanvasLayer define a ordem entre telas; z_index sozinho não supera a HUD.
	debug_layer = CanvasLayer.new()
	debug_layer.name = "DebugLayer"
	debug_layer.layer = 20
	add_child(debug_layer)
	debug_button.reparent(debug_layer)
	debug_panel = DEBUG_SCENE.instantiate()
	debug_layer.add_child(debug_panel)
	debug_panel.position = Vector2(682, 8)
	debug_panel.custom_minimum_size = Vector2(270, 524)
	debug_panel.size = Vector2(270, 524)
	debug_panel.clip_contents = true
	debug_panel.theme = hud_root.theme
	debug_panel.setup(self)
	debug_button.pressed.connect(debug_panel.toggle)
	shop_panel = SHOP_SCENE.instantiate()
	hud_layer.add_child(shop_panel)
	shop_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	shop_panel.theme = hud_root.theme
	shop_panel.setup(self, player)
	hud_layer.add_child(tutorial_panel)
	tutorial_panel.theme = hud_root.theme
	tutorial_panel.setup(self)
	shop_button.pressed.connect(open_shop)
	player.health_changed.connect(update_health)
	player.died.connect(handle_defeat)
	player.leveled_up.connect(show_level_up_message)
	player.leveled_up.connect(tutorial_panel.on_level_up)
	player.progression_changed.connect(_on_progression_changed)
	player.set_process(false)
	apply_map(0)
	show_start_screen()
	update_hud()
	update_debug()
	queue_redraw()

func _process(delta: float) -> void:
	if not campaign_started or game_over:
		return
	belt_offset = fmod(belt_offset + belt_speed * delta, 80.0)
	enemy_timer -= delta
	essence_timer -= delta
	wave_elapsed += delta
	time_since_kill += delta
	bonus_timer = maxf(0.0, bonus_timer - delta)
	if bonus_timer == 0.0:
		player.damage_bonus = false
	if enemy_timer <= 0.0 and wave_spawned_count < get_current_wave_total():
		spawn_enemy_group()
		enemy_timer = get_next_spawn_interval()
	if essence_timer <= 0.0 and is_hud_feature_visible("essencias"):
		spawn_essence()
		essence_timer = maxf(1.0, essence_spawn_interval)
	move_entities_and_resolve_contacts()
	if game_over:
		return
	automatic_attack()
	check_wave_completion()
	update_difficulty_hint(delta)
	update_hud()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if get_tree().paused or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.keycode == KEY_ESCAPE and campaign_started and not game_over:
		open_shop()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_1 and campaign_started and not game_over:
		select_element("Fogo")
	elif event.keycode == KEY_2 and campaign_started and not game_over:
		select_element("Agua")
	elif event.keycode == KEY_3 and campaign_started and not game_over:
		select_element("Terra")
	elif event.keycode == KEY_4 and campaign_started and not game_over:
		select_element("Ar")
	elif event.keycode == KEY_E and campaign_started and not game_over and is_hud_feature_visible("essencias"):
		collect_nearby_essence()
	elif event.keycode == KEY_Q and campaign_started and not game_over and is_hud_feature_visible("essencias"):
		activate_bonus()
	update_hud()

func spawn_enemy(enemy_element: String, is_wave_enemy: bool, spawn_position: Vector2 = Vector2(1000.0, 430.0)) -> void:
	if game_over:
		return
	var enemy := ENEMY_SCENE.instantiate()
	enemy.position = spawn_position
	enemy.element = enemy_element
	enemy.counts_for_wave = is_wave_enemy
	enemy.max_health = get_enemy_max_health()
	enemy.speed = get_enemy_speed()
	enemy.contact_damage = get_enemy_contact_damage()
	enemy.damage_modifier = player.get_damage_taken_multiplier
	add_child(enemy)
	enemy.add_to_group("runtime_entity")
	enemy.add_to_group("enemies")
	enemy.add_to_group("wave_enemies" if is_wave_enemy else "debug_enemies")
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy, is_wave_enemy))

func spawn_enemy_group() -> void:
	var configured_size := get_wave_int(wave_group_sizes, enemies_per_group)
	var group_size: int = mini(clampi(configured_size, 1, maxi(1, enemies_per_group)), get_current_wave_total() - wave_spawned_count)
	for index in group_size:
		var spawn_position := Vector2(1000.0 + index * maxf(0.0, group_enemy_spacing), 430.0)
		spawn_enemy(choose_wave_element(), true, spawn_position)
	wave_spawned_count += group_size

func get_next_spawn_interval() -> float:
	var opening_buffer := 1.0 if current_wave == 0 else 0.0
	var safe_minimum: float = maxf(min_spawn_interval, 1.0) + opening_buffer
	var safe_maximum: float = maxf(max_spawn_interval + opening_buffer, safe_minimum)
	return spawn_rng.randf_range(safe_minimum, safe_maximum)

func get_current_wave_total() -> int:
	return get_wave_total(current_wave)

func get_wave_total(wave_index: int) -> int:
	if wave_index < 0 or wave_enemy_counts.is_empty():
		return 0
	if wave_index == 0 and tutorial_first_wave_enemy_count > 0 and is_tutorial_active():
		return tutorial_first_wave_enemy_count
	var config_index := posmod(wave_index, wave_enemy_counts.size())
	var cycle := floori(float(wave_index) / wave_enemy_counts.size())
	return maxi(1, wave_enemy_counts[config_index] + cycle * maxi(0, wave_enemy_count_per_cycle))

func get_current_wave_elements() -> Array[String]:
	var elements: Array[String] = []
	if current_wave < 0 or wave_element_options.is_empty():
		return elements
	var config_index := posmod(current_wave, wave_element_options.size())
	for element_name in wave_element_options[config_index].split(","):
		var clean_name := element_name.strip_edges()
		if clean_name != "":
			elements.append(clean_name)
	return elements

func choose_wave_element() -> String:
	var elements := get_current_wave_elements()
	if elements.is_empty():
		return "Fogo"
	return elements[spawn_rng.randi_range(0, elements.size() - 1)]

func start_wave(wave_index: int, _save_wave_resources := true) -> void:
	if wave_index < 0 or wave_index > highest_unlocked_wave or wave_enemy_counts.is_empty():
		return
	is_resetting_wave = true
	if level_up_tween and level_up_tween.is_valid():
		level_up_tween.kill()
	level_up_label.hide()
	clear_runtime_entities()
	player.reset()
	current_wave = wave_index
	selected_start_wave = wave_index
	wave_spawned_count = 0
	wave_defeated_count = 0
	wave_escaped_count = 0
	wave_elapsed = 0.0
	time_since_kill = 0.0
	damage_samples.clear()
	last_health = player.health
	enemy_timer = 1.2
	essence_timer = 2.5
	bonus_timer = 0.0
	air_attack_counter = 0
	farm_hint_remaining = 0.0
	game_over = false
	wave_start_essence_count = essence_count # Compatibilidade; cargas coletadas nunca voltam no retry.
	apply_map(current_wave)
	play_map_transition()
	defeat_overlay.visible = false
	modal_shade.visible = false
	is_resetting_wave = false
	save_progress()
	update_hud()
	tutorial_panel.on_wave_started(current_wave)

# Retira do SceneTree agora: queue_free sozinho deixa projéteis/alvos acessíveis até o fim do frame.
func clear_runtime_entities() -> void:
	for entity in get_tree().get_nodes_in_group("runtime_entity"):
		if is_instance_valid(entity):
			entity.set_process(false)
			if entity.get_parent() != null:
				entity.get_parent().remove_child(entity)
			entity.queue_free()

func select_start_wave(wave_index: int) -> void:
	if wave_index < 0 or wave_index > highest_unlocked_wave:
		return
	selected_start_wave = wave_index
	if not campaign_started:
		apply_map(wave_index)
		save_progress()
		update_hud()
		return
	get_tree().paused = false
	start_wave(wave_index)
	update_debug()

func can_navigate_wave(direction: int) -> bool:
	if direction != -1 and direction != 1:
		return false
	if is_shop_open() or (is_instance_valid(tutorial_panel) and tutorial_panel.is_showing()):
		return false
	var wave := current_wave if campaign_started else selected_start_wave
	return wave + direction >= 0 and wave + direction <= highest_unlocked_wave

func navigate_wave(direction: int) -> void:
	if not can_navigate_wave(direction):
		return
	var wave := current_wave if campaign_started else selected_start_wave
	if direction < 0:
		farm_current_wave = true
	select_start_wave(wave + direction)

func apply_map(wave_index: int) -> void:
	if wave_index < 0:
		return
	var map_key: String = MAP_KEYS[posmod(wave_index, MAP_KEYS.size())]
	background.texture = MAP_BACKGROUNDS[map_key]
	for tile_index in range(1, 7):
		var tile := get_node_or_null("GroundTile%02d" % tile_index) as Sprite2D
		if tile != null:
			tile.texture = MAP_GROUNDS[map_key]

func play_map_transition() -> void:
	if not is_instance_valid(transition_rect):
		return
	if transition_tween and transition_tween.is_valid():
		transition_tween.kill()
	transition_rect.color.a = 1.0
	# Continua mesmo pausado: uma dica do tutorial pode pausar o jogo logo no inicio da wave.
	transition_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	transition_tween.tween_property(transition_rect, "color:a", 0.0, 0.35)

func show_start_screen() -> void:
	campaign_started = false
	game_over = false
	showing_instructions = false
	player.set_process(false)
	configure_overlay(Vector2(510, 452))
	overlay_scroll.custom_minimum_size.y = 56
	overlay_art.visible = true
	defeat_label.text = "Elemental Idle Runner"
	overlay_message.text = "Avance pelas waves, domine os quatro elementos e evolua seus ataques. O combate é automático."
	overlay_stats.text = "1–4  Elementos   ·   E — Coletar   ·   Q — Bônus\nP  Evolução de XP / Pausa"
	overlay_button.text = "Continuar jornada" if player.xp > 0 else "Iniciar jornada"
	overlay_secondary_button.visible = true
	overlay_secondary_button.text = "Como jogar"
	overlay_evolution_button.visible = false
	selected_start_wave = clampi(selected_start_wave, 0, highest_unlocked_wave)
	refresh_wave_navigation()
	update_hud()

func show_instructions() -> void:
	showing_instructions = true
	configure_overlay(Vector2(550, 480))
	overlay_scroll.custom_minimum_size.y = 250
	overlay_art.visible = false
	defeat_label.text = "Como jogar"
	overlay_message.text = "COMBATE AUTOMÁTICO\nO Avatar atira sozinho. 1–4 ou os ícones escolhem o elemento.\nFogo: ataques em vários alvos e queimadura com evolução.\nÁgua: lentidão. Terra: atordoamento. Ar: rapidez e empurrão.\nO ícone e o nome acima de cada inimigo mostram seu elemento.\n\nDOIS USOS DO XP\nEliminações geram XP de nível permanente e XP disponível do elemento usado no golpe final. O nível libera elementos. Use XP disponível nos cards de Evolução de XP (P); seu nível não diminui.\n\nESSÊNCIAS\nE — Coletar: recolhe 1 cristal próximo. Cada cristal vale 1 carga.\nQ — Bônus: consome 3 cargas para dobrar o dano por 5 segundos.\nEssências são cargas do bônus, separadas do XP.\n\nWAVES E FARM\n< Voltar retorna a uma wave desbloqueada e ativa Farmar.\n> Avançar só acessa waves já liberadas por eliminações.\nFarmar repete a wave; Progredir avança ao concluir.\nAo morrer ou trocar de wave, você mantém XP e evoluções; a vida se recupera e as eliminações da tentativa recomeçam."
	overlay_stats.text = "P / Esc  Evolução e pausa   ·   F1  Ferramentas de teste"
	overlay_button.text = "Voltar ao início"
	overlay_secondary_button.visible = false
	overlay_evolution_button.visible = false
	refresh_wave_navigation()

func handle_secondary_overlay_action() -> void:
	if game_over:
		if current_wave > 0:
			navigate_wave(-1)
		else:
			open_shop()
	else:
		show_instructions()

func begin_campaign() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	speed_index = 0
	campaign_started = true
	showing_instructions = false
	overlay_art.visible = false
	start_wave(selected_start_wave)
	update_debug()

func retry_current_wave() -> void:
	if not campaign_started:
		return
	get_tree().paused = false
	Engine.time_scale = 1.0
	speed_index = 0
	start_wave(current_wave)
	update_debug()

func has_active_enemies(group_name: String) -> bool:
	for enemy in get_tree().get_nodes_in_group(group_name):
		if is_instance_valid(enemy) and not enemy.already_defeated:
			return true
	return false

func check_wave_completion() -> void:
	if game_over or is_resetting_wave or not campaign_started:
		return
	if wave_defeated_count < get_current_wave_total():
		return
	if has_active_enemies("wave_enemies") or has_active_enemies("debug_enemies"):
		return
	failures_by_wave.erase(current_wave)
	highest_unlocked_wave = maxi(highest_unlocked_wave, current_wave + 1)
	unlocked_phase_count = mini(REGION_NAMES.size(), highest_unlocked_wave + 1)
	var next_wave := current_wave if farm_current_wave else current_wave + 1
	start_wave(next_wave)

func load_progress() -> void:
	var progress := ConfigFile.new()
	var error := progress.load(SAVE_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_error("Nao foi possivel carregar o progresso: %s" % error_string(error))
		return
	var saved_count: Variant = progress.get_value("campaign", "unlocked_phase_count", 1)
	if typeof(saved_count) == TYPE_INT:
		unlocked_phase_count = clampi(int(saved_count), 1, REGION_NAMES.size())
	var saved_wave: Variant = progress.get_value("campaign", "current_wave", 0)
	if typeof(saved_wave) == TYPE_INT:
		current_wave = maxi(0, int(saved_wave))
	var saved_selected: Variant = progress.get_value("campaign", "selected_start_wave", 0)
	if typeof(saved_selected) == TYPE_INT:
		selected_start_wave = clampi(int(saved_selected), 0, unlocked_phase_count - 1)
	var save_version := int(progress.get_value("meta", "version", 1))
	highest_unlocked_wave = maxi(current_wave, unlocked_phase_count - 1)
	if save_version >= 2:
		highest_unlocked_wave = maxi(highest_unlocked_wave, int(progress.get_value("campaign", "highest_unlocked_wave", 0)))
		selected_start_wave = clampi(int(saved_selected), 0, highest_unlocked_wave)
	elif current_wave >= REGION_NAMES.size():
		selected_start_wave = current_wave
	farm_current_wave = bool(progress.get_value("campaign", "farm_current_wave", false))
	essence_count = maxi(0, int(progress.get_value("resources", "essence_count", 0)))
	var saved_xp: Variant = progress.get_value("player", "xp", 0)
	var saved_level: Variant = progress.get_value("player", "level", 1)
	if typeof(saved_xp) == TYPE_INT:
		player.xp = maxi(0, int(saved_xp))
	if typeof(saved_level) == TYPE_INT:
		player.level = clampi(int(saved_level), 1, player.get_max_level())
	var saved_element: String = str(progress.get_value("player", "selected_element", "Fogo"))
	if player.is_element_unlocked(saved_element):
		player.selected_element = saved_element
	var saved_element_xp: Variant = progress.get_value("player", "element_xp", {})
	if saved_element_xp is Dictionary:
		for element in player.element_xp:
			player.element_xp[element] = maxi(0, int(saved_element_xp.get(element, 0)))
	var saved_upgrades: Variant = progress.get_value("player", "upgrade_levels", {})
	if saved_upgrades is Dictionary:
		player.upgrade_levels.clear()
		for upgrade_id in saved_upgrades:
			player.upgrade_levels[str(upgrade_id)] = maxi(0, int(saved_upgrades[upgrade_id]))
	player.normalize_progress()
	if progress.has_section("tutorial"):
		tutorial_panel.read_save(progress)
	elif player.level > 1 or player.xp > 0 or unlocked_phase_count > 1 or player.get_total_element_xp() > 0 or not player.upgrade_levels.is_empty():
		# Save anterior ao tutorial: quem ja tinha progresso continua com a HUD completa.
		tutorial_panel.complete()
	player.update_health_bar()

func save_progress() -> void:
	if save_suspended:
		return
	var progress := ConfigFile.new()
	progress.set_value("meta", "version", 2)
	progress.set_value("campaign", "highest_unlocked_wave", highest_unlocked_wave)
	progress.set_value("campaign", "unlocked_phase_count", unlocked_phase_count)
	progress.set_value("campaign", "current_wave", current_wave)
	progress.set_value("campaign", "selected_start_wave", selected_start_wave)
	progress.set_value("campaign", "farm_current_wave", farm_current_wave)
	progress.set_value("player", "xp", player.xp)
	progress.set_value("player", "level", player.level)
	progress.set_value("player", "selected_element", player.selected_element)
	progress.set_value("player", "element_xp", player.element_xp)
	progress.set_value("player", "upgrade_levels", player.upgrade_levels)
	progress.set_value("resources", "essence_count", essence_count)
	tutorial_panel.write_save(progress)
	var error := progress.save(SAVE_PATH)
	if error != OK:
		push_error("Nao foi possivel salvar o progresso: %s" % error_string(error))

func unlock_phase(phase_index: int) -> void:
	# API mantida para ferramentas antigas; não permite pular waves bloqueadas.
	if phase_index != highest_unlocked_wave + 1:
		return
	highest_unlocked_wave = phase_index
	unlocked_phase_count = mini(REGION_NAMES.size(), highest_unlocked_wave + 1)
	refresh_wave_navigation()
	save_progress()

func refresh_wave_navigation() -> void:
	if not is_instance_valid(previous_wave_button):
		return
	previous_wave_button.disabled = not can_navigate_wave(-1)
	next_wave_button.disabled = not can_navigate_wave(1)
	previous_wave_button.tooltip_text = "Voltar uma wave e repetir para acumular XP e essências."
	next_wave_button.tooltip_text = "Ir à próxima wave desbloqueada." if not next_wave_button.disabled else "Conclua esta wave para liberar a próxima."
	overlay_previous_button.disabled = previous_wave_button.disabled
	overlay_next_button.disabled = next_wave_button.disabled
	var shown_wave := current_wave if campaign_started else selected_start_wave
	overlay_wave_label.text = "Wave %d · %s" % [shown_wave + 1, REGION_NAMES[posmod(shown_wave, REGION_NAMES.size())]]
	var show_navigation := not showing_instructions and not game_over
	overlay_wave_label.get_parent().visible = show_navigation

func _on_progression_changed() -> void:
	if save_suspended:
		return
	save_progress()
	update_hud()
	if is_instance_valid(shop_panel) and shop_panel.visible:
		shop_panel.refresh()

func toggle_wave_mode() -> void:
	if not campaign_started or game_over or get_tree().paused:
		return
	farm_current_wave = not farm_current_wave
	save_progress()
	update_hud()

func handle_overlay_action() -> void:
	if showing_instructions:
		show_start_screen()
	elif not campaign_started:
		begin_campaign()
	elif game_over:
		retry_current_wave()
	else:
		begin_campaign()

func debug_spawn_enemy() -> void:
	if campaign_started and not game_over:
		spawn_enemy(choose_wave_element(), false)

func debug_add_xp() -> void:
	player.add_xp(100)
	update_hud()

func debug_add_element_xp() -> void:
	for element in ["Fogo", "Agua", "Terra", "Ar"]:
		player.add_element_xp(element, 100)
	save_progress()
	update_hud()

func debug_reset_progress() -> void:
	reset_all_progress()

func debug_skip_tutorial() -> void:
	tutorial_panel.complete()
	save_progress()
	if not campaign_started:
		show_start_screen()
	update_hud()

func reset_all_progress() -> void:
	# Fechar os painéis pode restaurar uma pausa antiga ou tentar abrir outra dica.
	# Suspenda a campanha antes e só então estabeleça o estado inicial.
	save_suspended = true
	campaign_started = false
	if is_instance_valid(shop_panel):
		shop_panel.close()
	tutorial_panel.reset_state()
	get_tree().paused = false
	Engine.time_scale = 1.0
	speed_index = 0
	if is_instance_valid(debug_panel):
		debug_panel.visible = false
	clear_runtime_entities()
	player.reset_progress()
	player.reset()
	unlocked_phase_count = 1
	highest_unlocked_wave = 0
	failures_by_wave.clear()
	farm_hint_remaining = 0.0
	farm_hint_cooldown_remaining = 0.0
	selected_start_wave = 0
	current_wave = 0
	farm_current_wave = false
	wave_spawned_count = 0
	wave_defeated_count = 0
	wave_start_essence_count = 0
	defeated_count = 0
	essence_count = 0
	bonus_timer = 0.0
	enemy_health_override = 0
	air_attack_counter = 0
	campaign_started = false
	game_over = false
	save_suspended = false
	show_start_screen()
	refresh_wave_navigation()
	var save_absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(save_absolute_path)
	save_progress()
	update_hud()
	update_debug()

func get_enemy_max_health() -> int:
	if enemy_health_override > 0:
		return enemy_health_override
	var cycle := floori(float(current_wave) / REGION_NAMES.size())
	var first_health := 44 if wave_enemy_health.is_empty() else wave_enemy_health[0]
	var last_health_in_cycle := 205 if wave_enemy_health.is_empty() else wave_enemy_health[-1]
	var cycle_step := maxi(1, last_health_in_cycle - first_health + roundi(first_health * maxf(0.0, health_growth_per_cycle)))
	return maxi(1, get_wave_int(wave_enemy_health, 44) + cycle * cycle_step)

func get_wave_int(values: Array[int], fallback: int) -> int:
	return fallback if values.is_empty() else values[posmod(current_wave, values.size())]

func get_enemy_speed() -> float:
	var base := 40.0 if wave_enemy_speeds.is_empty() else wave_enemy_speeds[posmod(current_wave, wave_enemy_speeds.size())]
	var cycle := floori(float(current_wave) / REGION_NAMES.size())
	return clampf(base + cycle * 1.5, 1.0, 64.0)

func get_enemy_contact_damage() -> int:
	var cycle := floori(float(current_wave) / REGION_NAMES.size())
	return maxi(1, get_wave_int(wave_contact_damage, 8) + cycle * 2)

func debug_set_enemy_health(value: float) -> void:
	enemy_health_override = maxi(1, roundi(value))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree() or enemy.already_defeated:
			continue
		var ratio := float(enemy.health) / float(maxi(1, enemy.max_health))
		enemy.max_health = enemy_health_override
		enemy.health = maxi(1, roundi(enemy_health_override * ratio))
		enemy.setup_health_bar()
		enemy.update_health_bar()
		enemy.queue_redraw()

func select_element(element: String) -> void:
	if not campaign_started or game_over:
		return
	player.select_element(element)
	save_progress()
	update_hud()

func spawn_essence() -> void:
	if game_over:
		return
	var essence := ESSENCE_SCENE.instantiate()
	essence.position = Vector2(1000, 370)
	add_child(essence)
	essence.add_to_group("runtime_entity")
	essence.add_to_group("essences")

func automatic_attack() -> void:
	if game_over or not campaign_started or get_tree().paused or not player.is_attack_ready():
		return
	var targets := get_enemies_near(player.global_position, player.get_attack_range())
	if targets.is_empty():
		return
	var element: String = player.selected_element
	var damage: int = player.get_attack_damage()
	var count: int = mini(player.get_projectile_count(), targets.size())
	var bounces := roundi(player.get_upgrade_number("ar_ricochete", "bounces")) if element == "Ar" else 0
	for index in count:
		var offset := Vector2(22, -32 + (index - (count - 1) / 2.0) * 12.0)
		spawn_projectile(player.global_position + offset, targets[index], damage, element, true, bounces)
	if element == "Ar":
		try_launch_tornado(damage)
	player.register_attack()

func spawn_projectile(from: Vector2, target: Node2D, damage: int, element: String, is_primary: bool, bounces_left := 0, chain_hit_ids: Array[int] = []) -> void:
	var projectile := PROJECTILE_SCENE.instantiate()
	projectile.global_position = from
	projectile.setup(target, damage, element, is_primary)
	projectile.bounces_left = bounces_left
	projectile.chain_hit_ids = chain_hit_ids
	projectile.impacted.connect(_on_projectile_impacted)
	add_child(projectile)
	projectile.add_to_group("runtime_entity")

# Inimigos vivos ate o raio informado, do mais proximo ao mais distante.
func get_enemies_near(origin: Vector2, radius: float, exclude_ids: Array[int] = []) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree() or enemy.already_defeated or exclude_ids.has(enemy.get_instance_id()):
			continue
		if origin.distance_to(enemy.global_position) <= radius:
			found.append(enemy)
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool: return origin.distance_to(a.global_position) < origin.distance_to(b.global_position))
	return found

func _on_projectile_impacted(projectile: Node2D) -> void:
	if game_over or is_resetting_wave or not is_instance_valid(projectile):
		return
	var target: Node2D = projectile.target
	if not is_instance_valid(target) or not target.is_inside_tree() or target.is_queued_for_deletion() or target.already_defeated:
		return
	var impact_position := target.global_position
	if projectile.is_primary:
		trigger_primary_effects(target, projectile.damage, projectile.element, impact_position)
	apply_hit(target, projectile.damage, projectile.element)
	if projectile.bounces_left > 0:
		bounce_projectile(projectile, target, impact_position)

# Todo dano passa por aqui: aplica o dano e depois os efeitos de status do elemento.
# Por isso explosao, onda, tremor, ricochete e tufao tambem queimam, afogam, deixam lento etc.
func apply_hit(enemy: Node2D, damage: int, element: String) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree() or enemy.already_defeated:
		return
	var was_slowed: bool = enemy.is_slowed()
	var push_distance: float = player.get_air_push_distance() if element == "Ar" else 0.0
	var dealt: int = enemy.receive_damage(damage, element, push_distance)
	if player.has_element_advantage(element, enemy.element):
		spawn_floating_text(enemy.global_position + Vector2(randf_range(-16.0, 4.0), -96), "%d!" % dealt, Color("#f3c969"), 22)
	if enemy.already_defeated:
		return
	match element:
		"Fogo":
			if player.get_upgrade_level("fogo_queimadura") > 0:
				enemy.apply_burn(roundi(player.get_upgrade_number("fogo_queimadura", "tick_damage")), player.get_upgrade_number("fogo_queimadura", "duration"))
		"Agua":
			if player.get_upgrade_level("agua_afogamento") > 0:
				enemy.apply_drown(roundi(player.get_upgrade_number("agua_afogamento", "tick_damage")), player.get_upgrade_number("agua_afogamento", "duration"), player.get_upgrade_percent("agua_afogamento", "execute_pct"))
			if was_slowed and player.get_upgrade_level("agua_congelamento") > 0:
				enemy.apply_stun(player.get_upgrade_number("agua_congelamento", "duration"), true)
			enemy.apply_slow(player.water_slow_factor, player.water_slow_duration)
		"Terra":
			enemy.apply_stun(player.earth_stun_duration)

# Efeitos disparados so pelo impacto principal de um projetil (evita reacao em cadeia).
func trigger_primary_effects(target: Node2D, damage: int, element: String, at: Vector2) -> void:
	var target_ids: Array[int] = [target.get_instance_id()]
	match element:
		"Fogo":
			var radius: float = player.get_upgrade_number("fogo_explosao", "radius")
			if radius > 0.0:
				var splash_damage := roundi(damage * player.get_upgrade_percent("fogo_explosao", "damage_pct"))
				for enemy in get_enemies_near(at, radius, target_ids):
					apply_hit(enemy, splash_damage, "Fogo")
				spawn_area_effect(at, radius, Color("#ff8a3d"))
		"Agua":
			var length: float = player.get_upgrade_number("agua_onda", "length")
			if length > 0.0:
				var wave_damage := roundi(damage * player.get_upgrade_percent("agua_onda", "damage_pct"))
				for enemy in get_enemies_near(at, length, target_ids):
					if enemy.global_position.x >= at.x:
						apply_hit(enemy, wave_damage, "Agua")
				spawn_area_effect(at + Vector2(length / 2.0, 0), length / 2.0, Color("#4bbbd8"))
		"Terra":
			if player.get_upgrade_level("terra_lamacal") > 0:
				spawn_mud_patch(at)
			var radius: float = player.get_upgrade_number("terra_tremor", "radius")
			if radius > 0.0:
				var tremor_damage := roundi(damage * player.get_upgrade_percent("terra_tremor", "damage_pct"))
				for enemy in get_enemies_near(at, radius, target_ids):
					apply_hit(enemy, tremor_damage, "Terra")
				spawn_area_effect(at, radius, Color("#c8925f"))
		"Ar":
			var radius: float = player.get_upgrade_number("ar_ventania", "radius")
			if radius > 0.0 and target.has_spreadable_status():
				for enemy in get_enemies_near(at, radius, target_ids):
					target.copy_statuses_to(enemy)
				spawn_area_effect(at, radius, Color("#e8f4f8"))

func bounce_projectile(projectile: Node2D, target: Node2D, at: Vector2) -> void:
	var hit_ids: Array[int] = projectile.chain_hit_ids.duplicate()
	hit_ids.append(target.get_instance_id())
	var candidates := get_enemies_near(at, player.get_upgrade_number("ar_ricochete", "radius"), hit_ids)
	if candidates.is_empty():
		return
	var bounce_damage: int = projectile.damage
	if projectile.is_primary:
		bounce_damage = maxi(1, roundi(projectile.damage * player.get_upgrade_percent("ar_ricochete", "damage_pct")))
	spawn_projectile(projectile.global_position, candidates[0], bounce_damage, projectile.element, false, projectile.bounces_left - 1, hit_ids)

func try_launch_tornado(damage: int) -> void:
	var every := roundi(player.get_upgrade_number("ar_tufao", "every"))
	if every <= 0:
		return
	air_attack_counter += 1
	if air_attack_counter < every:
		return
	air_attack_counter = 0
	var tornado := TORNADO_SCENE.instantiate()
	tornado.position = player.position + Vector2(30, 0)
	tornado.setup(roundi(damage * player.get_upgrade_percent("ar_tufao", "damage_pct")), player.position.x + player.get_attack_range() + 80.0)
	tornado.hit_enemy.connect(_on_tornado_hit)
	add_child(tornado)
	tornado.add_to_group("runtime_entity")

func _on_tornado_hit(enemy: Node2D, damage: int) -> void:
	apply_hit(enemy, damage, "Ar")

func spawn_mud_patch(at: Vector2) -> void:
	var mud := MUD_PATCH_SCENE.instantiate()
	mud.position = Vector2(at.x, player.position.y + 2.0)
	mud.setup(player.get_upgrade_number("terra_lamacal", "duration"), player.get_upgrade_number("terra_lamacal", "radius"), player.get_upgrade_percent("terra_lamacal", "speed_pct"))
	add_child(mud)
	mud.add_to_group("runtime_entity")

func spawn_area_effect(at: Vector2, radius: float, color: Color) -> void:
	var effect: Node2D = AREA_EFFECT.new()
	effect.position = at + Vector2(0, -36)
	effect.setup(radius, color)
	add_child(effect)
	effect.add_to_group("runtime_entity")

func move_entities_and_resolve_contacts() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if game_over:
			break
		if is_instance_valid(enemy) and enemy.is_inside_tree() and not enemy.is_queued_for_deletion() and not enemy.already_defeated and enemy.global_position.x <= player.global_position.x + 24.0:
			player.take_damage(enemy.contact_damage)
			enemy.die()
	for essence in get_tree().get_nodes_in_group("essences"):
		if is_instance_valid(essence) and essence.global_position.x < player.global_position.x - 90.0:
			essence.queue_free()

func collect_nearby_essence() -> void:
	if not campaign_started or game_over or get_tree().paused or not is_hud_feature_visible("essencias"):
		return
	var closest: Node2D
	var closest_distance := ESSENCE_RANGE
	for essence in get_tree().get_nodes_in_group("essences"):
		if not is_instance_valid(essence) or essence.is_queued_for_deletion() or essence.collected:
			continue
		var distance := player.global_position.distance_to(essence.global_position)
		if distance <= closest_distance:
			closest = essence
			closest_distance = distance
	if closest != null and closest.try_collect():
		essence_count += 1
		spawn_floating_text(player.position + Vector2(-20, -135), "+1 carga", UITheme.CYAN)
		save_progress()
		update_hud()

func activate_bonus() -> void:
	if not campaign_started or game_over or get_tree().paused or not is_hud_feature_visible("essencias") or essence_count < BONUS_COST or player.damage_bonus:
		return
	essence_count -= BONUS_COST
	player.damage_bonus = true
	bonus_timer = BONUS_DURATION
	spawn_floating_text(player.position + Vector2(-20, -135), "DANO ×2", UITheme.GOLD, 20)
	save_progress()
	update_hud()

func _on_enemy_defeated(killed_by_attack: bool, killer_element: String, enemy: Node2D, counts_for_wave: bool) -> void:
	if is_resetting_wave or game_over:
		return
	if killed_by_attack:
		defeated_count += 1
		time_since_kill = 0.0
		if counts_for_wave:
			wave_defeated_count += 1
		grant_kill_xp(enemy.global_position, killer_element)
	elif counts_for_wave:
		# Contato não é eliminação: repõe a vaga, sem XP e sem liberar a próxima wave.
		wave_escaped_count += 1
		wave_spawned_count = maxi(wave_defeated_count, wave_spawned_count - 1)
	update_hud()
	# A conclusão é verificada em _process, fora do sinal de morte do inimigo.

func grant_kill_xp(at: Vector2, element: String) -> void:
	var reward_growth := mini(current_wave * 2, 20)
	var amount := spawn_rng.randi_range(maxi(1, min_xp_per_kill), maxi(min_xp_per_kill, max_xp_per_kill)) + reward_growth
	player.grant_experience(element, amount)
	spawn_floating_text(at + Vector2(-24, -124), "+%d XP %s" % [amount, display_element(element)], get_element_color(element))

func spawn_floating_text(at: Vector2, text: String, color: Color, font_size := 0) -> void:
	var popup := Label.new()
	popup.text = text
	if font_size > 0:
		popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_color_override("font_color", color)
	popup.add_theme_color_override("font_outline_color", Color("#162d42"))
	popup.add_theme_constant_override("outline_size", 4)
	popup.z_index = 10
	popup.position = at
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(popup)
	popup.add_to_group("runtime_entity")
	var tween := popup.create_tween()
	tween.set_parallel()
	tween.tween_property(popup, "position:y", popup.position.y - 40.0, 0.8)
	tween.tween_property(popup, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tween.set_parallel(false)
	tween.tween_callback(popup.queue_free)

func show_level_up_message(new_level: int, unlocked_element: String) -> void:
	if unlocked_element != "":
		var element_keys := {"Fogo": 1, "Agua": 2, "Terra": 3, "Ar": 4}
		var unlocked_word := "liberado" if unlocked_element == "Ar" else "liberada"
		level_up_label.text = "NÍVEL %d! %s %s (tecla %d)" % [new_level, unlocked_element, unlocked_word, element_keys.get(unlocked_element, 0)]
	elif new_level >= player.get_max_level():
		level_up_label.text = "NÍVEL MÁX! +%d%% de dano" % roundi((player.max_level_damage_multiplier - 1.0) * 100.0)
	else:
		level_up_label.text = "NÍVEL %d!" % new_level
	if level_up_tween and level_up_tween.is_valid():
		level_up_tween.kill()
	level_up_label.visible = true
	level_up_label.modulate.a = 1.0
	level_up_tween = level_up_label.create_tween()
	level_up_tween.tween_interval(2.0)
	level_up_tween.tween_property(level_up_label, "modulate:a", 0.0, 0.5)
	level_up_tween.tween_callback(level_up_label.hide)
	update_hud()

func handle_defeat() -> void:
	if game_over:
		return
	game_over = true
	# A dica fica na fila durante a derrota e aparece ao tentar novamente.
	tutorial_panel.on_defeat()
	player.set_process(false)
	failures_by_wave[current_wave] = failures_by_wave.get(current_wave, 0) + 1
	if level_up_tween and level_up_tween.is_valid():
		level_up_tween.kill()
	level_up_label.hide()
	for entity in get_tree().get_nodes_in_group("runtime_entity"):
		entity.set_process(false)
	bonus_timer = 0.0
	player.damage_bonus = false
	configure_overlay(Vector2(550, 406))
	overlay_art.visible = false
	overlay_scroll.custom_minimum_size.y = 110
	defeat_label.text = "Uma pausa para evoluir"
	overlay_message.text = "Seu XP, suas evoluções e as cargas restantes foram preservados.\nApenas a tentativa da wave recomeça."
	if current_wave > 0:
		overlay_message.text += "\nVolte à Wave %d para farmar XP e essências antes de tentar novamente." % current_wave
	elif not is_hud_feature_visible("loja"):
		overlay_message.text += "\nTente novamente para aprender a evoluir seus ataques com o XP acumulado."
	else:
		overlay_message.text += "\nUse o XP disponível em Evolução de XP e tente a Wave 1 novamente."
	overlay_stats.text = "Wave %d · %d / %d eliminações · %d XP disponível" % [current_wave + 1, wave_defeated_count, get_current_wave_total(), player.get_total_element_xp()]
	overlay_button.text = "Tentar esta wave novamente"
	overlay_secondary_button.visible = current_wave > 0
	overlay_secondary_button.text = "< Voltar e farmar XP"
	overlay_evolution_button.visible = is_hud_feature_visible("loja")
	if failures_by_wave[current_wave] >= maxi(1, farm_hint_defeats):
		overlay_message.text = "Dificuldade detectada: %d derrotas nesta wave.\n" % failures_by_wave[current_wave] + overlay_message.text
		show_farm_hint("derrotas")
	save_progress()
	update_hud()
	if overlay_evolution_button.visible:
		overlay_evolution_button.grab_focus()
	else:
		overlay_button.grab_focus()
	update_debug()

func restart_game() -> void:
	if is_shop_open():
		shop_panel.close()
	tutorial_panel.close_message()
	get_tree().paused = false
	Engine.time_scale = 1.0
	speed_index = 0
	defeated_count = 0
	selected_start_wave = 0
	begin_campaign()
	update_hud()
	queue_redraw()

func toggle_pause() -> void:
	if not campaign_started:
		return
	if is_shop_open():
		shop_panel.close()
	else:
		open_shop()
	update_debug()

func cycle_speed() -> void:
	speed_index = (speed_index + 1) % speeds.size()
	Engine.time_scale = speeds[speed_index]
	update_debug()

func is_hud_feature_visible(feature: String) -> bool:
	return tutorial_panel.is_revealed(feature)

func is_tutorial_active() -> bool:
	return tutorial_panel.is_active()

func is_shop_open() -> bool:
	return is_instance_valid(shop_panel) and shop_panel.visible

func can_open_shop() -> bool:
	return campaign_started and is_hud_feature_visible("loja")

func open_shop() -> void:
	if can_open_shop() and not shop_panel.visible:
		shop_panel.open()

# Fecha a dica aberta antes de a loja guardar o estado de pausa.
func before_shop_open() -> void:
	tutorial_panel.close_message()
	# O painel de evolução possui seu próprio backdrop.
	modal_shade.visible = false
	shop_panel.move_to_front()

func after_shop_close() -> void:
	modal_shade.visible = defeat_overlay.visible
	if defeat_overlay.visible:
		defeat_overlay.move_to_front()
	tutorial_panel.try_show_next()

func get_tutorial_targets(key: String) -> Array[Control]:
	var targets: Array[Control] = []
	match key:
		"progresso":
			targets.append(progress_panel)
			targets.append(wave_panel)
		"loja":
			targets.append(shop_button)
		"essencias":
			targets.append(essence_counter)
			targets.append(bonus_indicator)
		"modo":
			targets.append(wave_mode_button)
		"fases":
			targets.append(previous_wave_button)
			targets.append(next_wave_button)
		_:
			var element_index := ["Fogo", "Agua", "Terra", "Ar"].find(key.trim_prefix("elemento_"))
			if key.begins_with("elemento_") and element_index >= 0:
				targets.append(element_buttons[element_index])
	return targets

func build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	hud_layer = canvas
	hud_root = Control.new()
	hud_root.name = "Interface"
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.theme = UITheme.create_theme()
	canvas.add_child(hud_root)

	# Números e barras ficam na HUD; explicações ficam no tutorial e nos tooltips.
	progress_panel = make_panel("XPProgress", Vector2(14, 14), Vector2(300, 96), UITheme.GOLD, 10)
	progress_panel.tooltip_text = "XP de nível é permanente e libera elementos. O saldo do elemento selecionado evolui os cards com P."
	var progression := make_column(progress_panel, 6)
	var health_row := HBoxContainer.new()
	health_row.add_theme_constant_override("separation", 8)
	progression.add_child(health_row)
	health_row.add_child(make_hud_icon(LEVEL_ICON, 22))
	level_label = make_label("", 16, UITheme.GOLD)
	health_row.add_child(level_label)
	health_bar = ProgressBar.new()
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_bar(health_bar, Color("#72ce9b"), 7)
	health_row.add_child(health_bar)
	health_label = make_label("", 12, UITheme.MUTED)
	health_label.tooltip_text = "Vida atual / vida máxima"
	health_label.mouse_filter = Control.MOUSE_FILTER_PASS
	health_row.add_child(health_label)
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	progression.add_child(xp_row)
	xp_row.add_child(make_label("XP", 12, UITheme.GOLD))
	xp_bar = ProgressBar.new()
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_bar(xp_bar, UITheme.GOLD)
	xp_row.add_child(xp_bar)
	xp_detail_label = make_label("", 12, UITheme.MUTED)
	xp_detail_label.mouse_filter = Control.MOUSE_FILTER_PASS
	xp_row.add_child(xp_detail_label)
	var balance_row := HBoxContainer.new()
	balance_row.add_theme_constant_override("separation", 6)
	progression.add_child(balance_row)
	element_xp_icon = make_hud_icon(ELEMENT_TEXTURES["Fogo"], 20)
	balance_row.add_child(element_xp_icon)
	element_xp_label = make_label("", 13)
	element_xp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	element_xp_label.mouse_filter = Control.MOUSE_FILTER_PASS
	balance_row.add_child(element_xp_label)
	upgrade_hint_label = make_label("", 12, UITheme.MUTED)
	upgrade_hint_label.mouse_filter = Control.MOUSE_FILTER_PASS
	balance_row.add_child(upgrade_hint_label)

	wave_panel = make_panel("WaveProgress", Vector2(326, 14), Vector2(300, 96), UITheme.CYAN, 8)
	var wave_column := make_column(wave_panel, 4)
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 8)
	wave_column.add_child(navigation)
	previous_wave_button = make_button("<", navigate_wave.bind(-1))
	previous_wave_button.name = "PreviousWave"
	previous_wave_button.custom_minimum_size.x = 32
	navigation.add_child(previous_wave_button)
	navigation.add_child(make_hud_icon(WAVE_ICON, 24))
	wave_label = make_label("", 18, UITheme.CYAN)
	wave_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(wave_label)
	next_wave_button = make_button(">", navigate_wave.bind(1))
	next_wave_button.name = "NextWave"
	next_wave_button.custom_minimum_size.x = 32
	navigation.add_child(next_wave_button)
	var wave_detail := HBoxContainer.new()
	wave_detail.add_theme_constant_override("separation", 8)
	wave_column.add_child(wave_detail)
	region_label = make_label("", 12, UITheme.MUTED)
	region_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	region_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	wave_detail.add_child(region_label)
	navigation_label = make_label("", 12)
	wave_detail.add_child(navigation_label)
	wave_progress = ProgressBar.new()
	UITheme.style_bar(wave_progress, UITheme.CYAN)
	wave_column.add_child(wave_progress)

	actions_panel = make_panel("Actions", Vector2(638, 14), Vector2(252, 96), Color("#527886"), 8)
	var actions_column := make_column(actions_panel, 4)
	shop_button = Button.new()
	shop_button.name = "EvolutionButton"
	shop_button.text = "P  Evoluir"
	shop_button.icon = LEVEL_ICON
	shop_button.expand_icon = true
	shop_button.custom_minimum_size.y = 36
	shop_button.tooltip_text = "Evolução de XP [P]: pausa o combate e abre os cards para aplicar XP disponível."
	actions_column.add_child(shop_button)
	wave_mode_button = make_button("", toggle_wave_mode)
	wave_mode_button.name = "WaveMode"
	wave_mode_button.expand_icon = true
	wave_mode_button.tooltip_text = "Farmar repete a wave concluída; Progredir segue para a próxima."
	actions_column.add_child(wave_mode_button)
	debug_button = Button.new()
	debug_button.text = "F1"
	debug_button.name = "DebugButton"
	debug_button.position = Vector2(902, 14)
	debug_button.size = Vector2(44, 36)
	debug_button.process_mode = Node.PROCESS_MODE_ALWAYS
	debug_button.tooltip_text = "Abrir / fechar ferramentas de teste [F1]"
	hud_root.add_child(debug_button)

	# E/Q mantêm rótulo e cor fixos; ícone, cargas e duração indicam o estado.
	essence_counter = make_panel("Collect", Vector2(14, 470), Vector2(214, 58), UITheme.CYAN, 5)
	essence_counter.tooltip_text = "E coleta um cristal ao alcance do Avatar. Cada cristal vale 1 carga do bônus; não é XP."
	var collect_column := make_column(essence_counter, 1)
	collect_button = make_button("E — Coletar", collect_nearby_essence)
	collect_button.name = "CollectButton"
	collect_button.tooltip_text = essence_counter.tooltip_text
	style_fixed_shortcut(collect_button, UITheme.CYAN)
	collect_button.custom_minimum_size.y = 26
	collect_column.add_child(collect_button)
	var collect_state := HBoxContainer.new()
	collect_state.alignment = BoxContainer.ALIGNMENT_CENTER
	collect_column.add_child(collect_state)
	collect_state.add_child(make_hud_icon(ESSENCE_ICON, 14))
	interaction_label = make_label("", 11, UITheme.MUTED)
	collect_state.add_child(interaction_label)

	bonus_indicator = make_panel("Bonus", Vector2(732, 470), Vector2(214, 58), UITheme.GOLD, 5)
	bonus_indicator.tooltip_text = "3 coletas com E = 3 cargas. Q consome 3 cargas e dobra o dano por 5 segundos."
	var bonus_column := make_column(bonus_indicator, 1)
	bonus_button = make_button("Q — Bônus", activate_bonus)
	bonus_button.name = "BonusButton"
	bonus_button.tooltip_text = bonus_indicator.tooltip_text
	style_fixed_shortcut(bonus_button, UITheme.GOLD)
	bonus_button.custom_minimum_size.y = 26
	bonus_column.add_child(bonus_button)
	var bonus_state := HBoxContainer.new()
	bonus_state.alignment = BoxContainer.ALIGNMENT_CENTER
	bonus_state.add_theme_constant_override("separation", 5)
	bonus_column.add_child(bonus_state)
	for index in BONUS_COST:
		var charge := ProgressBar.new()
		charge.name = "Charge%d" % (index + 1)
		charge.custom_minimum_size.x = 20
		charge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		charge.max_value = 1
		UITheme.style_bar(charge, UITheme.GOLD, 6)
		bonus_state.add_child(charge)
		bonus_charge_bars.append(charge)
	bonus_duration_bar = ProgressBar.new()
	bonus_duration_bar.custom_minimum_size.x = 70
	bonus_duration_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bonus_duration_bar.max_value = BONUS_DURATION
	UITheme.style_bar(bonus_duration_bar, UITheme.GOLD, 6)
	bonus_state.add_child(bonus_duration_bar)
	bonus_label = make_label("", 11, UITheme.MUTED)
	bonus_state.add_child(bonus_label)
	essence_label = bonus_label

	element_bar = make_panel("Elements", Vector2(240, 470), Vector2(480, 58), Color("#527886"), 4)
	element_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var elements := ["Fogo", "Agua", "Terra", "Ar"]
	for index in elements.size():
		element_buttons.append(create_element_button(canvas, str(index + 1), elements[index], Vector2(246 + index * 118, 476)))
	element_label = make_label("Automático", 12, UITheme.MUTED)
	element_label.position = Vector2(360, 445)
	element_label.size = Vector2(240, 22)
	element_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	element_label.mouse_filter = Control.MOUSE_FILTER_PASS
	element_label.tooltip_text = "O Avatar ataca sozinho. Escolha o elemento pelos ícones ou pelas teclas 1–4."
	element_label.add_theme_color_override("font_outline_color", UITheme.INK)
	element_label.add_theme_constant_override("outline_size", 4)
	hud_root.add_child(element_label)
	cooldown_label = make_label("", 12, UITheme.MUTED)
	cooldown_label.position = Vector2(14, 204)
	hud_root.add_child(cooldown_label)
	cooldown_label.visible = false
	stats_label = make_label("", 12)
	stats_label.visible = false
	hud_root.add_child(stats_label)
	advantage_label = make_label(get_advantage_text(), 12, UITheme.MUTED)
	advantage_label.visible = false
	hud_root.add_child(advantage_label)

	farm_hint_panel = make_panel("FarmHint", Vector2(14, 130), Vector2(932, 66), UITheme.GOLD, 10)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 12)
	farm_hint_panel.add_child(hint_row)
	farm_hint_label = make_label("", 13)
	farm_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	farm_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_row.add_child(farm_hint_label)
	farm_hint_button = make_button("Voltar e farmar", follow_farm_hint)
	farm_hint_button.custom_minimum_size.x = 152
	hint_row.add_child(farm_hint_button)
	var dismiss := make_button("×", dismiss_farm_hint)
	dismiss.tooltip_text = "Dispensar dica"
	hint_row.add_child(dismiss)
	farm_hint_panel.visible = false

	level_up_label = make_label("", 20, UITheme.GOLD)
	level_up_label.position = Vector2(240, 292)
	level_up_label.size = Vector2(650, 32)
	level_up_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_up_label.add_theme_color_override("font_outline_color", UITheme.INK)
	level_up_label.add_theme_constant_override("outline_size", 5)
	level_up_label.visible = false
	hud_root.add_child(level_up_label)

	modal_shade = ColorRect.new()
	modal_shade.name = "ModalShade"
	modal_shade.size = Vector2(960, 540)
	modal_shade.color = Color(0.02, 0.06, 0.1, 0.7)
	modal_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_shade.process_mode = Node.PROCESS_MODE_ALWAYS
	canvas.add_child(modal_shade)
	defeat_overlay = PanelContainer.new()
	defeat_overlay.name = "CampaignMenu"
	defeat_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	defeat_overlay.theme = hud_root.theme
	defeat_overlay.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.PANEL, UITheme.GOLD, 22))
	canvas.add_child(defeat_overlay)
	var defeat_column := make_column(defeat_overlay, 8)
	defeat_label = make_label("", 26, UITheme.GOLD)
	defeat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	defeat_column.add_child(defeat_label)
	overlay_art = TextureRect.new()
	overlay_art.texture = MENU_ART
	overlay_art.custom_minimum_size = Vector2(320, 110)
	overlay_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	defeat_column.add_child(overlay_art)
	overlay_scroll = ScrollContainer.new()
	overlay_scroll.custom_minimum_size.y = 100
	overlay_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defeat_column.add_child(overlay_scroll)
	overlay_message = make_label("", 14)
	overlay_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_scroll.add_child(overlay_message)
	overlay_stats = make_label("", 12, UITheme.MUTED)
	overlay_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	defeat_column.add_child(overlay_stats)
	var overlay_navigation := HBoxContainer.new()
	overlay_navigation.add_theme_constant_override("separation", 6)
	defeat_column.add_child(overlay_navigation)
	overlay_previous_button = make_button("<", navigate_wave.bind(-1))
	overlay_previous_button.tooltip_text = "Wave anterior"
	overlay_navigation.add_child(overlay_previous_button)
	overlay_wave_label = make_label("", 12)
	overlay_wave_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_navigation.add_child(overlay_wave_label)
	overlay_next_button = make_button(">", navigate_wave.bind(1))
	overlay_next_button.tooltip_text = "Próxima wave desbloqueada"
	overlay_navigation.add_child(overlay_next_button)
	overlay_button = make_button("", handle_overlay_action)
	defeat_column.add_child(overlay_button)
	overlay_secondary_button = make_button("", handle_secondary_overlay_action)
	defeat_column.add_child(overlay_secondary_button)
	overlay_evolution_button = make_button("P  Evolução de XP", open_shop)
	overlay_evolution_button.icon = LEVEL_ICON
	defeat_column.add_child(overlay_evolution_button)
	defeat_overlay.visible = false
	transition_rect = ColorRect.new()
	transition_rect.position = Vector2.ZERO
	transition_rect.size = Vector2(960, 540)
	transition_rect.color = Color(0.02, 0.04, 0.06, 0.0)
	transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_rect.z_index = 100
	canvas.add_child(transition_rect)

func make_panel(node_name: String, at: Vector2, dimensions: Vector2, accent: Color, padding := 12) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.position = at
	panel.size = dimensions
	panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.PANEL, accent, padding))
	hud_root.add_child(panel)
	return panel

func make_column(parent: Node, separation := 4) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	parent.add_child(column)
	return column

func make_label(text: String, font_size := 14, color := UITheme.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func make_hud_icon(texture: Texture2D, dimensions: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(dimensions, dimensions)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func make_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.pressed.connect(callback)
	return button

func style_fixed_shortcut(button: Button, color: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		button.add_theme_color_override(state, color)
	button.add_theme_font_size_override("font_size", 14)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := UITheme.panel_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0)
		style.shadow_size = 0
		button.add_theme_stylebox_override(state, style)

func configure_overlay(dimensions: Vector2) -> void:
	overlay_target_size = dimensions
	defeat_overlay.custom_minimum_size = dimensions
	defeat_overlay.size = dimensions
	defeat_overlay.position = (Vector2(960, 540) - dimensions) / 2.0
	defeat_overlay.visible = true
	modal_shade.visible = true
	modal_shade.move_to_front()
	defeat_overlay.move_to_front()
	call_deferred("settle_overlay_layout")

# Textos com autowrap precisam de dois passes dos Containers antes de encolher.
func settle_overlay_layout(passes_left := 2) -> void:
	if passes_left > 0:
		# Callable ligada ao nó é desconectada automaticamente se a cena sair.
		var next_pass := settle_overlay_layout.bind(passes_left - 1)
		if not get_tree().process_frame.is_connected(next_pass):
			get_tree().process_frame.connect(next_pass, CONNECT_ONE_SHOT)
		return
	defeat_overlay.size = overlay_target_size
	defeat_overlay.position = (Vector2(960, 540) - defeat_overlay.size) / 2.0

func create_element_button(_canvas: CanvasLayer, label: String, element: String, button_position: Vector2) -> Button:
	var button := Button.new()
	button.name = "Element" + element
	button.text = label
	button.icon = ELEMENT_TEXTURES[element]
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 24)
	button.add_theme_font_size_override("font_size", 12)
	button.position = button_position
	button.size = Vector2(112, 46)
	button.pivot_offset = button.size / 2.0
	button.tooltip_text = display_element(element)
	button.pressed.connect(select_element.bind(element))
	hud_root.add_child(button)
	return button

func update_health(current: int, maximum: int) -> void:
	if is_instance_valid(health_bar):
		health_bar.max_value = maximum
		health_bar.value = current
		health_label.text = "%d / %d" % [current, maximum]
		if campaign_started and not is_resetting_wave and current < last_health:
			damage_samples.append(Vector2(wave_elapsed, last_health - current))
		last_health = current

func update_hud() -> void:
	if not is_instance_valid(health_bar):
		return
	progress_panel.visible = is_hud_feature_visible("progresso")
	wave_panel.visible = progress_panel.visible
	shop_button.visible = is_hud_feature_visible("loja")
	upgrade_hint_label.visible = shop_button.visible
	# A recuperação pode levar ao farm antes da Wave 4; mantenha uma saída visível.
	wave_mode_button.visible = is_hud_feature_visible("modo") or farm_current_wave
	actions_panel.visible = shop_button.visible or wave_mode_button.visible
	previous_wave_button.visible = is_hud_feature_visible("fases")
	next_wave_button.visible = previous_wave_button.visible
	essence_counter.visible = is_hud_feature_visible("essencias")
	bonus_indicator.visible = essence_counter.visible
	element_label.visible = campaign_started
	update_health(player.health, player.max_health)
	level_label.text = "Nv. %s" % ("MÁX" if player.is_max_level() else str(player.level))
	if player.is_max_level():
		xp_detail_label.text = "Máx."
		xp_detail_label.tooltip_text = "Domínio completo · +%d%% de dano" % roundi((player.max_level_damage_multiplier - 1.0) * 100.0)
		xp_bar.min_value = 0
		xp_bar.max_value = 1
		xp_bar.value = 1
	else:
		xp_detail_label.text = "%d / %d" % [player.xp, player.get_next_level_xp()]
		xp_detail_label.tooltip_text = "XP de nível permanente · próximo nível: %d" % (player.level + 1)
		xp_bar.min_value = player.get_level_start_xp()
		xp_bar.max_value = player.get_next_level_xp()
		xp_bar.value = player.xp
	element_xp_icon.texture = ELEMENT_TEXTURES[player.selected_element]
	element_xp_label.text = "%d XP" % player.get_element_xp(player.selected_element)
	element_xp_label.tooltip_text = "XP disponível de %s para evoluir os cards. Saldo de todos os elementos: %d XP." % [display_element(player.selected_element), player.get_total_element_xp()]
	update_upgrade_hint()
	var shown_wave := current_wave if campaign_started else selected_start_wave
	var shown_total := get_wave_total(shown_wave)
	wave_label.text = "Wave %02d" % (shown_wave + 1)
	region_label.text = REGION_NAMES[posmod(shown_wave, REGION_NAMES.size())]
	wave_progress.max_value = maxi(1, shown_total)
	wave_progress.value = wave_defeated_count
	navigation_label.text = "%d / %d" % [wave_defeated_count, shown_total]
	wave_panel.tooltip_text = "Eliminações nesta tentativa. Conclua a wave para liberar a próxima.\n%d contato(s) sem XP." % wave_escaped_count
	shop_button.disabled = not campaign_started
	wave_mode_button.text = "Farmar" if farm_current_wave else "Progredir"
	wave_mode_button.icon = CYCLE_ICON if farm_current_wave else WAVE_ICON
	if farm_current_wave and not is_hud_feature_visible("modo"):
		wave_mode_button.text = "Retomar avanço"
		wave_mode_button.icon = WAVE_ICON
		wave_mode_button.tooltip_text = "Sair do farm: avance automaticamente quando concluir esta wave."
	else:
		wave_mode_button.tooltip_text = "Farmar repete a wave concluída; Progredir segue para a próxima."
	wave_mode_button.disabled = not campaign_started or game_over
	var nearby := has_nearby_essence()
	collect_button.disabled = not campaign_started or game_over or not nearby
	interaction_label.text = "Ao alcance" if nearby else "—"
	bonus_button.disabled = not campaign_started or game_over or essence_count < BONUS_COST or player.damage_bonus
	for index in bonus_charge_bars.size():
		bonus_charge_bars[index].visible = not player.damage_bonus
		bonus_charge_bars[index].value = 1 if essence_count > index else 0
	bonus_duration_bar.visible = player.damage_bonus
	bonus_duration_bar.value = bonus_timer
	if player.damage_bonus:
		bonus_label.text = "×2 · %.1f s" % bonus_timer
	else:
		bonus_label.text = "%d / %d" % [essence_count, BONUS_COST]
	if essence_count != last_essence_count:
		last_essence_count = essence_count
		animate_essence_feedback()
	if player.damage_bonus and not last_bonus_active:
		animate_bonus_feedback()
	last_bonus_active = player.damage_bonus
	var elements := ["Fogo", "Agua", "Terra", "Ar"]
	var roles := ["dano e evoluções em área", "lentidão", "atordoamento", "rapidez e empurrão"]
	for index in element_buttons.size():
		var element: String = elements[index]
		var button := element_buttons[index]
		var unlocked: bool = player.is_element_unlocked(element)
		button.visible = campaign_started and (unlocked or not is_tutorial_active())
		button.text = "%d %s" % [index + 1, display_element(element)] if unlocked else "%s · Nv%d" % [display_element(element), player.get_element_unlock_level(element)]
		button.disabled = not unlocked or not campaign_started or game_over
		button.tooltip_text = "%s: %s. Vantagem contra %s." % [display_element(element), roles[index], display_element(str(player.element_advantages.get(element, "—")))]
		var selected: bool = player.selected_element == element
		if not button.has_meta("selected") or bool(button.get_meta("selected")) != selected:
			button.set_meta("selected", selected)
			button.add_theme_stylebox_override("normal", UITheme.panel_style(Color("#304a52") if selected else Color("#1b3446"), get_element_color(element) if selected else Color("#385c6b"), 6))
	if player.selected_element != last_selected_element:
		last_selected_element = player.selected_element
		animate_selection_feedback()
	layout_element_buttons()
	refresh_wave_navigation()
	farm_hint_panel.visible = farm_hint_remaining > 0.0 and campaign_started and not game_over and not is_shop_open() and not tutorial_panel.is_showing()

func layout_element_buttons() -> void:
	var visible_count := 0
	for button in element_buttons:
		if button.visible:
			visible_count += 1
	element_bar.visible = visible_count > 0
	element_bar.size.x = visible_count * 118 + 8
	element_bar.position.x = (960.0 - element_bar.size.x) / 2.0
	var index := 0
	for button in element_buttons:
		if button.visible:
			button.position.x = element_bar.position.x + 6 + index * 118
			index += 1

func update_upgrade_hint() -> void:
	var cheapest_id := ""
	var cheapest_cost := 2147483647
	for id in UpgradeCatalog.get_for_element(player.selected_element):
		var cost: int = player.get_upgrade_cost(id)
		if cost > 0 and cost < cheapest_cost:
			cheapest_id = id
			cheapest_cost = cost
	if cheapest_id.is_empty():
		upgrade_hint_label.text = "✓"
		upgrade_hint_label.tooltip_text = "Elemento evoluído. Confira os cards Gerais em Evolução de XP [P]."
	else:
		var available: int = player.get_element_xp(player.selected_element)
		upgrade_hint_label.text = "↑ %d XP" % cheapest_cost
		upgrade_hint_label.tooltip_text = "%s: %d XP de %s. %s" % [UpgradeCatalog.get_upgrade_name(cheapest_id), cheapest_cost, display_element(player.selected_element), "Disponível em Evolução de XP [P]." if available >= cheapest_cost else "Acumule XP deste elemento para evoluir."]
		upgrade_hint_label.add_theme_color_override("font_color", UITheme.GOLD if available >= cheapest_cost else UITheme.MUTED)

func display_element(element: String) -> String:
	return element.replace("Agua", "Água")

func update_difficulty_hint(delta: float) -> void:
	farm_hint_remaining = maxf(0.0, farm_hint_remaining - delta)
	farm_hint_cooldown_remaining = maxf(0.0, farm_hint_cooldown_remaining - delta)
	while not damage_samples.is_empty() and wave_elapsed - damage_samples[0].x > farm_hint_damage_window:
		damage_samples.pop_front()
	if farm_hint_cooldown_remaining > 0.0 or farm_hint_remaining > 0.0 or wave_elapsed < 8.0:
		return
	var recent_damage := 0.0
	for sample in damage_samples:
		recent_damage += sample.y
	if recent_damage >= player.max_health * farm_hint_damage_ratio:
		show_farm_hint("vida")
	elif wave_elapsed >= 20.0 and time_since_kill >= farm_hint_stall_seconds and has_active_enemies("wave_enemies"):
		show_farm_hint("tempo")

func show_farm_hint(reason: String) -> void:
	if farm_hint_cooldown_remaining > 0.0:
		return
	var prefix := "Esta wave está exigindo mais evolução."
	match reason:
		"derrotas": prefix = "Duas tentativas difíceis? Seu XP está preservado."
		"vida": prefix = "Sua vida caiu rápido nesta wave."
		"tempo": prefix = "Poucas eliminações nesta tentativa."
	farm_hint_button.visible = current_wave > 0 or is_hud_feature_visible("loja")
	if current_wave > 0:
		var resources := "XP e essências" if is_hud_feature_visible("essencias") else "XP"
		farm_hint_label.text = "%s Volte à Wave %d para farmar %s." % [prefix, current_wave, resources]
		farm_hint_button.text = "< Voltar e farmar"
	elif not is_hud_feature_visible("loja"):
		farm_hint_label.text = "%s Seu XP fica salvo para a próxima tentativa." % prefix
	else:
		farm_hint_label.text = "%s Evolua com P; seu XP fica salvo ao tentar novamente." % prefix
		farm_hint_button.text = "Evoluir com XP"
	farm_hint_remaining = 14.0
	farm_hint_cooldown_remaining = maxf(1.0, farm_hint_cooldown)

func follow_farm_hint() -> void:
	if current_wave > 0:
		navigate_wave(-1)
	else:
		open_shop()
	dismiss_farm_hint()

func dismiss_farm_hint() -> void:
	farm_hint_remaining = 0.0
	farm_hint_panel.visible = false

func animate_selection_feedback() -> void:
	if selection_tween and selection_tween.is_valid():
		selection_tween.kill()
	var element_index := ["Fogo", "Agua", "Terra", "Ar"].find(player.selected_element)
	if element_index < 0 or element_index >= element_buttons.size():
		return
	var selected_button := element_buttons[element_index]
	selection_tween = selected_button.create_tween()
	selection_tween.tween_property(selected_button, "scale", Vector2(1.04, 1.04), 0.1)
	selection_tween.tween_property(selected_button, "scale", Vector2.ONE, 0.16)

func get_interaction_hint() -> String:
	return "E — Coletar   |   Q — Bônus"

func has_nearby_essence() -> bool:
	for essence in get_tree().get_nodes_in_group("essences"):
		if is_instance_valid(essence) and not essence.is_queued_for_deletion() and not essence.collected and player.global_position.distance_to(essence.global_position) <= ESSENCE_RANGE:
			return true
	return false

func animate_essence_feedback() -> void:
	if essence_tween and essence_tween.is_valid():
		essence_tween.kill()
	essence_counter.scale = Vector2.ONE
	essence_tween = essence_counter.create_tween()
	essence_tween.tween_property(essence_counter, "scale", Vector2(1.025, 1.025), 0.1)
	essence_tween.tween_property(essence_counter, "scale", Vector2.ONE, 0.16)

func animate_bonus_feedback() -> void:
	bonus_indicator.scale = Vector2.ONE
	var tween := bonus_indicator.create_tween()
	tween.tween_property(bonus_indicator, "scale", Vector2(1.08, 1.08), 0.12)
	tween.tween_property(bonus_indicator, "scale", Vector2.ONE, 0.18)

func get_advantage_text() -> String:
	var parts := PackedStringArray()
	for attacker in player.element_advantages:
		var defenders: String = player.element_advantages[attacker]
		parts.append("%s > %s" % [attacker, defenders.replace(" ", "").replace(",", ", ")])
	var bonus_min := roundi((player.advantage_multiplier_min - 1.0) * 100.0)
	var bonus_max := roundi((player.advantage_multiplier_max - 1.0) * 100.0)
	return "Vantagem +%d-%d%%: %s" % [bonus_min, bonus_max, " | ".join(parts)]

func get_element_color(element: String) -> Color:
	match element:
		"Fogo": return Color("#ef654f")
		"Agua": return Color("#4bbbd8")
		"Terra": return Color("#c8925f")
		"Ar": return Color("#a6dfe8")
	return Color("#f3c969")

func update_debug() -> void:
	if is_instance_valid(debug_panel):
		var state := "derrota" if game_over else ("pausado" if get_tree().paused else "em andamento")
		var cycle := floori(float(current_wave) / REGION_NAMES.size()) + 1
		var progress_text := "Fase %d/5 | Ciclo %d | Vida inimigo %d" % [posmod(current_wave, REGION_NAMES.size()) + 1, cycle, get_enemy_max_health()]
		debug_panel.update_display(state, speeds[speed_index], get_tree().paused, progress_text)

func _draw() -> void:
	for x in range(-80, 1040, 80):
		var belt_x := x - belt_offset
		draw_line(Vector2(belt_x, 458), Vector2(belt_x + 42, 500), Color("#53746b"), 5.0)
		draw_line(Vector2(belt_x + 42, 500), Vector2(belt_x + 80, 458), Color("#53746b"), 5.0)
	draw_line(Vector2(0, 456), Vector2(960, 456), Color("#f3c969"), 3.0)
