extends Node2D

signal health_changed(current: int, maximum: int)
signal died
signal xp_changed(xp: int, level: int)
signal leveled_up(level: int, unlocked_element: String)
# Um evento por transacao: nivel, XP disponivel e melhorias ja estao consistentes.
signal progression_changed

const UpgradeCatalog := preload("res://scripts/upgrade_catalog.gd")
const ELEMENT_COLORS := {"Fogo": Color("#ef654f"), "Agua": Color("#4bbbd8"), "Terra": Color("#c8925f"), "Ar": Color("#a6dfe8")}

@export var max_health := 100
@export var attack_range := 330.0
@export var fire_range := 330.0
@export var water_range := 310.0
@export var earth_range := 290.0
@export var air_range := 350.0
@export var fire_damage := 28
@export var fire_cooldown := 1.8
@export var air_damage := 12
@export var air_cooldown := 0.65
@export var water_damage := 18
@export var water_cooldown := 1.15
@export var earth_damage := 34
@export var earth_cooldown := 2.4
@export var level_xp_thresholds: Array[int] = [100, 200, 300, 400]
@export var element_unlock_levels: Dictionary[String, int] = {"Fogo": 1, "Agua": 2, "Terra": 3, "Ar": 4}
@export var max_level_damage_multiplier := 1.25
@export var water_slow_factor := 0.45
@export var water_slow_duration := 2.0
@export var earth_stun_duration := 1.0
# A recarga tambem escala esta distancia: Ar controla sem manter a horda
# recuando indefinidamente mesmo com a evolucao geral de recarga no maximo.
@export var air_push_distance := 18.0
# Atacante -> elementos de inimigo que ele vence (separados por virgula). Sem vantagem o dano e normal.
@export var element_advantages: Dictionary[String, String] = {"Agua": "Fogo,Terra", "Fogo": "Ar", "Ar": "Agua", "Terra": "Fogo"}
@export var advantage_multiplier_min := 1.25
@export var advantage_multiplier_max := 1.5

var health := 100
var xp := 0
var level := 1
var selected_element := "Fogo"
var fire_timer := 0.0
var air_timer := 0.0
var water_timer := 0.0
var earth_timer := 0.0
# Cadencia do ultimo ataque: alternar elementos nao pode cancelar a recarga.
var action_timer := 0.0
var damage_bonus := false
var element_xp: Dictionary[String, int] = {"Fogo": 0, "Agua": 0, "Terra": 0, "Ar": 0}
var upgrade_levels: Dictionary[String, int] = {}
@onready var sprite: Sprite2D = $Sprite
@onready var health_bar: ProgressBar = $HealthBar
@onready var leg_left: Line2D = $LegLeft
@onready var leg_right: Line2D = $LegRight
var base_sprite_scale := Vector2.ONE
var base_sprite_position := Vector2.ZERO
var attack_tween: Tween
var damage_tween: Tween
var walk_phase := 0.0
var attack_active := false
var damage_active := false
var dead := false

func _ready() -> void:
	max_health = maxi(1, max_health)
	health = max_health
	base_sprite_scale = sprite.scale
	base_sprite_position = sprite.position
	setup_health_bar()
	update_health_bar()
	queue_redraw()

func _process(delta: float) -> void:
	action_timer = maxf(0.0, action_timer - delta)
	fire_timer = maxf(0.0, fire_timer - delta)
	air_timer = maxf(0.0, air_timer - delta)
	water_timer = maxf(0.0, water_timer - delta)
	earth_timer = maxf(0.0, earth_timer - delta)
	if not attack_active and not damage_active and not dead:
		walk_phase = fmod(walk_phase + delta * 8.0, TAU)
		var stride := sin(walk_phase)
		sprite.position = base_sprite_position + Vector2(0, absf(stride) * 1.2)
		sprite.rotation = stride * 0.018
		leg_left.rotation = stride * 0.22
		leg_right.rotation = -stride * 0.22

func select_element(element: String) -> void:
	if element == "Fogo" or element == "Agua" or element == "Terra" or element == "Ar":
		if not is_element_unlocked(element):
			return
		selected_element = element
		queue_redraw()

func get_max_level() -> int:
	return level_xp_thresholds.size() + 1

func is_max_level() -> bool:
	return level >= get_max_level()

func get_level_start_xp() -> int:
	return 0 if level <= 1 else level_xp_thresholds[level - 2]

func get_next_level_xp() -> int:
	return get_level_start_xp() if is_max_level() else level_xp_thresholds[level - 1]

