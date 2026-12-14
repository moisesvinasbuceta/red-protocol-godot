extends Node3D

# =============================================================================
# RED PROTOCOL — Orquestador Principal 3D (Godot 4 Forward Plus)
# Iluminación PBR + HDR Bloom, Escaramuzas 2-4 Jugadores, Tierra + Aire + AA
# =============================================================================

var map_builder: MapBuilder
var vfx: VFXManager
var cam_rig: CameraRig
var hud: RTSHUD
var entities_root: Node3D
var ghost_node: Node3D

var match_active: bool = false
var paused: bool = false
var player_faction: String = GameData.FACTION_RED
var cursor_mode: String = "normal" # normal | repair | sell
var placing_item: Dictionary = {} # { tab, id }

var buildings: Array[RTSBuilding] = []
var units: Array[RTSUnit] = []
var selected_units: Array[RTSUnit] = []
var ai_commanders: Array[AICommander] = []

var credits: Dictionary = {}
var power_gen: Dictionary = {}
var power_use: Dictionary = {}
var player_factions: Dictionary = {}
var player_colors: Dictionary = {}
var player_queues: Dictionary = {"base": null, "defense": null, "units": null}

var _mouse_down: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _hud_tick: float = 0.0
var _last_attack_alert: float = -20.0
var _elapsed: float = 0.0

func _ready() -> void:
	_setup_environment_and_lights()

	map_builder = MapBuilder.new()
	add_child(map_builder)

	entities_root = Node3D.new()
	add_child(entities_root)

	vfx = VFXManager.new()
	add_child(vfx)

	cam_rig = CameraRig.new()
	add_child(cam_rig)

	hud = RTSHUD.new()
	add_child(hud)
	hud.setup(self)
	hud.start_match_requested.connect(_start_new_match)
	hud.build_clicked.connect(_on_build_clicked)
	hud.cancel_build_requested.connect(_on_cancel_build)
	hud.mode_changed.connect(_on_mode_changed)
	hud.toggle_pause_requested.connect(_toggle_pause)
	hud.center_hq_requested.connect(_center_on_player_hq)
	hud.select_army_requested.connect(_select_all_player_army)

	# Fondo inicial 3D visible detrás del menú
	map_builder.build_map("iron_border")
	cam_rig.focus_on(Vector3(-35, 0, 35))

func _setup_environment_and_lights() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.08, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.36, 0.44)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.28
	env.fog_enabled = true
	env.fog_light_color = Color(0.24, 0.22, 0.20)
	env.fog_density = 0.0022
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.80)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	add_child(sun)

