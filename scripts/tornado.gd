extends Node2D

signal hit_enemy(enemy: Node2D, damage: int)

const AIR_TEXTURE := preload("res://assets/projectiles/air.svg")
const HIT_RADIUS := 26.0

var damage := 1
var max_x := 960.0
var speed := 300.0
var hit_ids: Array[int] = []
var sprite: Sprite2D
var finished := false

func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture = AIR_TEXTURE
	sprite.position = Vector2(0, -34)
	sprite.scale = Vector2(1.7, 1.7)
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.85)
	add_child(sprite)

func setup(new_damage: int, new_max_x: float) -> void:
	damage = maxi(0, new_damage)
	max_x = minf(new_max_x, 980.0)
	finished = false
	hit_ids.clear()

func _process(delta: float) -> void:
	if finished or is_queued_for_deletion():
		return
	var previous_x := global_position.x
	# Limita o trajeto ao alcance: um frame longo nao pode atingir alem dele.
	global_position.x = minf(global_position.x + maxf(0.0, speed) * delta, max_x)
	sprite.rotation += 14.0 * delta
	var segment_start := minf(previous_x, global_position.x) - HIT_RADIUS
	var segment_end := maxf(previous_x, global_position.x) + HIT_RADIUS
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.already_defeated or hit_ids.has(enemy.get_instance_id()):
			continue
		# Colisao pelo segmento percorrido, nao so pela posicao final do frame.
		if enemy.global_position.x >= segment_start and enemy.global_position.x <= segment_end:
			hit_ids.append(enemy.get_instance_id())
			hit_enemy.emit(enemy, damage)
			if not is_inside_tree() or is_queued_for_deletion():
				return
	if global_position.x >= max_x:
		finished = true
		set_process(false)
		queue_free()
