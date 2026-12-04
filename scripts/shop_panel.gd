extends PanelContainer

const UpgradeCatalog := preload("res://scripts/upgrade_catalog.gd")
const SECTIONS := ["Fogo", "Agua", "Terra", "Ar", "Geral"]
const SECTION_ICONS := {
	"Fogo": preload("res://assets/elements/fire.svg"),
	"Agua": preload("res://assets/elements/water.svg"),
	"Terra": preload("res://assets/elements/earth.svg"),
	"Ar": preload("res://assets/elements/air.svg"),
	"Geral": preload("res://assets/ui/level.svg"),
}
const DEFAULT_DETAIL := "Clique em um card disponível para aplicar 1 nível. Passe o mouse ou use Tab para conferir o efeito."
const TEXT_COLOR := Color("#edf4f4")
const MUTED_COLOR := Color("#aebfc9")

var main_controller: Node
var player: Node2D
var was_paused := false
var selected_section := "Fogo"
var section_buttons: Dictionary[String, Button] = {}
var upgrade_buttons: Dictionary[String, Button] = {}
var card_labels: Dictionary = {}
var detail_label: Label
var balance_label: Label
var level_label: Label
var close_button: Button
var cards: GridContainer
var card_scroll: ScrollContainer
var backdrop: ColorRect
var entrance_tween: Tween
var previous_focus: WeakRef

func setup(controller: Node, player_node: Node2D) -> void:
	main_controller = controller
	player = player_node
	process_mode = Node.PROCESS_MODE_ALWAYS
	build_interface()
	get_viewport().size_changed.connect(layout_interface)
	layout_interface()
	call_deferred("settle_layout")

