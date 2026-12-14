class_name RTSBuilding
extends Node3D

# =============================================================================
# RTSBuilding — Estructura 3D con energía, humo por daño y torretas Tierra/AA
# =============================================================================

var building_id: String = "hq"
var owner_id: int = 0
var team_color: Color = Color.BLUE
var def: Dictionary = {}
var hp: float = 1000.0
var max_hp: float = 1000.0
var repairing: bool = false
var fire_cd: float = 0.0
var is_dead: bool = false

var _mesh_root: Node3D
var _turret: Node3D
var _spin_prop: Node3D
var _power_glow: MeshInstance3D
var _hp_bar_fg: MeshInstance3D
var _hp_bar_root: Node3D
var _damage_smoke: GPUParticles3D
var _main: Node

func setup(b_id: String, p_owner: int, color: Color, main_ref: Node) -> void:
	building_id = b_id
	owner_id = p_owner
	team_color = color
	_main = main_ref
	def = GameData.BUILDINGS[b_id]
	max_hp = float(def["hp"])
	hp = max_hp

	_mesh_root = MeshFactory.build_building_mesh(str(def["mesh"]), color)
	add_child(_mesh_root)
	_turret = _mesh_root.get_node_or_null("Turret")
	_spin_prop = _mesh_root.get_node_or_null("SpinProp")
	_power_glow = _mesh_root.get_node_or_null("PowerGlow")

	_build_hp_bar()
	_build_damage_smoke()

func _build_hp_bar() -> void:
	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0, 6.2, 0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg := MeshInstance3D.new()
	var bgm := BoxMesh.new(); bgm.size = Vector3(4.2, 0.25, 0.25)
	bg.mesh = bgm
	bg.material_override = MeshFactory.make_mat(Color(0.06, 0.07, 0.09), 0, 1)
	_hp_bar_root.add_child(bg)

	_hp_bar_fg = MeshInstance3D.new()
	var fgm := BoxMesh.new(); fgm.size = Vector3(4.0, 0.30, 0.30)
	_hp_bar_fg.mesh = fgm
	_hp_bar_fg.material_override = MeshFactory.make_mat(Color(0.18, 0.88, 0.35), 0, 0.3, Color(0.15, 0.85, 0.3), 1.0)
	_hp_bar_root.add_child(_hp_bar_fg)

func _build_damage_smoke() -> void:
	_damage_smoke = GPUParticles3D.new()
	_damage_smoke.position = Vector3(0, 2.2, 0)
	_damage_smoke.emitting = false
	_damage_smoke.amount = 14
	_damage_smoke.lifetime = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 22.0
	pm.initial_velocity_min = 1.8
	pm.initial_velocity_max = 3.5
	pm.gravity = Vector3(0.4, 1.0, 0.2)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	_damage_smoke.process_material = pm
	var sp := SphereMesh.new(); sp.radius = 0.45; sp.height = 0.9
	sp.material = MeshFactory.make_mat(Color(0.14, 0.13, 0.13, 0.72), 0, 1)
	sp.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_damage_smoke.draw_pass_1 = sp
	add_child(_damage_smoke)

func tick(delta: float, low_power: bool, vfx: VFXManager) -> void:
	if is_dead:
		return
	if is_instance_valid(_spin_prop):
		_spin_prop.rotation.y += delta * (0.4 if low_power else 1.8)
	if is_instance_valid(_power_glow):
		_power_glow.visible = not low_power or not bool(def.get("needs_power", false))

	# Humo oscuro realista si está por debajo del 55% de vida
	_damage_smoke.emitting = hp < max_hp * 0.55

	# Reparación activa
	if repairing:
		if hp >= max_hp:
			hp = max_hp
			repairing = false
		else:
			var heal := 60.0 * delta
			var cost := heal * 0.14
			if bool(_main.call("spend_credits", owner_id, cost)):
				hp = minf(max_hp, hp + heal)
				_update_hp_visual()
			else:
				repairing = false

	# Lógica de Torreta (Tierra o Antiaérea!)
	if def.has("range"):
		if bool(def.get("needs_power", false)) and low_power:
			return
		fire_cd = maxf(0.0, fire_cd - delta)
		if fire_cd <= 0.0:
			var targets_mode: String = str(def.get("targets", "ground"))
			var rng: float = float(def["range"])
			var tgt: Node3D = _main.call("find_nearest_enemy_unit", global_position, owner_id, rng, targets_mode)
			if is_instance_valid(tgt):
				if is_instance_valid(_turret):
					var look_p := tgt.global_position
					look_p.y = _turret.global_position.y
					if _turret.global_position.distance_squared_to(look_p) > 0.01:
						_turret.look_at(look_p, Vector3.UP)
						_turret.rotate_y(PI)
				_fire_at(tgt, vfx)
				fire_cd = float(def["fire_rate"])

func _fire_at(tgt: Node3D, vfx: VFXManager) -> void:
	var wpn: String = str(def.get("weapon", "bullet"))
	var dmg: float = float(def.get("dmg", 20.0))
	var splash: float = float(def.get("splash", 0.0))
	var muzzle := global_position + Vector3(0, 5.2 if wpn in ["tesla", "prism"] else 2.4, 0)

	if wpn == "tesla":
		vfx.spawn_tesla_arc(muzzle, tgt.global_position + Vector3(0, 1.0, 0))
		tgt.call("take_damage", dmg, owner_id)
	elif wpn == "prism":
		vfx.spawn_prism_beam(muzzle, tgt.global_position + Vector3(0, 1.0, 0))
		tgt.call("take_damage", dmg, owner_id)
		# Refracción Prisma secundaria a un enemigo cercano!
		var sec: Node3D = _main.call("find_nearest_enemy_unit_excluding", tgt.global_position, owner_id, 14.0, "ground", tgt)
		if is_instance_valid(sec):
			vfx.spawn_prism_beam(tgt.global_position + Vector3(0, 1.0, 0), sec.global_position + Vector3(0, 1.0, 0))
			sec.call("take_damage", dmg * 0.55, owner_id)
	elif wpn == "flak":
		vfx.spawn_flak_burst(tgt.global_position)
		_main.call("apply_splash_damage", tgt.global_position, splash, dmg, owner_id, true)
	else:
		vfx.spawn_projectile(muzzle, tgt, tgt.global_position, wpn, dmg, splash, owner_id, _main)

func take_damage(amount: float, _attacker_id: int) -> void:
	if is_dead:
		return
	hp -= amount
	_update_hp_visual()
	if owner_id == 0:
		_main.call("notify_base_under_attack")
	if hp <= 0.0:
		is_dead = true
		_main.call("on_building_destroyed", self)

func _update_hp_visual() -> void:
	var ratio := clampf(hp / max_hp, 0.0, 1.0)
	_hp_bar_root.visible = ratio < 0.999
	_hp_bar_fg.scale.x = maxf(0.01, ratio)
	var mat: StandardMaterial3D = _hp_bar_fg.material_override
	if ratio > 0.5:
		mat.albedo_color = Color(0.18, 0.88, 0.35)
		mat.emission = Color(0.15, 0.8, 0.3)
	elif ratio > 0.25:
		mat.albedo_color = Color(0.96, 0.78, 0.14)
		mat.emission = Color(0.95, 0.7, 0.1)
	else:
		mat.albedo_color = Color(0.94, 0.22, 0.22)
		mat.emission = Color(0.92, 0.2, 0.2)