func _start_new_match(fac_id: String, map_id: String, player_count: int, diff: String) -> void:
	# Limpiar partida previa
	for ch in entities_root.get_children(): ch.queue_free()
	if is_instance_valid(ghost_node): ghost_node.queue_free()
	buildings.clear(); units.clear(); selected_units.clear(); ai_commanders.clear()
	credits.clear(); power_gen.clear(); power_use.clear(); player_factions.clear(); player_colors.clear()
	player_queues = {"base": null, "defense": null, "units": null}
	placing_item.clear(); cursor_mode = "normal"; paused = false; _elapsed = 0.0

	player_faction = fac_id
	map_builder.build_map(map_id)
	cam_rig.bounds = map_builder.map_size * 0.48
	var spawns := map_builder.get_spawn_points(player_count)

	for p in range(player_count):
		var pf: String = fac_id if p == 0 else (GameData.FACTION_WEST if (p % 2 == 1 and fac_id == GameData.FACTION_RED) else GameData.FACTION_RED)
		if p > 1:
			pf = GameData.FACTION_RED if p % 2 == 0 else GameData.FACTION_WEST
		player_factions[p] = pf
		var col: Color = GameData.FACTIONS[pf]["color"] if p < 2 else GameData.TEAM_COLORS[p]
		player_colors[p] = col
		credits[p] = 2000.0 if p == 0 else 2200.0

		var base_p: Vector3 = spawns[p]
		var inward := (-base_p).normalized()
		var right := Vector3(-inward.z, 0, inward.x)

		# Base inicial asimétrica por civilización
		_spawn_building(p, "hq", base_p)
		_spawn_building(p, "power_red" if pf == GameData.FACTION_RED else "power_west", base_p - inward * 10.0 - right * 6.0)
		var ref := _spawn_building(p, "refinery", base_p + right * 11.0)
		_spawn_unit(p, "harvester", ref.global_position + inward * 8.0)

		if p == 0:
			# Tropas iniciales del jugador humano
			if pf == GameData.FACTION_RED:
				_spawn_unit(0, "conscript", base_p + inward * 12.0 - right * 3.0)
				_spawn_unit(0, "rpg_trooper", base_p + inward * 12.0 + right * 3.0)
				_spawn_unit(0, "heavy_tank", base_p + inward * 15.0)
			else:
				_spawn_unit(0, "ranger", base_p + inward * 12.0 - right * 3.0)
				_spawn_unit(0, "javelin_trooper", base_p + inward * 12.0 + right * 3.0)
				_spawn_unit(0, "abrams_tank", base_p + inward * 15.0)
		else:
			# Base IA completa con defensas AA + Tierra + Aeródromo
			_spawn_building(p, "power_red" if pf == GameData.FACTION_RED else "power_west", base_p - right * 10.0)
			_spawn_building(p, "barracks", base_p + inward * 9.0 - right * 8.0)
			_spawn_building(p, "factory", base_p + inward * 10.0 + right * 7.0)
			_spawn_building(p, "airfield_red" if pf == GameData.FACTION_RED else "airfield_west", base_p - inward * 11.0 + right * 7.0)
			_spawn_building(p, "flak_aa" if pf == GameData.FACTION_RED else "sam_site", base_p + inward * 16.0 - right * 5.0)
			_spawn_building(p, "pillbox" if pf == GameData.FACTION_RED else "vulcan_turret", base_p + inward * 16.0 + right * 5.0)
			_spawn_unit(p, "heavy_tank" if pf == GameData.FACTION_RED else "abrams_tank", base_p + inward * 20.0)
			var ai := AICommander.new()
			ai.setup(p, pf, diff)
			ai_commanders.append(ai)

	_recalc_all_power()
	match_active = true
	hud.rebuild_build_grid()
	_center_on_player_hq()
	hud.show_alert("BASE DESPLEGADA — ¡DESTRUYE LOS CENTROS DE MANDO RIVALES!")
	AudioSynth.play_sfx("ui_ready")

func _spawn_building(owner_id: int, b_id: String, pos: Vector3) -> RTSBuilding:
	var b := RTSBuilding.new()
	b.setup(b_id, owner_id, player_colors[owner_id], self)
	b.position = Vector3(pos.x, 0.0, pos.z)
	entities_root.add_child(b)
	buildings.append(b)
	_recalc_all_power()
	return b

func _spawn_unit(owner_id: int, u_id: String, pos: Vector3) -> RTSUnit:
	var u := RTSUnit.new()
	u.setup(u_id, owner_id, player_colors[owner_id], self)
	var alt: float = float(u.def.get("altitude", 0.0))
	u.position = Vector3(pos.x, alt, pos.z)
	entities_root.add_child(u)
	units.append(u)
	return u

func spawn_unit_for_player(owner_id: int, u_id: String) -> RTSUnit:
	var def: Dictionary = GameData.UNITS[u_id]
	var prod_id: String = str(def["producer"])
	var prod: RTSBuilding = null
	for b in buildings:
		if is_instance_valid(b) and not b.is_dead and b.owner_id == owner_id and b.building_id == prod_id:
			prod = b
			break
	if prod == null:
		return null
	var offset := Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(5.0, 9.0))
	return _spawn_unit(owner_id, u_id, prod.global_position + offset)

func _recalc_all_power() -> void:
	for p in player_factions.keys():
		power_gen[p] = 0
		power_use[p] = 0
	for b in buildings:
		if not is_instance_valid(b) or b.is_dead: continue
		var pw: int = int(b.def["power"])
		if pw > 0: power_gen[b.owner_id] = int(power_gen.get(b.owner_id, 0)) + pw
		else: power_use[b.owner_id] = int(power_use.get(b.owner_id, 0)) + (-pw)

