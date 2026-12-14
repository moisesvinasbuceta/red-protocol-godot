class_name VFXManager
extends Node3D

# =============================================================================
# VFXManager — Efectos 3D realistas por GPU (Godot 4 Forward Plus + HDR Bloom)
# Explosiones multicapa (fuego + humo + luz + onda), cráteres quemados 3D,
# arcos Tesla 3D, láseres Prisma, explosiones Flak antiaéreas y proyectiles.
# =============================================================================

var _crater_tex: ImageTexture
var _projectiles: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _craters: Array[Node3D] = []

func _ready() -> void:
	_crater_tex = _generate_crater_texture()

func _generate_crater_texture() -> ImageTexture:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x, y) - center
			var dist := p.length() / (sz * 0.5)
			var angle := atan2(p.y, p.x)
			var jag := sin(angle * 7.0) * 0.07 + cos(angle * 13.0) * 0.05
			var d := dist + jag
			if d > 0.96:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif d < 0.45:
				# Centro calcinado oscuro
				var n := randf_range(-0.04, 0.04)
				img.set_pixel(x, y, Color(0.06 + n, 0.05 + n, 0.04 + n, 0.94))
			elif d < 0.68:
				# Borde de tierra levantada y hollín
				var t := (d - 0.45) / 0.23
				var n := randf_range(-0.05, 0.05)
				img.set_pixel(x, y, Color(0.18 + t * 0.14 + n, 0.14 + t * 0.09 + n, 0.10 + t * 0.05, 0.88 * (1.0 - t * 0.25)))
			else:
				# Difuminado de ceniza exterior
				var alpha := clampf((0.96 - d) / 0.28, 0.0, 1.0) * 0.52
				img.set_pixel(x, y, Color(0.11, 0.09, 0.08, alpha))
	return ImageTexture.create_from_image(img)

func spawn_crater(world_pos: Vector3, radius: float = 3.2) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.2, radius * 2.2)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _crater_tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mi.material_override = mat
	mi.position = Vector3(world_pos.x, 0.06 + randf_range(0.0, 0.02), world_pos.z)
	mi.rotation.y = randf_range(0.0, TAU)
	add_child(mi)
	_craters.append(mi)
	# Limitar cráteres antiguos para mantener 60 FPS constantes
	if _craters.size() > 90:
		var old: Node3D = _craters.pop_front()
		if is_instance_valid(old):
			old.queue_free()

func spawn_explosion(pos: Vector3, scale_mult: float = 1.0, leave_crater: bool = true) -> void:
	AudioSynth.play_sfx("explosion", 0.0 if scale_mult >= 1.0 else -4.0)
	if leave_crater and pos.y < 2.5:
		spawn_crater(pos, 2.4 * scale_mult)

	# 1. Bola de fuego GPU 3D con gradiente térmico real (blanco -> naranja -> rojo -> negro)
	var fire := GPUParticles3D.new()
	fire.position = pos + Vector3(0, 0.5, 0)
	fire.one_shot = true
	fire.explosiveness = 0.92
	fire.amount = int(26 * scale_mult)
	fire.lifetime = 0.65 * clampf(scale_mult, 0.7, 1.6)
	var fmat := ParticleProcessMaterial.new()
	fmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fmat.emission_sphere_radius = 0.7 * scale_mult
	fmat.direction = Vector3(0, 1, 0)
	fmat.spread = 85.0
	fmat.initial_velocity_min = 3.5 * scale_mult
	fmat.initial_velocity_max = 10.0 * scale_mult
	fmat.gravity = Vector3(0, 2.5, 0)
	fmat.damping_min = 3.0
	fmat.damping_max = 5.0
	fmat.scale_min = 0.55 * scale_mult
	fmat.scale_max = 1.45 * scale_mult
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.96, 0.75, 1.0), Color(1.0, 0.48, 0.08, 0.95), Color(0.55, 0.12, 0.04, 0.6), Color(0.08, 0.08, 0.08, 0.0)])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	fmat.color_ramp = gtex
	fire.process_material = fmat

	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.1
	var smat := StandardMaterial3D.new()
	smat.vertex_color_use_as_albedo = true
	smat.emission_enabled = true
	smat.emission = Color(1.0, 0.52, 0.1)
	smat.emission_energy_multiplier = 3.2
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = smat
	fire.draw_pass_1 = sphere
	add_child(fire)
	fire.emitting = true

	# 2. Columna de humo negro ascendente
	var smoke := GPUParticles3D.new()
	smoke.position = pos + Vector3(0, 0.8, 0)
	smoke.one_shot = true
	smoke.explosiveness = 0.75
	smoke.amount = int(18 * scale_mult)
	smoke.lifetime = 1.6 * clampf(scale_mult, 0.7, 1.5)
	var skmat := ParticleProcessMaterial.new()
	skmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	skmat.emission_sphere_radius = 1.0 * scale_mult
	skmat.direction = Vector3(0, 1, 0)
	skmat.spread = 45.0
	skmat.initial_velocity_min = 2.0 * scale_mult
	skmat.initial_velocity_max = 5.5 * scale_mult
	skmat.gravity = Vector3(0.8, 1.8, 0.4)
	skmat.scale_min = 0.9 * scale_mult
	skmat.scale_max = 2.2 * scale_mult
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	sgrad.colors = PackedColorArray([Color(0.18, 0.16, 0.15, 0.75), Color(0.12, 0.12, 0.13, 0.5), Color(0.1, 0.1, 0.1, 0.0)])
	var sgtex := GradientTexture1D.new()
	sgtex.gradient = sgrad
	skmat.color_ramp = sgtex
	smoke.process_material = skmat

	var sp2 := SphereMesh.new()
	sp2.radius = 0.65
	sp2.height = 1.3
	var sp2m := StandardMaterial3D.new()
	sp2m.vertex_color_use_as_albedo = true
	sp2m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp2m.roughness = 1.0
	sp2.material = sp2m
	smoke.draw_pass_1 = sp2
	add_child(smoke)
	smoke.emitting = true

	# 3. Destello de luz dinámica OmniLight3D
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 1.6, 0)
	light.light_color = Color(1.0, 0.6, 0.18)
	light.light_energy = 7.0 * scale_mult
	light.omni_range = 16.0 * scale_mult
	add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.32)
	tw.tween_callback(light.queue_free)

	get_tree().create_timer(2.4).timeout.connect(func():
		if is_instance_valid(fire): fire.queue_free()
		if is_instance_valid(smoke): smoke.queue_free()
	)

