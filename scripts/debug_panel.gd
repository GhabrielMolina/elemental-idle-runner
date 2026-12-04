extends PanelContainer

var main_controller: Node
var state_label: Label
var speed_label: Label
var progress_label: Label
var pause_button: Button
var speed_button: Button
var reset_confirmation: ConfirmationDialog

func setup(controller: Node) -> void:
	main_controller = controller
	build_interface()

func build_interface() -> void:
	custom_minimum_size = Vector2(270, 524)
	size = Vector2(270, 524)
	clip_contents = true
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(246, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	column.custom_minimum_size.x = 240
	scroll.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "PAINEL DE DEBUG"
	title.add_theme_color_override("font_color", Color("#f3c969"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.tooltip_text = "Fechar ferramentas [F1]"
	close_button.pressed.connect(toggle)
	header.add_child(close_button)
	state_label = Label.new()
	state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(state_label)
	speed_label = Label.new()
	column.add_child(speed_label)
	progress_label = Label.new()
	progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(progress_label)
	pause_button = Button.new()
	pause_button.custom_minimum_size = Vector2(220, 34)
	pause_button.pressed.connect(main_controller.toggle_pause)
	column.add_child(pause_button)
	speed_button = Button.new()
	speed_button.custom_minimum_size = Vector2(220, 34)
	speed_button.text = "Velocidade: 1×"
	speed_button.pressed.connect(main_controller.cycle_speed)
	column.add_child(speed_button)
	var spawn_button := Button.new()
	spawn_button.text = "Gerar inimigo"
	spawn_button.pressed.connect(main_controller.debug_spawn_enemy)
	column.add_child(spawn_button)
	var health_row := HBoxContainer.new()
	column.add_child(health_row)
	var health_label := Label.new()
	health_label.text = "Vida dos inimigos"
	health_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health_row.add_child(health_label)
	var health_input := SpinBox.new()
	health_input.custom_minimum_size = Vector2(90, 0)
	health_input.min_value = 1
	health_input.max_value = 9999
	health_input.step = 1
	health_input.select_all_on_focus = true
	health_input.value = main_controller.get_enemy_max_health()
	health_input.value_changed.connect(main_controller.debug_set_enemy_health)
	var health_line_edit := health_input.get_line_edit()
	health_line_edit.text_submitted.connect(func(_text: String) -> void: health_line_edit.release_focus())
	health_row.add_child(health_input)
	var add_xp_button := Button.new()
	add_xp_button.text = "+100 XP"
	add_xp_button.pressed.connect(main_controller.debug_add_xp)
	column.add_child(add_xp_button)
	var add_element_xp_button := Button.new()
	add_element_xp_button.text = "+100 XP elemental"
	add_element_xp_button.pressed.connect(main_controller.debug_add_element_xp)
	column.add_child(add_element_xp_button)
	var skip_tutorial_button := Button.new()
	skip_tutorial_button.text = "Pular tutorial"
	skip_tutorial_button.pressed.connect(main_controller.debug_skip_tutorial)
	column.add_child(skip_tutorial_button)
	var reset_progress_button := Button.new()
	reset_progress_button.text = "Zerar progresso"
	reset_confirmation = ConfirmationDialog.new()
	reset_confirmation.title = "Zerar todo o progresso?"
	reset_confirmation.dialog_text = "Essa acao apagará niveis, XP, recursos, evoluções e waves desbloqueadas. O jogo voltara ao estado inicial."
	reset_confirmation.ok_button_text = "Confirmar e zerar"
	reset_confirmation.cancel_button_text = "Cancelar"
	reset_confirmation.process_mode = Node.PROCESS_MODE_ALWAYS
	reset_confirmation.confirmed.connect(main_controller.debug_reset_progress)
	add_child(reset_confirmation)
	reset_progress_button.pressed.connect(reset_confirmation.popup_centered)
	column.add_child(reset_progress_button)
	var reset_button := Button.new()
	reset_button.text = "Reiniciar partida"
	reset_button.pressed.connect(main_controller.restart_game)
	column.add_child(reset_button)
	var hint := Label.new()
	hint.text = "F1 abre/fecha este painel"
	hint.add_theme_color_override("font_color", Color("#a7a39a"))
	column.add_child(hint)
	visible = false

func update_display(state: String, speed: float, is_paused: bool, progress_text := "") -> void:
	if not is_instance_valid(state_label):
		return
	state_label.text = "Estado: " + state
	speed_label.text = "Simulacao: " + str(int(speed)) + "×"
	progress_label.text = progress_text
	speed_button.text = "Velocidade: " + str(int(speed)) + "×"
	pause_button.text = "Continuar" if is_paused else "Pausar"

func toggle() -> void:
	visible = not visible
	if visible:
		main_controller.update_debug()
		pause_button.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			focused.release_focus()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		toggle()
		get_viewport().set_input_as_handled()