# =============================================================================
# PRODUCTION QUEUES & PLACEMENT
# =============================================================================
func _on_build_clicked(tab_key: String, item_id: String) -> void:
	if not match_active: return
	var q = player_queues[tab_key]
	if tab_key == "units":
		var def: Dictionary = GameData.UNITS[item_id]
		var cost: int = int(def["cost"])
		if float(credits[0]) < float(cost): return
		if q == null:
			credits[0] = float(credits[0]) - float(cost)
			player_queues["units"] = {"id": item_id, "progress": 0.0, "total": float(def["time"]), "count": 1}
		elif str(q["id"]) == item_id and int(q["count"]) < 9:
			credits[0] = float(credits[0]) - float(cost)
			q["count"] = int(q["count"]) + 1
	else:
		var def: Dictionary = GameData.BUILDINGS[item_id]
		var cost: int = int(def["cost"])
		if q != null and str(q["id"]) == item_id and bool(q["ready"]):
			_start_placing(tab_key, item_id)
		elif q == null and float(credits[0]) >= float(cost):
			credits[0] = float(credits[0]) - float(cost)
			player_queues[tab_key] = {"id": item_id, "progress": 0.0, "total": float(def["time"]), "ready": false, "paid": cost}
	hud.update_hud()

func _on_cancel_build(tab_key: String, item_id: String) -> void:
	var q = player_queues[tab_key]
	if q == null or str(q["id"]) != item_id: return
	if tab_key == "units":
		var cost: int = int(GameData.UNITS[item_id]["cost"])
		credits[0] = float(credits[0]) + float(cost)
		q["count"] = int(q["count"]) - 1
		if int(q["count"]) <= 0: player_queues["units"] = null
	else:
		credits[0] = float(credits[0]) + float(q.get("paid", 0))
		player_queues[tab_key] = null
		_clear_ghost()
	hud.update_hud()

func _start_placing(tab_key: String, item_id: String) -> void:
	cursor_mode = "normal"
	placing_item = {"tab": tab_key, "id": item_id}
	_clear_ghost()
	ghost_node = MeshFactory.build_building_mesh(str(GameData.BUILDINGS[item_id]["mesh"]), Color(0.2, 0.95, 0.45))
	add_child(ghost_node)

func _clear_ghost() -> void:
	placing_item.clear()
	if is_instance_valid(ghost_node):
		ghost_node.queue_free()
		ghost_node = null

func _can_place_at(world_pos: Vector3, b_id: String) -> bool:
	if not map_builder.is_ground_passable(world_pos): return false
	var fp: float = float(GameData.BUILDINGS[b_id]["footprint"])
	var near_base := false
	for b in buildings:
		if not is_instance_valid(b) or b.is_dead: continue
		var d := world_pos.distance_to(b.global_position)
		if d < (fp + float(b.def["footprint"])) * 0.52: return false
		if b.owner_id == 0 and b.building_id != "wall" and d <= 34.0: near_base = true
	return near_base

func _on_mode_changed(mode_name: String) -> void:
	_clear_ghost()
	cursor_mode = "normal" if cursor_mode == mode_name else mode_name
	hud.update_hud()

func _toggle_pause() -> void:
	if not match_active: return
	paused = not paused
	hud.update_hud()

func _center_on_player_hq() -> void:
	for b in buildings:
		if is_instance_valid(b) and not b.is_dead and b.owner_id == 0 and b.building_id == "hq":
			cam_rig.focus_on(b.global_position)
			return

func _select_all_player_army() -> void:
	_clear_selection()
	for u in units:
		if is_instance_valid(u) and not u.is_dead and u.owner_id == 0 and not bool(u.def.get("is_harvester", false)):
			u.set_selected(true)
			selected_units.append(u)

func _clear_selection() -> void:
	for u in selected_units:
		if is_instance_valid(u): u.set_selected(false)
	selected_units.clear()

