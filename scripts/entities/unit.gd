class_name RTSUnit
extends Node3D

# =============================================================================
# RTSUnit — Unidad 3D (Tierra y Aire) con torreta independiente, inclinación
# aérea realista, hélices animadas, combate AA/tierra y recolección automática.
# =============================================================================

var unit_id: String = "conscript"
var owner_id: int = 0
var team_color: Color = Color.BLUE
var def: Dictionary = {}
var hp: float = 100.0
var max_hp: float = 100.0
var is_air: bool = false
var cruise_alt: float = 0.0
var is_dead: bool = false
var selected: bool = false

var move_dest: Vector3 = Vector3.ZERO
var has_move_order: bool = false
var attack_move: bool = false
var target_node: Node3D = null
var fire_cd: float = 0.0

# Recolector
var cargo: float = 0.0
var harvest_state: String = "seek_ore"

var _mesh_root: Node3D
var _turret: Node3D
var _rotor: Node3D
var _cargo_mesh: Node3D
var _sel_ring: MeshInstance3D
var _hp_bar_root: Node3D
var _hp_bar_fg: MeshInstance3D
var _main: Node

func setup(u_id: String, p_owner: int, color: Color, main_ref: Node) -> void:
	unit_id = u_id
	owner_id = p_owner
	team_color = color
	_main = main_ref
	def = GameData.UNITS[u_id]
	max_hp = float(def["hp"])
	hp = max_hp
	is_air = str(def.get("layer", "ground")) == "air"
	cruise_alt = float(def.get("altitude", 0.0))

	_mesh_root = MeshFactory.build_unit_mesh(str(def["mesh"]), color)
	add_child(_mesh_root)
	_turret = _mesh_root.get_node_or_null("Turret")
	_rotor = _mesh_root.get_node_or_null("Rotor")
	_cargo_mesh = _mesh_root.get_node_or_null("CargoMesh")

	_build_selection_ring()
	_build_hp_bar()

func _build_selection_ring() -> void:
	_sel_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	var r: float = float(def.get("radius", 1.5)) + 0.55
	tm.inner_radius = r - 0.16
	tm.outer_radius = r
	_sel_ring.mesh = tm
	_sel_ring.material_override = MeshFactory.make_mat(Color(0.25, 0.96, 0.45), 0, 0.2, Color(0.2, 0.95, 0.4), 2.2)
	_sel_ring.position = Vector3(0, 0.12 - cruise_alt, 0)
	_sel_ring.visible = false
	add_child(_sel_ring)

func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0, 3.0, 0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)
	var bg := MeshInstance3D.new()
	var bgm := BoxMesh.new(); bgm.size = Vector3(2.4, 0.18, 0.18)
	bg.mesh = bgm; bg.material_override = MeshFactory.make_mat(Color(0.06, 0.07, 0.09), 0, 1)
	_hp_bar_root.add_child(bg)
	_hp_bar_fg = MeshInstance3D.new()
	var fgm := BoxMesh.new(); fgm.size = Vector3(2.25, 0.22, 0.22)
	_hp_bar_fg.mesh = fgm
	_hp_bar_fg.material_override = MeshFactory.make_mat(Color(0.2, 0.9, 0.35), 0, 0.3, Color(0.18, 0.85, 0.3), 1.0)
	_hp_bar_root.add_child(_hp_bar_fg)

func set_selected(v: bool) -> void:
	selected = v
	if is_instance_valid(_sel_ring):
		_sel_ring.visible = v
	_update_hp_visual()

func command_move(dest: Vector3, is_attack_move: bool = true) -> void:
	target_node = null
	move_dest = Vector3(dest.x, cruise_alt, dest.z)
	has_move_order = true
	attack_move = is_attack_move

func command_attack(tgt: Node3D) -> void:
	target_node = tgt
	has_move_order = false
	attack_move = false

