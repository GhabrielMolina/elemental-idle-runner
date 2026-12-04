extends Node2D

signal defeated(killed_by_attack: bool, killer_element: String)

const STATUS_TICK_INTERVAL := 0.5
const ELEMENT_TEXTURES := {
	"Fogo": preload("res://assets/elements/fire.svg"),
	"Agua": preload("res://assets/elements/water.svg"),
	"Terra": preload("res://assets/elements/earth.svg"),
	"Ar": preload("res://assets/elements/air.svg"),
}
const ELEMENT_COLORS := {"Fogo": Color("#ef654f"), "Agua": Color("#4bbbd8"), "Terra": Color("#c8925f"), "Ar": Color("#a6dfe8")}

@export var max_health := 45
@export var speed := 48.0
@export var contact_damage := 12
@export var element := "Fogo"

var health := 45
var already_defeated := false
var counts_for_wave := false
var base_speed := 48.0
# Lentidoes por origem ("golpe", "lama"): x = fator de velocidade, y = tempo restante.
var slow_effects: Dictionary[String, Vector2] = {}
var stun_timer := 0.0
var frozen_timer := 0.0
var burn_timer := 0.0
var burn_tick_timer := 0.0
var burn_tick_damage := 0
var drown_timer := 0.0
var drown_tick_timer := 0.0
var drown_tick_damage := 0
var drown_execute_ratio := 0.0
var last_damage_element := ""
# Definido pelo Main: devolve o multiplicador de dano recebido (Ressonancia, Rachadura).
var damage_modifier: Callable
@onready var sprite: Sprite2D = $Sprite
@onready var health_bar: ProgressBar = $HealthBar
@onready var leg_left: Line2D = $LegLeft
@onready var leg_right: Line2D = $LegRight
@onready var element_icon: Sprite2D = $ElementIcon
@onready var element_name: Label = $ElementName
var base_sprite_scale := Vector2.ONE
var base_sprite_position := Vector2.ZERO
var damage_tween: Tween
var death_tween: Tween
var walk_phase := 0.0
var damage_active := false

func _ready() -> void:
	max_health = maxi(1, max_health)
	health = max_health
	base_speed = maxf(1.0, speed)
	base_sprite_scale = sprite.scale
	base_sprite_position = sprite.position
	apply_element_color()
	setup_health_bar()
	update_health_bar()
	queue_redraw()

func _process(delta: float) -> void:
	if already_defeated:
		return
	for source in slow_effects.keys():
		var effect: Vector2 = slow_effects[source]
		effect.y -= delta
		if effect.y <= 0.0:
			slow_effects.erase(source)
		else:
			slow_effects[source] = effect
	stun_timer = maxf(0.0, stun_timer - delta)
	frozen_timer = maxf(0.0, frozen_timer - delta)
	process_damage_over_time(delta)
	queue_redraw()
	if already_defeated or stun_timer > 0.0:
		reset_walk_visual()
		return
	if not damage_active:
		walk_phase = fmod(walk_phase + delta * 7.0, TAU)
		var stride := sin(walk_phase)
		sprite.position = base_sprite_position + Vector2(0, absf(stride) * 0.9)
		sprite.rotation = stride * 0.015
		leg_left.rotation = stride * 0.2
		leg_right.rotation = -stride * 0.2
	position.x -= base_speed * get_speed_multiplier() * delta

func process_damage_over_time(delta: float) -> void:
	if already_defeated:
		return
	# Processa todos os ticks devidos durante o tempo realmente ativo do efeito.
	# Evita perder dano em 3x/frames longos e evita ticks depois da duracao.
	if burn_timer > 0.0:
		burn_tick_timer -= minf(delta, burn_timer)
		while burn_tick_timer <= 0.00001 and not already_defeated:
			burn_tick_timer += STATUS_TICK_INTERVAL
			receive_damage(burn_tick_damage, "Fogo")
		burn_timer = maxf(0.0, burn_timer - delta)
	if drown_timer > 0.0 and not already_defeated:
		drown_tick_timer -= minf(delta, drown_timer)
		while drown_tick_timer <= 0.00001 and not already_defeated:
			drown_tick_timer += STATUS_TICK_INTERVAL
			receive_damage(drown_tick_damage, "Agua")
		drown_timer = maxf(0.0, drown_timer - delta)