# =============================================================================
# INPUT (SELECCIÓN 3D TIERRA/AIRE, COLOCACIÓN Y ÓRDENES)
# =============================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not match_active: return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event
		if ke.keycode == KEY_SPACE: _toggle_pause()
		elif ke.keycode == KEY_H: _center_on_player_hq()
		elif ke.keycode == KEY_E: _select_all_player_army()
		elif ke.keycode == KEY_ESCAPE: _clear_ghost(); cursor_mode = "normal"; hud.update_hud()
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var vp_size := get_viewport().get_visible_rect().size
		if mb.position.x > vp_size.x - 310.0:
			return # Clic dentro de la barra lateral

		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var gpos := cam_rig.screen_to_ground(mb.position)
				if not placing_item.is_empty():
					var b_id: String = str(placing_item["id"])
					if _can_place_at(gpos, b_id):
						var nb := _spawn_building(0, b_id, gpos)
						if b_id == "refinery":
							_spawn_unit(0, "harvester", nb.global_position + Vector3(0, 0, 7.5))
						player_queues[str(placing_item["tab"])] = null
						_clear_ghost()
						AudioSynth.play_sfx("ui_ready")
						hud.update_hud()
					else:
						hud.show_alert("No se puede construir aquí (debe ser suelo despejado cerca de tu base)")
					return
				if cursor_mode == "repair" or cursor_mode == "sell":
					var b := _pick_building_near(gpos, 0)
					if is_instance_valid(b):
						if cursor_mode == "repair": b.repairing = not b.repairing
						elif cursor_mode == "sell" and b.building_id != "hq":
							credits[0] = float(credits[0]) + float(b.def["cost"]) * 0.5
							b.is_dead = true
							on_building_destroyed(b)
					return
				_mouse_down = true
				_drag_start = mb.position
				_is_dragging = false
			else:
				if _mouse_down:
					if _is_dragging:
						var rect := Rect2(_drag_start, mb.position - _drag_start).abs()
						_box_select_units(rect)
					else:
						_single_select(mb.position)
					_mouse_down = false
					_is_dragging = false
					hud.set_drag_box(false, Rect2())

		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if not placing_item.is_empty(): _clear_ghost(); return
			if cursor_mode != "normal": cursor_mode = "normal"; hud.update_hud(); return
			_issue_right_click_order(mb.position)

	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if not placing_item.is_empty() and is_instance_valid(ghost_node):
			var gp := cam_rig.screen_to_ground(mm.position)
			ghost_node.position = Vector3(gp.x, 0.1, gp.z)
		elif _mouse_down and mm.position.distance_to(_drag_start) > 8.0:
			_is_dragging = true
			hud.set_drag_box(true, Rect2(_drag_start, mm.position - _drag_start).abs())

func _box_select_units(rect: Rect2) -> void:
	_clear_selection()
	for u in units:
		if not is_instance_valid(u) or u.is_dead or u.owner_id != 0: continue
		if bool(u.def.get("is_harvester", false)): continue
		var sp := cam_rig.camera.unproject_position(u.global_position)
		if rect.has_point(sp):
			u.set_selected(true)
			selected_units.append(u)

func _single_select(screen_pos: Vector2) -> void:
	_clear_selection()
	var best: RTSUnit = null
	var best_d := 34.0
	for u in units:
		if not is_instance_valid(u) or u.is_dead or u.owner_id != 0: continue
		var sp := cam_rig.camera.unproject_position(u.global_position)
		var d := sp.distance_to(screen_pos)
		if d < best_d: best_d = d; best = u
	if is_instance_valid(best):
		best.set_selected(true)
		selected_units.append(best)

func _issue_right_click_order(screen_pos: Vector2) -> void:
	if selected_units.is_empty(): return
	# Comprobar si el clic cae sobre una unidad enemiga (tierra o aire!)
	var enemy_u: RTSUnit = null
	var best_d := 36.0
	for u in units:
		if not is_instance_valid(u) or u.is_dead or u.owner_id == 0: continue
		var sp := cam_rig.camera.unproject_position(u.global_position)
		var d := sp.distance_to(screen_pos)
		if d < best_d: best_d = d; enemy_u = u

	var gpos := cam_rig.screen_to_ground(screen_pos)
	var enemy_b: RTSBuilding = _pick_building_near(gpos, -1) if enemy_u == null else null
	if is_instance_valid(enemy_b) and enemy_b.owner_id == 0: enemy_b = null

	var cols := int(ceil(sqrt(float(selected_units.size()))))
	for i in range(selected_units.size()):
		var u: RTSUnit = selected_units[i]
		if not is_instance_valid(u) or u.is_dead: continue
		if is_instance_valid(enemy_u):
			u.command_attack(enemy_u)
		elif is_instance_valid(enemy_b):
			u.command_attack(enemy_b)
		else:
			var ox := (float(i % cols) - float(cols - 1) * 0.5) * 4.2
			var oz := (float(i / cols) - float(cols - 1) * 0.5) * 4.2
			u.command_move(gpos + Vector3(ox, 0, oz), true)

