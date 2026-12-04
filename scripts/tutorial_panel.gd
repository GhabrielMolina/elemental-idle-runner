extends PanelContainer

# Tutorial progressivo: cada wave apresenta uma parte da HUD.
# Os IDs internos antigos continuam validos para os saves e para o main.gd.
const FEATURES := ["progresso", "loja", "essencias", "modo", "fases"]
# Indice da wave (0 = Wave 1) -> dica apresentada ao chegar nela.
const WAVE_STEPS := {0: "boas_vindas", 1: "progresso", 2: "essencias", 3: "estrategia"}
const STEPS := {
	"boas_vindas": {
		"title": "Você escolhe. O Avatar ataca.",
		"text": "O Avatar ataca sozinho quando um inimigo entra no alcance. Use 1–4 ou os ícones para escolher um elemento liberado.",
		"button": "Começar",
		"highlight": ["elemento_Fogo"],
	},
	"progresso": {
		"title": "XP e progresso da wave",
		"text": "XP de nível libera elementos; XP elemental evolui ataques. A barra da wave conta eliminações desta tentativa, separadas do XP.",
		"reveal": ["progresso"],
	},
	"loja": {
		"title": "Seu XP continua com você",
		"text": "A derrota preserva seu XP e suas evoluções. Use P para abrir Evolução de XP e fortalecer os ataques pelos cards.",
		"reveal": ["loja"],
		"button": "Evolução de XP",
		"secondary": "Depois",
	},
	"loja_sem_derrota": {
		"title": "Evolua seus ataques",
		"text": "Use P para abrir Evolução de XP e aplicar XP elemental nos cards. Evoluir um ataque não reduz seu nível.",
		"reveal": ["loja"],
		"button": "Evolução de XP",
		"secondary": "Depois",
	},
	"essencias": {
		"title": "E — Coletar   •   Q — Bônus",
		"text": "E recolhe um cristal próximo e concede 1 carga, separada do XP. Com 3 cargas, Q ativa dano ×2 por 5 segundos.",
		"reveal": ["essencias"],
	},
	"estrategia": {
		"title": "Volte para se fortalecer",
		"text": "Use < Voltar para repetir uma wave e farmar XP e essências. Evolua com P e use Avançar > para retornar a uma wave já liberada.",
		"reveal": ["modo", "fases"],
		"button": "Vamos lá",
	},
}
# Dicas dos elementos liberados por nivel; a vantagem elemental vem de Player.element_advantages.
const ELEMENT_TIPS := {
	"Agua": {"key": 2, "effect": "deixa os inimigos lentos"},
	"Terra": {"key": 3, "effect": "causa dano alto e atordoa os inimigos"},
	"Ar": {"key": 4, "effect": "ataca rápido e empurra os inimigos"},
}
const DEFAULT_BUTTON := "Entendi"
const PULSE_SCALE := Vector2(1.025, 1.025)
const PULSE_TIME := 0.35

var main_controller: Node
var revealed: Dictionary[String, bool] = {}
var seen: Dictionary[String, bool] = {}
var completed := false
var pending: Array[String] = []
var current_step := ""
var was_paused := false
var pulse_tween: Tween
var pulsing: Array[Control] = []
var title_label: Label
var text_label: Label
var primary_button: Button
var secondary_button: Button

func setup(controller: Node) -> void:
	main_controller = controller
	build_interface()
	get_viewport().size_changed.connect(layout_interface)
	layout_interface()

