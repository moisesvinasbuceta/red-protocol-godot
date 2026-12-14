class_name MapBuilder
extends Node3D

# =============================================================================
# MapBuilder — Terreno 3D texturizado con ruido procedural, agua animada,
# puentes de acero, mesetas rocosas y yacimientos de mineral 3D.
# Soporta escaramuzas de 2, 3 y 4 jugadores en 2 mapas distintos.
# =============================================================================

var map_size: float = 160.0
var map_id: String = "iron_border"
var ore_nodes: Array[Dictionary] = [] # { pos: Vector3, amount: float, max_amount: float, node: Node3D }
var obstacles: Array[Dictionary] = [] # { pos: Vector2, radius: float }
var water_mesh: MeshInstance3D = null
var _water_time: float = 0.0

func build_map(selected_map_id: String) -> void:
	map_id = selected_map_id
	var mdef: Dictionary = GameData.MAPS[map_id]
	map_size = float(mdef["size"])
	ore_nodes.clear()
	obstacles.clear()
	for ch in get_children():
		ch.queue_free()

	_build_ground(bool(mdef["has_ocean"]))
	if bool(mdef["has_ocean"]):
		_build_archipelago_features()
	else:
		_build_iron_border_features()

func _build_ground(has_ocean: bool) -> void:
	# Terreno con textura de ruido orgánico procedural (tierra ocre / estepa fría)
	var noise := FastNoiseLite.new()
	noise.seed = 420 if has_ocean else 1984
	noise.frequency = 0.035
	noise.fractal_octaves = 4

	var grad := Gradient.new()
	if has_ocean:
		grad.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
		grad.colors = PackedColorArray([Color(0.24, 0.25, 0.20), Color(0.32, 0.30, 0.23), Color(0.42, 0.36, 0.27), Color(0.50, 0.44, 0.34)])
	else:
		grad.offsets = PackedFloat32Array([0.0, 0.4, 0.72, 1.0])
		grad.colors = PackedColorArray([Color(0.24, 0.19, 0.15), Color(0.34, 0.26, 0.19), Color(0.42, 0.33, 0.24), Color(0.30, 0.29, 0.22)])

	var ntex := NoiseTexture2D.new()
	ntex.width = 512
	ntex.height = 512
	ntex.seamless = true
	ntex.noise = noise
	ntex.color_ramp = grad

	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(map_size, map_size)
	ground.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = ntex
	gmat.uv1_scale = Vector3(4, 4, 4)
	gmat.roughness = 0.92
	gmat.metallic = 0.04
	ground.material_override = gmat
	add_child(ground)

	# Agua 3D animada (océano circundante o río tóxico)
	water_mesh = MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(map_size + 120.0, map_size + 120.0) if has_ocean else Vector2(14.0, map_size)
	water_mesh.mesh = wm
	var wmat := StandardMaterial3D.new()
	if has_ocean:
		wmat.albedo_color = Color(0.06, 0.24, 0.38, 0.9)
		wmat.emission_enabled = true
		wmat.emission = Color(0.02, 0.10, 0.18)
		wmat.emission_energy_multiplier = 0.35
	else:
		wmat.albedo_color = Color(0.06, 0.28, 0.20, 0.92)
		wmat.emission_enabled = true
		wmat.emission = Color(0.08, 0.42, 0.22)
		wmat.emission_energy_multiplier = 0.55
	wmat.roughness = 0.16
	wmat.metallic = 0.45
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mesh.material_override = wmat
	water_mesh.position = Vector3(0, -0.35 if has_ocean else 0.04, 0)
	if has_ocean:
		# En Bahía Guerra Fría, el agua rodea las islas y cruza el centro
		water_mesh.position = Vector3(0, -0.05, 0)
		# Reducir ligeramente el suelo central a plataformas/penínsulas visuales
		pm.size = Vector2(map_size - 16.0, map_size - 16.0)
	add_child(water_mesh)