func spawn_tesla_arc(from_pos: Vector3, to_pos: Vector3) -> void:
	AudioSynth.play_sfx("tesla")
	var container := Node3D.new()
	add_child(container)
	var mat := MeshFactory.make_mat(Color(0.55, 0.94, 1.0), 0.0, 0.1, Color(0.35, 0.88, 1.0), 6.5)

	var segments := 7
	var prev := from_pos
	for i in range(1, segments + 1):
		var t := float(i) / float(segments)
		var next_p := from_pos.lerp(to_pos, t)
		if i < segments:
			next_p += Vector3(randf_range(-1.3, 1.3), randf_range(-0.9, 1.1), randf_range(-1.3, 1.3))
		_add_beam_segment(container, prev, next_p, 0.14, mat)
		prev = next_p

	# Chispas eléctricas en el impacto + luz azul
	var light := OmniLight3D.new()
	light.position = to_pos + Vector3(0, 1.2, 0)
	light.light_color = Color(0.35, 0.85, 1.0)
	light.light_energy = 6.0
	light.omni_range = 14.0
	container.add_child(light)

	_spawn_sparks(to_pos, Color(0.4, 0.9, 1.0), 16)
	_beams.append({"node": container, "life": 0.24})

func spawn_prism_beam(from_pos: Vector3, to_pos: Vector3) -> void:
	AudioSynth.play_sfx("prism")
	var container := Node3D.new()
	add_child(container)
	var mat := MeshFactory.make_mat(Color(0.95, 1.0, 1.0), 0.0, 0.05, Color(0.45, 0.92, 1.0), 8.0)
	_add_beam_segment(container, from_pos, to_pos, 0.22, mat)
	_spawn_sparks(to_pos, Color(1.0, 0.88, 0.4), 14)
	_beams.append({"node": container, "life": 0.26})

func spawn_flak_burst(pos: Vector3) -> void:
	AudioSynth.play_sfx("flak")
	spawn_explosion(pos, 0.62, false)

func _spawn_sparks(pos: Vector3, col: Color, count: int) -> void:
	var p := GPUParticles3D.new()
	p.position = pos + Vector3(0, 0.6, 0)
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = count
	p.lifetime = 0.4
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 110.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 15.0
	pm.gravity = Vector3(0, -18.0, 0)
	p.process_material = pm
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.18, 0.35)
	box.material = MeshFactory.make_mat(col, 0.0, 0.1, col, 5.0)
	p.draw_pass_1 = box
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.6).timeout.connect(func():
		if is_instance_valid(p): p.queue_free()
	)

func _add_beam_segment(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.01:
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	var up := Vector3.UP
	var dir := diff.normalized()
	if absf(dir.dot(up)) > 0.99:
		mi.basis = Basis.IDENTITY
	else:
		mi.basis = Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5)
	parent.add_child(mi)