func _pick_building_near(gpos: Vector3, filter_owner: int) -> RTSBuilding:
	for b in buildings:
		if not is_instance_valid(b) or b.is_dead: continue
		if filter_owner >= 0 and b.owner_id != filter_owner: continue
		if gpos.distance_to(b.global_position) <= float(b.def["footprint"]) * 0.65:
			return b
	return null

# =============================================================================
# SIMULATION TICK & COMBAT HELPERS
# =============================================================================
func _process(delta: float) -> void:
	if not match_active or paused:
		return
	var dt := minf(delta, 0.05)
	_elapsed += dt

	# Colas de producción del jugador humano
	var p_low: bool = int(power_use.get(0, 0)) > int(power_gen.get(0, 0))
	var bspd := 0.5 if p_low else 1.0
	for tk in ["base", "defense"]:
		var q = player_queues[tk]
		if q != null and not bool(q["ready"]):
			q["progress"] = float(q["progress"]) + dt * bspd
			if float(q["progress"]) >= float(q["total"]):
				q["progress"] = q["total"]; q["ready"] = true
				hud.show_alert("✔ %s LISTO PARA COLOCAR" % str(GameData.BUILDINGS[str(q["id"])]["name"]).to_upper())
				AudioSynth.play_sfx("ui_ready")

	var uq = player_queues["units"]
	if uq != null:
		uq["progress"] = float(uq["progress"]) + dt * bspd
		if float(uq["progress"]) >= float(uq["total"]):
			var uid: String = str(uq["id"])
			spawn_unit_for_player(0, uid)
			AudioSynth.play_sfx("ui_ready")
			uq["count"] = int(uq["count"]) - 1
			var cost: int = int(GameData.UNITS[uid]["cost"])
			if int(uq["count"]) > 0 and float(credits[0]) >= float(cost):
				credits[0] = float(credits[0]) - float(cost)
				uq["progress"] = 0.0
			else:
				player_queues["units"] = null

	for b in buildings:
		if is_instance_valid(b) and not b.is_dead:
			var low_p: bool = int(power_use.get(b.owner_id, 0)) > int(power_gen.get(b.owner_id, 0))
			b.tick(dt, low_p, vfx)

	for u in units:
		if is_instance_valid(u) and not u.is_dead:
			u.tick(dt, map_builder, vfx, units)

	for ai in ai_commanders:
		ai.tick(dt, self)

	_hud_tick += dt
	if _hud_tick >= 0.14:
		_hud_tick = 0.0
		hud.update_hud()

# Helpers invocados por edificios, unidades, IA y VFX
func get_player_credits(p: int) -> float: return float(credits.get(p, 0.0))
func get_power_gen(p: int) -> int: return int(power_gen.get(p, 0))
func get_power_use(p: int) -> int: return int(power_use.get(p, 0))
func spend_credits(p: int, amt: float) -> bool:
	if float(credits.get(p, 0.0)) >= amt:
		credits[p] = float(credits[p]) - amt
		return true
	return false
func deposit_credits(p: int, amt: int) -> void:
	credits[p] = float(credits.get(p, 0.0)) + float(amt)
	if p == 0: AudioSynth.play_sfx("ui_ready", -6.0)
func deposit_credits_silent(p: int, amt: float) -> void:
	credits[p] = float(credits.get(p, 0.0)) + amt
func add_camera_shake(amt: float) -> void: cam_rig.add_shake(amt)
func show_alert(msg: String) -> void: hud.show_alert(msg)

func notify_base_under_attack() -> void:
	if _elapsed - _last_attack_alert > 12.0:
		_last_attack_alert = _elapsed
		hud.show_alert("⚠ ¡BASE BAJO ATAQUE!")

func is_player_alive(p: int) -> bool:
	return has_building_type(p, "hq")

func has_building_type(p: int, b_id: String) -> bool:
	for b in buildings:
		if is_instance_valid(b) and not b.is_dead and b.owner_id == p and b.building_id == b_id:
			return true
	return false

