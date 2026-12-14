extends Node

# =============================================================================
# RED PROTOCOL — Datos maestros de Facciones, Edificios, Unidades y Mapas
# Pacto Rojo (Bloque del Este) vs Alianza Occidental
# =============================================================================

const FACTION_RED := "red_pact"
const FACTION_WEST := "west_alliance"

const TEAM_COLORS: Array[Color] = [
	Color(0.22, 0.56, 0.98), # Jugador 0 (Azul / o Rojo si elige Pacto Rojo)
	Color(0.90, 0.22, 0.22), # Jugador 1 (Rojo)
	Color(0.95, 0.76, 0.16), # Jugador 2 (Amarillo)
	Color(0.18, 0.80, 0.42), # Jugador 3 (Verde)
]

const FACTIONS: Dictionary = {
	"red_pact": {
		"id": "red_pact",
		"name": "Pacto Rojo (Bloque del Este)",
		"short": "Pacto Rojo",
		"color": Color(0.86, 0.18, 0.18),
		"accent": Color(0.98, 0.72, 0.18),
		"desc": "Potencia industrial brutal: Tanques Apocalipsis doble cañón, Bobinas Tesla, Cazas MiG, Dirigibles Kirov y Cañones Flak.",
		"buildings": ["power_red", "refinery", "barracks", "factory", "airfield_red", "radar_red"],
		"defenses": ["wall", "pillbox", "flak_aa", "tesla_coil"],
		"units": ["conscript", "rpg_trooper", "harvester", "heavy_tank", "katyusha", "mig_jet", "kirov_blimp"],
	},
	"west_alliance": {
		"id": "west_alliance",
		"name": "Alianza Occidental",
		"short": "Occidente",
		"color": Color(0.18, 0.48, 0.92),
		"accent": Color(0.32, 0.86, 0.98),
		"desc": "Alta tecnología y precisión: Tanques Abrams veloces, Torres Prisma láser, Misiles SAM, Helicópteros Apache y Cazas Furtivos.",
		"buildings": ["power_west", "refinery", "barracks", "factory", "airfield_west", "radar_west"],
		"defenses": ["wall", "vulcan_turret", "sam_site", "prism_tower"],
		"units": ["ranger", "javelin_trooper", "harvester", "abrams_tank", "prism_tank", "apache_heli", "stealth_jet"],
	}
}

