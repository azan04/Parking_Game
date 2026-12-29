extends Node3D

const GEARS: Array[String] = ["P", "R", "N", "D"]
const CAMERA_NAMES: Array[String] = ["CHASE", "COCKPIT", "TOP-DOWN"]

@export_group("Vehicle")
@export var vehicle_mass: float = 1350.0
@export var engine_force: float = 320.0
@export var reverse_force: float = 450.0
@export var engine_braking_force: float = 10.0
@export var creep_force: float = 900.0
@export var creep_speed_mps: float = 1.8
@export var service_brake_force: float = 35.0
@export var parking_brake_force: float = 40.0
@export var handbrake_force: float = 45.0
@export var maximum_forward_speed: float = 35.0
@export var maximum_reverse_speed: float = 8.0
@export var wheel_radius: float = 0.34
@export var wheelbase: float = 2.57
@export var track_width: float = 1.56
@export var wheel_mount_offset_y: float = -0.12
@export var wheel_rest_length: float = 0.19
@export var suspension_travel: float = 0.20
@export var suspension_stiffness: float = 28.0
@export var suspension_max_force: float = 9000.0
@export var suspension_compression_damping: float = 0.36
@export var suspension_relaxation_damping: float = 0.48
@export var tire_friction_slip: float = 8.0
@export var wheel_roll_influence: float = 0.12

@export_group("Steering")
@export var max_steer_low_speed: float = 0.56
@export var max_steer_high_speed: float = 0.19
@export var speed_sensitive_speed: float = 27.0
@export var steering_response_curve: float = 1.55
@export var steering_rise_rate: float = 3.8
@export var steering_return_rate: float = 5.0

@export_group("Camera")
@export var chase_distance: float = 7.2
@export var chase_height: float = 3.0
@export var top_down_height: float = 19.0
@export var camera_follow_speed: float = 5.5
@export var mouse_sensitivity: float = 0.0025
@export var stick_look_speed: float = 1.8

var vehicle: VehicleBody3D
var front_left: VehicleWheel3D
var front_right: VehicleWheel3D
var rear_left: VehicleWheel3D
var rear_right: VehicleWheel3D
var wheels: Array[VehicleWheel3D] = []
var wheel_visuals: Array[MeshInstance3D] = []
var camera: Camera3D
var speed_label: Label
var gear_index: int = 0
var camera_index: int = 0
var smoothed_steering_input: float = 0.0
var camera_yaw: float = 0.0
var camera_pitch: float = 0.0
var wheel_spin: float = 0.0


