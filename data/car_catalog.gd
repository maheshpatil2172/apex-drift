class_name CarCatalog
extends RefCounted

## Pure data definitions for playable sports cars and paint finishes.

const PAINTS: Array[Dictionary] = [
	{"id": "crimson", "name": "Crimson", "color": Color(0.88, 0.14, 0.16), "accent": Color(0.12, 0.12, 0.14), "metallic": 0.65, "roughness": 0.22},
	{"id": "cyan", "name": "Electric Cyan", "color": Color(0.05, 0.72, 0.92), "accent": Color(0.08, 0.12, 0.18), "metallic": 0.72, "roughness": 0.2},
	{"id": "amber", "name": "Solar Amber", "color": Color(0.96, 0.56, 0.08), "accent": Color(0.1, 0.1, 0.12), "metallic": 0.6, "roughness": 0.24},
	{"id": "emerald", "name": "Apex Mint", "color": Color(0.08, 0.76, 0.48), "accent": Color(0.08, 0.12, 0.1), "metallic": 0.68, "roughness": 0.22},
	{"id": "violet", "name": "Hyper Violet", "color": Color(0.48, 0.22, 0.92), "accent": Color(0.08, 0.08, 0.14), "metallic": 0.78, "roughness": 0.18},
	{"id": "pearl", "name": "Pearl White", "color": Color(0.92, 0.94, 0.97), "accent": Color(0.12, 0.14, 0.18), "metallic": 0.45, "roughness": 0.2},
]

const CARS: Array[Dictionary] = [
	{
		"id": "vortex_gt",
		"name": "VORTEX GT",
		"tagline": "Balanced Track Coupe",
		"body_style": "coupe",
		"default_paint": 0,
		"max_speed": 64.0,          # m/s (~230 km/h)
		"reverse_speed": 18.0,
		"acceleration": 25.0,
		"brake_force": 38.0,
		"handling": 1.0,
		"drift_grip": 5.2,
		"nitro_boost": 24.0,
		"nitro_capacity": 100.0,
		"nitro_drain": 28.0,
		"nitro_recharge": 11.0,
		"length": 4.45,
		"width": 1.98,
		"height": 1.18,
		"stat_speed": 82,
		"stat_accel": 80,
		"stat_handling": 84,
		"stat_nitro": 80,
	},
	{
		"id": "apex_rs",
		"name": "APEX RS",
		"tagline": "V10 Hyper Velocity",
		"body_style": "hyper",
		"default_paint": 1,
		"max_speed": 74.0,          # m/s (~266 km/h)
		"reverse_speed": 20.0,
		"acceleration": 28.5,
		"brake_force": 42.0,
		"handling": 0.94,
		"drift_grip": 4.6,
		"nitro_boost": 30.0,
		"nitro_capacity": 100.0,
		"nitro_drain": 32.0,
		"nitro_recharge": 9.5,
		"length": 4.7,
		"width": 2.08,
		"height": 1.08,
		"stat_speed": 96,
		"stat_accel": 88,
		"stat_handling": 78,
		"stat_nitro": 92,
	},
	{
		"id": "volt_sr",
		"name": "VOLT SR",
		"tagline": "Agile Drift Roadster",
		"body_style": "roadster",
		"default_paint": 2,
		"max_speed": 59.0,          # m/s (~212 km/h)
		"reverse_speed": 17.0,
		"acceleration": 31.0,
		"brake_force": 44.0,
		"handling": 1.16,
		"drift_grip": 6.0,
		"nitro_boost": 22.0,
		"nitro_capacity": 120.0,
		"nitro_drain": 25.0,
		"nitro_recharge": 14.0,
		"length": 4.25,
		"width": 1.94,
		"height": 1.14,
		"stat_speed": 74,
		"stat_accel": 95,
		"stat_handling": 96,
		"stat_nitro": 88,
	},
]


static func get_car(car_id: String) -> Dictionary:
	for car: Dictionary in CARS:
		if String(car.get("id", "")) == car_id:
			return car
	return CARS[0]


static func get_car_by_index(index: int) -> Dictionary:
	if CARS.is_empty():
		return {}
	return CARS[posmod(index, CARS.size())]


static func get_car_index(car_id: String) -> int:
	for i in CARS.size():
		if String(CARS[i].get("id", "")) == car_id:
			return i
	return 0


static func get_paint(index: int) -> Dictionary:
	if PAINTS.is_empty():
		return {}
	return PAINTS[posmod(index, PAINTS.size())]
