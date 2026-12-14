class_name CameraRig
extends Node3D

# =============================================================================
# CameraRig — Cámara isométrica 3D fija estilo Red Alert / C&C Generals
# Controles: WASD / Flechas desplazar, Rueda ratón zoom, Clic central arrastrar
# =============================================================================

var camera: Camera3D
var zoom_dist: float = 46.0
var min_zoom: float = 20.0
var max_zoom: float = 82.0
var pan_speed: float = 48.0
var bounds: float = 78.0
var shake_strength: float = 0.0
var _middle_dragging: bool = false

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 44.0
	camera.far = 380.0
	add_child(camera)
	_update_cam_transform()

func focus_on(world_pos: Vector3) -> void:
	position = Vector3(clampf(world_pos.x, -bounds, bounds), 0.0, clampf(world_pos.z, -bounds, bounds))

func add_shake(amount: float) -> void:
	shake_strength = minf(2.2, shake_strength + amount)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_dist = maxf(min_zoom, zoom_dist - 4.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_dist = minf(max_zoom, zoom_dist + 4.5)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_middle_dragging = mb.pressed
	elif event is InputEventMouseMotion and _middle_dragging:
		var mm: InputEventMouseMotion = event
		var factor := zoom_dist * 0.0022
		position.x = clampf(position.x - mm.relative.x * factor, -bounds, bounds)
		position.z = clampf(position.z - mm.relative.y * factor, -bounds, bounds)

func _process(delta: float) -> void:
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1.0
	if move.length_squared() > 0.0:
		var spd := pan_speed * (zoom_dist / 45.0)
		position += move.normalized() * spd * delta
		position.x = clampf(position.x, -bounds, bounds)
		position.z = clampf(position.z, -bounds, bounds)

	shake_strength = maxf(0.0, shake_strength - delta * 3.8)
	_update_cam_transform()

func _update_cam_transform() -> void:
	if not is_instance_valid(camera):
		return
	var offset := Vector3(0.0, zoom_dist * 0.86, zoom_dist * 0.72)
	if shake_strength > 0.01:
		offset += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_strength
	camera.position = offset
	camera.look_at(global_position, Vector3.UP)

func screen_to_ground(screen_pos: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(origin, dir)
	return hit if hit != null else global_position