func tick(delta: float, map_ref: MapBuilder, vfx: VFXManager, all_units: Array) -> void:
	if is_dead:
		return
	fire_cd = maxf(0.0, fire_cd - delta)

	if is_instance_valid(_rotor):
		_rotor.rotation.y += delta * 26.0
	if is_instance_valid(_cargo_mesh):
		var cap: float = float(def.get("capacity", 260))
		_cargo_mesh.visible = cargo > 5.0
		_cargo_mesh.scale.y = clampf(cargo / cap, 0.15, 1.0)

	# Recolector automático
	if bool(def.get("is_harvester", false)):
		_tick_harvester(delta, map_ref)
		return

	# Validar objetivo
	if target_node != null and (not is_instance_valid(target_node) or bool(target_node.get("is_dead"))):
		target_node = null

	var targets_mode: String = str(def.get("targets", "ground"))
	var rng: float = float(def.get("range", 18.0))

	# Auto-adquirir enemigos cercanos
	if target_node == null and (not has_move_order or attack_move or owner_id != 0):
		var aggro := maxf(rng + 8.0, 26.0)
		var nu: Node3D = _main.call("find_nearest_enemy_unit", global_position, owner_id, aggro, targets_mode)
		if is_instance_valid(nu):
			target_node = nu
		elif targets_mode != "air":
			var nb: Node3D = _main.call("find_nearest_enemy_building", global_position, owner_id, rng + 6.0)
			if is_instance_valid(nb):
				target_node = nb

	var in_range := false
	if is_instance_valid(target_node):
		var d2d := Vector2(target_node.global_position.x - global_position.x, target_node.global_position.z - global_position.z).length()
		var pad := 3.2 if target_node is RTSBuilding else 1.2
		if d2d - pad <= rng:
			in_range = true
			_aim_turret_at(target_node.global_position, delta)
			if fire_cd <= 0.0:
				_fire_at(target_node, vfx)
				fire_cd = float(def["fire_rate"])
		else:
			# Perseguir al objetivo
			_steer_toward(Vector3(target_node.global_position.x, cruise_alt, target_node.global_position.z), delta, map_ref, all_units)

	if not in_range and has_move_order:
		var d_dest := Vector2(move_dest.x - global_position.x, move_dest.z - global_position.z).length()
		if d_dest < 2.2:
			has_move_order = false
			attack_move = false
		else:
			_steer_toward(move_dest, delta, map_ref, all_units)

	# Estabilizar alabeo aéreo cuando vuela recto
	if is_air:
		_mesh_root.rotation.z = lerpf(_mesh_root.rotation.z, 0.0, delta * 3.5)
		global_position.y = lerpf(global_position.y, cruise_alt + sin(Time.get_ticks_msec() * 0.003 + float(get_instance_id() % 10)) * 0.35, delta * 4.0)
		_sel_ring.position.y = 0.12 - global_position.y

func _steer_toward(goal: Vector3, delta: float, map_ref: MapBuilder, all_units: Array) -> void:
	var spd: float = float(def["speed"])
	var target_pt := goal

	# Si es unidad terrestre y debe cruzar el río/canal, encaminarla por el puente más cercano
	if not is_air:
		target_pt = _bridge_waypoint(global_position, goal, map_ref)

	var diff := Vector3(target_pt.x - global_position.x, 0.0, target_pt.z - global_position.z)
	if diff.length_squared() < 0.04:
		return
	var dir := diff.normalized()

	# Separación suave entre unidades del mismo plano (tierra o aire)
	var sep: Vector3 = Vector3.ZERO
	var my_r: float = float(def.get("radius", 1.5))
	for item in all_units:
		var other: RTSUnit = item as RTSUnit
		if other == null or other == self or not is_instance_valid(other) or other.is_dead or other.is_air != is_air:
			continue
		var od: Vector3 = global_position - other.global_position
		od.y = 0.0
		var min_d: float = my_r + float(other.def.get("radius", 1.5)) + 0.8
		var d2: float = od.length_squared()
		if d2 > 0.001 and d2 < min_d * min_d:
			sep += od.normalized() * ((min_d - sqrt(d2)) * 1.6)

	var move_vec: Vector3 = (dir + sep * 0.45).normalized()
	var desired_yaw: float = atan2(move_vec.x, move_vec.z)
	var yaw_diff: float = wrapf(desired_yaw - rotation.y, -PI, PI)
	rotation.y += clampf(yaw_diff, -delta * 5.2, delta * 5.2)

	# Inclinación realista al virar para cazas/helicópteros!
	if is_air:
		_mesh_root.rotation.z = lerpf(_mesh_root.rotation.z, clampf(-yaw_diff * 0.75, -0.55, 0.55), delta * 6.0)

	var next_pos: Vector3 = global_position + move_vec * spd * delta
	if is_air:
		var half: float = map_ref.map_size * 0.5 - 2.0
		global_position.x = clampf(next_pos.x, -half, half)
		global_position.z = clampf(next_pos.z, -half, half)
	else:
		if map_ref.is_ground_passable(next_pos):
			global_position.x = next_pos.x
			global_position.z = next_pos.z
		elif map_ref.is_ground_passable(Vector3(next_pos.x, 0, global_position.z)):
			global_position.x = next_pos.x
		elif map_ref.is_ground_passable(Vector3(global_position.x, 0, next_pos.z)):
			global_position.z = next_pos.z