# Retorna o dano final aplicado (depois de Ressonancia, Rachadura e vantagem elemental).
func receive_damage(amount: int, source_element := "", push_distance := 0.0) -> int:
	if already_defeated or is_queued_for_deletion() or amount <= 0:
		return 0
	var final_amount := amount
	if damage_modifier.is_valid():
		final_amount = maxi(0, roundi(amount * float(damage_modifier.call(self, source_element))))
	if final_amount <= 0:
		return 0
	if source_element != "":
		last_damage_element = source_element
	health = maxi(0, health - final_amount)
	update_health_bar()
	play_damage_feedback()
	if push_distance != 0.0:
		position.x = minf(position.x + push_distance, 920.0)
	queue_redraw()
	if health == 0:
		die(true)
	else:
		check_drown_execution()
	return final_amount

func apply_burn(tick_damage: int, duration: float) -> void:
	if already_defeated or tick_damage <= 0 or duration <= 0.0:
		return
	if burn_timer <= 0.0:
		burn_tick_timer = STATUS_TICK_INTERVAL
		burn_tick_damage = tick_damage
	else:
		burn_tick_damage = maxi(burn_tick_damage, tick_damage)
	burn_timer = maxf(burn_timer, duration)

func apply_drown(tick_damage: int, duration: float, execute_ratio: float) -> void:
	if already_defeated or duration <= 0.0:
		return
	if drown_timer <= 0.0:
		drown_tick_timer = STATUS_TICK_INTERVAL
		drown_tick_damage = tick_damage
		drown_execute_ratio = execute_ratio
	else:
		drown_tick_damage = maxi(drown_tick_damage, tick_damage)
		drown_execute_ratio = maxf(drown_execute_ratio, execute_ratio)
	drown_timer = maxf(drown_timer, duration)
	check_drown_execution()

func check_drown_execution() -> void:
	if already_defeated or drown_timer <= 0.0 or health <= 0:
		return
	if float(health) <= max_health * drown_execute_ratio:
		health = 0
		last_damage_element = "Agua"
		update_health_bar()
		die(true)

func apply_slow(factor: float, duration: float, source := "golpe") -> void:
	if already_defeated or duration <= 0.0:
		return
	var current: Vector2 = slow_effects.get(source, Vector2(1.0, 0.0))
	slow_effects[source] = Vector2(minf(current.x, clampf(factor, 0.05, 1.0)), maxf(current.y, duration))

func apply_stun(duration: float, frozen := false) -> void:
	if already_defeated or duration <= 0.0:
		return
	stun_timer = maxf(stun_timer, duration)
	if frozen:
		frozen_timer = maxf(frozen_timer, duration)

func get_speed_multiplier() -> float:
	var multiplier := 1.0
	for effect in slow_effects.values():
		multiplier = minf(multiplier, effect.x)
	return multiplier

func is_slowed() -> bool:
	return not slow_effects.is_empty()

func is_stunned() -> bool:
	return stun_timer > 0.0

func has_any_status() -> bool:
	return burn_timer > 0.0 or drown_timer > 0.0 or is_slowed() or is_stunned()

func has_spreadable_status() -> bool:
	return burn_timer > 0.0 or drown_timer > 0.0 or is_slowed()

# Ventania: repassa queimadura, afogamento e lentidao para outro inimigo.
func copy_statuses_to(other: Node2D) -> void:
	if not is_instance_valid(other) or other.is_queued_for_deletion() or other.already_defeated:
		return
	if burn_timer > 0.0:
		other.apply_burn(burn_tick_damage, burn_timer)
	if drown_timer > 0.0:
		other.apply_drown(drown_tick_damage, drown_timer, drown_execute_ratio)
	for source in slow_effects:
		other.apply_slow(slow_effects[source].x, slow_effects[source].y, source)

func clear_statuses() -> void:
	slow_effects.clear()
	stun_timer = 0.0
	frozen_timer = 0.0
	burn_timer = 0.0
	drown_timer = 0.0

func apply_element_color() -> void:
	var color: Color = ELEMENT_COLORS.get(element, ELEMENT_COLORS["Fogo"])
	# Mantem o desenho hostil legivel; o simbolo e o nome identificam o elemento
	# sem depender apenas de uma multiplicacao de cores sobre o SVG roxo.
	sprite.self_modulate = Color.WHITE.lerp(color, 0.38)
	element_icon.texture = ELEMENT_TEXTURES.get(element, ELEMENT_TEXTURES["Fogo"])
	element_name.text = "Água" if element == "Agua" else element
	element_name.add_theme_color_override("font_color", color)

