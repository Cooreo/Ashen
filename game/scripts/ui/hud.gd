class_name AshenHUD
extends CanvasLayer

signal start_requested
signal resume_requested
signal restart_requested

const HEART_FULL: Texture2D = preload("res://assets/ui/heart_full.png")
const HEART_HALF: Texture2D = preload("res://assets/ui/heart_half.png")
const HEART_EMPTY: Texture2D = preload("res://assets/ui/heart_empty.png")
const ORB_EMPTY: Texture2D = preload("res://assets/ui/ember_orb_empty.png")
const ORB_CHARGING: Texture2D = preload("res://assets/ui/ember_orb_charging.png")
const ORB_FULL: Texture2D = preload("res://assets/ui/ember_orb_full.png")
const LANCE_ICON: Texture2D = preload("res://assets/ui/soul_lance_icon.png")
const BOSS_ICON: Texture2D = preload("res://assets/ui/boss_skull_icon.png")
const CROWN_ICON: Texture2D = preload("res://assets/ui/crown_emblem.png")
const DASH_ICON: Texture2D = preload("res://assets/ui/dash_icon.png")
const SWORD_ICON: Texture2D = preload("res://assets/ui/sword_icon.png")
const PARRY_ICON: Texture2D = preload("res://assets/ui/shield_parry_icon.png")
const CORNER_TEXTURES: Array[Texture2D] = [
	preload("res://assets/ui/frame_corner_tl.png"),
	preload("res://assets/ui/frame_corner_tr.png"),
	preload("res://assets/ui/frame_corner_bl.png"),
	preload("res://assets/ui/frame_corner_br.png"),
]

var _health_row: HBoxContainer
var _gauge_bar: ProgressBar
var _orb_icon: TextureRect
var _soul_icon: TextureRect
var _wave_label: Label
var _timer_label: Label
var _boss_panel: Panel
var _boss_name_label: Label
var _boss_phase_label: Label
var _boss_bar: ProgressBar
var _boss_max_hp: int = 1
var _run_stats_labels: Array[Label] = []
var _overlays: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_combat_hud()
	_build_boss_hud()
	_build_overlays()
	SignalBus.player_health_changed.connect(_on_player_health_changed)
	SignalBus.ashen_gauge_changed.connect(_on_gauge_changed)
	SignalBus.wave_changed.connect(_on_wave_changed)
	SignalBus.boss_spawned.connect(_on_boss_spawned)
	SignalBus.boss_health_changed.connect(_on_boss_health_changed)
	SignalBus.game_state_changed.connect(_on_game_state_changed)
	_on_game_state_changed(GameManager.current_state)
	var player := get_tree().get_first_node_in_group("player") as AshenKnight
	if player != null:
		_on_player_health_changed(
			player.health_component.current_hp, player.health_component.max_hp
		)
	_on_gauge_changed(GameManager.ashen_gauge, GameManager.MAX_ASHEN_GAUGE)
	_on_wave_changed(GameManager.current_wave, GameManager.total_waves)


func _process(_delta: float) -> void:
	_timer_label.text = _format_time(GameManager.elapsed_time)
	if (
		GameManager.current_state
		in [
			GameManager.GameState.VICTORY,
			GameManager.GameState.GAME_OVER,
		]
	):
		_refresh_run_stats()