func _bridge_waypoint(from_p: Vector3, to_p: Vector3, map_ref: MapBuilder) -> Vector3:
	if map_ref.map_id == "iron_border":
		# Río vertical en X=0 con puentes en Z = -48, 0, +48
		if (from_p.x < -7.5 and to_p.x > 7.5) or (from_p.x > 7.5 and to_p.x < -7.5):
			var best_z: float = 0.0
			var best_d: float = 1e9
			for bz: float in [-48.0, 0.0, 48.0]:
				var d: float = absf(from_p.z - bz) + absf(to_p.z - bz) * 0.5
				if d < best_d:
					best_d = d; best_z = bz
			var entry_x: float = -9.5 if from_p.x < 0.0 else 9.5
			if absf(from_p.z - best_z) > 4.8:
				return Vector3(entry_x, 0.0, best_z)
			return Vector3(0.0, 0.0, best_z)
	else:
		# Canal horizontal en Z=0 con puentes en X = -42, 0, +42
		if (from_p.z < -8.5 and to_p.z > 8.5) or (from_p.z > 8.5 and to_p.z < -8.5):
			var best_x: float = 0.0
			var best_d: float = 1e9
			for bx: float in [-42.0, 0.0, 42.0]:
				var d: float = absf(from_p.x - bx) + absf(to_p.x - bx) * 0.5
				if d < best_d:
					best_d = d; best_x = bx
			var entry_z: float = -10.5 if from_p.z < 0.0 else 10.5
			if absf(from_p.x - best_x) > 5.0:
				return Vector3(best_x, 0.0, entry_z)
			return Vector3(best_x, 0.0, 0.0)
	return to_p

func _aim_turret_at(world_target: Vector3, delta: float) -> void:
	var target_node_to_rot: Node3D = _turret if is_instance_valid(_turret) else self
	var diff := world_target - global_position
	var desired_yaw := atan2(diff.x, diff.z)
	if target_node_to_rot == _turret:
		var local_yaw := wrapf(desired_yaw - rotation.y, -PI, PI)
		_turret.rotation.y += clampf(wrapf(local_yaw - _turret.rotation.y, -PI, PI), -delta * 7.5, delta * 7.5)
	else:
		rotation.y += clampf(wrapf(desired_yaw - rotation.y, -PI, PI), -delta * 5.0, delta * 5.0)

func _fire_at(tgt: Node3D, vfx: VFXManager) -> void:
	var wpn: String = str(def.get("weapon", "bullet"))
	var dmg: float = float(def.get("dmg", 15.0))
	var splash: float = float(def.get("splash", 0.0))
	var muzzle := global_position + Vector3(0, 1.5 if not is_air else -0.4, 0)
	if wpn == "prism":
		vfx.spawn_prism_beam(muzzle, tgt.global_position + Vector3(0, 1.0, 0))
		tgt.call("take_damage", dmg, owner_id)
	else:
		vfx.spawn_projectile(muzzle, tgt, tgt.global_position, wpn, dmg, splash, owner_id, _main)

func _tick_harvester(delta: float, map_ref: MapBuilder) -> void:
	var cap: float = float(def.get("capacity", 260))
	if harvest_state == "seek_ore":
		if cargo >= cap:
			harvest_state = "return_ref"
			return
		var ore_p := map_ref.find_nearest_ore(global_position)
		if ore_p == Vector3.ZERO:
			return
		if global_position.distance_to(ore_p) < 7.0:
			var got := map_ref.mine_ore_near(global_position, 52.0 * delta)
			cargo += got
			if cargo >= cap or got <= 0.01:
				harvest_state = "return_ref" if cargo > 15.0 else "seek_ore"
		else:
			_steer_toward(ore_p, delta, map_ref, [])
	elif harvest_state == "return_ref":
		var ref: Node3D = _main.call("find_friendly_refinery", owner_id, global_position)
		if not is_instance_valid(ref):
			return
		if global_position.distance_to(ref.global_position) < 9.5:
			_main.call("deposit_credits", owner_id, int(round(cargo)))
			cargo = 0.0
			harvest_state = "seek_ore"
		else:
			_steer_toward(ref.global_position + Vector3(0, 0, 5.5), delta, map_ref, [])

func take_damage(amount: float, _attacker_id: int) -> void:
	if is_dead:
		return
	hp -= amount
	_update_hp_visual()
	if hp <= 0.0:
		is_dead = true
		_main.call("on_unit_destroyed", self)

func _update_hp_visual() -> void:
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	_hp_bar_root.visible = selected or ratio < 0.999
	_hp_bar_fg.scale.x = maxf(0.01, ratio)
	var mat: StandardMaterial3D = _hp_bar_fg.material_override
	if ratio > 0.5:
		mat.albedo_color = Color(0.2, 0.9, 0.35)
	elif ratio > 0.25:
		mat.albedo_color = Color(0.95, 0.78, 0.14)
	else:
		mat.albedo_color = Color(0.95, 0.22, 0.22)
