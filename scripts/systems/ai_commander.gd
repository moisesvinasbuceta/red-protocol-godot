class_name AICommander
extends RefCounted

# =============================================================================
# AICommander — Comandante IA independiente (soporta 1 a 3 rivales en mapa)
# Construye defensas AA/Tesla/Prisma, entrena tanques + escuadrones AÉREOS y
# coordina oleadas contra jugadores rivales.
# =============================================================================

var player_id: int = 1
var faction_id: String = "red_pact"
var difficulty: String = "normal"
var wave_timer: float = 38.0
var wave_num: int = 0
var economy_timer: float = 0.0

func setup(p_id: int, fac_id: String, diff: String) -> void:
	player_id = p_id
	faction_id = fac_id
	difficulty = diff
	wave_timer = (28.0 if diff == "hard" else 38.0) + float(p_id) * 6.0

func tick(delta: float, main_ref: Node) -> void:
	if not bool(main_ref.call("is_player_alive", player_id)):
		return

	# Ingreso pasivo si conserva refinería
	if bool(main_ref.call("has_building_type", player_id, "refinery")):
		var income := (22.0 if difficulty == "hard" else 13.0) * delta
		main_ref.call("deposit_credits_silent", player_id, income)

	wave_timer -= delta
	if wave_timer <= 0.0:
		wave_num += 1
		wave_timer = (52.0 if difficulty == "hard" else 68.0)
		_launch_attack_wave(main_ref)

func _launch_attack_wave(main_ref: Node) -> void:
	var target_hq: RTSBuilding = main_ref.call("find_nearest_enemy_hq", player_id) as RTSBuilding
	if not is_instance_valid(target_hq):
		return

	var has_bar: bool = bool(main_ref.call("has_building_type", player_id, "barracks"))
	var has_fac: bool = bool(main_ref.call("has_building_type", player_id, "factory"))
	var air_b := "airfield_red" if faction_id == GameData.FACTION_RED else "airfield_west"
	var has_air: bool = bool(main_ref.call("has_building_type", player_id, air_b))
	var mult := 1.4 if difficulty == "hard" else 1.0

	var to_spawn: Array[String] = []
	if faction_id == GameData.FACTION_RED:
		if has_bar:
			for i in range(mini(6, int((2 + wave_num) * mult))): to_spawn.append("conscript")
			if wave_num >= 2:
				for i in range(mini(4, int(wave_num * mult))): to_spawn.append("rpg_trooper")
		if has_fac:
			for i in range(mini(5, int(wave_num * mult))): to_spawn.append("heavy_tank")
			if wave_num >= 3: to_spawn.append("katyusha")
		if has_air and wave_num >= 2:
			to_spawn.append("mig_jet")
			if wave_num >= 3: to_spawn.append("mig_jet")
			if wave_num >= 4: to_spawn.append("kirov_blimp")
	else:
		if has_bar:
			for i in range(mini(6, int((2 + wave_num) * mult))): to_spawn.append("ranger")
			if wave_num >= 2:
				for i in range(mini(4, int(wave_num * mult))): to_spawn.append("javelin_trooper")
		if has_fac:
			for i in range(mini(5, int(wave_num * mult))): to_spawn.append("abrams_tank")
			if wave_num >= 3: to_spawn.append("prism_tank")
		if has_air and wave_num >= 2:
			to_spawn.append("apache_heli")
			if wave_num >= 3: to_spawn.append("apache_heli")
			if wave_num >= 4: to_spawn.append("stealth_jet")

	var spawned_air := false
	for u_id in to_spawn:
		var u: RTSUnit = main_ref.call("spawn_unit_for_player", player_id, u_id)
		if is_instance_valid(u):
			if u.is_air: spawned_air = true
			u.command_move(target_hq.global_position, true)

	if target_hq.owner_id == 0:
		var msg := "✈ ¡ALERTA AÉREA Y TERRESTRE! Oleada %d enemiga" if spawned_air else "🚨 Oleada %d enemiga detectada"
		main_ref.call("show_alert", msg % wave_num)