func spawn_projectile(from_pos: Vector3, target_node: Node3D, fallback_pos: Vector3, weapon: String, dmg: float, splash: float, owner_id: int, main_ref: Node) -> void:
	var mi := MeshInstance3D.new()
	var speed := 42.0
	var arc_h := 0.0
	match weapon:
		"bullet":
			var bm := BoxMesh.new(); bm.size = Vector3(0.14, 0.14, 0.85)
			mi.mesh = bm; mi.material_override = MeshFactory.make_mat(Color(1, 0.9, 0.4), 0, 0.1, Color(1, 0.85, 0.2), 4.0)
			speed = 72.0; AudioSynth.play_sfx("bullet", -3.0)
		"shell":
			var sm := SphereMesh.new(); sm.radius = 0.24; sm.height = 0.48
			mi.mesh = sm; mi.material_override = MeshFactory.make_mat(Color(1, 0.72, 0.25), 0, 0.1, Color(1, 0.6, 0.1), 4.5)
			speed = 50.0; arc_h = 2.2; AudioSynth.play_sfx("shell")
		"artillery":
			var am := SphereMesh.new(); am.radius = 0.36; am.height = 0.72
			mi.mesh = am; mi.material_override = MeshFactory.make_mat(Color(1, 0.45, 0.1), 0, 0.1, Color(1, 0.4, 0.05), 5.0)
			speed = 32.0; arc_h = 12.0; AudioSynth.play_sfx("shell", 2.0)
		"bomb":
			var bmb := SphereMesh.new(); bmb.radius = 0.42; bmb.height = 0.95
			mi.mesh = bmb; mi.material_override = MeshFactory.make_mat(Color(0.2, 0.2, 0.24), 0.7, 0.4)
			speed = 18.0; arc_h = 0.0; AudioSynth.play_sfx("rocket")
		"sam_missile", "air_missile", "rocket":
			var cm := CylinderMesh.new(); cm.top_radius = 0.06; cm.bottom_radius = 0.16; cm.height = 1.2
			mi.mesh = cm; mi.material_override = MeshFactory.make_mat(Color(1.0, 0.85, 0.35), 0.2, 0.2, Color(1.0, 0.45, 0.1), 4.2)
			speed = 54.0 if weapon == "sam_missile" else 44.0
			AudioSynth.play_sfx("rocket")
		_:
			var dm := SphereMesh.new(); dm.radius = 0.2
			mi.mesh = dm

	mi.position = from_pos
	add_child(mi)
	var dest := target_node.global_position + Vector3(0, 1.0, 0) if is_instance_valid(target_node) else fallback_pos
	var dist := from_pos.distance_to(dest)
	_projectiles.append({
		"node": mi,
		"start": from_pos,
		"pos": from_pos,
		"dest": dest,
		"target": target_node,
		"homing": weapon in ["sam_missile", "air_missile", "rocket"],
		"weapon": weapon,
		"dmg": dmg,
		"splash": splash,
		"owner_id": owner_id,
		"main": main_ref,
		"t": 0.0,
		"dur": maxf(0.08, dist / speed),
		"arc_h": arc_h,
	})

func _process(delta: float) -> void:
	# Update beams
	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			var n: Node3D = b["node"]
			if is_instance_valid(n): n.queue_free()
			_beams.remove_at(i)

	# Update projectiles
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		var n: MeshInstance3D = p["node"]
		p["t"] = float(p["t"]) + delta / float(p["dur"])
		var t: float = float(p["t"])

		if bool(p["homing"]) and is_instance_valid(p["target"]):
			var tgt: Node3D = p["target"]
			p["dest"] = tgt.global_position + Vector3(0, 0.8, 0)

		var start_p: Vector3 = p["start"]
		var dest_p: Vector3 = p["dest"]
		var cur_p := start_p.lerp(dest_p, clampf(t, 0.0, 1.0))
		cur_p.y += sin(clampf(t, 0.0, 1.0) * PI) * float(p["arc_h"])

		if is_instance_valid(n):
			var prev_pos: Vector3 = p["pos"]
			var vel: Vector3 = cur_p - prev_pos
			if vel.length_squared() > 0.001:
				n.look_at(cur_p + vel, Vector3.UP)
			n.position = cur_p
		p["pos"] = cur_p

		if t >= 1.0:
			var main_ref: Node = p["main"]
			var weapon: String = str(p["weapon"])
			var splash: float = float(p["splash"])
			var dmg: float = float(p["dmg"])
			var owner_id: int = int(p["owner_id"])
			if is_instance_valid(main_ref):
				if splash > 0.1:
					main_ref.call("apply_splash_damage", dest_p, splash, dmg, owner_id, weapon in ["sam_missile", "air_missile", "flak"])
				elif is_instance_valid(p["target"]) and p["target"].has_method("take_damage"):
					p["target"].call("take_damage", dmg, owner_id)
			if weapon in ["artillery", "bomb"]:
				spawn_explosion(dest_p, 1.35, true)
				if is_instance_valid(main_ref): main_ref.call("add_camera_shake", 0.55)
			elif weapon in ["shell", "air_missile", "sam_missile", "rocket"]:
				spawn_explosion(dest_p, 0.65, weapon == "shell")
			else:
				_spawn_sparks(dest_p, Color(1.0, 0.85, 0.3), 6)
			if is_instance_valid(n): n.queue_free()
			_projectiles.remove_at(i)
