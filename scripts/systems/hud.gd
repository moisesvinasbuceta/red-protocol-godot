class_name RTSHUD
extends CanvasLayer

# =============================================================================
# RTSHUD — Menú de Escaramuza (2-4 Jugadores, Este vs Occidente) +
# Barra lateral clásica Red Alert + Caja de selección 2D en pantalla.
# =============================================================================

signal start_match_requested(faction_id: String, map_id: String, player_count: int, difficulty: String)
signal build_clicked(tab_key: String, item_id: String)
signal cancel_build_requested(tab_key: String, item_id: String)
signal mode_changed(mode_name: String)
signal toggle_pause_requested
signal center_hq_requested
signal select_army_requested

var _main: Node
var _sel_box_ctrl: Control
var _drag_rect: Rect2 = Rect2()
var _is_dragging: bool = false

# HUD refs
var _credits_lbl: Label
var _power_lbl: Label
var _power_bar: ProgressBar
var _low_power_lbl: Label
var _status_lbl: Label
var _alert_lbl: Label
var _alert_timer: float = 0.0
var _build_grid: GridContainer
var _tooltip_lbl: Label
var _pause_btn: Button
var _repair_btn: Button
var _sell_btn: Button
var _tab_btns: Dictionary = {}
var _active_tab: String = "base"

# Menu refs
var _menu_overlay: ColorRect
var _menu_title: Label
var _menu_sub: Label
var _sel_faction: String = GameData.FACTION_RED
var _sel_map: String = "iron_border"
var _sel_players: int = 2
var _sel_diff: String = "normal"

func setup(main_ref: Node) -> void:
	_main = main_ref
	_build_selection_overlay()
	_build_top_bar()
	_build_right_sidebar()
	_build_start_menu()

func _style_panel(bg: Color, border: Color, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _build_selection_overlay() -> void:
	_sel_box_ctrl = Control.new()
	_sel_box_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sel_box_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_box_ctrl.draw.connect(func():
		if _is_dragging:
			_sel_box_ctrl.draw_rect(_drag_rect, Color(0.22, 0.74, 0.98, 0.16), true)
			_sel_box_ctrl.draw_rect(_drag_rect, Color(0.22, 0.74, 0.98, 0.92), false, 2.0)
	)
	add_child(_sel_box_ctrl)

func set_drag_box(active: bool, rect: Rect2) -> void:
	_is_dragging = active
	_drag_rect = rect
	_sel_box_ctrl.queue_redraw()

func _build_top_bar() -> void:
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _style_panel(Color(0.08, 0.10, 0.14, 0.92), Color(0.26, 0.32, 0.42)))
	top.position = Vector2(10, 10)
	add_child(top)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	top.add_child(hbox)

	var title := Label.new()
	title.text = "RED PROTOCOL 3D"
	title.add_theme_color_override("font_color", Color(0.98, 0.75, 0.18))
	hbox.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.text = "| Escaramuza 3D"
	hbox.add_child(_status_lbl)

	_pause_btn = Button.new()
	_pause_btn.text = "⏸ Pausa (Espacio)"
	_pause_btn.pressed.connect(func(): toggle_pause_requested.emit())
	hbox.add_child(_pause_btn)

	var btn_army := Button.new()
	btn_army.text = "⚔ Ejército (E)"
	btn_army.pressed.connect(func(): select_army_requested.emit())
	hbox.add_child(btn_army)

	var btn_hq := Button.new()
	btn_hq.text = "🏠 Base (H)"
	btn_hq.pressed.connect(func(): center_hq_requested.emit())
	hbox.add_child(btn_hq)

	var btn_sfx := Button.new()
	btn_sfx.text = "🔊 Audio"
	btn_sfx.pressed.connect(func():
		AudioSynth.enabled = not AudioSynth.enabled
		btn_sfx.text = "🔊 Audio" if AudioSynth.enabled else "🔇 Silencio"
	)
	hbox.add_child(btn_sfx)

	var btn_menu := Button.new()
	btn_menu.text = "☰ Menú"
	btn_menu.pressed.connect(func(): show_menu("RED PROTOCOL: GUERRA FRÍA", "Configura una nueva escaramuza 3D"))
	hbox.add_child(btn_menu)

	_alert_lbl = Label.new()
	_alert_lbl.anchor_left = 0.5
	_alert_lbl.anchor_right = 0.5
	_alert_lbl.offset_left = -260
	_alert_lbl.offset_right = 260
	_alert_lbl.offset_top = 64
	_alert_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	_alert_lbl.add_theme_font_size_override("font_size", 18)
	_alert_lbl.visible = false
	add_child(_alert_lbl)

