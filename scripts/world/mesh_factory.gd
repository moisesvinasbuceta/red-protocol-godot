class_name MeshFactory
extends RefCounted

# =============================================================================
# MeshFactory — Constructor procedural de modelos 3D PBR estilo Red Alert
# Todos los vehículos y torretas separan Chasis y Torreta ("Turret") para
# rotación 360° independiente y perspectiva isométrica perfecta.
# =============================================================================

static func make_mat(color: Color, metallic: float = 0.35, roughness: float = 0.55, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

static func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, scale_v: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi

# =============================================================================
# EDIFICIOS 3D
# =============================================================================
static func build_building_mesh(mesh_type: String, team_color: Color) -> Node3D:
	var root := Node3D.new()
	var concrete := make_mat(Color(0.36, 0.37, 0.38), 0.1, 0.85)
	var steel := make_mat(Color(0.28, 0.31, 0.36), 0.65, 0.42)
	var dark := make_mat(Color(0.14, 0.16, 0.19), 0.5, 0.55)
	var team := make_mat(team_color, 0.35, 0.45)
	var copper := make_mat(Color(0.76, 0.45, 0.22), 0.8, 0.3)
	var glow_cyan := make_mat(Color(0.3, 0.88, 1.0), 0.1, 0.2, Color(0.25, 0.85, 1.0), 3.2)
	var glow_gold := make_mat(Color(1.0, 0.82, 0.2), 0.2, 0.25, Color(1.0, 0.78, 0.15), 2.4)

	match mesh_type:
		"hq":
			_add_box(root, Vector3(6.6, 0.6, 6.6), Vector3(0, 0.3, 0), concrete)
			_add_box(root, Vector3(5.2, 2.2, 5.2), Vector3(0, 1.6, 0), steel)
			_add_box(root, Vector3(5.4, 0.55, 5.4), Vector3(0, 2.2, 0), team)
			_add_box(root, Vector3(3.0, 1.4, 3.0), Vector3(0, 3.2, 0), concrete)
			var radar := Node3D.new()
			radar.name = "SpinProp"
			radar.position = Vector3(0, 4.3, 0)
			root.add_child(radar)
			_add_cyl(radar, 0.18, 0.25, 0.9, Vector3(0, 0, 0), steel)
			_add_box(radar, Vector3(2.2, 0.9, 0.22), Vector3(0, 0.7, 0), glow_gold, Vector3(-18, 0, 0))
		"power_red", "power_west":
			_add_box(root, Vector3(4.8, 0.5, 4.8), Vector3(0, 0.25, 0), concrete)
			_add_box(root, Vector3(4.0, 1.4, 3.8), Vector3(0, 1.1, 0), steel)
			_add_box(root, Vector3(4.1, 0.35, 3.9), Vector3(0, 1.5, 0), team)
			var glow := glow_gold if mesh_type == "power_red" else glow_cyan
			_add_cyl(root, 0.75, 1.05, 3.4, Vector3(-1.1, 2.4, -0.5), concrete)
			_add_cyl(root, 0.75, 1.05, 3.4, Vector3(1.1, 2.4, -0.5), concrete)
			_add_sphere(root, 0.62, Vector3(-1.1, 4.2, -0.5), glow)
			_add_sphere(root, 0.62, Vector3(1.1, 4.2, -0.5), glow)
		"refinery":
			_add_box(root, Vector3(6.2, 0.5, 5.6), Vector3(0, 0.25, 0), concrete)
			_add_box(root, Vector3(2.8, 3.0, 4.4), Vector3(-1.4, 1.8, -0.3), steel)
			_add_box(root, Vector3(2.9, 0.5, 4.5), Vector3(-1.4, 2.6, -0.3), team)
			_add_cyl(root, 0.35, 0.48, 3.6, Vector3(-2.1, 4.2, -1.2), dark)
			_add_cyl(root, 0.35, 0.48, 3.1, Vector3(-0.9, 3.9, -1.2), dark)
			_add_box(root, Vector3(2.6, 1.2, 3.2), Vector3(1.4, 0.9, 0.6), dark)
			_add_box(root, Vector3(1.8, 0.8, 2.0), Vector3(1.4, 1.1, 0.6), glow_gold)
		"barracks":
			_add_box(root, Vector3(4.8, 0.45, 4.8), Vector3(0, 0.22, 0), concrete)
			_add_cyl(root, 1.55, 1.55, 4.0, Vector3(0, 1.35, 0), steel, Vector3(0, 0, 90))
			_add_box(root, Vector3(4.1, 0.45, 3.3), Vector3(0, 1.0, 0), team)
			_add_box(root, Vector3(0.8, 2.8, 0.8), Vector3(-1.8, 1.6, -1.6), concrete)
		"factory":
			_add_box(root, Vector3(6.4, 0.5, 5.6), Vector3(0, 0.25, 0), concrete)
			_add_box(root, Vector3(5.6, 2.9, 4.6), Vector3(0, 1.8, -0.2), steel)
			_add_box(root, Vector3(5.7, 0.5, 4.7), Vector3(0, 2.9, -0.2), team)
			_add_box(root, Vector3(2.8, 2.0, 0.4), Vector3(0, 1.3, 2.15), dark)
			_add_box(root, Vector3(2.8, 0.15, 1.6), Vector3(0, 0.45, 2.8), glow_gold)
		"airfield":
			_add_box(root, Vector3(6.6, 0.4, 6.2), Vector3(0, 0.2, 0), dark)
			_add_box(root, Vector3(6.2, 0.12, 1.6), Vector3(0, 0.45, 1.4), concrete)
			_add_box(root, Vector3(5.2, 0.14, 0.25), Vector3(0, 0.48, 1.4), glow_gold)
			_add_box(root, Vector3(2.4, 2.2, 2.4), Vector3(-1.8, 1.4, -1.6), steel)
			_add_box(root, Vector3(2.5, 0.45, 2.5), Vector3(-1.8, 2.3, -1.6), team)
			_add_box(root, Vector3(1.6, 3.6, 1.6), Vector3(2.0, 2.0, -1.8), concrete)
			_add_box(root, Vector3(1.8, 0.8, 1.8), Vector3(2.0, 3.8, -1.8), glow_cyan)
		"radar":
			_add_box(root, Vector3(4.8, 0.5, 4.8), Vector3(0, 0.25, 0), concrete)
			_add_sphere(root, 1.8, Vector3(0, 1.5, 0), steel)
			_add_cyl(root, 2.1, 2.2, 0.6, Vector3(0, 0.7, 0), team)
			var dish := Node3D.new()
			dish.name = "SpinProp"
			dish.position = Vector3(0, 3.4, 0)
			root.add_child(dish)
			_add_cyl(dish, 0.15, 0.15, 1.0, Vector3.ZERO, steel)
			_add_sphere(dish, 0.55, Vector3(0, 0.6, 0), glow_cyan, Vector3(1.6, 0.35, 1.6))
		"wall":
			_add_box(root, Vector3(2.6, 1.6, 2.6), Vector3(0, 0.8, 0), concrete)
			_add_box(root, Vector3(2.7, 0.35, 2.7), Vector3(0, 1.35, 0), team)
		"pillbox", "vulcan":
			_add_cyl(root, 1.5, 1.75, 1.2, Vector3(0, 0.6, 0), concrete)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.4, 0)
			root.add_child(tur)
			_add_box(tur, Vector3(1.4, 0.85, 1.5), Vector3.ZERO, team)
			_add_cyl(tur, 0.12, 0.12, 1.8, Vector3(-0.25, 0.05, 1.2), dark, Vector3(90, 0, 0))
			_add_cyl(tur, 0.12, 0.12, 1.8, Vector3(0.25, 0.05, 1.2), dark, Vector3(90, 0, 0))
		"flak_aa":
			_add_box(root, Vector3(3.0, 0.7, 3.0), Vector3(0, 0.35, 0), concrete)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.3, 0)
			root.add_child(tur)
			_add_box(tur, Vector3(1.6, 1.0, 1.6), Vector3.ZERO, team)
			_add_cyl(tur, 0.14, 0.18, 2.6, Vector3(-0.35, 0.85, 0.9), dark, Vector3(52, 0, 0))
			_add_cyl(tur, 0.14, 0.18, 2.6, Vector3(0.35, 0.85, 0.9), dark, Vector3(52, 0, 0))
		"sam_site":
			_add_box(root, Vector3(3.0, 0.7, 3.0), Vector3(0, 0.35, 0), concrete)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.35, 0)
			root.add_child(tur)
			_add_box(tur, Vector3(1.6, 0.8, 1.6), Vector3.ZERO, steel)
			_add_box(tur, Vector3(2.0, 0.95, 2.2), Vector3(0, 0.85, 0.2), team, Vector3(-32, 0, 0))
			_add_cyl(tur, 0.18, 0.18, 1.8, Vector3(-0.55, 1.1, 0.7), glow_gold, Vector3(58, 0, 0))
			_add_cyl(tur, 0.18, 0.18, 1.8, Vector3(0.55, 1.1, 0.7), glow_gold, Vector3(58, 0, 0))
		"tesla_coil":
			_add_cyl(root, 1.4, 1.75, 1.0, Vector3(0, 0.5, 0), steel)
			_add_cyl(root, 1.5, 1.5, 0.35, Vector3(0, 1.05, 0), team)
			_add_cyl(root, 0.32, 0.55, 4.2, Vector3(0, 3.0, 0), steel)
			for ring_y in [1.9, 2.6, 3.3, 4.0]:
				_add_cyl(root, 0.95, 0.95, 0.16, Vector3(0, ring_y, 0), copper)
			var orb := _add_sphere(root, 0.65, Vector3(0, 5.2, 0), glow_cyan)
			orb.name = "PowerGlow"
		"prism_tower":
			_add_cyl(root, 1.3, 1.75, 1.1, Vector3(0, 0.55, 0), concrete)
			_add_cyl(root, 0.45, 0.75, 4.0, Vector3(0, 2.9, 0), steel)
			_add_box(root, Vector3(1.5, 0.35, 1.5), Vector3(0, 1.3, 0), team)
			var crystal := _add_box(root, Vector3(0.95, 1.5, 0.95), Vector3(0, 5.2, 0), glow_cyan, Vector3(0, 45, 0))
			crystal.name = "PowerGlow"
		_:
			_add_box(root, Vector3(3.5, 2.0, 3.5), Vector3(0, 1.0, 0), team)

	return root