func find_friendly_refinery(p: int, from_pos: Vector3) -> Node3D:
	var best: Node3D = null; var bd := 1e9
	for b in buildings:
		if is_instance_valid(b) and not b.is_dead and b.owner_id == p and b.building_id == "refinery":
			var d := from_pos.distance_to(b.global_position)
			if d < bd: bd = d; best = b
	return best

func find_nearest_enemy_hq(my_id: int) -> Node3D:
	var my_pos := Vector3.ZERO
	for b in buildings:
		if is_instance_valid(b) and not b.is_dead and b.owner_id == my_id and b.building_id == "hq":
			my_pos = b.global_position; break
	var best: Node3D = null; var bd := 1e9
	for b in buildings:
		if is_instance_valid(b) and not b.is_dead and b.owner_id != my_id and b.building_id == "hq":
			var d := my_pos.distance_to(b.global_position)
			if d < bd: bd = d; best = b
	return best

func find_nearest_enemy_unit(from_pos: Vector3, my_id: int, max_range: float, targets_mode: String) -> Node3D:
	return find_nearest_enemy_unit_excluding(from_pos, my_id, max_range, targets_mode, null)

func find_nearest_enemy_unit_excluding(from_pos: Vector3, my_id: int, max_range: float, targets_mode: String, exclude: Node3D) -> Node3D:
	var best: Node3D = null; var bd := max_range
	for u in units:
		if not is_instance_valid(u) or u.is_dead or u.owner_id == my_id or u == exclude: continue
		if targets_mode == "ground" and u.is_air: continue
		if targets_mode == "air" and not u.is_air: continue
		var d := Vector2(u.global_position.x - from_pos.x, u.global_position.z - from_pos.z).length()
		if d < bd: bd = d; best = u
	return best

func find_nearest_enemy_building(from_pos: Vector3, my_id: int, max_range: float) -> Node3D:
	var best: Node3D = null; var bd := max_range
	for b in buildings:
		if not is_instance_valid(b) or b.is_dead or b.owner_id == my_id: continue
		var d := Vector2(b.global_position.x - from_pos.x, b.global_position.z - from_pos.z).length()
		if d < bd: bd = d; best = b
	return best

func apply_splash_damage(center: Vector3, radius: float, dmg: float, attacker_id: int, hit_air: bool) -> void:
	for u in units:
		if not is_instance_valid(u) or u.is_dead or u.owner_id == attacker_id: continue
		if u.is_air and not hit_air: continue
		if not u.is_air and hit_air and center.y > 4.0: continue
		var d := u.global_position.distance_to(center)
		if d <= radius:
			u.take_damage(dmg * (1.0 - d / (radius * 1.45)), attacker_id)
	if not hit_air:
		for b in buildings:
			if not is_instance_valid(b) or b.is_dead or b.owner_id == attacker_id: continue
			var d := b.global_position.distance_to(center) - float(b.def["footprint"]) * 0.35
			if d <= radius:
				b.take_damage(dmg * 0.85, attacker_id)

func on_unit_destroyed(u: RTSUnit) -> void:
	vfx.spawn_explosion(u.global_position, 1.15 if u.is_air else 0.9, not u.is_air)
	cam_rig.add_shake(0.35 if u.is_air else 0.18)
	selected_units.erase(u)
	units.erase(u)
	u.queue_free()

func on_building_destroyed(b: RTSBuilding) -> void:
	vfx.spawn_explosion(b.global_position, 1.65, true)
	cam_rig.add_shake(0.75)
	buildings.erase(b)
	b.queue_free()
	_recalc_all_power()
	_check_victory()

func get_alive_enemy_count() -> int:
	var count := 0
	for p in player_factions.keys():
		if int(p) != 0 and is_player_alive(int(p)):
			count += 1
	return count

func _check_victory() -> void:
	if not is_player_alive(0):
		match_active = false
		hud.show_menu("💀 DERROTA — CENTRO DE MANDO DESTRUIDO", "Las fuerzas rivales han tomado el sector.")
	elif get_alive_enemy_count() == 0:
		match_active = false
		hud.show_menu("🏆 ¡VICTORIA TOTAL!", "Has eliminado todos los Centros de Mando enemigos.")