func _build_right_sidebar() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -310
	panel.offset_right = 0
	panel.add_theme_stylebox_override("panel", _style_panel(Color(0.09, 0.11, 0.15, 0.96), Color(0.28, 0.34, 0.44), 0))
	add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	# Créditos + Energía
	var res_row := HBoxContainer.new()
	vb.add_child(res_row)
	_credits_lbl = Label.new()
	_credits_lbl.text = "$2000"
	_credits_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_credits_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.18))
	_credits_lbl.add_theme_font_size_override("font_size", 22)
	res_row.add_child(_credits_lbl)

	_power_lbl = Label.new()
	_power_lbl.text = "⚡ +100 / 35"
	_power_lbl.add_theme_color_override("font_color", Color(0.25, 0.90, 0.52))
	res_row.add_child(_power_lbl)

	_power_bar = ProgressBar.new()
	_power_bar.max_value = 100
	_power_bar.value = 100
	_power_bar.show_percentage = false
	_power_bar.custom_minimum_size = Vector2(0, 12)
	vb.add_child(_power_bar)

	_low_power_lbl = Label.new()
	_low_power_lbl.text = "⚡ BAJA TENSIÓN — TESLA / PRISMA OFF"
	_low_power_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_low_power_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.38))
	_low_power_lbl.visible = false
	vb.add_child(_low_power_lbl)

	# Botones Reparar / Vender
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	vb.add_child(tools)
	_repair_btn = Button.new()
	_repair_btn.text = "🔧 Reparar"
	_repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repair_btn.pressed.connect(func(): mode_changed.emit("repair"))
	tools.add_child(_repair_btn)

	_sell_btn = Button.new()
	_sell_btn.text = "💰 Vender (+50%)"
	_sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_btn.pressed.connect(func(): mode_changed.emit("sell"))
	tools.add_child(_sell_btn)

	# Pestañas Base / Defensa / Tropas
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	for pair in [["base", "🏭 Base"], ["defense", "🛡 Defensa"], ["units", "⚔ Tropas/Aire"]]:
		var btn := Button.new()
		btn.text = pair[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tk: String = pair[0]
		btn.pressed.connect(func():
			_active_tab = tk
			rebuild_build_grid()
		)
		tabs.add_child(btn)
		_tab_btns[tk] = btn

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_build_grid = GridContainer.new()
	_build_grid.columns = 2
	_build_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_grid.add_theme_constant_override("h_separation", 6)
	_build_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_build_grid)

	_tooltip_lbl = Label.new()
	_tooltip_lbl.text = "Clic izq. para producir/colocar. Clic der. en mapa para mover/atacar. Rueda del ratón para Zoom 3D."
	_tooltip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_lbl.custom_minimum_size = Vector2(0, 68)
	_tooltip_lbl.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	vb.add_child(_tooltip_lbl)

