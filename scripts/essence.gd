extends Node2D

@export var speed := 42.0

var collected := false
var bob_phase := 0.0
@onready var sprite: Sprite2D = $Sprite

func _process(delta: float) -> void:
	if collected:
		return
	position.x -= speed * delta
	bob_phase = fmod(bob_phase + delta * 3.0, TAU)
	sprite.position.y = sin(bob_phase) * 4.0
	queue_redraw()

# queue_free e adiado; esta trava impede duas coletas no mesmo frame.
func try_collect() -> bool:
	if collected or is_queued_for_deletion():
		return false
	collected = true
	set_process(false)
	queue_free()
	return true

func _draw() -> void:
	draw_circle(Vector2(0, sprite.position.y), 13.0, Color(0.45, 0.83, 0.9, 0.12))