func get_element_unlock_level(element: String) -> int:
	return element_unlock_levels.get(element, 1)

func is_element_unlocked(element: String) -> bool:
	return element_unlock_levels.has(element) and level >= get_element_unlock_level(element)

func get_element_unlocked_at(target_level: int) -> String:
	for element in element_unlock_levels:
		if element_unlock_levels[element] == target_level:
			return element
	return ""

# O XP de nivel e acumulado, nunca gasto; o XP elemental financia a evolucao.
# Ambos sao creditados ANTES de emitir sinais para HUD, tutorial e salvamento.
func grant_experience(element: String, amount: int) -> void:
	if amount <= 0:
		return
	if element_xp.has(element):
		element_xp[element] += amount
	var gained_levels := apply_level_xp(amount)
	notify_progression_changed(gained_levels)

func add_xp(amount: int) -> int:
	if is_max_level() or amount <= 0:
		return 0
	var previous_xp := xp
	var gained_levels := apply_level_xp(amount)
	notify_progression_changed(gained_levels)
	return xp - previous_xp

func apply_level_xp(amount: int) -> Array[int]:
	var gained_levels: Array[int] = []
	if amount <= 0 or is_max_level():
		return gained_levels
	var maximum_xp: int = level_xp_thresholds.back() if not level_xp_thresholds.is_empty() else 0
	xp = mini(xp + amount, maximum_xp)
	while not is_max_level() and xp >= get_next_level_xp():
		level += 1
		gained_levels.append(level)
	return gained_levels

func notify_progression_changed(gained_levels: Array[int]) -> void:
	xp_changed.emit(xp, level)
	for gained_level in gained_levels:
		leveled_up.emit(gained_level, get_element_unlocked_at(gained_level))
	progression_changed.emit()

func add_element_xp(element: String, amount: int) -> void:
	if element_xp.has(element) and amount > 0:
		element_xp[element] += amount
		progression_changed.emit()

# Normaliza saves antigos: o nivel sempre corresponde ao XP acumulado.
# Nao emite sinais enquanto o Main ainda esta construindo a interface.
func normalize_progress() -> void:
	var maximum_xp: int = level_xp_thresholds.back() if not level_xp_thresholds.is_empty() else 0
	xp = clampi(xp, 0, maximum_xp)
	level = 1
	while not is_max_level() and xp >= get_next_level_xp():
		level += 1
	for element in element_xp:
		element_xp[element] = maxi(0, element_xp[element])
	for id in upgrade_levels.keys():
		if not UpgradeCatalog.UPGRADES.has(id):
			upgrade_levels.erase(id)
		else:
			upgrade_levels[id] = clampi(upgrade_levels[id], 0, UpgradeCatalog.MAX_LEVEL)
	if not is_element_unlocked(selected_element):
		selected_element = "Fogo"

func get_element_xp(element: String) -> int:
	return element_xp.get(element, 0)

func get_total_element_xp() -> int:
	var total := 0
	for element in element_xp:
		total += element_xp[element]
	return total

func get_upgrade_level(id: String) -> int:
	return upgrade_levels.get(id, 0)

func get_upgrade_number(id: String, key: String) -> float:
	return float(UpgradeCatalog.get_value(id, key, get_upgrade_level(id), 0))

func get_upgrade_percent(id: String, key: String) -> float:
	return get_upgrade_number(id, key) / 100.0

func get_upgrade_cost(id: String) -> int:
	return UpgradeCatalog.get_cost(id, get_upgrade_level(id) + 1)

func get_upgrade_funds(id: String) -> int:
	var element := UpgradeCatalog.get_element(id)
	return get_total_element_xp() if element == UpgradeCatalog.GENERAL else get_element_xp(element)

func is_upgrade_unlocked(id: String) -> bool:
	var element := UpgradeCatalog.get_element(id)
	return element == UpgradeCatalog.GENERAL or (element != "" and is_element_unlocked(element))

func can_purchase(id: String) -> bool:
	var cost := get_upgrade_cost(id)
	return cost > 0 and is_upgrade_unlocked(id) and get_upgrade_funds(id) >= cost

func has_affordable_upgrade() -> bool:
	for id in UpgradeCatalog.UPGRADES:
		if can_purchase(id):
			return true
	return false

func purchase(id: String) -> bool:
	if not can_purchase(id):
		return false
	var cost := get_upgrade_cost(id)
	var element := UpgradeCatalog.get_element(id)
	if element == UpgradeCatalog.GENERAL:
		spend_pooled_element_xp(cost)
	else:
		element_xp[element] -= cost
	upgrade_levels[id] = get_upgrade_level(id) + 1
	progression_changed.emit()
	return true