func _build_combat_hud() -> void:
	var left_panel := _make_panel(Vector2(18.0, 18.0), Vector2(410.0, 205.0))
	left_panel.name = "PlayerStatusPanel"
	add_child(left_panel)
	var content := _panel_content(left_panel, 14.0)
	var header := _make_label("ASHEN KNIGHT", 15, Color(0.93, 0.77, 0.52, 1.0))
	content.add_child(header)
	_health_row = HBoxContainer.new()
	_health_row.add_theme_constant_override("separation", 3)
	content.add_child(_health_row)

	var gauge_row := HBoxContainer.new()
	gauge_row.add_theme_constant_override("separation", 9)
	content.add_child(gauge_row)
	_orb_icon = _make_icon(ORB_EMPTY, Vector2(42.0, 42.0))
	gauge_row.add_child(_orb_icon)
	var gauge_column := VBoxContainer.new()
	gauge_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauge_column.add_child(_make_label("ASHEN GAUGE", 11, Color(0.77, 0.72, 0.68, 1.0)))
	_gauge_bar = ProgressBar.new()
	_gauge_bar.custom_minimum_size = Vector2(210.0, 15.0)
	_gauge_bar.show_percentage = false
	_gauge_bar.max_value = GameManager.MAX_ASHEN_GAUGE
	_gauge_bar.add_theme_stylebox_override(
		"background",
		_make_flat_style(Color(0.08, 0.07, 0.09, 0.96), Color(0.42, 0.28, 0.2, 1.0), 1)
	)
	_gauge_bar.add_theme_stylebox_override(
		"fill", _make_flat_style(Color(0.9, 0.33, 0.12, 1.0), Color(1.0, 0.67, 0.27, 1.0), 1)
	)
	gauge_column.add_child(_gauge_bar)
	gauge_row.add_child(gauge_column)
	_soul_icon = _make_icon(LANCE_ICON, Vector2(34.0, 34.0))
	_soul_icon.tooltip_text = "Soul Lance ready at 100 Ashen Gauge (Q)"
	gauge_row.add_child(_soul_icon)

	var keys_row := HBoxContainer.new()
	keys_row.add_theme_constant_override("separation", 12)
	content.add_child(keys_row)
	_add_key_badge(keys_row, SWORD_ICON, "LMB", "Attack")
	_add_key_badge(keys_row, PARRY_ICON, "RMB", "Parry")
	_add_key_badge(keys_row, DASH_ICON, "SPACE", "Dash")
	_add_key_badge(keys_row, LANCE_ICON, "Q", "Soul Lance")

	var right_panel := Panel.new()
	right_panel.name = "RunStatusPanel"
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.offset_left = -318.0
	right_panel.offset_right = -18.0
	right_panel.offset_top = 18.0
	right_panel.offset_bottom = 112.0
	right_panel.add_theme_stylebox_override(
		"panel", _make_flat_style(Color(0.055, 0.045, 0.055, 0.9), Color(0.49, 0.31, 0.19, 0.95), 2)
	)
	add_child(right_panel)
	var right_content := _panel_content(right_panel, 13.0)
	_wave_label = _make_label("Wave 1/3", 18, Color(0.95, 0.84, 0.67, 1.0))
	right_content.add_child(_wave_label)
	_timer_label = _make_label("00:00", 17, Color(0.82, 0.75, 0.68, 1.0))
	right_content.add_child(_timer_label)