func setup_health_bar() -> void:
	health_bar.max_value = max_health
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#17242b")
	background.corner_radius_top_left = 2
	background.corner_radius_top_right = 2
	background.corner_radius_bottom_left = 2
	background.corner_radius_bottom_right = 2
	health_bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.corner_radius_top_left = 2
	fill.corner_radius_top_right = 2
	fill.corner_radius_bottom_left = 2
	fill.corner_radius_bottom_right = 2
	health_bar.add_theme_stylebox_override("fill", fill)

func update_health_bar() -> void:
	health_bar.max_value = maxi(1, max_health)
	health_bar.value = health
	var fill := health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill == null:
		return
	var health_ratio := float(health) / float(max_health)
	fill.bg_color = Color("#e77d79") if health_ratio > 0.25 else Color("#f2ba73")

func play_damage_feedback() -> void:
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	damage_active = true
	reset_walk_visual()
	sprite.scale = base_sprite_scale
	sprite.modulate = Color("#fff1c2")
	damage_tween = create_tween()
	damage_tween.set_parallel()
	damage_tween.tween_property(sprite, "position", base_sprite_position + Vector2(-3, 0), 0.05)
	damage_tween.tween_property(sprite, "rotation", -0.07, 0.05)
	damage_tween.set_parallel(false)
	damage_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	damage_tween.tween_property(sprite, "scale", base_sprite_scale * 1.06, 0.05)
	damage_tween.set_ease(Tween.EASE_IN)
	damage_tween.tween_property(sprite, "scale", base_sprite_scale, 0.1)
	damage_tween.parallel().tween_property(sprite, "modulate", Color.WHITE, 0.12)
	damage_tween.parallel().tween_property(sprite, "position", base_sprite_position, 0.12)
	damage_tween.parallel().tween_property(sprite, "rotation", 0.0, 0.12)
	damage_tween.tween_callback(finish_damage_feedback)

func finish_damage_feedback() -> void:
	damage_active = false
	reset_walk_visual()

func reset_walk_visual() -> void:
	sprite.position = base_sprite_position
	sprite.rotation = 0.0
	leg_left.rotation = 0.0
	leg_right.rotation = 0.0

func die(killed_by_attack := false) -> void:
	if already_defeated:
		return
	already_defeated = true
	set_process(false)
	health_bar.visible = false
	element_icon.visible = false
	element_name.visible = false
	clear_statuses()
	queue_redraw()
	if damage_tween and damage_tween.is_valid():
		damage_tween.kill()
	damage_active = false
	defeated.emit(killed_by_attack, last_damage_element if killed_by_attack else "")
	death_tween = create_tween()
	death_tween.set_parallel()
	death_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	death_tween.tween_property(sprite, "scale", base_sprite_scale * 0.72, 0.28)
	death_tween.tween_property(self, "modulate:a", 0.0, 0.28)
	death_tween.set_parallel(false)
	death_tween.tween_callback(queue_free)

func _draw() -> void:
	if already_defeated:
		return
	draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.24))
	draw_circle(Vector2.ZERO, 24.0, Color(0.15, 0.05, 0.12, 0.4))
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2(-38, -96), 12.0, Color("#14293e"))
	draw_arc(Vector2(-38, -96), 12.0, 0.0, TAU, 24, ELEMENT_COLORS.get(element, Color.WHITE), 1.5, true)
	if frozen_timer > 0.0:
		draw_circle(Vector2(0, -36), 36.0, Color(0.65, 0.92, 1.0, 0.4))
	var colors: Array[Color] = []
	if burn_timer > 0.0:
		colors.append(Color("#ff8a3d"))
	if drown_timer > 0.0:
		colors.append(Color("#2f7fd0"))
	if is_slowed():
		colors.append(Color("#a6dfe8"))
	if stun_timer > 0.0:
		colors.append(Color("#f3c969"))
	var start_x := -(colors.size() - 1) * 7.0
	for index in colors.size():
		draw_circle(Vector2(start_x + index * 14.0, -82.0), 5.0, colors[index])
		draw_arc(Vector2(start_x + index * 14.0, -82.0), 5.0, 0.0, TAU, 16, Color("#162d42"), 1.5)