func _build_start_menu() -> void:
	_menu_overlay = ColorRect.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.color = Color(0.04, 0.05, 0.08, 0.88)
	add_child(_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 0)
	card.add_theme_stylebox_override("panel", _style_panel(Color(0.10, 0.13, 0.18, 0.98), Color(0.95, 0.65, 0.14), 8))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_menu_title = Label.new()
	_menu_title.text = "RED PROTOCOL — GUERRA FRÍA 3D"
	_menu_title.add_theme_font_size_override("font_size", 26)
	_menu_title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.22))
	vb.add_child(_menu_title)

	_menu_sub = Label.new()
	_menu_sub.text = "Hito 1 Godot 4: Pacto Rojo vs Alianza Occidental • Tierra, Aire, Antiaéreos y Escaramuzas 2-4 Jugadores"
	_menu_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_menu_sub)

	# Selector de Facción
	var fac_lbl := Label.new(); fac_lbl.text = "1. Elige tu Civilización:"; vb.add_child(fac_lbl)
	var fac_row := HBoxContainer.new(); fac_row.add_theme_constant_override("separation", 8); vb.add_child(fac_row)
	var btn_red := Button.new(); btn_red.text = "🔴 PACTO ROJO (Tesla + Apocalipsis + MiG + Kirov)"; btn_red.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn_west := Button.new(); btn_west.text = "🔵 ALIANZA OCCIDENTAL (Prisma + Abrams + Apache + SAM)"; btn_west.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_red.pressed.connect(func():
		_sel_faction = GameData.FACTION_RED
		btn_red.modulate = Color(1.2, 0.85, 0.85); btn_west.modulate = Color(0.7, 0.7, 0.7)
	)
	btn_west.pressed.connect(func():
		_sel_faction = GameData.FACTION_WEST
		btn_west.modulate = Color(0.85, 1.0, 1.25); btn_red.modulate = Color(0.7, 0.7, 0.7)
	)
	btn_red.modulate = Color(1.2, 0.85, 0.85); btn_west.modulate = Color(0.7, 0.7, 0.7)
	fac_row.add_child(btn_red); fac_row.add_child(btn_west)

	# Selector de Mapa
	var map_lbl := Label.new(); map_lbl.text = "2. Elige el Mapa:"; vb.add_child(map_lbl)
	var map_row := HBoxContainer.new(); map_row.add_theme_constant_override("separation", 8); vb.add_child(map_row)
	var btn_m1 := Button.new(); btn_m1.text = "🌉 Frontera de Hierro"; btn_m1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn_m2 := Button.new(); btn_m2.text = "🌊 Bahía Guerra Fría (Mar + Puentes)"; btn_m2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_m1.pressed.connect(func(): _sel_map = "iron_border"; btn_m1.modulate = Color(1.2, 1.1, 0.8); btn_m2.modulate = Color(0.7, 0.7, 0.7))
	btn_m2.pressed.connect(func(): _sel_map = "burning_archipelago"; btn_m2.modulate = Color(0.85, 1.1, 1.25); btn_m1.modulate = Color(0.7, 0.7, 0.7))
	btn_m1.modulate = Color(1.2, 1.1, 0.8); btn_m2.modulate = Color(0.7, 0.7, 0.7)
	map_row.add_child(btn_m1); map_row.add_child(btn_m2)

	# Selector de Jugadores (2, 3, 4) y Dificultad
	var cfg_row := HBoxContainer.new(); cfg_row.add_theme_constant_override("separation", 10); vb.add_child(cfg_row)
	var pl_opt := OptionButton.new()
	pl_opt.add_item("2 Jugadores (1 vs 1)", 2)
	pl_opt.add_item("3 Jugadores (Todos contra todos)", 3)
	pl_opt.add_item("4 Jugadores (Guerra Total 4 bandos)", 4)
	pl_opt.item_selected.connect(func(idx: int): _sel_players = pl_opt.get_item_id(idx))
	cfg_row.add_child(pl_opt)

	var diff_opt := OptionButton.new()
	diff_opt.add_item("Dificultad: Normal", 0)
	diff_opt.add_item("Dificultad: Veterano", 1)
	diff_opt.item_selected.connect(func(idx: int): _sel_diff = "hard" if idx == 1 else "normal")
	cfg_row.add_child(diff_opt)

	var tips := Label.new()
	tips.text = "Controles: Arrastrar Clic Izq. seleccionar (tierra y aire) • Clic Der. mover/atacar • WASD mover cámara • Rueda ratón zoom • Espacio Pausa Táctica."
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tips.add_theme_color_override("font_color", Color(0.72, 0.78, 0.86))
	vb.add_child(tips)

	var start_btn := Button.new()
	start_btn.text = "▶ DESPLEGAR BASE Y COMENZAR"
	start_btn.custom_minimum_size = Vector2(0, 44)
	start_btn.pressed.connect(func():
		_menu_overlay.visible = false
		start_match_requested.emit(_sel_faction, _sel_map, _sel_players, _sel_diff)
	)
	vb.add_child(start_btn)

func show_menu(title_txt: String, sub_txt: String) -> void:
	_menu_title.text = title_txt
	_menu_sub.text = sub_txt
	_menu_overlay.visible = true

func show_alert(msg: String) -> void:
	_alert_lbl.text = msg
	_alert_lbl.visible = true
	_alert_timer = 3.6
	AudioSynth.play_sfx("ui_alert")