func _ready() -> void:
	_build_test_ground()
	_build_vehicle()
	_build_camera()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_camera(1.0)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("shift_up"):
		gear_index = mini(gear_index + 1, GEARS.size() - 1)
	if Input.is_action_just_pressed("shift_down"):
		gear_index = maxi(gear_index - 1, 0)
	if Input.is_action_just_pressed("change_camera"):
		camera_index = (camera_index + 1) % CAMERA_NAMES.size()
	if Input.is_action_just_pressed("capture_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.is_action_just_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_read_controller_look(delta)
	_update_camera(delta)
	_update_hud()
	_animate_wheels(delta)


func _physics_process(_delta: float) -> void:
	if vehicle == null:
		return

	var steering_axis := Input.get_axis("steer_right", "steer_left")
	var steering_rate := steering_rise_rate if absf(steering_axis) > absf(smoothed_steering_input) else steering_return_rate
	smoothed_steering_input = move_toward(smoothed_steering_input, steering_axis, steering_rate * _delta)
	var curved_steering := signf(smoothed_steering_input) * pow(absf(smoothed_steering_input), steering_response_curve)
	var forward_speed := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	var speed_ratio := clampf(absf(forward_speed) / speed_sensitive_speed, 0.0, 1.0)
	var max_angle := lerpf(max_steer_low_speed, max_steer_high_speed, speed_ratio)
	_apply_ackermann(curved_steering * max_angle)
	_apply_drive_controls(forward_speed)


func _apply_drive_controls(forward_speed: float) -> void:
	var throttle_input := Input.get_action_strength("throttle")
	var brake_input := Input.get_action_strength("brake")
	var handbrake_active := Input.is_action_pressed("handbrake")
	var drive_input := 0.0 if brake_input > 0.05 else throttle_input
	var drive_direction := 1.0 if gear_index == 3 else (-1.0 if gear_index == 1 else 0.0)
	var resisting_wrong_direction := drive_direction != 0.0 and forward_speed * drive_direction < -0.35 and drive_input > 0.05

	vehicle.engine_force = 0.0
	vehicle.brake = brake_input * service_brake_force
	for wheel in wheels:
		wheel.engine_force = 0.0
		wheel.brake = 0.0
	if handbrake_active:
		rear_left.brake = maxf(rear_left.brake, handbrake_force)
		rear_right.brake = maxf(rear_right.brake, handbrake_force)

	if gear_index == 0:
		vehicle.brake = maxf(vehicle.brake, parking_brake_force)
		return

	if drive_direction == 0.0:
		return
	if resisting_wrong_direction:
		vehicle.brake = maxf(vehicle.brake, throttle_input * service_brake_force)
		return

	var selected_engine_force := reverse_force if drive_direction < 0.0 else engine_force
	var speed_in_gear := maxf(forward_speed * drive_direction, 0.0)
	var creep := creep_force * clampf(1.0 - speed_in_gear / creep_speed_mps, 0.0, 1.0) * (1.0 - drive_input)
	if brake_input > 0.05:
		creep = 0.0
	var maximum_speed := maximum_reverse_speed if drive_direction < 0.0 else maximum_forward_speed
	var speed_fade := clampf(1.0 - speed_in_gear / maximum_speed, 0.0, 1.0)
	var propulsion := (drive_input * selected_engine_force + creep) * speed_fade
	var engine_braking := 0.0
	if drive_input < 0.05 and speed_in_gear > 0.2:
		engine_braking = engine_braking_force

	vehicle.brake = maxf(vehicle.brake, engine_braking)
	vehicle.engine_force = drive_direction * propulsion


func _apply_ackermann(center_angle: float) -> void:
	if absf(center_angle) < 0.001:
		front_left.steering = 0.0
		front_right.steering = 0.0
		return

	var radius := wheelbase / tan(absf(center_angle))
	var inner_angle := atan(wheelbase / maxf(radius - track_width * 0.5, 0.2))
	var outer_angle := atan(wheelbase / (radius + track_width * 0.5))
	if center_angle > 0.0:
		front_left.steering = -inner_angle
		front_right.steering = -outer_angle
	else:
		front_left.steering = outer_angle
		front_right.steering = inner_angle


func _read_controller_look(delta: float) -> void:
	var look_x := Input.get_axis("look_left", "look_right")
	var look_y := Input.get_axis("look_up", "look_down")
	camera_yaw = wrapf(camera_yaw + look_x * stick_look_speed * delta, -PI, PI)
	camera_pitch = clampf(camera_pitch - look_y * stick_look_speed * delta, -0.45, 0.45)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw = wrapf(camera_yaw - event.relative.x * mouse_sensitivity, -PI, PI)
		camera_pitch = clampf(camera_pitch - event.relative.y * mouse_sensitivity, -0.45, 0.45)


func _update_camera(delta: float) -> void:
	if camera == null or vehicle == null:
		return

	var target_position: Vector3
	var look_target := vehicle.global_position + Vector3(0.0, 0.9, 0.0)
	var up_direction := Vector3.UP
	match camera_index:
		0:
			var orbit_offset := Vector3(sin(camera_yaw) * chase_distance, chase_height + sin(camera_pitch) * 3.0, -cos(camera_yaw) * chase_distance)
			target_position = vehicle.global_position + vehicle.global_basis * orbit_offset
		1:
			target_position = vehicle.to_global(Vector3(0.0, 0.45, 0.05))
			var forward := vehicle.global_basis.z
			forward = forward.rotated(Vector3.UP, camera_yaw)
			var right := Vector3.UP.cross(forward).normalized()
			forward = forward.rotated(right, -camera_pitch).normalized()
			look_target = target_position + forward * 12.0
		_:
			target_position = vehicle.global_position + Vector3(0.0, top_down_height, 0.01)
			look_target = vehicle.global_position
			up_direction = Vector3.FORWARD

	if camera_index == 1:
		camera.global_position = target_position
	else:
		var blend := 1.0 - exp(-camera_follow_speed * delta)
		camera.global_position = camera.global_position.lerp(target_position, blend)
	camera.look_at(look_target, up_direction)


func _update_hud() -> void:
	if speed_label == null:
		return
	var speed_kph := 0.0
	if vehicle != null:
		speed_kph = vehicle.linear_velocity.length() * 3.6
	var mouse_hint := "Mouse visible: click to capture" if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else "Mouse captured: Esc to release"
	speed_label.text = "PARKING GROUND  |  %s  |  %05.1f km/h  |  %s\nWASD / Left stick: steer & drive    Space / A: handbrake    Q/E / LB/RB: gear\nC / Y: camera    Right stick / mouse: look    %s" % [
		GEARS[gear_index],
		speed_kph,
		CAMERA_NAMES[camera_index],
		mouse_hint
	]


func _animate_wheels(delta: float) -> void:
	if wheel_visuals.is_empty() or vehicle == null:
		return
	var forward_speed := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	wheel_spin += forward_speed * delta / maxf(wheel_radius, 0.01)
	for visual in wheel_visuals:
		visual.rotation.x = wheel_spin


func _build_test_ground() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	light.light_energy = 1.25
	light.shadow_enabled = true
	add_child(light)

	var ground := StaticBody3D.new()
	ground.name = "TestGround"
	add_child(ground)
	_add_box_visual(ground, "Concrete", Vector3(120.0, 0.4, 120.0), Vector3(0.0, -0.2, 0.0), Color(0.28, 0.32, 0.34))
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(120.0, 0.4, 120.0)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.2
	ground.add_child(ground_collision)

	var marking_color := Color(0.88, 0.87, 0.76)
	for index in range(9):
		var x := -12.0 + float(index) * 3.0
		_add_box_visual(self, "ParkingBayLine", Vector3(0.12, 0.025, 6.0), Vector3(x, 0.015, -11.0), marking_color)
	_add_box_visual(self, "ParkingBayBackLine", Vector3(24.0, 0.025, 0.12), Vector3(0.0, 0.015, -8.0), marking_color)
	_add_box_visual(self, "ParkingBayFrontLine", Vector3(24.0, 0.025, 0.12), Vector3(0.0, 0.015, -14.0), marking_color)

	for lane_x in [-5.0, 5.0]:
		_add_box_visual(self, "SlalomLaneMarking", Vector3(0.12, 0.025, 28.0), Vector3(lane_x, 0.016, 12.0), Color(0.93, 0.91, 0.82))
	for index in range(7):
		var cone_z := -1.0 + float(index) * 4.0
		var cone_x := -3.2 if index % 2 == 0 else 3.2
		_add_cone(Vector3(cone_x, 0.0, cone_z))
	_add_box_visual(self, "PadCenterLine", Vector3(0.08, 0.025, 42.0), Vector3(0.0, 0.018, 13.0), Color(0.91, 0.75, 0.23))


func _build_vehicle() -> void:
	vehicle = VehicleBody3D.new()
	vehicle.name = "Sedan"
	vehicle.mass = vehicle_mass
	vehicle.position = Vector3(0.0, 1.0, -8.0)
	vehicle.linear_damp = 0.08
	vehicle.angular_damp = 1.2
	vehicle.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	vehicle.center_of_mass = Vector3(0.0, -0.18, 0.0)
	add_child(vehicle)

	var chassis_collision := CollisionShape3D.new()
	var chassis_shape := BoxShape3D.new()
	chassis_shape.size = Vector3(1.82, 0.56, 4.28)
	chassis_collision.shape = chassis_shape
	chassis_collision.position = Vector3(0.0, 0.36, 0.0)
	vehicle.add_child(chassis_collision)

	_add_box_visual(vehicle, "LowerBody", Vector3(1.85, 0.52, 4.30), Vector3(0.0, 0.04, 0.0), Color(0.12, 0.32, 0.58))
	_add_box_visual(vehicle, "Cabin", Vector3(1.58, 0.66, 2.18), Vector3(0.0, 0.57, 0.15), Color(0.10, 0.26, 0.43))
	_add_box_visual(vehicle, "Roof", Vector3(1.43, 0.10, 1.55), Vector3(0.0, 0.96, 0.14), Color(0.12, 0.34, 0.61))
	_add_box_visual(vehicle, "Windshield", Vector3(1.44, 0.43, 0.08), Vector3(0.0, 0.61, 0.91), Color(0.12, 0.19, 0.23))
	_add_box_visual(vehicle, "RearWindow", Vector3(1.38, 0.39, 0.08), Vector3(0.0, 0.61, -1.19), Color(0.12, 0.19, 0.23))
	_add_box_visual(vehicle, "Dashboard", Vector3(1.40, 0.20, 0.32), Vector3(0.0, 0.30, 0.91), Color(0.045, 0.055, 0.065))
	_add_box_visual(vehicle, "FrontBumper", Vector3(1.82, 0.16, 0.18), Vector3(0.0, -0.10, 2.13), Color(0.08, 0.10, 0.12))
	_add_box_visual(vehicle, "RearBumper", Vector3(1.82, 0.16, 0.18), Vector3(0.0, -0.10, -2.13), Color(0.08, 0.10, 0.12))
	_add_box_visual(vehicle, "LeftHeadlight", Vector3(0.36, 0.16, 0.045), Vector3(-0.57, 0.10, 2.18), Color(0.96, 0.88, 0.67))
	_add_box_visual(vehicle, "RightHeadlight", Vector3(0.36, 0.16, 0.045), Vector3(0.57, 0.10, 2.18), Color(0.96, 0.88, 0.67))
	_add_box_visual(vehicle, "LeftTaillight", Vector3(0.38, 0.16, 0.045), Vector3(-0.58, 0.11, -2.18), Color(0.72, 0.08, 0.06))
	_add_box_visual(vehicle, "RightTaillight", Vector3(0.38, 0.16, 0.045), Vector3(0.58, 0.11, -2.18), Color(0.72, 0.08, 0.06))

	front_left = _create_wheel("FrontLeft", Vector3(-track_width * 0.5, wheel_mount_offset_y, wheelbase * 0.5), true, true)
	front_right = _create_wheel("FrontRight", Vector3(track_width * 0.5, wheel_mount_offset_y, wheelbase * 0.5), true, true)
	rear_left = _create_wheel("RearLeft", Vector3(-track_width * 0.5, wheel_mount_offset_y, -wheelbase * 0.5), false, false)
	rear_right = _create_wheel("RearRight", Vector3(track_width * 0.5, wheel_mount_offset_y, -wheelbase * 0.5), false, false)
	wheels = [front_left, front_right, rear_left, rear_right]


func _create_wheel(wheel_name: String, wheel_position: Vector3, steering_wheel: bool, traction_wheel: bool) -> VehicleWheel3D:
	var wheel := VehicleWheel3D.new()
	wheel.name = wheel_name
	wheel.position = wheel_position
	wheel.use_as_steering = steering_wheel
	wheel.use_as_traction = traction_wheel
	wheel.wheel_radius = wheel_radius
	wheel.wheel_rest_length = wheel_rest_length
	wheel.suspension_travel = suspension_travel
	wheel.suspension_stiffness = suspension_stiffness
	wheel.suspension_max_force = suspension_max_force
	wheel.damping_compression = suspension_compression_damping
	wheel.damping_relaxation = suspension_relaxation_damping
	wheel.wheel_friction_slip = tire_friction_slip
	wheel.wheel_roll_influence = wheel_roll_influence
	vehicle.add_child(wheel)

	var tire := MeshInstance3D.new()
	tire.name = "PlaceholderTire"
	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = wheel_radius
	tire_mesh.bottom_radius = wheel_radius
	tire_mesh.height = 0.22
	tire_mesh.radial_segments = 20
	tire.mesh = tire_mesh
	tire.rotation.z = PI * 0.5
	tire.material_override = _make_material(Color(0.035, 0.04, 0.045), 0.95)
	wheel.add_child(tire)
	wheel_visuals.append(tire)
	return wheel


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.current = true
	camera.fov = 72.0
	add_child(camera)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	speed_label = Label.new()
	speed_label.position = Vector2(24.0, 18.0)
	speed_label.add_theme_font_size_override("font_size", 21)
	speed_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	speed_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.9))
	speed_label.add_theme_constant_override("shadow_offset_x", 2)
	speed_label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(speed_label)