# =============================================================================
# UNIDADES 3D (TIERRA Y AIRE — Con torreta independiente o hélices)
# =============================================================================
static func build_unit_mesh(mesh_type: String, team_color: Color) -> Node3D:
	var root := Node3D.new()
	var steel := make_mat(Color(0.32, 0.35, 0.39), 0.6, 0.45)
	var dark := make_mat(Color(0.13, 0.14, 0.16), 0.5, 0.65)
	var team := make_mat(team_color, 0.38, 0.42)
	var skin := make_mat(Color(0.84, 0.68, 0.55), 0.0, 0.8)
	var glow_cyan := make_mat(Color(0.3, 0.88, 1.0), 0.1, 0.2, Color(0.25, 0.85, 1.0), 3.0)
	var glow_gold := make_mat(Color(1.0, 0.82, 0.2), 0.2, 0.25, Color(1.0, 0.75, 0.15), 2.5)
	var glow_jet := make_mat(Color(1.0, 0.55, 0.15), 0.1, 0.2, Color(1.0, 0.5, 0.1), 4.0)

	match mesh_type:
		"infantry", "infantry_aa":
			_add_box(root, Vector3(0.55, 0.85, 0.42), Vector3(0, 0.65, 0), team)
			_add_sphere(root, 0.26, Vector3(0, 1.25, 0), skin)
			_add_sphere(root, 0.28, Vector3(0, 1.32, 0), steel, Vector3(1.05, 0.75, 1.05))
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 0.85, 0)
			root.add_child(tur)
			if mesh_type == "infantry_aa":
				_add_cyl(tur, 0.11, 0.11, 1.45, Vector3(0.32, 0.22, 0.25), dark, Vector3(85, 0, 0))
			else:
				_add_box(tur, Vector3(0.12, 0.14, 0.95), Vector3(0.26, 0.0, 0.45), dark)
		"harvester":
			_add_box(root, Vector3(2.4, 0.7, 3.6), Vector3(0, 0.55, 0), dark)
			_add_box(root, Vector3(2.0, 1.0, 1.4), Vector3(0, 1.25, 1.0), team)
			_add_box(root, Vector3(2.1, 1.1, 2.0), Vector3(0, 1.25, -0.7), steel)
			var cargo := _add_box(root, Vector3(1.6, 0.8, 1.5), Vector3(0, 1.65, -0.7), glow_gold)
			cargo.name = "CargoMesh"
			_add_box(root, Vector3(2.5, 0.6, 0.4), Vector3(0, 0.55, 2.0), steel)
		"apocalypse_tank":
			# Orugas masivas + Chasis pesado + Torreta doble cañón
			_add_box(root, Vector3(0.75, 0.75, 4.1), Vector3(-1.35, 0.42, 0), dark)
			_add_box(root, Vector3(0.75, 0.75, 4.1), Vector3(1.35, 0.42, 0), dark)
			_add_box(root, Vector3(2.3, 0.95, 3.7), Vector3(0, 0.85, 0), steel)
			_add_box(root, Vector3(2.4, 0.3, 3.3), Vector3(0, 1.2, 0), team)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.65, -0.1)
			root.add_child(tur)
			_add_box(tur, Vector3(1.9, 0.85, 2.1), Vector3.ZERO, team)
			_add_cyl(tur, 0.15, 0.17, 2.7, Vector3(-0.42, 0.08, 1.85), dark, Vector3(90, 0, 0))
			_add_cyl(tur, 0.15, 0.17, 2.7, Vector3(0.42, 0.08, 1.85), dark, Vector3(90, 0, 0))
		"abrams_tank":
			_add_box(root, Vector3(0.6, 0.65, 3.6), Vector3(-1.15, 0.38, 0), dark)
			_add_box(root, Vector3(0.6, 0.65, 3.6), Vector3(1.15, 0.38, 0), dark)
			_add_box(root, Vector3(1.95, 0.75, 3.4), Vector3(0, 0.72, 0), steel)
			_add_box(root, Vector3(2.0, 0.24, 3.0), Vector3(0, 1.02, 0), team)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.38, 0)
			root.add_child(tur)
			_add_box(tur, Vector3(1.55, 0.62, 1.9), Vector3.ZERO, team)
			_add_cyl(tur, 0.12, 0.14, 2.7, Vector3(0, 0.05, 1.9), dark, Vector3(90, 0, 0))
		"katyusha":
			_add_box(root, Vector3(2.1, 0.65, 3.8), Vector3(0, 0.55, 0), dark)
			_add_box(root, Vector3(1.8, 0.95, 1.2), Vector3(0, 1.2, 1.25), team)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.4, -0.5)
			root.add_child(tur)
			_add_box(tur, Vector3(1.85, 0.9, 2.3), Vector3(0, 0.55, 0), steel, Vector3(-28, 0, 0))
			for rx in [-0.55, 0.0, 0.55]:
				_add_cyl(tur, 0.14, 0.14, 2.4, Vector3(rx, 0.8, 0.25), glow_gold, Vector3(62, 0, 0))
		"prism_tank":
			_add_box(root, Vector3(0.55, 0.6, 3.4), Vector3(-1.1, 0.35, 0), dark)
			_add_box(root, Vector3(0.55, 0.6, 3.4), Vector3(1.1, 0.35, 0), dark)
			_add_box(root, Vector3(1.9, 0.72, 3.2), Vector3(0, 0.72, 0), steel)
			var tur := Node3D.new()
			tur.name = "Turret"
			tur.position = Vector3(0, 1.45, 0)
			root.add_child(tur)
			_add_box(tur, Vector3(1.4, 0.55, 1.6), Vector3.ZERO, team)
			_add_box(tur, Vector3(0.65, 0.65, 1.7), Vector3(0, 0.45, 0.8), glow_cyan)
		"mig_jet":
			# Caza supersónico con alas en flecha y postquemadores brillantes
			_add_cyl(root, 0.22, 0.48, 4.4, Vector3(0, 0, 0.2), steel, Vector3(90, 0, 0))
			_add_box(root, Vector3(4.6, 0.14, 1.6), Vector3(0, -0.05, -0.35), team)
			_add_box(root, Vector3(2.2, 0.12, 0.85), Vector3(0, 0.0, -1.75), team)
			_add_box(root, Vector3(0.14, 1.0, 1.0), Vector3(-0.45, 0.52, -1.5), team, Vector3(0, 0, 14))
			_add_box(root, Vector3(0.14, 1.0, 1.0), Vector3(0.45, 0.52, -1.5), team, Vector3(0, 0, -14))
			_add_sphere(root, 0.35, Vector3(0, 0.32, 0.85), glow_cyan, Vector3(0.75, 0.55, 1.8))
			_add_sphere(root, 0.25, Vector3(-0.26, 0, -2.1), glow_jet)
			_add_sphere(root, 0.25, Vector3(0.26, 0, -2.1), glow_jet)
		"stealth_jet":
			# Ala delta furtiva oscura con franjas de equipo
			_add_box(root, Vector3(5.2, 0.16, 2.2), Vector3(0, 0, -0.3), dark)
			_add_box(root, Vector3(2.4, 0.38, 4.2), Vector3(0, 0.08, 0.3), dark)
			_add_box(root, Vector3(4.8, 0.18, 0.45), Vector3(0, 0.06, -0.6), team)
			_add_sphere(root, 0.36, Vector3(0, 0.34, 0.9), glow_cyan, Vector3(0.9, 0.45, 1.9))
			_add_sphere(root, 0.28, Vector3(0, 0, -1.9), glow_jet)
		"apache_heli":
			_add_box(root, Vector3(1.15, 1.05, 3.4), Vector3(0, 0, 0.3), team)
			_add_box(root, Vector3(0.32, 0.38, 2.8), Vector3(0, 0.15, -2.3), steel)
			_add_box(root, Vector3(2.7, 0.16, 0.65), Vector3(0, -0.15, 0.4), dark)
			_add_sphere(root, 0.45, Vector3(0, 0.35, 1.2), glow_cyan, Vector3(0.9, 0.65, 1.4))
			var rotor := Node3D.new()
			rotor.name = "Rotor"
			rotor.position = Vector3(0, 0.85, 0.2)
			root.add_child(rotor)
			_add_box(rotor, Vector3(5.2, 0.06, 0.24), Vector3.ZERO, dark)
			_add_box(rotor, Vector3(0.24, 0.06, 5.2), Vector3.ZERO, dark)
		"kirov_blimp":
			# Dirigible acorazado gigante estilo Red Alert 2
			_add_sphere(root, 2.1, Vector3(0, 0.8, 0), team, Vector3(0.95, 0.92, 2.1))
			_add_box(root, Vector3(1.2, 0.9, 2.6), Vector3(0, -1.25, 0.2), steel)
			_add_box(root, Vector3(3.6, 0.18, 1.5), Vector3(0, 0.8, -3.2), dark)
			_add_box(root, Vector3(0.18, 3.2, 1.5), Vector3(0, 0.8, -3.2), dark)
			_add_sphere(root, 0.4, Vector3(-1.5, -0.4, -1.2), glow_jet)
			_add_sphere(root, 0.4, Vector3(1.5, -0.4, -1.2), glow_jet)
		_:
			_add_box(root, Vector3(2.0, 1.0, 2.5), Vector3(0, 0.5, 0), team)

	return root