# Melhorias gerais: desconta primeiro do elemento com mais XP.
func spend_pooled_element_xp(amount: int) -> void:
	var remaining := amount
	while remaining > 0:
		var richest := ""
		for element in element_xp:
			if element_xp[element] > 0 and (richest == "" or element_xp[element] > element_xp[richest]):
				richest = element
		if richest == "":
			return
		var spent := mini(remaining, element_xp[richest])
		element_xp[richest] -= spent
		remaining -= spent

func get_projectile_count() -> int:
	if selected_element != "Fogo":
		return 1
	return maxi(1, roundi(get_upgrade_number("fogo_multiplo", "projectiles")))

func get_damage_taken_multiplier(enemy: Node2D, source_element := "") -> float:
	var multiplier := 1.0
	if enemy.has_any_status():
		multiplier += get_upgrade_percent("geral_ressonancia", "bonus_pct")
	if enemy.is_stunned():
		multiplier += get_upgrade_percent("terra_rachadura", "bonus_pct")
	return multiplier * roll_element_multiplier(source_element, enemy.element)

func has_element_advantage(attacker: String, defender: String) -> bool:
	for element_name in element_advantages.get(attacker, "").split(","):
		if element_name.strip_edges() == defender:
			return true
	return false

# Sorteado a cada instancia de dano (inclusive ticks de queimadura e afogamento).
func roll_element_multiplier(attacker: String, defender: String) -> float:
	if not has_element_advantage(attacker, defender):
		return 1.0
	return randf_range(advantage_multiplier_min, maxf(advantage_multiplier_min, advantage_multiplier_max))

func reset_progress() -> void:
	xp = 0
	level = 1
	for element in element_xp:
		element_xp[element] = 0
	upgrade_levels.clear()
	if not is_element_unlocked(selected_element):
		selected_element = "Fogo"
	xp_changed.emit(xp, level)
	progression_changed.emit()
	queue_redraw()

func is_attack_ready() -> bool:
	return not dead and health > 0 and get_cooldown_remaining(selected_element) <= 0.0

func get_attack_damage() -> int:
	var damage := fire_damage
	match selected_element:
		"Agua": damage = water_damage
		"Terra": damage = earth_damage
		"Ar": damage = air_damage
	if is_max_level():
		damage = roundi(damage * max_level_damage_multiplier)
	return damage * 2 if damage_bonus else damage

func get_attack_range() -> float:
	var base_range := fire_range
	match selected_element:
		"Agua": base_range = water_range
		"Terra": base_range = earth_range
		"Ar": base_range = air_range
	return base_range * (1.0 + get_upgrade_percent("geral_alcance", "range_pct"))

func get_cooldown_multiplier() -> float:
	return clampf(1.0 - get_upgrade_percent("geral_recarga", "cooldown_pct"), 0.1, 1.0)

func get_air_push_distance() -> float:
	return maxf(0.0, air_push_distance) * get_cooldown_multiplier()

func register_attack() -> void:
	if not is_attack_ready():
		return
	var cooldown_multiplier := get_cooldown_multiplier()
	var base_cooldown := fire_cooldown
	match selected_element:
		"Agua": base_cooldown = water_cooldown
		"Terra": base_cooldown = earth_cooldown
		"Ar": base_cooldown = air_cooldown
	action_timer = maxf(0.1, base_cooldown * cooldown_multiplier)
	match selected_element:
		"Fogo": fire_timer = action_timer
		"Agua": water_timer = action_timer
		"Terra": earth_timer = action_timer
		"Ar": air_timer = action_timer
	play_attack_feedback()

func get_cooldown_remaining(element: String) -> float:
	var element_timer := fire_timer
	match element:
		"Agua": element_timer = water_timer
		"Terra": element_timer = earth_timer
		"Ar": element_timer = air_timer
	return maxf(action_timer, element_timer)

func take_damage(amount: int) -> void:
	if dead or health <= 0 or amount <= 0:
		return
	health = maxi(0, health - amount)
	play_damage_feedback()
	update_health_bar()
	health_changed.emit(health, max_health)
	queue_redraw()
	if health == 0:
		dead = true
		set_process(false)
		if damage_tween and damage_tween.is_valid():
			damage_tween.kill()
		damage_active = false
		sprite.position = base_sprite_position
		sprite.rotation = 0.0
		died.emit()