# Edificios (tamaño en unidades de mundo 3D: 1 casilla = 3.0m)
const BUILDINGS: Dictionary = {
	"hq": {
		"id": "hq", "name": "Centro de Mando", "tab": "base", "cost": 2500, "time": 12.0,
		"hp": 2600.0, "power": 30, "footprint": 7.0, "mesh": "hq",
		"desc": "Núcleo de mando. Si es destruido, pierdes la batalla."
	},
	"power_red": {
		"id": "power_red", "name": "Reactor Nuclear", "tab": "base", "cost": 350, "time": 4.5,
		"hp": 700.0, "power": 80, "footprint": 5.0, "mesh": "power_red",
		"desc": "Genera +80 de energía. Vital para Bobinas Tesla y radares."
	},
	"power_west": {
		"id": "power_west", "name": "Central Turbina", "tab": "base", "cost": 320, "time": 4.0,
		"hp": 640.0, "power": 75, "footprint": 5.0, "mesh": "power_west",
		"desc": "Genera +75 de energía limpia para Torres Prisma y baterías SAM."
	},
	"refinery": {
		"id": "refinery", "name": "Refinería Mineral", "tab": "base", "cost": 700, "time": 7.5,
		"hp": 1100.0, "power": -15, "footprint": 6.5, "mesh": "refinery",
		"desc": "Procesa mineral radiactivo (+1 Recolector gratuito al desplegar)."
	},
	"barracks": {
		"id": "barracks", "name": "Cuartel", "tab": "base", "cost": 400, "time": 5.0,
		"hp": 800.0, "power": -10, "footprint": 5.0, "mesh": "barracks",
		"desc": "Entrena infantería básica y escuadrones antitanque/antiaéreos."
	},
	"factory": {
		"id": "factory", "name": "Fábrica Blindada", "tab": "base", "cost": 850, "time": 8.5,
		"hp": 1350.0, "power": -20, "footprint": 6.8, "req": "refinery", "mesh": "factory",
		"desc": "Produce tanques pesados, artillería y recolectores."
	},
	"airfield_red": {
		"id": "airfield_red", "name": "Aeródromo Rojo", "tab": "base", "cost": 950, "time": 9.0,
		"hp": 1050.0, "power": -25, "footprint": 6.8, "req": "factory", "mesh": "airfield",
		"desc": "Despliega Cazas MiG y Dirigibles Bombarderos Kirov."
	},
	"airfield_west": {
		"id": "airfield_west", "name": "Base Aérea OTAN", "tab": "base", "cost": 950, "time": 9.0,
		"hp": 1050.0, "power": -25, "footprint": 6.8, "req": "factory", "mesh": "airfield",
		"desc": "Despliega Helicópteros Apache y Cazas Furtivos."
	},
	"radar_red": {
		"id": "radar_red", "name": "Laboratorio Tesla", "tab": "base", "cost": 800, "time": 9.0,
		"hp": 850.0, "power": -25, "footprint": 5.2, "req": "factory", "mesh": "radar",
		"desc": "Desbloquea Bobinas Tesla, Artillería Katyusha y Dirigibles Kirov."
	},
	"radar_west": {
		"id": "radar_west", "name": "Centro Prisma", "tab": "base", "cost": 800, "time": 9.0,
		"hp": 850.0, "power": -25, "footprint": 5.2, "req": "factory", "mesh": "radar",
		"desc": "Desbloquea Torres Prisma, Tanques Prisma y Cazas Furtivos."
	},
	# DEFENSAS
	"wall": {
		"id": "wall", "name": "Muro Blindado", "tab": "defense", "cost": 60, "time": 1.2,
		"hp": 600.0, "power": 0, "footprint": 2.8, "mesh": "wall",
		"desc": "Barricada de hormigón y acero para frenar blindados."
	},
	"pillbox": {
		"id": "pillbox", "name": "Búnker MG", "tab": "defense", "cost": 260, "time": 3.5,
		"hp": 620.0, "power": -5, "footprint": 3.2, "mesh": "pillbox",
		"range": 24.0, "dmg": 16.0, "fire_rate": 0.26, "weapon": "bullet", "targets": "ground",
		"desc": "Ametralladora pesada contra infantería y vehículos ligeros."
	},
	"vulcan_turret": {
		"id": "vulcan_turret", "name": "Torreta Vulcan", "tab": "defense", "cost": 280, "time": 3.5,
		"hp": 580.0, "power": -5, "footprint": 3.2, "mesh": "vulcan",
		"range": 26.0, "dmg": 15.0, "fire_rate": 0.22, "weapon": "bullet", "targets": "ground",
		"desc": "Cañón rotativo de alta cadencia contra tierra."
	},
	"flak_aa": {
		"id": "flak_aa", "name": "Cañón Flak AA", "tab": "defense", "cost": 380, "time": 4.5,
		"hp": 650.0, "power": -10, "footprint": 3.4, "req": "barracks", "mesh": "flak_aa",
		"range": 38.0, "dmg": 46.0, "fire_rate": 0.65, "weapon": "flak", "targets": "air", "splash": 5.0,
		"desc": "Defensa antiaérea explosiva. Destroza helicópteros y cazas."
	},
	"sam_site": {
		"id": "sam_site", "name": "Batería SAM AA", "tab": "defense", "cost": 420, "time": 4.5,
		"hp": 600.0, "power": -12, "footprint": 3.4, "req": "barracks", "mesh": "sam_site",
		"range": 44.0, "dmg": 65.0, "fire_rate": 1.05, "weapon": "sam_missile", "targets": "air",
		"desc": "Misiles tierra-aire teledirigidos de largo alcance."
	},
	"tesla_coil": {
		"id": "tesla_coil", "name": "Bobina Tesla", "tab": "defense", "cost": 720, "time": 7.5,
		"hp": 780.0, "power": -35, "footprint": 3.5, "req": "radar_red", "needs_power": true, "mesh": "tesla_coil",
		"range": 29.0, "dmg": 135.0, "fire_rate": 1.45, "weapon": "tesla", "targets": "ground",
		"desc": "Descarga eléctrica letal contra tanques. ¡Se apaga sin electricidad!"
	},
	"prism_tower": {
		"id": "prism_tower", "name": "Torre Prisma", "tab": "defense", "cost": 750, "time": 7.5,
		"hp": 700.0, "power": -35, "footprint": 3.5, "req": "radar_west", "needs_power": true, "mesh": "prism_tower",
		"range": 32.0, "dmg": 125.0, "fire_rate": 1.5, "weapon": "prism", "targets": "ground",
		"desc": "Láser térmico de largo alcance que refracta a objetivos cercanos."
	}
}