func build_interface() -> void:
	name = "TutorialPanel"
	z_index = 60
	custom_minimum_size = Vector2(460, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#102535", 0.99)
	style.border_color = Color("#f3c969")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", Color("#f3c969"))
	column.add_child(title_label)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(424, 0)
	text_label.add_theme_font_size_override("font_size", 15)
	text_label.add_theme_color_override("font_color", Color("#e4edf2"))
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(text_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	secondary_button = Button.new()
	secondary_button.custom_minimum_size = Vector2(120, 36)
	secondary_button.pressed.connect(close_message)
	buttons.add_child(secondary_button)
	primary_button = Button.new()
	primary_button.custom_minimum_size = Vector2(150, 36)
	primary_button.pressed.connect(_on_primary_pressed)
	buttons.add_child(primary_button)
	visible = false

func is_active() -> bool:
	return not completed

func is_revealed(feature: String) -> bool:
	return completed or revealed.get(feature, false)

func is_showing() -> bool:
	return visible

func on_wave_started(wave_index: int) -> void:
	if completed:
		return
	# Quem chega a Wave 3 sem perder aprende a evoluir antes da dica de essencias.
	if wave_index >= 2 and not is_revealed("loja"):
		enqueue("loja_sem_derrota")
	for step_wave in WAVE_STEPS:
		if step_wave <= wave_index:
			enqueue(WAVE_STEPS[step_wave])
	try_show_next()

func on_defeat() -> void:
	if completed:
		return
	if not is_revealed("loja"):
		enqueue("loja")
		try_show_next()
	elif main_controller.player.has_affordable_upgrade():
		pulse(main_controller.get_tutorial_targets("loja"), 3)

func on_level_up(_level: int, unlocked_element: String) -> void:
	if not ELEMENT_TIPS.has(unlocked_element):
		return
	enqueue("elemento_" + unlocked_element)
	try_show_next()

func enqueue(step_id: String) -> void:
	if seen.has(step_id) or pending.has(step_id) or step_id == current_step:
		return
	pending.append(step_id)

# Mostra a proxima dica sem cobrir a derrota ou o painel de evolucao.
func try_show_next() -> void:
	if visible or main_controller == null or not main_controller.campaign_started or main_controller.game_over or main_controller.is_shop_open():
		return
	while not pending.is_empty():
		var step_id: String = pending.pop_front()
		var step := get_step(step_id)
		if step.is_empty() or seen.has(step_id):
			continue
		# A loja pode ter sido liberada por outra dica enquanto esta esperava na fila.
		if step_id.begins_with("loja") and is_revealed("loja"):
			seen[step_id] = true
			continue
		show_step(step_id, step)
		return

func get_step(step_id: String) -> Dictionary:
	if STEPS.has(step_id):
		return STEPS[step_id]
	var element := step_id.trim_prefix("elemento_")
	if not step_id.begins_with("elemento_") or not ELEMENT_TIPS.has(element):
		return {}
	var tip: Dictionary = ELEMENT_TIPS[element]
	var text := "Use %d ou o ícone: %s %s." % [tip["key"], ("Água" if element == "Agua" else element), tip["effect"]]
	var weak_elements := PackedStringArray()
	for weak_element in String(main_controller.player.element_advantages.get(element, "")).split(","):
		if weak_element.strip_edges() != "":
			weak_elements.append(weak_element.strip_edges())
	if not weak_elements.is_empty():
		text += " Causa dano extra contra %s; confira o símbolo acima de cada inimigo." % join_names(weak_elements)
	return {"title": "Novo elemento: %s" % ("Água" if element == "Agua" else element), "text": text, "highlight": [step_id]}

# "Fogo", "Fogo e Terra", "Fogo, Terra e Ar".
func join_names(names: PackedStringArray) -> String:
	if names.size() <= 1:
		return "".join(names)
	return "%s e %s" % [", ".join(names.slice(0, names.size() - 1)), names[names.size() - 1]]

func show_step(step_id: String, step: Dictionary) -> void:
	current_step = step_id
	seen[step_id] = true
	for feature in step.get("reveal", []):
		revealed[feature] = true
	completed = FEATURES.all(func(feature: String) -> bool: return revealed.get(feature, false))
	title_label.text = step.get("title", "")
	text_label.text = step.get("text", "")
	primary_button.text = step.get("button", DEFAULT_BUTTON)
	secondary_button.text = step.get("secondary", "")
	secondary_button.visible = step.has("secondary")
	reset_size()
	call_deferred("layout_interface")
	was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	primary_button.grab_focus()
	main_controller.update_hud()
	main_controller.save_progress()
	main_controller.update_debug()
	var targets: Array[Control] = []
	for key in step.get("reveal", []) + step.get("highlight", []):
		targets.append_array(main_controller.get_tutorial_targets(key))
	pulse(targets, 0)

func close_message() -> void:
	if not visible or not is_inside_tree():
		return
	visible = false
	current_step = ""
	stop_pulse()
	get_tree().paused = was_paused
	main_controller.update_hud()
	main_controller.update_debug()
	call_deferred("try_show_next")

func _on_primary_pressed() -> void:
	var opens_shop := current_step.begins_with("loja")
	close_message()
	if opens_shop:
		main_controller.open_shop()

# loops = 0 pulsa ate a dica fechar. O tween e deste painel, entao roda mesmo com o jogo pausado.
func pulse(targets: Array[Control], loops: int) -> void:
	stop_pulse()
	for target in targets:
		if is_instance_valid(target) and target.visible:
			target.pivot_offset = target.size / 2.0
			pulsing.append(target)
	if pulsing.is_empty():
		return
	pulse_tween = create_tween().set_loops(loops).set_trans(Tween.TRANS_SINE)
	for target_scale in [PULSE_SCALE, Vector2.ONE]:
		for index in pulsing.size():
			if index > 0:
				pulse_tween.parallel()
			pulse_tween.tween_property(pulsing[index], "scale", target_scale, PULSE_TIME)

func stop_pulse() -> void:
	if pulse_tween and pulse_tween.is_valid():
		pulse_tween.kill()
	pulse_tween = null
	for target in pulsing:
		if is_instance_valid(target):
			target.scale = Vector2.ONE
	pulsing.clear()

# Pula o tutorial: libera toda a HUD e marca todas as dicas como vistas.
func complete() -> void:
	close_message()
	pending.clear()
	completed = true
	for feature in FEATURES:
		revealed[feature] = true
	for step_id in STEPS:
		seen[step_id] = true
	for element in ELEMENT_TIPS:
		seen["elemento_" + element] = true

func reset_state() -> void:
	# Um reset durante uma dica tambem devolve a pausa que o tutorial assumiu.
	if visible and is_inside_tree():
		get_tree().paused = was_paused
	visible = false
	stop_pulse()
	current_step = ""
	pending.clear()
	revealed.clear()
	seen.clear()
	completed = false
	was_paused = false

func write_save(progress: ConfigFile) -> void:
	progress.set_value("tutorial", "completed", completed)
	progress.set_value("tutorial", "revealed", revealed.keys())
	progress.set_value("tutorial", "seen", seen.keys())

func read_save(progress: ConfigFile) -> void:
	reset_state()
	completed = bool(progress.get_value("tutorial", "completed", false))
	var saved_seen: Variant = progress.get_value("tutorial", "seen", [])
	if saved_seen is Array:
		for step_id in saved_seen:
			if STEPS.has(str(step_id)) or str(step_id).begins_with("elemento_"):
				seen[str(step_id)] = true
	if completed:
		for feature in FEATURES:
			revealed[feature] = true
		return
	# Saves incompletos da revisao anterior podiam revelar toda a HUD na Wave 1.
	# Reconstrua apenas o que as dicas corretas ja apresentaram, sem liberar tudo
	# pela simples presenca de "boas_vindas" no save.
	var highest_wave := maxi(int(progress.get_value("campaign", "current_wave", 0)), int(progress.get_value("campaign", "highest_unlocked_wave", 0)))
	highest_wave = maxi(highest_wave, int(progress.get_value("campaign", "unlocked_phase_count", 1)) - 1)
	for step_wave in WAVE_STEPS:
		if step_wave > highest_wave:
			seen.erase(WAVE_STEPS[step_wave])
	for step_id in seen:
		if not STEPS.has(step_id):
			continue
		for feature in STEPS[step_id].get("reveal", []):
			revealed[feature] = true

# Centralizado pelo tamanho logico do viewport, incluindo janelas maiores que 960x540.
func layout_interface() -> void:
	if not is_instance_valid(text_label):
		return
	var viewport_size := get_viewport_rect().size
	var panel_width := minf(520.0, viewport_size.x - 40.0)
	custom_minimum_size.x = panel_width
	text_label.custom_minimum_size.x = panel_width - 36.0
	size.x = panel_width
	position = (viewport_size - size) / 2.0

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_message()
		get_viewport().set_input_as_handled()