func _build_boss_hud() -> void:
	_boss_panel = _make_panel(Vector2.ZERO, Vector2.ZERO)
	_boss_panel.name = "BossHealthPanel"
	_boss_panel.anchor_left = 0.5
	_boss_panel.anchor_right = 0.5
	_boss_panel.anchor_top = 1.0
	_boss_panel.anchor_bottom = 1.0
	_boss_panel.offset_left = -310.0
	_boss_panel.offset_right = 310.0
	_boss_panel.offset_top = -142.0
	_boss_panel.offset_bottom = -22.0
	_boss_panel.modulate.a = 0.0
	_boss_panel.visible = false
	add_child(_boss_panel)
	_add_corner_frame(_boss_panel, 30.0)
	var content := _panel_content(_boss_panel, 16.0)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	content.add_child(top_row)
	top_row.add_child(_make_icon(CROWN_ICON, Vector2(26.0, 26.0)))
	top_row.add_child(_make_icon(BOSS_ICON, Vector2(30.0, 30.0)))
	_boss_name_label = _make_label("VAEL, THE ASHEN SOVEREIGN", 17, Color(0.96, 0.79, 0.56, 1.0))
	_boss_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_boss_name_label)
	_boss_phase_label = _make_label("PHASE I", 13, Color(0.86, 0.65, 0.52, 1.0))
	top_row.add_child(_boss_phase_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(0.0, 23.0)
	_boss_bar.show_percentage = false
	_boss_bar.add_theme_stylebox_override(
		"background",
		_make_flat_style(Color(0.1, 0.055, 0.07, 1.0), Color(0.45, 0.23, 0.19, 1.0), 1)
	)
	_boss_bar.add_theme_stylebox_override(
		"fill", _make_flat_style(Color(0.72, 0.12, 0.13, 1.0), Color(0.98, 0.46, 0.2, 1.0), 1)
	)
	content.add_child(_boss_bar)


func _build_overlays() -> void:
	_overlays["menu"] = _build_overlay(
		"menu", "ASHEN", "A ruined cathedral. A sovereign awakens.", "Enter Cathedral"
	)
	_overlays["pause"] = _build_overlay("pause", "PAUSED", "The embers wait for you.", "Resume")
	_overlays["game_over"] = _build_overlay(
		"game_over", "GAME OVER", "The cathedral claims another soul.", "Play Again"
	)
	_overlays["victory"] = _build_overlay(
		"victory", "VICTORY", "The Ashen Sovereign has fallen.", "Play Again"
	)


func _build_overlay(key: String, heading: String, subtitle: String, button_text: String) -> Control:
	var overlay := Control.new()
	overlay.name = "%sOverlay" % key.capitalize()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false
	add_child(overlay)
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.015, 0.012, 0.02, 0.84)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(veil)
	_add_fullscreen_corner_frame(overlay)

	var panel := Panel.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -370.0
	panel.offset_right = 370.0
	panel.offset_top = -255.0
	panel.offset_bottom = 255.0
	panel.add_theme_stylebox_override(
		"panel", _make_flat_style(Color(0.055, 0.045, 0.052, 0.98), Color(0.56, 0.35, 0.21, 1.0), 3)
	)
	overlay.add_child(panel)
	_add_corner_frame(panel, 44.0)
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.offset_left = 55.0
	stack.offset_right = -55.0
	stack.offset_top = 58.0
	stack.offset_bottom = -48.0
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 18)
	panel.add_child(stack)
	var title := _make_label(heading, 42, Color(0.95, 0.75, 0.45, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(260.0, 2.0)
	divider.color = Color(0.66, 0.39, 0.22, 0.9)
	stack.add_child(divider)
	var desc := _make_label(subtitle, 18, Color(0.83, 0.76, 0.7, 1.0))
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(desc)
	if key == "menu":
		var controls := _make_label(
			(
				"WASD / Arrows  Move     ·     LMB  Attack\n"
				+ "RMB  Parry     ·     SPACE  Dash     ·     Q  Soul Lance\n"
				+ "Parry enemy strikes to build the Ashen Gauge."
			),
			16,
			Color(0.72, 0.68, 0.64, 1.0)
		)
		controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(controls)
	if key == "game_over" or key == "victory":
		var stats_label := _make_label(
			"TIME 00:00  ·  KILLS 0  ·  PARRIES 0", 16, Color(0.88, 0.76, 0.59, 1.0)
		)
		stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_run_stats_labels.append(stats_label)
		stack.add_child(stats_label)
	var button := _make_button(button_text)
	button.custom_minimum_size = Vector2(250.0, 54.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(button)
	match key:
		"menu":
			button.pressed.connect(func() -> void: start_requested.emit())
		"pause":
			button.pressed.connect(func() -> void: resume_requested.emit())
			var restart_button := _make_button("Restart")
			restart_button.custom_minimum_size = Vector2(250.0, 48.0)
			restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			restart_button.pressed.connect(func() -> void: restart_requested.emit())
			stack.add_child(restart_button)
		_:
			button.pressed.connect(func() -> void: restart_requested.emit())
	_overlays[key] = overlay
	return overlay


func _add_key_badge(
	parent: HBoxContainer, icon_texture: Texture2D, key_text: String, hint: String
) -> void:
	var badge := HBoxContainer.new()
	badge.add_theme_constant_override("separation", 4)
	badge.tooltip_text = hint
	badge.add_child(_make_icon(icon_texture, Vector2(24.0, 24.0)))
	var label := _make_label(key_text, 10, Color(0.82, 0.76, 0.69, 1.0))
	badge.add_child(label)
	parent.add_child(badge)


func _make_panel(panel_position: Vector2, panel_size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = panel_position
	panel.size = panel_size
	panel.add_theme_stylebox_override(
		"panel", _make_flat_style(Color(0.055, 0.045, 0.055, 0.9), Color(0.49, 0.31, 0.19, 0.95), 2)
	)
	return panel


func _panel_content(panel: Control, inset: float) -> VBoxContainer:
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = inset
	content.offset_right = -inset
	content.offset_top = inset
	content.offset_bottom = -inset
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	return content


func _make_flat_style(background: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(7)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


func _make_icon(texture: Texture2D, icon_size: Vector2) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = icon_size
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color(0.97, 0.85, 0.66, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.8, 1.0))
	button.add_theme_stylebox_override(
		"normal", _make_flat_style(Color(0.22, 0.1, 0.075, 1.0), Color(0.75, 0.43, 0.21, 1.0), 2)
	)
	button.add_theme_stylebox_override(
		"hover", _make_flat_style(Color(0.37, 0.15, 0.08, 1.0), Color(1.0, 0.62, 0.28, 1.0), 2)
	)
	button.add_theme_stylebox_override(
		"pressed", _make_flat_style(Color(0.12, 0.07, 0.065, 1.0), Color(0.85, 0.45, 0.2, 1.0), 2)
	)
	return button


func _add_corner_frame(parent: Control, corner_size: float) -> void:
	for index in range(CORNER_TEXTURES.size()):
		var corner := _make_icon(CORNER_TEXTURES[index], Vector2(corner_size, corner_size))
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match index:
			0:
				corner.anchor_left = 0.0
				corner.anchor_right = 0.0
				corner.anchor_top = 0.0
				corner.anchor_bottom = 0.0
				corner.position = Vector2(2.0, 2.0)
			1:
				corner.anchor_left = 1.0
				corner.anchor_right = 1.0
				corner.anchor_top = 0.0
				corner.anchor_bottom = 0.0
				corner.position = Vector2(-corner_size - 2.0, 2.0)
			2:
				corner.anchor_left = 0.0
				corner.anchor_right = 0.0
				corner.anchor_top = 1.0
				corner.anchor_bottom = 1.0
				corner.position = Vector2(2.0, -corner_size - 2.0)
			_:
				corner.anchor_left = 1.0
				corner.anchor_right = 1.0
				corner.anchor_top = 1.0
				corner.anchor_bottom = 1.0
				corner.position = Vector2(-corner_size - 2.0, -corner_size - 2.0)
		parent.add_child(corner)


func _add_fullscreen_corner_frame(parent: Control) -> void:
	var size := Vector2(72.0, 72.0)
	for index in range(CORNER_TEXTURES.size()):
		var corner := _make_icon(CORNER_TEXTURES[index], size)
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match index:
			0:
				corner.anchor_left = 0.0
				corner.anchor_right = 0.0
				corner.anchor_top = 0.0
				corner.anchor_bottom = 0.0
				corner.position = Vector2(18.0, 18.0)
			1:
				corner.anchor_left = 1.0
				corner.anchor_right = 1.0
				corner.anchor_top = 0.0
				corner.anchor_bottom = 0.0
				corner.position = Vector2(-size.x - 18.0, 18.0)
			2:
				corner.anchor_left = 0.0
				corner.anchor_right = 0.0
				corner.anchor_top = 1.0
				corner.anchor_bottom = 1.0
				corner.position = Vector2(18.0, -size.y - 18.0)
			_:
				corner.anchor_left = 1.0
				corner.anchor_right = 1.0
				corner.anchor_top = 1.0
				corner.anchor_bottom = 1.0
				corner.position = Vector2(-size.x - 18.0, -size.y - 18.0)
		parent.add_child(corner)


func _on_player_health_changed(current_hp: int, max_hp: int) -> void:
	for child in _health_row.get_children():
		child.queue_free()
	var heart_count := ceili(float(max_hp) / 20.0)
	for index in range(heart_count):
		var heart_value := clampi(current_hp - index * 20, 0, 20)
		var heart_texture := HEART_EMPTY
		if heart_value >= 20:
			heart_texture = HEART_FULL
		elif heart_value > 0:
			heart_texture = HEART_HALF
		_health_row.add_child(_make_icon(heart_texture, Vector2(34.0, 34.0)))


func _on_gauge_changed(current_value: float, max_value: float) -> void:
	_gauge_bar.max_value = max_value
	_gauge_bar.value = current_value
	if current_value >= max_value:
		_orb_icon.texture = ORB_FULL
		_soul_icon.modulate = Color(1.0, 0.75, 0.32, 1.0)
		_soul_icon.self_modulate = Color(1.0, 0.75, 0.32, 1.0)
	else:
		_orb_icon.texture = ORB_CHARGING if current_value > 0.0 else ORB_EMPTY
		_soul_icon.modulate = Color(0.62, 0.58, 0.53, 0.72)
		_soul_icon.self_modulate = Color.WHITE


func _on_wave_changed(wave_number: int, total_waves: int) -> void:
	if wave_number <= 0:
		_wave_label.text = "Cathedral of Ash"
	else:
		_wave_label.text = "Wave %d/%d" % [wave_number, total_waves]


func _on_boss_spawned(boss_name: String, max_hp: int) -> void:
	_wave_label.text = "Sovereign Duel"
	_boss_max_hp = maxi(max_hp, 1)
	_boss_name_label.text = boss_name.to_upper()
	_boss_bar.max_value = _boss_max_hp
	_boss_bar.value = _boss_max_hp
	_boss_phase_label.text = "PHASE I"
	_boss_panel.visible = true
	_boss_panel.position.y += 28.0
	_boss_panel.modulate.a = 0.0
	var reveal := create_tween().set_parallel(true)
	reveal.tween_property(_boss_panel, "modulate:a", 1.0, 0.55)
	(
		reveal
		. tween_property(_boss_panel, "position:y", _boss_panel.position.y - 28.0, 0.55)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


func _on_boss_health_changed(current_hp: int, max_hp: int, phase: int) -> void:
	_boss_max_hp = maxi(max_hp, 1)
	_boss_bar.max_value = _boss_max_hp
	_boss_bar.value = clampi(current_hp, 0, _boss_max_hp)
	_boss_phase_label.text = "PHASE II" if phase == 2 else "PHASE I"


func _on_game_state_changed(new_state: int) -> void:
	for overlay in _overlays.values():
		overlay.visible = false
	match new_state:
		GameManager.GameState.MENU:
			_overlays["menu"].visible = true
		GameManager.GameState.PAUSED:
			_overlays["pause"].visible = true
		GameManager.GameState.GAME_OVER:
			_overlays["game_over"].visible = true
			_refresh_run_stats()
		GameManager.GameState.VICTORY:
			_overlays["victory"].visible = true
			_refresh_run_stats()


func _refresh_run_stats() -> void:
	var stats_text := (
		"TIME %s  ·  KILLS %d  ·  PARRIES %d"
		% [
			_format_time(GameManager.elapsed_time),
			GameManager.kills,
			GameManager.parries_landed,
		]
	)
	for stats_label in _run_stats_labels:
		stats_label.text = stats_text


func _format_time(total_seconds: float) -> String:
	var elapsed := maxi(roundi(total_seconds), 0)
	return "%02d:%02d" % [elapsed / 60, elapsed % 60]