func rebuild_build_grid() -> void:
	for ch in _build_grid.get_children():
		ch.queue_free()
	if _main == null:
		return
	var fac_id: String = str(_main.get("player_faction"))
	var fac: Dictionary = GameData.FACTIONS[fac_id]
	var ids: Array = fac["buildings"] if _active_tab == "base" else (fac["defenses"] if _active_tab == "defense" else fac["units"])

	for item_id in ids:
		var id_s: String = str(item_id)
		var is_unit := _active_tab == "units"
		var def: Dictionary = GameData.UNITS[id_s] if is_unit else GameData.BUILDINGS[id_s]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(132, 68)
		btn.name = "Btn_" + id_s
		btn.set_meta("item_id", id_s)
		btn.set_meta("tab_key", _active_tab)
		btn.mouse_entered.connect(func():
			_tooltip_lbl.text = "%s ($%d): %s" % [str(def["name"]), int(def["cost"]), str(def["desc"])]
		)
		btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				cancel_build_requested.emit(_active_tab, id_s)
		)
		btn.pressed.connect(func(): build_clicked.emit(_active_tab, id_s))
		_build_grid.add_child(btn)

	update_hud()

func update_hud() -> void:
	if _main == null or not bool(_main.get("match_active")):
		return
	var creds: int = int(floor(float(_main.call("get_player_credits", 0))))
	_credits_lbl.text = "$%d" % creds
	var pgen: int = int(_main.call("get_power_gen", 0))
	var puse: int = int(_main.call("get_power_use", 0))
	var low_p: bool = puse > pgen
	_power_lbl.text = "⚡ +%d / %d" % [pgen, puse]
	_power_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35) if low_p else Color(0.25, 0.90, 0.52))
	_power_bar.value = 20.0 if low_p else clampf(float(pgen) / maxf(1.0, float(puse + 20)) * 100.0, 20.0, 100.0)
	_low_power_lbl.visible = low_p

	var alive_enemies: int = int(_main.call("get_alive_enemy_count"))
	_status_lbl.text = "| Rivales activos: %d" % alive_enemies
	_pause_btn.text = "▶ Reanudar" if bool(_main.get("paused")) else "⏸ Pausa (Espacio)"

	var mode: String = str(_main.get("cursor_mode"))
	_repair_btn.modulate = Color(0.6, 1.1, 1.3) if mode == "repair" else Color.WHITE
	_sell_btn.modulate = Color(1.3, 1.1, 0.5) if mode == "sell" else Color.WHITE

	# Sincronizar estado de botones de la barra lateral
	var queues: Dictionary = _main.get("player_queues")
	for child in _build_grid.get_children():
		var btn: Button = child as Button
		if btn == null:
			continue
		var id_s: String = str(btn.get_meta("item_id"))
		var tk: String = str(btn.get_meta("tab_key"))
		var is_unit: bool = tk == "units"
		var def: Dictionary = GameData.UNITS[id_s] if is_unit else GameData.BUILDINGS[id_s]
		var cost: int = int(def["cost"])
		var req_ok: bool = true
		if is_unit:
			req_ok = bool(_main.call("has_building_type", 0, str(def["producer"])))
			if def.has("req"):
				req_ok = req_ok and bool(_main.call("has_building_type", 0, str(def["req"])))
		elif def.has("req"):
			req_ok = bool(_main.call("has_building_type", 0, str(def["req"])))

		var q = queues.get(tk, null)
		var is_q: bool = q != null and str(q["id"]) == id_s
		var is_ready: bool = is_q and bool(q.get("ready", false))
		var busy_other: bool = q != null and str(q["id"]) != id_s

		btn.disabled = (not req_ok) or busy_other or ((not is_q) and creds < cost)
		var sub: String = ""
		if is_ready:
			sub = "▶ COLOCAR"
			btn.modulate = Color(0.65, 1.35, 0.75)
		elif is_q:
			var pct: int = int(float(q["progress"]) / float(q["total"]) * 100.0)
			sub = ("x%d (%d%%)" % [int(q.get("count", 1)), pct]) if is_unit else ("%d%%" % pct)
			btn.modulate = Color(0.8, 1.1, 1.3)
		elif not req_ok:
			var req_key: String = str(def["producer"]) if (is_unit and not bool(_main.call("has_building_type", 0, str(def["producer"])))) else str(def.get("req", ""))
			sub = "Req: " + str(GameData.BUILDINGS[req_key]["name"])
			btn.modulate = Color(0.75, 0.75, 0.75)
		else:
			var air_tag: String = " ✈" if (is_unit and str(def.get("layer", "ground")) == "air") else ""
			sub = "$%d%s" % [cost, air_tag]
			btn.modulate = Color.WHITE

		btn.text = "%s\n%s" % [str(def["name"]), sub]

func _process(delta: float) -> void:
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			_alert_lbl.visible = false