func _add_box_visual(parent: Node3D, object_name: String, size: Vector3, object_position: Vector3, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = object_name
	var box := BoxMesh.new()
	box.size = size
	visual.mesh = box
	visual.position = object_position
	visual.material_override = _make_material(color, 0.82)
	parent.add_child(visual)
	return visual


func _add_cone(cone_position: Vector3) -> void:
	var cone := StaticBody3D.new()
	cone.name = "PracticeCone"
	cone.position = cone_position
	add_child(cone)
	var cone_collision := CollisionShape3D.new()
	var cone_shape := CylinderShape3D.new()
	cone_shape.radius = 0.27
	cone_shape.height = 0.60
	cone_collision.shape = cone_shape
	cone_collision.position.y = 0.30
	cone.add_child(cone_collision)
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.22
	base_mesh.bottom_radius = 0.31
	base_mesh.height = 0.60
	base_mesh.radial_segments = 12
	base.mesh = base_mesh
	base.position.y = 0.30
	base.material_override = _make_material(Color(0.95, 0.28, 0.055), 0.75)
	cone.add_child(base)
	var band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.195
	band_mesh.bottom_radius = 0.225
	band_mesh.height = 0.12
	band_mesh.radial_segments = 12
	band.mesh = band_mesh
	band.position.y = 0.38
	band.material_override = _make_material(Color(0.96, 0.91, 0.76), 0.68)
	cone.add_child(band)


func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