func build_interface() -> void:
	name = "EvolutionPanel"
	z_index = 40
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", make_style(Color("#102535"), Color("#5c8f93"), 12))
	backdrop = ColorRect.new()
	backdrop.name = "EvolutionBackdrop"
	backdrop.color = Color(0.01, 0.025, 0.04, 0.72)
	backdrop.z_index = 39
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(backdrop)
	backdrop.hide()
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var emblem := make_icon(SECTION_ICONS["Geral"], Vector2(32, 32))
	header.add_child(emblem)
	var title := make_label("Evolução de XP", 25, Color("#f3d58a"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	level_label = make_label("", 14, MUTED_COLOR)
	header.add_child(level_label)
	close_button = Button.new()
	close_button.text = "Fechar  [P / Esc]"
	close_button.custom_minimum_size.y = 36
	style_button(close_button, Color("#5c8f93"))
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var explanation := make_label("XP de nível libera elementos e não é gasto. Aplique XP elemental nos cards para evoluir seus ataques.\nEssências são os cristais do caminho: 3 coletas com E liberam Q — Bônus. XP e evolução ficam salvos ao morrer.", 13, MUTED_COLOR)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(explanation)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	for section in SECTIONS:
		var tab := Button.new()
		tab.name = "Tab" + section
		tab.text = display_section(section)
		tab.icon = SECTION_ICONS[section]
		tab.expand_icon = true
		tab.add_theme_constant_override("icon_max_width", 23)
		tab.custom_minimum_size = Vector2(90, 38)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		style_button(tab, get_section_color(section))
		tab.pressed.connect(select_section.bind(section))
		tabs.add_child(tab)
		section_buttons[section] = tab
	balance_label = make_label("", 16, Color("#f3d58a"))
	balance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(balance_label)
	card_scroll = ScrollContainer.new()
	card_scroll.name = "UpgradeScroll"
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_scroll.custom_minimum_size.y = 132
	card_scroll.follow_focus = true
	column.add_child(card_scroll)
	cards = GridContainer.new()
	cards.name = "UpgradeCards"
	cards.columns = 3
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	card_scroll.add_child(cards)
	for section in SECTIONS:
		for id in UpgradeCatalog.get_for_element(section):
			build_upgrade_card(id, section)
	var details_panel := PanelContainer.new()
	details_panel.add_theme_stylebox_override("panel", make_style(Color("#0a1b28"), Color("#2e4a5b"), 6))
	column.add_child(details_panel)
	detail_label = make_label(DEFAULT_DETAIL, 13, TEXT_COLOR)
	detail_label.custom_minimum_size.y = 44
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details_panel.add_child(detail_label)
	var hint := make_label("Jogo pausado  •  Tab / setas: navegar  •  Enter / Espaço: evoluir  •  P / Esc: fechar", 12, MUTED_COLOR)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	visible = false
	select_section("Fogo")

func build_upgrade_card(id: String, section: String) -> void:
	var button := Button.new()
	button.name = "Upgrade_" + id
	button.custom_minimum_size = Vector2(230, 188)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_button(button, get_section_color(section))
	button.pressed.connect(_on_upgrade_pressed.bind(id))
	button.mouse_entered.connect(show_details.bind(id))
	button.focus_entered.connect(show_details.bind(id))
	cards.add_child(button)
	upgrade_buttons[id] = button
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in ["left", "right", "top", "bottom"]:
		inset.add_theme_constant_override("margin_" + edge, 12)
	button.add_child(inset)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 5)
	inset.add_child(column)
	var icon_row := HBoxContainer.new()
	icon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_row.add_theme_constant_override("separation", 10)
	column.add_child(icon_row)
	icon_row.add_child(make_icon(load(UpgradeCatalog.get_icon_path(id)) as Texture2D, Vector2(42, 42)))
	var name_column := VBoxContainer.new()
	name_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_row.add_child(name_column)
	var title := make_label(UpgradeCatalog.get_upgrade_name(id), 16, TEXT_COLOR)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_column.add_child(title)
	var rank := make_label("", 12, get_section_color(section))
	name_column.add_child(rank)
	var effect := make_label("", 13, TEXT_COLOR)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(effect)
	var cost := make_label("", 14, get_section_color(section))
	column.add_child(cost)
	var status := make_label("", 12, MUTED_COLOR)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	card_labels[id] = {"rank": rank, "effect": effect, "cost": cost, "status": status}

func make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func make_icon(texture: Texture2D, icon_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

func make_style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func style_button(button: Button, accent: Color) -> void:
	button.add_theme_stylebox_override("normal", make_style(Color("#1b3447"), accent.darkened(0.5), 8))
	button.add_theme_stylebox_override("hover", make_style(Color("#25465a"), accent, 8))
	button.add_theme_stylebox_override("pressed", make_style(Color("#304d5d"), accent, 8))
	button.add_theme_stylebox_override("disabled", make_style(Color("#142936"), Color("#304651"), 8))
	var focus := make_style(Color(0, 0, 0, 0), Color("#fff1b0"), 8)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 14)

func layout_interface() -> void:
	var viewport_size := get_viewport_rect().size
	var panel_width := minf(1060.0, maxf(320.0, viewport_size.x - 32.0))
	var panel_height := minf(580.0, maxf(420.0, viewport_size.y - 28.0))
	position = (viewport_size - Vector2(panel_width, panel_height)) / 2.0
	size = Vector2(panel_width, panel_height)
	backdrop.position = Vector2.ZERO
	backdrop.size = viewport_size
	cards.columns = 3 if panel_width >= 800.0 else (2 if panel_width >= 560.0 else 1)

# Labels com quebra automatica recalculam a altura apos a primeira ordenacao.
# Ajusta apenas na abertura/resize; a atualizacao dos cards continua por eventos.
func settle_layout(passes_left := 2) -> void:
	if not is_inside_tree():
		return
	layout_interface()
	if passes_left > 0:
		# A conexao ligada ao painel desaparece se ele sair da arvore.
		var next_pass := settle_layout.bind(passes_left - 1)
		if not get_tree().process_frame.is_connected(next_pass):
			get_tree().process_frame.connect(next_pass, CONNECT_ONE_SHOT)

func display_section(section: String) -> String:
	return "Água" if section == "Agua" else section

func get_section_color(section: String) -> Color:
	match section:
		"Fogo": return Color("#ff9479")
		"Agua": return Color("#71d6f3")
		"Terra": return Color("#dfb782")
		"Ar": return Color("#b2eac9")
	return Color("#f3d58a")

func select_section(section: String) -> void:
	if not SECTIONS.has(section):
		return
	selected_section = section
	for key in section_buttons:
		section_buttons[key].set_pressed_no_signal(key == section)
	for id in upgrade_buttons:
		upgrade_buttons[id].visible = UpgradeCatalog.get_element(id) == section
	if is_instance_valid(detail_label):
		detail_label.text = DEFAULT_DETAIL
	card_scroll.scroll_vertical = 0
	refresh()

func refresh() -> void:
	if player == null:
		return
	level_label.text = "Nível %d  ·  %d XP de nível" % [player.level, player.xp]
	if selected_section == UpgradeCatalog.GENERAL:
		balance_label.text = "%d XP disponíveis • Geral usa a soma dos elementos; desconta primeiro do maior saldo." % player.get_total_element_xp()
	elif player.is_element_unlocked(selected_section):
		balance_label.text = "%s: %d XP disponíveis • Obtidos ao derrotar inimigos usando este elemento." % [display_section(selected_section), player.get_element_xp(selected_section)]
	else:
		balance_label.text = "%s será liberado no nível %d. Continue reunindo XP de nível com os elementos disponíveis." % [display_section(selected_section), player.get_element_unlock_level(selected_section)]
	for section in section_buttons:
		var amount: int = player.get_total_element_xp() if section == UpgradeCatalog.GENERAL else player.get_element_xp(section)
		section_buttons[section].tooltip_text = "%s: %d XP disponíveis" % [display_section(section), amount]
	for id in upgrade_buttons:
		var level: int = player.get_upgrade_level(id)
		var labels: Dictionary = card_labels[id]
		labels["rank"].text = "Nível %d / %d" % [level, UpgradeCatalog.MAX_LEVEL]
		labels["effect"].text = ("Próximo: " if level < UpgradeCatalog.MAX_LEVEL else "Ativo: ") + UpgradeCatalog.describe(id, mini(level + 1, UpgradeCatalog.MAX_LEVEL))
		var section: String = UpgradeCatalog.get_element(id)
		var pool := "XP total" if section == UpgradeCatalog.GENERAL else "XP de " + display_section(section)
		if level >= UpgradeCatalog.MAX_LEVEL:
			labels["cost"].text = "Domínio completo"
			labels["status"].text = "Efeito máximo ativo"
		elif not player.is_upgrade_unlocked(id):
			labels["cost"].text = "%d %s" % [player.get_upgrade_cost(id), pool]
			labels["status"].text = "Libera no nível %d" % player.get_element_unlock_level(section)
		else:
			var cost: int = player.get_upgrade_cost(id)
			var funds: int = player.get_upgrade_funds(id)
			labels["cost"].text = "%d %s" % [cost, pool]
			labels["status"].text = "Clique para evoluir →" if funds >= cost else "Faltam %d XP • volte uma wave para farmar" % (cost - funds)
		var available: bool = player.can_purchase(id)
		# Mantem foco e tooltip para explicar por que um aprimoramento esta indisponivel.
		upgrade_buttons[id].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if available else Control.CURSOR_HELP
		upgrade_buttons[id].modulate = Color.WHITE if available else Color("#a9b5bd")
		upgrade_buttons[id].tooltip_text = "%s\n%s\n%s" % [UpgradeCatalog.get_upgrade_name(id), labels["effect"].text, labels["status"].text]

func show_details(id: String) -> void:
	var level: int = player.get_upgrade_level(id)
	var current := UpgradeCatalog.describe(id, level) if level > 0 else "ainda não evoluído"
	var next := UpgradeCatalog.describe(id, level + 1) if level < UpgradeCatalog.MAX_LEVEL else "domínio completo"
	detail_label.text = "%s • Atual: %s\nPróximo: %s" % [UpgradeCatalog.get_upgrade_name(id), current, next]

func _on_upgrade_pressed(id: String) -> void:
	if not visible:
		return
	if player.purchase(id):
		main_controller.save_progress()
		main_controller.update_hud()
		refresh()
		show_details(id)
		detail_label.text = "%s evoluído para nível %d!\n%s" % [UpgradeCatalog.get_upgrade_name(id), player.get_upgrade_level(id), UpgradeCatalog.describe(id, player.get_upgrade_level(id))]
	else:
		show_details(id)
		var labels: Dictionary = card_labels[id]
		detail_label.text = "%s • %s\n%s" % [UpgradeCatalog.get_upgrade_name(id), labels["status"].text, labels["effect"].text]

func open() -> void:
	if visible or not main_controller.can_open_shop():
		return
	main_controller.before_shop_open()
	var focus_owner := get_viewport().gui_get_focus_owner()
	previous_focus = weakref(focus_owner) if focus_owner != null else null
	was_paused = get_tree().paused
	get_tree().paused = true
	backdrop.show()
	visible = true
	select_section(player.selected_element)
	layout_interface()
	call_deferred("settle_layout")
	section_buttons[selected_section].grab_focus()
	if entrance_tween and entrance_tween.is_valid():
		entrance_tween.kill()
	modulate.a = 0.0
	entrance_tween = create_tween().set_ignore_time_scale(true)
	entrance_tween.tween_property(self, "modulate:a", 1.0, 0.14)
	main_controller.update_debug()

func close() -> void:
	if not visible:
		return
	visible = false
	backdrop.hide()
	get_tree().paused = was_paused
	if previous_focus != null:
		var previous := previous_focus.get_ref() as Control
		if is_instance_valid(previous) and previous.is_visible_in_tree():
			previous.grab_focus()
	main_controller.update_hud()
	main_controller.update_debug()
	main_controller.after_shop_close()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_P:
		if get_viewport().gui_get_focus_owner() is LineEdit:
			return
		if visible:
			close()
		elif main_controller.can_open_shop():
			open()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and visible:
		close()
		get_viewport().set_input_as_handled()
