extends Node2D

signal impacted(projectile: Node2D)

const FIRE_TEXTURE := preload("res://assets/projectiles/fire.svg")
const WATER_TEXTURE := preload("res://assets/projectiles/water.svg")
const EARTH_TEXTURE := preload("res://assets/projectiles/earth.svg")
const AIR_TEXTURE := preload("res://assets/projectiles/air.svg")

var target: Node2D
var damage := 1
var element := "Fogo"
# Somente o impacto principal dispara explosao, onda, lama, tremor e ventania.
var is_primary := true
var bounces_left := 0
var chain_hit_ids: Array[int] = []
var speed := 520.0
var sprite: Sprite2D
var consumed := false
var lifetime := 0.0
const MAX_LIFETIME := 8.0
const HIT_RADIUS := 18.0

func _ready() -> void:
	ensure_sprite()

func ensure_sprite() -> void:
	if sprite != null:
		return
	sprite = Sprite2D.new()
	add_child(sprite)

func setup(new_target: Node2D, new_damage: int, new_element: String, primary := true) -> void:
	target = new_target
	damage = new_damage
	element = new_element
	is_primary = primary
	consumed = false
	lifetime = 0.0
	var textures := {"Fogo": FIRE_TEXTURE, "Agua": WATER_TEXTURE, "Terra": EARTH_TEXTURE, "Ar": AIR_TEXTURE}
	ensure_sprite()
	sprite.texture = textures.get(element, FIRE_TEXTURE)
	sprite.scale = Vector2.ONE if is_primary else Vector2(0.75, 0.75)

func _process(delta: float) -> void:
	if consumed:
		return
	lifetime += delta
	if not is_live_target() or lifetime >= MAX_LIFETIME:
		consume(false)
		return
	# move_toward impede ultrapassar o alvo em 2x/3x ou em frames demorados.
	var destination := target.global_position + Vector2(0, -32)
	var distance := global_position.distance_to(destination)
	if distance <= HIT_RADIUS + speed * delta:
		global_position = destination
		consume(true)
		return
	global_position = global_position.move_toward(destination, speed * delta)

func is_live_target() -> bool:
	return is_instance_valid(target) and target.is_inside_tree() and not target.is_queued_for_deletion() and not target.already_defeated

func consume(should_impact: bool) -> void:
	if consumed:
		return
	# Trava antes do sinal: um impacto pode matar alvos e iniciar outra wave.
	consumed = true
	set_process(false)
	if should_impact and is_live_target():
		impacted.emit(self)
	queue_free()