func _build_iron_border_features() -> void:
	# Río central con 3 puentes de acero estratégicos
	var bridge_z := [-48.0, 0.0, 48.0]
	var bridge_mat := MeshFactory.make_mat(Color(0.32, 0.36, 0.42), 0.7, 0.45)
	var stripe_mat := MeshFactory.make_mat(Color(0.95, 0.74, 0.12), 0.2, 0.4)
	for bz in bridge_z:
		var br := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(17.5, 0.55, 13.0)
		br.mesh = bm
		br.material_override = bridge_mat
		br.position = Vector3(0, 0.22, bz)
		add_child(br)
		for side in [-6.1, 6.1]:
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new(); rm.size = Vector3(17.5, 0.8, 0.5)
			rail.mesh = rm; rail.material_override = stripe_mat
			rail.position = Vector3(0, 0.7, bz + side)
			add_child(rail)

	# Rocas / mesetas tácticas
	var rock_pts := [
		Vector2(-32, -22), Vector2(-28, 26), Vector2(30, -25), Vector2(34, 24),
		Vector2(-18, -58), Vector2(20, 56), Vector2(-50, 0), Vector2(50, 0)
	]
	for rp in rock_pts:
		_spawn_rock(rp, randf_range(3.5, 5.5))

	# Yacimientos de mineral (cerca de las 4 esquinas + 2 disputados en el centro)
	for op in [
		Vector2(-56, 32), Vector2(-34, 58),
		Vector2(56, -32), Vector2(34, -58),
		Vector2(-56, -32), Vector2(56, 32),
		Vector2(-18, 0), Vector2(18, 0)
	]:
		_spawn_ore_field(op, 1800.0)

func _build_archipelago_features() -> void:
	# Canal central costero + 2 puentes anchos + islote mineral central
	var canal := MeshInstance3D.new()
	var cm := PlaneMesh.new(); cm.size = Vector2(map_size, 18.0)
	canal.mesh = cm; canal.material_override = water_mesh.material_override
	canal.position = Vector3(0, 0.05, 0)
	add_child(canal)

	var bridge_mat := MeshFactory.make_mat(Color(0.36, 0.40, 0.46), 0.7, 0.42)
	for bx in [-42.0, 0.0, 42.0]:
		var br := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(14.0, 0.6, 22.0)
		br.mesh = bm; br.material_override = bridge_mat
		br.position = Vector3(bx, 0.25, 0)
		add_child(br)

	for rp in [Vector2(-24, -34), Vector2(24, 34), Vector2(-24, 34), Vector2(24, -34)]:
		_spawn_rock(rp, 4.5)

	for op in [
		Vector2(-58, 36), Vector2(-34, 60),
		Vector2(58, -36), Vector2(34, -60),
		Vector2(-58, -36), Vector2(58, 36),
		Vector2(0, -18), Vector2(0, 18)
	]:
		_spawn_ore_field(op, 2100.0)

func _spawn_rock(pos2: Vector2, rad: float) -> void:
	var mat := MeshFactory.make_mat(Color(0.45, 0.34, 0.26), 0.05, 0.92)
	var rock := Node3D.new()
	rock.position = Vector3(pos2.x, 0, pos2.y)
	add_child(rock)
	var main_m := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = rad * 0.62
	bm.bottom_radius = rad
	bm.height = rad * 1.15
	bm.radial_segments = 7
	main_m.mesh = bm; main_m.material_override = mat
	main_m.position = Vector3(0, rad * 0.52, 0)
	rock.add_child(main_m)
	obstacles.append({"pos": pos2, "radius": rad + 0.8})