# Unidades (Tierra y Aire)
const UNITS: Dictionary = {
	"conscript": {
		"id": "conscript", "name": "Conscripto", "producer": "barracks", "cost": 80, "time": 2.0,
		"hp": 95.0, "speed": 7.5, "range": 15.0, "dmg": 11.0, "fire_rate": 0.42, "radius": 0.9,
		"layer": "ground", "targets": "ground", "weapon": "bullet", "mesh": "infantry",
		"desc": "Infantería barata del Pacto Rojo."
	},
	"ranger": {
		"id": "ranger", "name": "Ranger OTAN", "producer": "barracks", "cost": 90, "time": 2.2,
		"hp": 100.0, "speed": 8.2, "range": 16.5, "dmg": 13.0, "fire_rate": 0.4, "radius": 0.9,
		"layer": "ground", "targets": "ground", "weapon": "bullet", "mesh": "infantry",
		"desc": "Infantería de élite occidental con fusil de precisión."
	},
	"rpg_trooper": {
		"id": "rpg_trooper", "name": "Antitanque RPG", "producer": "barracks", "cost": 150, "time": 3.0,
		"hp": 110.0, "speed": 6.6, "range": 22.0, "dmg": 38.0, "fire_rate": 1.35, "radius": 0.95,
		"layer": "ground", "targets": "both", "weapon": "rocket", "mesh": "infantry_aa",
		"desc": "Lanzacohetes capaz de dañar tanques y derribar aeronaves."
	},
	"javelin_trooper": {
		"id": "javelin_trooper", "name": "Misil Javelin", "producer": "barracks", "cost": 165, "time": 3.0,
		"hp": 105.0, "speed": 7.0, "range": 24.0, "dmg": 42.0, "fire_rate": 1.35, "radius": 0.95,
		"layer": "ground", "targets": "both", "weapon": "rocket", "mesh": "infantry_aa",
		"desc": "Infantería con misil guiado tierra-tierra y antiaéreo."
	},
	"harvester": {
		"id": "harvester", "name": "Recolector", "producer": "factory", "cost": 600, "time": 6.0,
		"hp": 650.0, "speed": 7.4, "range": 0.0, "dmg": 0.0, "fire_rate": 1.0, "radius": 2.0,
		"layer": "ground", "targets": "none", "is_harvester": true, "capacity": 260, "mesh": "harvester",
		"desc": "Extrae mineral automáticamente y lo descarga en tu Refinería."
	},
	"heavy_tank": {
		"id": "heavy_tank", "name": "Tanque Apocalipsis", "producer": "factory", "cost": 560, "time": 6.5,
		"hp": 640.0, "speed": 6.4, "range": 22.0, "dmg": 72.0, "fire_rate": 1.55, "radius": 2.1,
		"layer": "ground", "targets": "ground", "weapon": "shell", "splash": 3.5, "mesh": "apocalypse_tank",
		"desc": "Bestia soviética doble cañón con blindaje pesado."
	},
	"abrams_tank": {
		"id": "abrams_tank", "name": "Tanque Abrams", "producer": "factory", "cost": 460, "time": 5.5,
		"hp": 470.0, "speed": 9.2, "range": 23.0, "dmg": 54.0, "fire_rate": 1.25, "radius": 1.9,
		"layer": "ground", "targets": "ground", "weapon": "shell", "splash": 2.5, "mesh": "abrams_tank",
		"desc": "Tanque rápido occidental para maniobras y flanqueos."
	},
	"katyusha": {
		"id": "katyusha", "name": "Artillería Katyusha", "producer": "factory", "req": "radar_red", "cost": 600, "time": 7.0,
		"hp": 290.0, "speed": 6.8, "range": 40.0, "dmg": 105.0, "fire_rate": 2.9, "radius": 1.9,
		"layer": "ground", "targets": "ground", "weapon": "artillery", "splash": 7.5, "mesh": "katyusha",
		"desc": "Lanzacohetes de asedio que deja grandes cráteres en defensas."
	},
	"prism_tank": {
		"id": "prism_tank", "name": "Tanque Prisma", "producer": "factory", "req": "radar_west", "cost": 640, "time": 7.2,
		"hp": 320.0, "speed": 8.0, "range": 34.0, "dmg": 96.0, "fire_rate": 1.85, "radius": 1.9,
		"layer": "ground", "targets": "ground", "weapon": "prism", "mesh": "prism_tank",
		"desc": "Cañón láser móvil devastador contra bases y columnas."
	},
	# UNIDADES AÉREAS (vuelan sobre barrancos y agua; vulnerables a AA)
	"mig_jet": {
		"id": "mig_jet", "name": "Caza MiG Rojo", "producer": "airfield_red", "cost": 620, "time": 6.5,
		"hp": 260.0, "speed": 18.5, "range": 26.0, "dmg": 62.0, "fire_rate": 1.3, "radius": 2.0,
		"layer": "air", "altitude": 8.5, "targets": "both", "weapon": "air_missile", "splash": 4.0, "mesh": "mig_jet",
		"desc": "Caza supersónico de ataque rápido contra tierra y aire."
	},
	"kirov_blimp": {
		"id": "kirov_blimp", "name": "Dirigible Kirov", "producer": "airfield_red", "req": "radar_red", "cost": 980, "time": 10.5,
		"hp": 1150.0, "speed": 5.8, "range": 14.0, "dmg": 185.0, "fire_rate": 2.4, "radius": 3.2,
		"layer": "air", "altitude": 11.0, "targets": "ground", "weapon": "bomb", "splash": 9.0, "mesh": "kirov_blimp",
		"desc": "Icono acorazado aéreo. Lento pero imparable sin defensas SAM/AA."
	},
	"apache_heli": {
		"id": "apache_heli", "name": "Helicóptero Apache", "producer": "airfield_west", "cost": 580, "time": 6.0,
		"hp": 310.0, "speed": 14.5, "range": 25.0, "dmg": 38.0, "fire_rate": 0.65, "radius": 2.0,
		"layer": "air", "altitude": 7.5, "targets": "both", "weapon": "rocket", "splash": 3.0, "mesh": "apache_heli",
		"desc": "Helicóptero de combate con rotor animado, letal contra blindados."
	},
	"stealth_jet": {
		"id": "stealth_jet", "name": "Caza Furtivo", "producer": "airfield_west", "req": "radar_west", "cost": 780, "time": 7.5,
		"hp": 290.0, "speed": 21.0, "range": 30.0, "dmg": 95.0, "fire_rate": 1.6, "radius": 2.1,
		"layer": "air", "altitude": 9.5, "targets": "both", "weapon": "air_missile", "splash": 5.5, "mesh": "stealth_jet",
		"desc": "Ataque quirúrgico de altísima velocidad contra objetivos clave."
	}
}

const MAPS: Dictionary = {
	"iron_border": {
		"id": "iron_border",
		"name": "Frontera de Hierro (2-4 Jugadores)",
		"size": 160.0,
		"has_ocean": false,
		"desc": "Valle dividido por un río tóxico con puentes estratégicos y mesetas ricas en mineral."
	},
	"burning_archipelago": {
		"id": "burning_archipelago",
		"name": "Bahía Guerra Fría (Tierra + Mar + Aire)",
		"size": 170.0,
		"has_ocean": true,
		"desc": "Penínsulas y pasos costeros rodeados de océano 3D animado. Ideal para dominar los cielos (base lista para barcos en Hito 2)."
	}
}