func play_attack_feedback() -> void:
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	sprite.modulate = Color.WHITE
	if attack_tween and attack_tween.is_valid():
		attack_tween.kill()
	attack_active = true
	damage_active = false
	sprite.scale = base_sprite_scale
	sprite.position = base_sprite_position
	var tilt := -0.06 if selected_element == "Ar" else 0.06
	attack_tween = create_tween()
	attack_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	attack_tween.tween_property(sprite, "scale", base_sprite_scale * 1.08, 0.07)
	attack_tween.parallel().tween_property(sprite, "rotation", tilt, 0.07)
	attack_tween.parallel().tween_property(sprite, "position", base_sprite_position + Vector2(4, -1), 0.07)
	attack_tween.set_ease(Tween.EASE_IN)
	attack_tween.tween_property(sprite, "scale", base_sprite_scale, 0.12)
	attack_tween.parallel().tween_property(sprite, "rotation", 0.0, 0.12)
	attack_tween.parallel().tween_property(sprite, "position", base_sprite_position, 0.12)
	attack_tween.tween_callback(finish_attack_feedback)

func finish_attack_feedback() -> void:
	attack_active = false
	sprite.position = base_sprite_position
	sprite.rotation = 0.0

func play_damage_feedback() -> void:
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	if attack_tween and attack_tween.is_valid():
		attack_tween.kill()
	attack_active = false
	damage_active = true
	sprite.modulate = Color("#ff9b8f")
	sprite.position = base_sprite_position
	damage_tween = create_tween()
	damage_tween.set_parallel()
	damage_tween.tween_property(sprite, "position", base_sprite_position + Vector2(-4, 0), 0.06)
	damage_tween.tween_property(sprite, "rotation", -0.08, 0.06)
	damage_tween.set_parallel(false)
	damage_tween.tween_property(sprite, "modulate", Color.WHITE, 0.16)
	damage_tween.parallel().tween_property(sprite, "position", base_sprite_position, 0.16)
	damage_tween.parallel().tween_property(sprite, "rotation", 0.0, 0.16)
	damage_tween.tween_callback(finish_damage_feedback)

func finish_damage_feedback() -> void:
	damage_active = false
	sprite.position = base_sprite_position
	sprite.rotation = 0.0

func setup_health_bar() -> void:
	health_bar.max_value = max_health
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#17242b")
	background.corner_radius_top_left = 3
	background.corner_radius_top_right = 3
	background.corner_radius_bottom_left = 3
	background.corner_radius_bottom_right = 3
	health_bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.corner_radius_top_left = 3
	fill.corner_radius_top_right = 3
	fill.corner_radius_bottom_left = 3
	fill.corner_radius_bottom_right = 3
	health_bar.add_theme_stylebox_override("fill", fill)

func update_health_bar() -> void:
	health_bar.max_value = maxi(1, max_health)
	health_bar.value = health
	var fill := health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill == null:
		return
	var health_ratio := float(health) / float(max_health)
	fill.bg_color = Color("#68c17d") if health_ratio > 0.5 else (Color("#e5bd58") if health_ratio > 0.25 else Color("#df6255"))

# Reinicia apenas o combate; morte e troca de wave preservam toda a evolucao.
func reset() -> void:
	if attack_tween and attack_tween.is_valid():
		attack_tween.kill()
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	attack_active = false
	damage_active = false
	health = maxi(1, max_health)
	if not is_element_unlocked(selected_element):
		selected_element = "Fogo"
	fire_timer = 0.0
	air_timer = 0.0
	water_timer = 0.0
	earth_timer = 0.0
	action_timer = 0.0
	damage_bonus = false
	dead = false
	set_process(true)
	walk_phase = 0.0
	update_health_bar()
	sprite.scale = base_sprite_scale
	sprite.position = base_sprite_position
	sprite.rotation = 0.0
	sprite.modulate = Color.WHITE
	leg_left.rotation = 0.0
	leg_right.rotation = 0.0
	health_changed.emit(health, max_health)
	queue_redraw()
	xp_changed.emit(xp, level)

func _draw() -> void:
	var color: Color = ELEMENT_COLORS.get(selected_element, Color.WHITE)
	draw_ellipse_shadow()
	draw_arc(Vector2(0, 0), 27.0, PI * 0.1, PI * 0.9, 20, color, 2.0, true)

func draw_ellipse_shadow() -> void:
	draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 27.0, Color(0.05, 0.1, 0.15, 0.35))
	draw_set_transform(Vector2.ZERO)