func _spawn_ore_field(pos2: Vector2, amount: float) -> void:
	var field := Node3D.new()
	field.position = Vector3(pos2.x, 0, pos2.y)
	add_child(field)
	var gold := MeshFactory.make_mat(Color(0.98, 0.82, 0.16), 0.4, 0.22, Color(0.95, 0.72, 0.1), 1.4)
	var green := MeshFactory.make_mat(Color(0.32, 0.95, 0.35), 0.2, 0.2, Color(0.2, 0.9, 0.28), 1.8)
	for i in range(9):
		var a := float(i) * TAU / 9.0 + randf_range(-0.2, 0.2)
		var dist := randf_range(0.6, 3.8)
		var mi := MeshInstance3D.new()
		var cm := BoxMesh.new()
		var h := randf_range(1.1, 2.3)
		cm.size = Vector3(0.55, h, 0.55)
		mi.mesh = cm
		mi.material_override = gold if i % 3 != 0 else green
		mi.position = Vector3(cos(a) * dist, h * 0.42, sin(a) * dist)
		mi.rotation_degrees = Vector3(randf_range(-16, 16), randf_range(0, 90), randf_range(-16, 16))
		field.add_child(mi)
	ore_nodes.append({"pos": Vector3(pos2.x, 0, pos2.y), "amount": amount, "max_amount": amount, "node": field})

func mine_ore_near(world_pos: Vector3, want: float) -> float:
	for o in ore_nodes:
		if float(o["amount"]) <= 0.0:
			continue
		var opos: Vector3 = o["pos"]
		if opos.distance_to(world_pos) < 8.5:
			var taken := minf(float(o["amount"]), want)
			o["amount"] = float(o["amount"]) - taken
			var n: Node3D = o["node"]
			if is_instance_valid(n):
				var sc := clampf(float(o["amount"]) / float(o["max_amount"]), 0.0, 1.0)
				n.scale = Vector3.ONE * maxf(0.15, sc)
				if float(o["amount"]) <= 1.0:
					n.visible = false
			return taken
	return 0.0

func find_nearest_ore(world_pos: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := 1e9
	for o in ore_nodes:
		if float(o["amount"]) <= 5.0:
			continue
		var opos: Vector3 = o["pos"]
		var d := opos.distance_to(world_pos)
		if d < best_d:
			best_d = d
			best = opos
	return best

func is_ground_passable(world_pos: Vector3) -> bool:
	var half := map_size * 0.5 - 3.0
	if absf(world_pos.x) > half or absf(world_pos.z) > half:
		return false
	# Comprobar río/canal (salvo en los puentes!)
	if map_id == "iron_border":
		if absf(world_pos.x) < 7.2:
			var on_bridge := absf(world_pos.z) < 6.2 or absf(world_pos.z - 48.0) < 6.2 or absf(world_pos.z + 48.0) < 6.2
			if not on_bridge:
				return false
	else:
		if absf(world_pos.z) < 8.5:
			var on_bridge := absf(world_pos.x) < 6.8 or absf(world_pos.x - 42.0) < 6.8 or absf(world_pos.x + 42.0) < 6.8
			if not on_bridge:
				return false
	for ob in obstacles:
		var op: Vector2 = ob["pos"]
		if Vector2(world_pos.x, world_pos.z).distance_to(op) < float(ob["radius"]):
			return false
	return true

func get_spawn_points(player_count: int) -> Array[Vector3]:
	var d := map_size * 0.36
	var all_pts: Array[Vector3] = [
		Vector3(-d, 0, d),   # Jugador 0 (Suroeste)
		Vector3(d, 0, -d),   # Jugador 1 (Noreste)
		Vector3(-d, 0, -d),  # Jugador 2 (Noroeste)
		Vector3(d, 0, d),    # Jugador 3 (Sureste)
	]
	return all_pts.slice(0, clampi(player_count, 2, 4))

func _process(delta: float) -> void:
	_water_time += delta
	if is_instance_valid(water_mesh):
		water_mesh.position.y = (-0.06 if map_id == "burning_archipelago" else 0.04) + sin(_water_time * 1.8) * 0.04
