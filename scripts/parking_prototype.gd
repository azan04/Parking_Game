extends Node3D

const GEARS: Array[String] = ["P", "R", "N", "D"]
const CAMERA_NAMES: Array[String] = ["CHASE", "COCKPIT", "TOP-DOWN"]
const PROGRESS_PATH: String = "user://parking_progress.cfg"
const SETTINGS_PATH: String = "user://parking_settings.cfg"
const LEVEL_COUNT: int = 6
const QUALITY_PRESET_NAMES: Array[String] = ["Low", "Balanced", "High"]
const SEDAN_MODEL_PATH: String = "res://assets/models/vehicles/sedan/oldsmobile_cutlass_supreme_sedan_71.glb"
const AUTOSHOP_HDRI_PATH: String = "res://assets/environment/autoshop_01_2k.exr"
const ASPHALT_COLOR_PATH: String = "res://assets/materials/garage/asphalt001/Asphalt001_1K-JPG_Color.jpg"
const ASPHALT_NORMAL_PATH: String = "res://assets/materials/garage/asphalt001/Asphalt001_1K-JPG_NormalGL.jpg"
const ASPHALT_ROUGHNESS_PATH: String = "res://assets/materials/garage/asphalt001/Asphalt001_1K-JPG_Roughness.jpg"
const CONCRETE_COLOR_PATH: String = "res://assets/materials/garage/concrete034/Concrete034_1K-JPG_Color.jpg"
const CONCRETE_NORMAL_PATH: String = "res://assets/materials/garage/concrete034/Concrete034_1K-JPG_NormalGL.jpg"
const CONCRETE_ROUGHNESS_PATH: String = "res://assets/materials/garage/concrete034/Concrete034_1K-JPG_Roughness.jpg"
const METAL_COLOR_PATH: String = "res://assets/materials/garage/metalplates001/MetalPlates001_1K-JPG_Color.jpg"
const METAL_NORMAL_PATH: String = "res://assets/materials/garage/metalplates001/MetalPlates001_1K-JPG_NormalGL.jpg"
const METAL_ROUGHNESS_PATH: String = "res://assets/materials/garage/metalplates001/MetalPlates001_1K-JPG_Roughness.jpg"
const METALNESS_PATH: String = "res://assets/materials/garage/metalplates001/MetalPlates001_1K-JPG_Metalness.jpg"
const REBIND_ACTIONS: Array[String] = [
	"throttle", "brake", "steer_left", "steer_right", "handbrake",
	"shift_down", "shift_up", "change_camera", "pause_menu", "restart_challenge",
	"next_challenge", "free_roam", "challenge_forward", "challenge_reverse",
	"challenge_parallel", "toggle_debug", "capture_mouse", "look_left",
	"look_right", "look_up", "look_down"
]

@export var tuning: VehicleTuning

@export_group("Parking Challenges")
@export var parking_alignment_tolerance_degrees: float = 12.0
@export var parking_stop_speed_mps: float = 0.15
@export var parking_stop_angular_speed: float = 0.12

@export_group("Visuals")
@export_range(0.005, 0.05, 0.0005) var sedan_model_scale: float = 0.0185
@export_range(-3.0, 3.0, 0.05) var sedan_model_center_z_offset_m: float = 2.2
@export_range(1.0, 64.0, 1.0) var garage_texture_uv_repeat: float = 24.0
@export_enum("Low", "Balanced", "High") var default_quality_preset: int = 1
@export_range(0.5, 1.0, 0.05) var low_quality_render_scale: float = 0.75
@export_range(0.5, 1.0, 0.05) var balanced_quality_render_scale: float = 0.9
@export_range(0.5, 1.0, 0.05) var high_quality_render_scale: float = 1.0
@export_enum("Disabled", "2x", "4x") var low_quality_msaa: int = 0
@export_enum("Disabled", "2x", "4x") var balanced_quality_msaa: int = 1
@export_enum("Disabled", "2x", "4x") var high_quality_msaa: int = 1
@export var low_quality_shadow_atlas_size: int = 512
@export var balanced_quality_shadow_atlas_size: int = 1024
@export var high_quality_shadow_atlas_size: int = 2048
@export_enum("Orthogonal", "2 Splits", "4 Splits") var low_quality_directional_shadow_mode: int = 0
@export_enum("Orthogonal", "2 Splits", "4 Splits") var balanced_quality_directional_shadow_mode: int = 1
@export_enum("Orthogonal", "2 Splits", "4 Splits") var high_quality_directional_shadow_mode: int = 2
@export_enum("64", "128", "256") var garage_voxel_gi_subdivision: int = 0
@export_range(16.0, 128.0, 1.0) var low_quality_shadow_distance_m: float = 42.0
@export_range(16.0, 128.0, 1.0) var balanced_quality_shadow_distance_m: float = 64.0
@export_range(16.0, 128.0, 1.0) var high_quality_shadow_distance_m: float = 96.0

var vehicle: VehicleBody3D
var front_left: VehicleWheel3D
var front_right: VehicleWheel3D
var rear_left: VehicleWheel3D
var rear_right: VehicleWheel3D
var wheels: Array[VehicleWheel3D] = []
var camera: Camera3D
var camera_collision_shape: SphereShape3D
var auxiliary_viewports: Array[SubViewport] = []
var auxiliary_cameras: Array[Camera3D] = []
var auxiliary_views: Array[TextureRect] = []
var auxiliary_labels: Array[Label] = []
var speed_label: Label
var debug_label: Label
var challenge_label: Label
var collision_label: Label
var assistance_label: Label
var collision_marker: MeshInstance3D
var collision_timer: Timer
var proximity_beep_player: AudioStreamPlayer
var bay_highlights: Array[MeshInstance3D] = []
var map_roots: Array[Node3D] = []
var reflection_probes: Array[ReflectionProbe] = []
var box_mesh_cache: Dictionary = {}
var material_cache: Dictionary = {}
var asphalt_material: StandardMaterial3D
var concrete_material: StandardMaterial3D
var metal_material: StandardMaterial3D
var world_environment: WorldEnvironment
var garage_environment: Environment
var directional_light: DirectionalLight3D
var sedan_model_scene: PackedScene
var map_action_button: Button
var home_overlay: ColorRect
var home_menu: Control
var home_continue_button: Button
var home_first_focus: Button
var level_complete_overlay: ColorRect
var level_complete_menu: Control
var level_complete_label: Label
var level_complete_first_focus: Button
var pause_menu: Control
var settings_menu: Control
var settings_overlay: ColorRect
var rebind_status_label: Label
var pause_first_focus: Control
var settings_first_focus: Control
var graphics_quality_option: OptionButton
var rebind_buttons: Dictionary = {}
var rebind_action: String = ""
var rebind_input_consumed: bool = false
var camera_desired_position: Vector3 = Vector3.ZERO
var camera_focus_position: Vector3 = Vector3.ZERO
var camera_collision_fraction: float = 1.0
var camera_has_pose: bool = false
var proximity_distance_m: float = -1.0
var proximity_beep_timer: float = 0.0
var auxiliary_viewport_timer: float = 0.0
var auxiliary_viewport_index: int = 0
var was_reverse_active: bool = false
var rumble_enabled: bool = true
var mouse_sensitivity_scale: float = 1.0
var master_volume: float = 1.0
var quality_preset_index: int = 1
var mouse_was_captured_before_pause: bool = false
var gear_index: int = 0
var camera_index: int = 0
var smoothed_steering_input: float = 0.0
var smoothed_throttle_input: float = 0.0
var smoothed_brake_input: float = 0.0
var camera_yaw: float = 0.0
var camera_pitch: float = 0.0
var debug_overlay_visible: bool = false
var last_world_velocity: Vector3 = Vector3.ZERO
var local_acceleration: Vector3 = Vector3.ZERO
var challenges: Array[Dictionary] = []
var challenge_index: int = 0
var current_map_index: int = 0
var challenge_active: bool = true
var challenge_completed: bool = false
var game_started: bool = false
var completed_challenges: Dictionary = {}
var last_collision_text: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_define_challenges()
	_load_progress()
	_load_settings()
	_load_sedan_model()
	_build_parking_garage()
	_build_challenge_bays()
	_build_vehicle()
	_build_camera()
	_build_hud()
	_build_menus()
	_apply_visual_quality_preset(quality_preset_index)
	_build_proximity_audio()
	_setup_collision_feedback()
	_set_active_map(current_map_index)
	_start_challenge(current_map_index)
	game_started = false
	get_tree().paused = true
	home_overlay.visible = true
	home_menu.visible = true
	_update_home_menu_ui()
	home_first_focus.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_camera(1.0)
	_update_auxiliary_cameras()


func _exit_tree() -> void:
	for map_root in map_roots:
		if is_instance_valid(map_root) and map_root.get_parent() == null:
			map_root.free()


func _process(delta: float) -> void:
	if get_tree().paused:
		if home_overlay.visible or level_complete_overlay.visible:
			return
		if rebind_input_consumed:
			rebind_input_consumed = false
			return
		if not rebind_action.is_empty():
			return
		if Input.is_action_just_pressed("pause_menu") or Input.is_action_just_pressed("ui_cancel"):
			if settings_menu.visible:
				_close_settings_menu()
			else:
				_toggle_pause_menu()
		return
	if Input.is_action_just_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.is_action_just_pressed("pause_menu"):
		_toggle_pause_menu()
		return
	if Input.is_action_just_pressed("shift_up"):
		gear_index = mini(gear_index + 1, GEARS.size() - 1)
	if Input.is_action_just_pressed("shift_down"):
		gear_index = maxi(gear_index - 1, 0)
	if Input.is_action_just_pressed("change_camera"):
		camera_index = (camera_index + 1) % CAMERA_NAMES.size()
	if Input.is_action_just_pressed("toggle_debug"):
		debug_overlay_visible = not debug_overlay_visible
		debug_label.visible = debug_overlay_visible
	if Input.is_action_just_pressed("restart_challenge"):
		_restart_challenge()
	if Input.is_action_just_pressed("next_challenge"):
		_next_challenge()
	if Input.is_action_just_pressed("free_roam"):
		_enter_free_roam()
	if Input.is_action_just_pressed("challenge_forward"):
		_select_map_challenge(0)
	if Input.is_action_just_pressed("challenge_reverse"):
		_select_map_challenge(1)
	if Input.is_action_just_pressed("challenge_parallel"):
		_select_map_challenge(2)

	_read_controller_look(delta)
	_update_camera(delta)
	_update_auxiliary_cameras()
	_update_auxiliary_viewports(delta)
	_update_hud()



func _physics_process(delta: float) -> void:
	if vehicle == null or get_tree().paused:
		return

	var steering_axis := _get_signed_input("steer_left", "steer_right", tuning.steering_deadzone)
	var throttle_target := _get_input_strength("throttle", tuning.pedal_deadzone)
	var brake_target := _get_input_strength("brake", tuning.pedal_deadzone)
	var steering_is_increasing := absf(steering_axis) > absf(smoothed_steering_input) and (is_zero_approx(smoothed_steering_input) or signf(steering_axis) == signf(smoothed_steering_input))
	var steering_rate := tuning.steering_rise_rate if steering_is_increasing else tuning.steering_return_rate
	smoothed_steering_input = move_toward(smoothed_steering_input, steering_axis, steering_rate * delta)
	smoothed_throttle_input = move_toward(smoothed_throttle_input, throttle_target, tuning.pedal_response_rate * delta)
	smoothed_brake_input = move_toward(smoothed_brake_input, brake_target, tuning.pedal_response_rate * delta)
	var curved_steering := signf(smoothed_steering_input) * pow(absf(smoothed_steering_input), tuning.steering_response_curve)
	var forward_speed := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	var speed_ratio := clampf(absf(forward_speed) / tuning.speed_sensitive_speed, 0.0, 1.0)
	var max_angle := lerpf(tuning.max_steer_low_speed, tuning.max_steer_high_speed, speed_ratio)
	_apply_ackermann(curved_steering * max_angle)
	_update_tire_grip(delta)
	_apply_drive_controls(forward_speed)
	_update_proximity_assistance(delta)
	_update_camera_collision()
	_check_parking_success()


func _apply_drive_controls(forward_speed: float) -> void:
	var throttle_input := pow(smoothed_throttle_input, tuning.throttle_response_curve)
	var brake_input := pow(smoothed_brake_input, tuning.brake_response_curve)
	var handbrake_active := Input.is_action_pressed("handbrake")
	var drive_input := 0.0 if brake_input > 0.05 else throttle_input
	var drive_direction := 1.0 if gear_index == 3 else (-1.0 if gear_index == 1 else 0.0)

	vehicle.engine_force = 0.0
	vehicle.brake = brake_input * tuning.service_brake_force
	for wheel in wheels:
		wheel.engine_force = 0.0
		wheel.brake = 0.0
	if handbrake_active:
		rear_left.brake = maxf(rear_left.brake, tuning.handbrake_force)
		rear_right.brake = maxf(rear_right.brake, tuning.handbrake_force)

	if gear_index == 0:
		vehicle.brake = maxf(vehicle.brake, tuning.parking_brake_force)
		return

	if drive_direction == 0.0:
		return

	var selected_engine_force := tuning.reverse_force if drive_direction < 0.0 else tuning.engine_force
	var speed_in_gear := maxf(forward_speed * drive_direction, 0.0)
	var creep := tuning.creep_force * clampf(1.0 - speed_in_gear / tuning.creep_speed_mps, 0.0, 1.0) * (1.0 - drive_input)
	if brake_input > 0.05:
		creep = 0.0
	var maximum_speed := tuning.maximum_reverse_speed if drive_direction < 0.0 else tuning.maximum_forward_speed
	var speed_fade := clampf(1.0 - speed_in_gear / maximum_speed, 0.0, 1.0)
	var propulsion := (drive_input * selected_engine_force + creep) * speed_fade
	var engine_braking := 0.0
	if drive_input < 0.05 and speed_in_gear > tuning.creep_speed_mps:
		engine_braking = tuning.engine_braking_force

	vehicle.brake = maxf(vehicle.brake, engine_braking)
	vehicle.engine_force = drive_direction * propulsion


func _apply_ackermann(center_angle: float) -> void:
	if absf(center_angle) < 0.001:
		front_left.steering = 0.0
		front_right.steering = 0.0
		return

	var radius := tuning.wheelbase / tan(absf(center_angle))
	var inner_angle := atan(tuning.wheelbase / maxf(radius - tuning.track_width * 0.5, 0.2))
	var outer_angle := atan(tuning.wheelbase / (radius + tuning.track_width * 0.5))
	if center_angle > 0.0:
		front_left.steering = inner_angle
		front_right.steering = outer_angle
	else:
		front_left.steering = -outer_angle
		front_right.steering = -inner_angle


func _update_tire_grip(delta: float) -> void:
	var world_velocity := vehicle.linear_velocity
	if delta > 0.0:
		var world_acceleration := (world_velocity - last_world_velocity) / delta
		var raw_local_acceleration := vehicle.global_basis.inverse() * world_acceleration
		raw_local_acceleration.x = clampf(raw_local_acceleration.x, -tuning.maximum_transfer_acceleration, tuning.maximum_transfer_acceleration)
		raw_local_acceleration.y = clampf(raw_local_acceleration.y, -tuning.maximum_transfer_acceleration, tuning.maximum_transfer_acceleration)
		raw_local_acceleration.z = clampf(raw_local_acceleration.z, -tuning.maximum_transfer_acceleration, tuning.maximum_transfer_acceleration)
		var accel_blend := 1.0 - exp(-10.0 * delta)
		local_acceleration = local_acceleration.lerp(raw_local_acceleration, accel_blend)
	last_world_velocity = world_velocity

	var longitudinal_acceleration := clampf(local_acceleration.z, -tuning.maximum_transfer_acceleration, tuning.maximum_transfer_acceleration)
	var lateral_acceleration := clampf(local_acceleration.x, -tuning.maximum_transfer_acceleration, tuning.maximum_transfer_acceleration)
	var front_load_fraction := clampf(0.5 - longitudinal_acceleration * tuning.weight_transfer_height / (9.8 * tuning.wheelbase), 0.25, 0.75)
	var left_load_fraction := clampf(0.5 - lateral_acceleration * tuning.weight_transfer_height / (9.8 * tuning.track_width), 0.25, 0.75)
	_set_wheel_grip(front_left, front_load_fraction * left_load_fraction)
	_set_wheel_grip(front_right, front_load_fraction * (1.0 - left_load_fraction))
	_set_wheel_grip(rear_left, (1.0 - front_load_fraction) * left_load_fraction)
	_set_wheel_grip(rear_right, (1.0 - front_load_fraction) * (1.0 - left_load_fraction))


func _set_wheel_grip(wheel: VehicleWheel3D, load_fraction: float) -> void:
	var load_ratio := load_fraction / 0.25
	var grip_multiplier := clampf(pow(load_ratio, tuning.tire_load_sensitivity), tuning.minimum_grip_multiplier, tuning.maximum_grip_multiplier)
	wheel.wheel_friction_slip = tuning.tire_friction_slip * grip_multiplier


func _get_input_strength(action_name: String, deadzone: float) -> float:
	var raw_strength := Input.get_action_strength(action_name)
	if raw_strength <= deadzone:
		return 0.0
	return clampf((raw_strength - deadzone) / (1.0 - deadzone), 0.0, 1.0)


func _get_signed_input(positive_action: String, negative_action: String, deadzone: float) -> float:
	var raw_axis := Input.get_action_strength(positive_action) - Input.get_action_strength(negative_action)
	var magnitude := absf(raw_axis)
	if magnitude <= deadzone:
		return 0.0
	var remapped_magnitude := clampf((magnitude - deadzone) / (1.0 - deadzone), 0.0, 1.0)
	return signf(raw_axis) * remapped_magnitude


func _read_controller_look(delta: float) -> void:
	var look_x := _get_signed_input("look_right", "look_left", tuning.look_deadzone)
	var look_y := _get_signed_input("look_down", "look_up", tuning.look_deadzone)
	camera_yaw = wrapf(camera_yaw + look_x * tuning.stick_look_speed * delta, -PI, PI)
	camera_pitch = clampf(camera_pitch - look_y * tuning.stick_look_speed * delta, -0.45, 0.45)


func _input(event: InputEvent) -> void:
	if not rebind_action.is_empty():
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
			rebind_action = ""
			rebind_input_consumed = true
			rebind_status_label.text = "Rebinding cancelled."
			get_viewport().set_input_as_handled()
			return
		if _is_rebindable_event(event):
			_apply_rebind(rebind_action, event)
			rebind_action = ""
			rebind_input_consumed = true
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_yaw = wrapf(camera_yaw - event.relative.x * tuning.mouse_sensitivity * mouse_sensitivity_scale, -PI, PI)
		camera_pitch = clampf(camera_pitch - event.relative.y * tuning.mouse_sensitivity * mouse_sensitivity_scale, -0.45, 0.45)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not rebind_action.is_empty():
		return
	if event.is_action_pressed("capture_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _update_camera(delta: float) -> void:
	if camera == null or vehicle == null:
		return

	var target_position: Vector3
	var look_target := vehicle.global_position + Vector3(0.0, 0.9, 0.0)
	var up_direction := Vector3.UP
	match camera_index:
		0:
			var orbit_offset := Vector3(
				sin(camera_yaw) * tuning.chase_distance,
				tuning.chase_height + sin(camera_pitch) * 3.0,
				-cos(camera_yaw) * tuning.chase_distance
			)
			target_position = vehicle.global_position + vehicle.global_basis * orbit_offset
		1:
			target_position = vehicle.to_global(Vector3(0.0, 0.45, 0.05))
			var forward := vehicle.global_basis.z
			forward = forward.rotated(Vector3.UP, camera_yaw)
			var right := Vector3.UP.cross(forward).normalized()
			forward = forward.rotated(right, -camera_pitch).normalized()
			look_target = target_position + forward * 12.0
		_:
			var top_down_offset := Vector3(
				sin(camera_yaw) * sin(camera_pitch),
				cos(camera_pitch),
				-cos(camera_yaw) * sin(camera_pitch)
			) * tuning.top_down_height
			target_position = vehicle.global_position + top_down_offset
			look_target = vehicle.global_position
			up_direction = Vector3.FORWARD.rotated(Vector3.UP, camera_yaw)

	if camera_index == 1 or not camera_has_pose:
		camera_desired_position = target_position
	else:
		var blend := 1.0 - exp(-tuning.camera_follow_speed * delta)
		camera_desired_position = camera_desired_position.lerp(target_position, blend)
	camera_focus_position = look_target
	camera_has_pose = true
	camera.global_position = look_target + (camera_desired_position - look_target) * camera_collision_fraction
	camera.look_at(look_target, up_direction)


func _update_camera_collision() -> void:
	if not camera_has_pose or vehicle == null:
		return
	var full_distance := camera_focus_position.distance_to(camera_desired_position)
	if full_distance <= 0.001:
		camera_collision_fraction = 1.0
		return
	var safe_position := _resolve_camera_collision(camera_focus_position, camera_desired_position)
	camera_collision_fraction = clampf(camera_focus_position.distance_to(safe_position) / full_distance, 0.0, 1.0)


func _update_auxiliary_cameras() -> void:
	if vehicle == null or auxiliary_cameras.size() != 3:
		return
	var mirror_left := vehicle.to_global(Vector3(1.03, 0.82, 0.55))
	var mirror_right := vehicle.to_global(Vector3(-1.03, 0.82, 0.55))
	var rear_camera := vehicle.to_global(Vector3(0.0, 1.16, -2.12))
	var reverse_active := gear_index == 1
	auxiliary_views[2].visible = reverse_active
	auxiliary_labels[2].visible = reverse_active
	auxiliary_cameras[0].global_position = mirror_left
	auxiliary_cameras[0].look_at(mirror_left - vehicle.global_basis.z * 11.0 + vehicle.global_basis.x * 2.0, Vector3.UP)
	auxiliary_cameras[1].global_position = mirror_right
	auxiliary_cameras[1].look_at(mirror_right - vehicle.global_basis.z * 11.0 - vehicle.global_basis.x * 2.0, Vector3.UP)
	auxiliary_cameras[2].global_position = rear_camera
	auxiliary_cameras[2].look_at(rear_camera - vehicle.global_basis.z * 14.0, Vector3.UP)


func _update_auxiliary_viewports(delta: float) -> void:
	var reverse_active := gear_index == 1
	if not reverse_active:
		auxiliary_viewports[2].render_target_update_mode = SubViewport.UPDATE_DISABLED
	var active_count := 3 if reverse_active else 2
	var step_interval := tuning.mirror_refresh_interval_s / float(active_count)
	auxiliary_viewport_timer += delta
	if auxiliary_viewport_timer < step_interval:
		return
	auxiliary_viewport_timer = 0.0
	var render_index: int
	if reverse_active and not was_reverse_active:
		render_index = 2
		auxiliary_viewport_index = 0
	else:
		render_index = auxiliary_viewport_index % active_count
		auxiliary_viewport_index = (auxiliary_viewport_index + 1) % active_count
	was_reverse_active = reverse_active
	for index in range(auxiliary_viewports.size()):
		auxiliary_viewports[index].render_target_update_mode = (
			SubViewport.UPDATE_ONCE if index == render_index else SubViewport.UPDATE_DISABLED
		)


func _update_proximity_assistance(delta: float) -> void:
	proximity_distance_m = -1.0
	var sensor_direction := 0.0
	if gear_index == 1:
		sensor_direction = -1.0
	elif gear_index == 3:
		sensor_direction = 1.0
	if sensor_direction == 0.0:
		proximity_beep_timer = 0.0
		return

	var space_state := get_world_3d().direct_space_state
	for lateral_offset in [-0.90, -0.45, 0.0, 0.45, 0.90]:
		var origin := vehicle.to_global(Vector3(lateral_offset, -0.42, sensor_direction * 2.22))
		var destination := origin + vehicle.global_basis.z * sensor_direction * tuning.proximity_sensor_range_m
		var query := PhysicsRayQueryParameters3D.create(origin, destination)
		query.exclude = [vehicle.get_rid()]
		var result := space_state.intersect_ray(query)
		if not result.is_empty():
			var hit_collider: Object = result["collider"]
			if hit_collider is Node and (hit_collider.name in ["Map1Ground", "Map2Ground", "UpperLevelSlab", "AccessRamp"] or hit_collider.is_in_group("garage_access_ramps")):
				continue
			if absf((result["normal"] as Vector3).y) >= 0.7:
				continue
			var obstacle_position: Vector3 = result["position"]
			var measured_distance := origin.distance_to(obstacle_position)
			if proximity_distance_m < 0.0 or measured_distance < proximity_distance_m:
				proximity_distance_m = measured_distance

	if proximity_distance_m < 0.0 or proximity_distance_m > tuning.proximity_alert_distance_m:
		proximity_beep_timer = 0.0
		return

	var danger_ratio := 1.0 - clampf(proximity_distance_m / tuning.proximity_alert_distance_m, 0.0, 1.0)
	var beep_interval := lerpf(
		tuning.proximity_beep_far_interval_s,
		tuning.proximity_beep_near_interval_s,
		danger_ratio
	)
	proximity_beep_timer += delta
	if proximity_beep_timer >= beep_interval:
		proximity_beep_timer = 0.0
		proximity_beep_player.play()


func _resolve_camera_collision(focus_position: Vector3, desired_position: Vector3) -> Vector3:
	var motion := desired_position - focus_position
	if motion.is_zero_approx():
		return desired_position

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = camera_collision_shape
	query.transform = Transform3D(Basis.IDENTITY, focus_position)
	query.motion = motion
	query.margin = tuning.camera_collision_margin
	query.exclude = [vehicle.get_rid()]
	var cast_result := get_world_3d().direct_space_state.cast_motion(query)
	if cast_result.size() < 2 or cast_result[0] >= 1.0:
		return desired_position
	return focus_position + motion * maxf(cast_result[0] - 0.005, 0.0)


func _update_hud() -> void:
	if speed_label == null:
		return
	var speed_kph := 0.0
	if vehicle != null:
		speed_kph = vehicle.linear_velocity.length() * 3.6
	var mouse_hint := "Mouse visible: click to capture" if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else "Mouse captured: Esc to release"
	speed_label.text = "MULTI-STOREY PARKING  |  LEVEL %d / %d  |  %s  |  %05.1f km/h  |  %s\nWASD / Left stick: steer & drive    Space / A: handbrake    Q/E / LB/RB: gear\nR: retry    N: continue after completion    F: free roam    C / Y: camera    F3: debug    %s" % [
		current_map_index + 1,
		LEVEL_COUNT,
		GEARS[gear_index],
		speed_kph,
		CAMERA_NAMES[camera_index],
		mouse_hint
	]
	if challenge_active and not challenge_completed:
		challenge_label.text = "%s  |  Park fully inside, align, stop, then select P." % String(challenges[challenge_index]["name"])
	elif challenge_completed:
		var completion_message := "LEVEL COMPLETE - use Continue to proceed." if _is_map_complete(current_map_index) else "PARKED SUCCESSFULLY - progress saved."
		challenge_label.text = "%s  |  %s" % [String(challenges[challenge_index]["name"]), completion_message]
	else:
		challenge_label.text = "FREE ROAM  |  No timer. Choose a challenge whenever you like."
	collision_label.text = last_collision_text
	if proximity_distance_m >= 0.0 and proximity_distance_m <= tuning.proximity_alert_distance_m:
		assistance_label.text = "PARKING SENSOR  |  %.1f m" % proximity_distance_m
		assistance_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.24) if proximity_distance_m < 0.8 else Color(1.0, 0.82, 0.30))
	else:
		assistance_label.text = "PARKING SENSORS  |  ACTIVE IN D / R"
		assistance_label.add_theme_color_override("font_color", Color(0.76, 0.89, 0.91))
	debug_label.text = "DEBUG  |  local accel: %.2f / %.2f m/s^2  |  steer: %.2f  throttle: %.2f  brake: %.2f\nTyre slip FL/FR/RL/RR: %.2f / %.2f / %.2f / %.2f" % [
		local_acceleration.z,
		local_acceleration.x,
		smoothed_steering_input,
		smoothed_throttle_input,
		smoothed_brake_input,
		front_left.wheel_friction_slip,
		front_right.wheel_friction_slip,
		rear_left.wheel_friction_slip,
		rear_right.wheel_friction_slip
	]


func _define_challenges() -> void:
	challenges = [
		{
			"name": "FORWARD PARK",
			"center": Vector3(-10.0, 0.0, -13.0),
			"yaw": 0.0,
			"width": 3.2,
			"depth": 6.2,
			"spawn": Vector3(-10.0, 1.0, -22.0),
			"spawn_yaw": 0.0,
			"map": 0
		},
		{
			"name": "REVERSE PARK",
			"center": Vector3(-3.0, 0.0, -13.0),
			"yaw": 0.0,
			"width": 3.2,
			"depth": 6.2,
			"spawn": Vector3(-3.0, 1.0, -5.0),
			"spawn_yaw": 0.0,
			"map": 1
		},
		{
			"name": "PARALLEL PARK",
			"center": Vector3(13.0, 0.0, 12.0),
			"yaw": PI * 0.5,
			"width": 3.3,
			"depth": 6.4,
			"spawn": Vector3(19.0, 1.0, 15.6),
			"spawn_yaw": PI * 0.5,
			"map": 2
		},
		{
			"name": "FORWARD PARK",
			"center": Vector3(-18.0, 6.075, 27.6),
			"yaw": 0.0,
			"width": 3.2,
			"depth": 6.2,
			"spawn": Vector3(-18.0, 7.075, 20.6),
			"spawn_yaw": 0.0,
			"map": 3
		},
		{
			"name": "REVERSE PARK",
			"center": Vector3(-9.0, 6.075, 21.2),
			"yaw": 0.0,
			"width": 3.2,
			"depth": 6.2,
			"spawn": Vector3(-9.0, 7.075, 28.1),
			"spawn_yaw": 0.0,
			"map": 4
		},
		{
			"name": "PARALLEL PARK",
			"center": Vector3(15.0, 6.075, 29.0),
			"yaw": PI * 0.5,
			"width": 3.3,
			"depth": 6.4,
			"spawn": Vector3(21.1, 7.075, 25.0),
			"spawn_yaw": PI * 0.5,
			"map": 5
		}
	]


func _load_progress() -> void:
	if not FileAccess.file_exists(PROGRESS_PATH):
		return
	var progress := ConfigFile.new()
	var result := progress.load(PROGRESS_PATH)
	if result != OK:
		push_error("Could not load parking progress: %s" % error_string(result))
		return
	challenge_index = clampi(int(progress.get_value("parking", "challenge_index", 0)), 0, challenges.size() - 1)
	current_map_index = clampi(int(progress.get_value("parking", "current_map_index", challenge_index)), 0, LEVEL_COUNT - 1)
	var saved_completions: Variant = progress.get_value("parking", "completed", {})
	if saved_completions is Dictionary:
		completed_challenges = saved_completions
	while current_map_index > 0 and not _is_map_complete(current_map_index - 1):
		current_map_index = 0
	if int(challenges[challenge_index]["map"]) != current_map_index:
		challenge_index = current_map_index


func _save_progress() -> void:
	var progress := ConfigFile.new()
	progress.set_value("parking", "challenge_index", challenge_index)
	progress.set_value("parking", "current_map_index", current_map_index)
	progress.set_value("parking", "completed", completed_challenges)
	var result := progress.save(PROGRESS_PATH)
	if result != OK:
		push_error("Could not save parking progress: %s" % error_string(result))


func _start_challenge(index: int, reset_vehicle: bool = true) -> void:
	if challenges.is_empty():
		return
	var requested_index := clampi(index, 0, challenges.size() - 1)
	if int(challenges[requested_index]["map"]) != current_map_index or not _is_level_unlocked(requested_index):
		return
	challenge_index = requested_index
	challenge_active = true
	challenge_completed = false
	level_complete_overlay.visible = false
	_set_active_map(current_map_index)
	for bay_index in range(bay_highlights.size()):
		bay_highlights[bay_index].visible = bay_index == challenge_index
	gear_index = 0
	if reset_vehicle and vehicle != null:
		var challenge := challenges[challenge_index]
		vehicle.global_position = challenge["spawn"]
		vehicle.global_rotation = Vector3(0.0, challenge["spawn_yaw"], 0.0)
		vehicle.linear_velocity = Vector3.ZERO
		vehicle.angular_velocity = Vector3.ZERO
		last_world_velocity = Vector3.ZERO
		local_acceleration = Vector3.ZERO
		smoothed_steering_input = 0.0
		smoothed_throttle_input = 0.0
		smoothed_brake_input = 0.0
	_save_progress()
	_update_map_progress_ui()


func _restart_challenge() -> void:
	if challenge_active:
		_start_challenge(challenge_index)
	else:
		_enter_free_roam()


func _next_challenge() -> void:
	_continue_to_next_level()


func _select_map_challenge(local_index: int) -> void:
	var tier_offset := 3 if current_map_index >= 3 else 0
	var target_index := clampi(tier_offset + posmod(local_index, 3), 0, challenges.size() - 1)
	if not _is_level_unlocked(target_index):
		return
	if target_index == current_map_index:
		_start_challenge(target_index)
	else:
		_switch_to_map(target_index)


func _is_map_complete(map_index: int) -> bool:
	return bool(completed_challenges.get(str(map_index), false))


func _is_level_unlocked(level_index: int) -> bool:
	return level_index == 0 or _is_map_complete(level_index - 1)


func _continue_to_next_level() -> void:
	if not _is_map_complete(current_map_index):
		return
	if current_map_index >= LEVEL_COUNT - 1:
		_return_to_home_screen()
		return
	_switch_to_map(current_map_index + 1)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _return_to_first_map() -> void:
	if current_map_index == 0:
		return
	_switch_to_map(0)


func _switch_to_map(map_index: int) -> void:
	if map_index < 0 or map_index >= LEVEL_COUNT:
		return
	if not _is_level_unlocked(map_index):
		return
	current_map_index = map_index
	_set_active_map(current_map_index)
	_start_challenge(current_map_index)
	_save_progress()
	_update_map_progress_ui()


func _update_map_progress_ui() -> void:
	if map_action_button == null:
		return
	if _is_map_complete(current_map_index):
		map_action_button.text = "Continue" if current_map_index < LEVEL_COUNT - 1 else "Finish"
		map_action_button.disabled = false
	else:
		map_action_button.text = "Level %d locked" % (current_map_index + 2)
		map_action_button.disabled = true


func _start_game() -> void:
	current_map_index = 0
	_set_active_map(current_map_index)
	_start_challenge(current_map_index)
	game_started = true
	home_overlay.visible = false
	level_complete_overlay.visible = false
	get_tree().paused = false
	_release_ui_focus()


func _continue_saved_game() -> void:
	_set_active_map(current_map_index)
	_start_challenge(current_map_index)
	game_started = true
	home_overlay.visible = false
	level_complete_overlay.visible = false
	get_tree().paused = false
	_release_ui_focus()


func _update_home_menu_ui() -> void:
	if home_continue_button == null:
		return
	var has_saved_progress := current_map_index > 0
	home_continue_button.visible = has_saved_progress
	home_continue_button.disabled = not has_saved_progress
	if has_saved_progress:
		home_continue_button.text = "Continue - Level %d" % (current_map_index + 1)
	var start_button := home_menu.find_child("StartGameButton", true, false) as Button
	home_first_focus = home_continue_button if has_saved_progress else start_button


func _show_level_complete() -> void:
	level_complete_label.text = "LEVEL %d COMPLETE\n%s" % [
		current_map_index + 1,
		String(challenges[challenge_index]["name"])
	]
	level_complete_overlay.visible = true
	get_tree().paused = true
	level_complete_first_focus.grab_focus()


func _retry_level() -> void:
	_start_challenge(current_map_index)
	get_tree().paused = false
	_release_ui_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _return_to_home_screen() -> void:
	game_started = false
	level_complete_overlay.visible = false
	home_overlay.visible = true
	home_menu.visible = true
	get_tree().paused = true
	_update_home_menu_ui()
	home_first_focus.grab_focus()


func _quit_game() -> void:
	get_tree().quit()


func _enter_free_roam() -> void:
	challenge_active = false
	challenge_completed = false
	_set_active_layout(1)
	for highlight in bay_highlights:
		highlight.visible = false
	gear_index = 0
	vehicle.global_position = Vector3(0.0, 1.0, 2.0)
	vehicle.global_rotation = Vector3.ZERO
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	last_world_velocity = Vector3.ZERO
	local_acceleration = Vector3.ZERO
	smoothed_steering_input = 0.0
	smoothed_throttle_input = 0.0
	smoothed_brake_input = 0.0
	_save_progress()


func _check_parking_success() -> void:
	if not challenge_active or challenge_completed or gear_index != 0:
		return
	if vehicle.linear_velocity.length() > parking_stop_speed_mps:
		return
	if vehicle.angular_velocity.length() > parking_stop_angular_speed:
		return
	var challenge := challenges[challenge_index]
	var target_yaw: float = challenge["yaw"]
	var yaw_error := absf(wrapf(vehicle.global_rotation.y - target_yaw, -PI, PI))
	if yaw_error > deg_to_rad(parking_alignment_tolerance_degrees):
		return
	var bay_transform := Transform3D(Basis(Vector3.UP, target_yaw), challenge["center"])
	var bay_local := bay_transform.affine_inverse()
	var half_width: float = float(challenge["width"]) * 0.5
	var half_depth: float = float(challenge["depth"]) * 0.5
	for corner_x in [-0.93, 0.93]:
		for corner_z in [-2.15, 2.15]:
			var corner := bay_local * (vehicle.global_transform * Vector3(corner_x, 0.0, corner_z))
			if absf(corner.x) > half_width or absf(corner.z) > half_depth:
				return
	challenge_completed = true
	completed_challenges[str(challenge_index)] = true
	_save_progress()
	_update_map_progress_ui()
	_show_level_complete()


func _setup_collision_feedback() -> void:
	vehicle.contact_monitor = true
	vehicle.max_contacts_reported = 8
	vehicle.body_entered.connect(_on_vehicle_body_entered)
	collision_timer = Timer.new()
	collision_timer.one_shot = true
	collision_timer.wait_time = 5.0
	collision_timer.timeout.connect(_clear_collision_feedback)
	add_child(collision_timer)
	collision_marker = MeshInstance3D.new()
	collision_marker.name = "CollisionLocation"
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.22
	marker_mesh.height = 0.44
	collision_marker.mesh = marker_mesh
	var marker_material := _make_material(Color(1.0, 0.08, 0.025), 0.3)
	marker_material.emission_enabled = true
	marker_material.emission = Color(1.0, 0.035, 0.01)
	collision_marker.material_override = marker_material
	collision_marker.visible = false
	add_child(collision_marker)


func _on_vehicle_body_entered(other_body: Node3D) -> void:
	if other_body == null or other_body == vehicle:
		return
	if other_body.name in ["Map1Ground", "Map2Ground", "UpperLevelSlab", "AccessRamp"] or other_body.is_in_group("garage_access_ramps"):
		return
	var state := PhysicsServer3D.body_get_direct_state(vehicle.get_rid())
	if state == null:
		return
	var best_impact_speed := -1.0
	var best_impact_position := Vector3.ZERO
	var other_id := other_body.get_instance_id()
	for contact_index in range(state.get_contact_count()):
		if state.get_contact_collider_id(contact_index) != other_id:
			continue
		var contact_normal := state.get_contact_local_normal(contact_index)
		if contact_normal.is_zero_approx():
			continue
		contact_normal = contact_normal.normalized()
		if absf(contact_normal.y) >= 0.7:
			continue
		var contact_position := state.get_contact_collider_position(contact_index)
		var vehicle_velocity := state.get_velocity_at_local_position(contact_position - state.transform.origin)
		var collider_velocity := state.get_contact_collider_velocity_at_position(contact_index)
		var normal_speed := absf((vehicle_velocity - collider_velocity).dot(contact_normal))
		if normal_speed > best_impact_speed:
			best_impact_speed = normal_speed
			best_impact_position = contact_position
	if best_impact_speed < 0.0:
		return
	collision_marker.global_position = best_impact_position
	collision_marker.visible = true
	if best_impact_speed >= tuning.collision_rumble_min_speed_mps:
		_trigger_controller_rumble()
	last_collision_text = "COLLISION: %s at (%.1f, %.1f, %.1f)" % [
		other_body.name,
		best_impact_position.x,
		best_impact_position.y,
		best_impact_position.z
	]
	collision_timer.start()


func _clear_collision_feedback() -> void:
	collision_marker.visible = false
	last_collision_text = ""


func _build_parking_garage() -> void:
	_build_garage_materials()
	_build_world_environment()
	directional_light = DirectionalLight3D.new()
	directional_light.name = "GarageKeyLight"
	directional_light.rotation_degrees = Vector3(-54.0, -32.0, 0.0)
	directional_light.light_energy = 1.1
	directional_light.shadow_enabled = true
	directional_light.light_bake_mode = Light3D.BAKE_DYNAMIC
	add_child(directional_light)

	var lower_garage := Node3D.new()
	lower_garage.name = "LowerGarage"
	map_roots.append(lower_garage)
	_build_first_map(lower_garage)
	_add_garage_reflection_probe(lower_garage, "LowerGarageReflectionProbe", Vector3(0.0, 3.0, 0.0), Vector3(28.0, 5.0, 32.0))
	_add_garage_voxel_gi(lower_garage)

	var upper_garage := Node3D.new()
	upper_garage.name = "UpperGarage"
	map_roots.append(upper_garage)
	_build_second_map(upper_garage)
	_add_garage_reflection_probe(upper_garage, "LowerDeckReflectionProbe", Vector3(0.0, 2.5, 0.0), Vector3(28.0, 4.0, 32.0))
	_add_garage_reflection_probe(upper_garage, "UpperDeckReflectionProbe", Vector3(0.0, 8.5, 24.5), Vector3(27.0, 4.0, 7.0))
	_add_garage_voxel_gi(upper_garage)
	_set_active_map(current_map_index)


func _load_sedan_model() -> void:
	var gltf_document := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var load_result := gltf_document.append_from_file(ProjectSettings.globalize_path(SEDAN_MODEL_PATH), gltf_state)
	if load_result != OK:
		push_error("Could not load sedan model %s: %s" % [SEDAN_MODEL_PATH, error_string(load_result)])
		return
	var model_root := gltf_document.generate_scene(gltf_state)
	if model_root == null:
		push_error("Could not create a scene from sedan model %s." % SEDAN_MODEL_PATH)
		return
	_set_subtree_owner(model_root, model_root)
	sedan_model_scene = PackedScene.new()
	var pack_result := sedan_model_scene.pack(model_root)
	if pack_result != OK:
		push_error("Could not package sedan model %s: %s" % [SEDAN_MODEL_PATH, error_string(pack_result)])
		sedan_model_scene = null
	model_root.free()


func _set_subtree_owner(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner = scene_root
		_set_subtree_owner(child, scene_root)


func _load_texture_file(resource_path: String) -> Texture2D:
	var image := Image.load_from_file(ProjectSettings.globalize_path(resource_path))
	if image.is_empty():
		push_error("Could not load texture image %s." % resource_path)
		return null
	var mipmap_result := image.generate_mipmaps()
	if mipmap_result != OK:
		push_error("Could not generate texture mipmaps for %s: %s" % [resource_path, error_string(mipmap_result)])
		return null
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = resource_path.get_file()
	return texture


func _build_garage_materials() -> void:
	asphalt_material = _create_pbr_material(
		_load_texture_file(ASPHALT_COLOR_PATH),
		_load_texture_file(ASPHALT_NORMAL_PATH),
		_load_texture_file(ASPHALT_ROUGHNESS_PATH),
		null,
		garage_texture_uv_repeat
	)
	concrete_material = _create_pbr_material(
		_load_texture_file(CONCRETE_COLOR_PATH),
		_load_texture_file(CONCRETE_NORMAL_PATH),
		_load_texture_file(CONCRETE_ROUGHNESS_PATH),
		null,
		garage_texture_uv_repeat
	)
	metal_material = _create_pbr_material(
		_load_texture_file(METAL_COLOR_PATH),
		_load_texture_file(METAL_NORMAL_PATH),
		_load_texture_file(METAL_ROUGHNESS_PATH),
		_load_texture_file(METALNESS_PATH),
		garage_texture_uv_repeat
	)


func _build_world_environment() -> void:
	var panorama_texture := _load_texture_file(AUTOSHOP_HDRI_PATH)
	if panorama_texture == null:
		return
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = panorama_texture
	var sky := Sky.new()
	sky.sky_material = panorama

	garage_environment = Environment.new()
	garage_environment.background_mode = Environment.BG_SKY
	garage_environment.sky = sky
	garage_environment.background_energy_multiplier = 0.28
	garage_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	garage_environment.ambient_light_energy = 0.65
	garage_environment.ambient_light_sky_contribution = 0.22
	garage_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	world_environment = WorldEnvironment.new()
	world_environment.name = "GarageWorldEnvironment"
	world_environment.environment = garage_environment
	add_child(world_environment)


func _add_garage_reflection_probe(parent: Node3D, probe_name: String, probe_position: Vector3, probe_size: Vector3) -> void:
	var probe := ReflectionProbe.new()
	probe.name = probe_name
	probe.position = probe_position
	probe.size = probe_size
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	parent.add_child(probe)
	reflection_probes.append(probe)


func _add_garage_voxel_gi(parent: Node3D) -> void:
	var voxel_gi := VoxelGI.new()
	voxel_gi.name = "GarageVoxelGI"
	voxel_gi.position = Vector3(0.0, 6.0, 0.0)
	voxel_gi.size = Vector3(60.0, 14.0, 68.0)
	match clampi(garage_voxel_gi_subdivision, 0, 2):
		1:
			voxel_gi.subdiv = VoxelGI.SUBDIV_128
		2:
			voxel_gi.subdiv = VoxelGI.SUBDIV_256
		_:
			voxel_gi.subdiv = VoxelGI.SUBDIV_64
	parent.add_child(voxel_gi)


func _build_first_map(map_root: Node3D) -> void:
	_add_static_box(map_root, "Map1Ground", Vector3(56.0, 0.4, 64.0), Vector3(0.0, -0.2, 0.0), Color(0.25, 0.28, 0.29))
	for wall_x in [-28.0, 28.0]:
		_add_static_box(map_root, "PerimeterWall", Vector3(0.5, 4.8, 64.0), Vector3(wall_x, 2.2, 0.0), Color(0.38, 0.40, 0.40))
	for wall_z in [-32.0, 32.0]:
		_add_static_box(map_root, "PerimeterWall", Vector3(56.0, 4.8, 0.5), Vector3(0.0, 2.2, wall_z), Color(0.38, 0.40, 0.40))

	for column_x in [-24.0, -16.0]:
		for column_z in [-25.0, -3.0, 7.0, 14.0]:
			_add_static_box(map_root, "SupportPillar", Vector3(0.65, 6.0, 0.65), Vector3(column_x, 2.8, column_z), Color(0.52, 0.53, 0.52))
	_add_static_box(map_root, "AisleKerb", Vector3(0.28, 0.22, 32.0), Vector3(-18.0, 0.11, -16.0), Color(0.78, 0.74, 0.62))
	_add_static_box(map_root, "AisleKerb", Vector3(0.28, 0.22, 32.0), Vector3(18.0, 0.11, -16.0), Color(0.78, 0.74, 0.62))
	_add_box_visual(map_root, "LowerLevelLaneMarking", Vector3(0.10, 0.025, 44.0), Vector3(0.0, 0.018, 0.0), Color(0.91, 0.75, 0.23))
	for parked_position in [
		Vector3(-21.0, 0.0, -27.0), Vector3(-9.0, 0.0, -27.0),
		Vector3(-17.0, 0.0, 3.0), Vector3(23.0, 0.0, -18.0),
		Vector3(7.0, 0.0, 12.0), Vector3(19.0, 0.0, 12.0)
	]:
		_add_parked_car(map_root, parked_position, 0.0 if parked_position.z < 0.0 else PI * 0.5)


func _build_second_map(map_root: Node3D) -> void:
	_add_static_box(map_root, "Map2Ground", Vector3(56.0, 0.4, 64.0), Vector3(0.0, -0.2, 0.0), Color(0.25, 0.28, 0.29))
	for wall_x in [-28.0, 28.0]:
		_add_static_box(map_root, "Map2PerimeterWall", Vector3(0.5, 4.8, 64.0), Vector3(wall_x, 2.2, 0.0), Color(0.38, 0.40, 0.40))
	for wall_z in [-32.0, 32.0]:
		_add_static_box(map_root, "Map2PerimeterWall", Vector3(56.0, 4.8, 0.5), Vector3(0.0, 2.2, wall_z), Color(0.38, 0.40, 0.40))

	_add_static_box(map_root, "UpperLevelSlab", Vector3(54.0, 0.45, 14.0), Vector3(0.0, 5.85, 24.5), Color(0.30, 0.32, 0.32))
	_add_static_box(map_root, "UpperLevelFrontWall", Vector3(40.0, 1.4, 0.3), Vector3(-7.0, 6.6, 17.4), Color(0.40, 0.42, 0.42))
	_add_static_box(map_root, "UpperLevelFrontWall", Vector3(2.0, 1.4, 0.3), Vector3(26.0, 6.6, 17.4), Color(0.40, 0.42, 0.42))
	for side_wall_x in [-27.0, 27.0]:
		_add_static_box(map_root, "UpperLevelSideWall", Vector3(0.3, 1.4, 14.0), Vector3(side_wall_x, 6.6, 24.5), Color(0.40, 0.42, 0.42))
	var ramp_bottom_z := -0.5
	var ramp_top_z := 17.5
	var ramp_rise := 6.075
	var ramp_run := ramp_top_z - ramp_bottom_z
	var ramp_thickness := 0.38
	var ramp_width := 5.5
	var ramp_length := sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise)
	var ramp_angle_rad := atan2(ramp_rise, ramp_run)
	var ramp_angle_deg := rad_to_deg(ramp_angle_rad)
	var ramp_normal := Vector3(0.0, cos(ramp_angle_rad), -sin(ramp_angle_rad))
	var kerb_height := 0.65
	var kerb_width := 0.28
	for ramp_x in [16.0, 22.0]:
		var top_mid := Vector3(ramp_x, ramp_rise * 0.5, (ramp_bottom_z + ramp_top_z) * 0.5)
		var ramp_center := top_mid - ramp_normal * (ramp_thickness * 0.5)
		_add_static_box(map_root, "AccessRamp", Vector3(ramp_width, ramp_thickness, ramp_length), ramp_center, Color(0.32, 0.34, 0.34), Vector3(-ramp_angle_deg, 0.0, 0.0))
		var ramp_markings := Node3D.new()
		ramp_markings.name = "RampMarkings"
		ramp_markings.position = top_mid
		ramp_markings.rotation_degrees.x = -ramp_angle_deg
		map_root.add_child(ramp_markings)
		_add_box_visual(ramp_markings, "RampLaneMarking", Vector3(0.10, 0.025, ramp_length - 1.0), Vector3(0.0, 0.0125, 0.0), Color(0.95, 0.88, 0.61))
		var kerb_center := top_mid + ramp_normal * (kerb_height * 0.5)
		for side in [-1.0, 1.0]:
			_add_static_box(map_root, "RampKerb", Vector3(kerb_width, kerb_height, ramp_length), kerb_center + Vector3(side * (ramp_width * 0.5 + kerb_width * 0.5), 0.0, 0.0), Color(0.67, 0.65, 0.58), Vector3(-ramp_angle_deg, 0.0, 0.0))

	for column_x in [-24.0, -16.0]:
		for column_z in [-25.0, -3.0, 7.0, 14.0]:
			_add_static_box(map_root, "SupportPillar", Vector3(0.65, 6.0, 0.65), Vector3(column_x, 2.8, column_z), Color(0.52, 0.53, 0.52))
	_add_static_box(map_root, "UpperLevelKerb", Vector3(54.0, 0.22, 0.25), Vector3(0.0, 6.185, 31.375), Color(0.78, 0.74, 0.62))
	_add_parked_car(map_root, Vector3(-24.0, 6.075, 24.0), 0.0)
	for parallel_position in [
		Vector3(8.9, 6.075, 29.0), Vector3(21.1, 6.075, 29.0)
	]:
		_add_parked_car(map_root, parallel_position, PI * 0.5)


func _get_layout_index(level_index: int) -> int:
	return 0 if level_index < 3 else 1


func _set_active_layout(layout_index: int) -> void:
	for index in range(map_roots.size()):
		var map_root := map_roots[index]
		var active := index == layout_index
		if active and map_root.get_parent() == null:
			add_child(map_root)
		elif not active and map_root.get_parent() != null:
			remove_child(map_root)


func _set_active_map(map_index: int) -> void:
	_set_active_layout(_get_layout_index(map_index))
	call_deferred("_bake_active_garage_voxel_gi")


func _bake_active_garage_voxel_gi() -> void:
	if quality_preset_index == 0 or RenderingServer.get_rendering_device() == null:
		return
	var layout_index := _get_layout_index(current_map_index)
	if layout_index >= map_roots.size():
		return
	var map_root := map_roots[layout_index]
	if map_root.get_parent() != self:
		return
	var voxel_gi := map_root.get_node_or_null("GarageVoxelGI") as VoxelGI
	if voxel_gi == null or voxel_gi.data != null:
		return
	voxel_gi.bake(self)
	if voxel_gi.data == null:
		push_error("VoxelGI failed to bake the active garage layout.")


func _build_challenge_bays() -> void:
	for index in range(challenges.size()):
		var challenge := challenges[index]
		var layout_index := _get_layout_index(int(challenge["map"]))
		_add_parking_bay(
			map_roots[layout_index],
			String(challenge["name"]),
			challenge["center"],
			float(challenge["yaw"]),
			float(challenge["width"]),
			float(challenge["depth"]),
			index == challenge_index
		)


func _add_parking_bay(parent: Node3D, bay_name: String, center: Vector3, yaw: float, width: float, depth: float, active: bool) -> void:
	var bay := Node3D.new()
	bay.name = bay_name.replace(" ", "")
	bay.position = center
	bay.rotation.y = yaw
	parent.add_child(bay)
	var line_color := Color(1.0, 0.76, 0.20) if active else Color(0.88, 0.87, 0.76)
	_add_box_visual(bay, "BaySide", Vector3(0.10, 0.035, depth), Vector3(-width * 0.5, 0.025, 0.0), line_color)
	_add_box_visual(bay, "BaySide", Vector3(0.10, 0.035, depth), Vector3(width * 0.5, 0.025, 0.0), line_color)
	_add_box_visual(bay, "BayEnd", Vector3(width, 0.035, 0.10), Vector3(0.0, 0.025, -depth * 0.5), line_color)
	var highlight := _add_box_visual(bay, "ActiveBayHighlight", Vector3(width - 0.2, 0.015, depth - 0.2), Vector3(0.0, 0.012, 0.0), Color(0.98, 0.69, 0.12, 0.22))
	highlight.visible = active
	bay_highlights.append(highlight)


func _add_static_box(parent: Node3D, object_name: String, size: Vector3, object_position: Vector3, color: Color, rotation_degrees: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = object_name
	if object_name == "AccessRamp":
		body.add_to_group("garage_access_ramps")
	elif object_name == "SupportPillar":
		body.add_to_group("garage_support_pillars")
	body.position = object_position
	body.rotation_degrees = rotation_degrees
	parent.add_child(body)
	_add_box_visual(body, "PlaceholderMesh", size, Vector3.ZERO, color, _get_garage_surface_material(object_name))
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body


func _get_garage_surface_material(object_name: String) -> StandardMaterial3D:
	if object_name == "Map1Ground" or object_name == "Map2Ground":
		return asphalt_material
	if object_name == "AccessRamp":
		return metal_material
	return concrete_material


func _add_parked_car(parent: Node3D, car_position: Vector3, yaw: float) -> void:
	var parked_car := StaticBody3D.new()
	parked_car.name = "ParkedPlaceholderCar"
	parked_car.position = car_position
	parked_car.rotation.y = yaw
	parent.add_child(parked_car)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.25, 4.4)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.68
	parked_car.add_child(collision)
	_add_sedan_visual(parked_car, 0.64)


func _add_sedan_visual(parent: Node3D, vertical_offset: float) -> void:
	if sedan_model_scene == null:
		return
	var sedan_instance := sedan_model_scene.instantiate()
	if not sedan_instance is Node3D:
		push_error("The imported sedan scene root must be a Node3D.")
		sedan_instance.free()
		return
	var sedan_root := sedan_instance as Node3D
	sedan_root.name = "SedanVisual"
	sedan_root.scale = Vector3.ONE * sedan_model_scale
	sedan_root.position = Vector3(0.0, vertical_offset, sedan_model_center_z_offset_m)
	sedan_root.rotation.y = PI
	parent.add_child(sedan_root)
	for mesh_node in sedan_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_name := mesh_node.name.to_lower()
		if parent is StaticBody3D:
			(mesh_node as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if mesh_name.contains("ground"):
			(mesh_node as MeshInstance3D).visible = false


func _build_vehicle() -> void:
	vehicle = VehicleBody3D.new()
	vehicle.name = "Sedan"
	vehicle.mass = tuning.vehicle_mass
	vehicle.position = Vector3(0.0, 1.0, -8.0)
	vehicle.linear_damp = tuning.linear_damp
	vehicle.angular_damp = tuning.angular_damp
	vehicle.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	vehicle.center_of_mass = Vector3(0.0, -tuning.center_of_mass_height, 0.0)
	add_child(vehicle)

	var chassis_collision := CollisionShape3D.new()
	var chassis_shape := BoxShape3D.new()
	chassis_shape.size = Vector3(1.85, 0.48, 4.44)
	chassis_collision.shape = chassis_shape
	chassis_collision.position = Vector3(0.0, 0.06, 0.0)
	vehicle.add_child(chassis_collision)
	var cabin_collision := CollisionShape3D.new()
	var cabin_shape := BoxShape3D.new()
	cabin_shape.size = Vector3(1.58, 0.71, 2.18)
	cabin_collision.shape = cabin_shape
	cabin_collision.position = Vector3(0.0, 0.655, 0.15)
	vehicle.add_child(cabin_collision)

	_add_sedan_visual(vehicle, 0.0)

	front_left = _create_wheel("FrontLeft", Vector3(tuning.track_width * 0.5, tuning.wheel_mount_offset_y, tuning.wheelbase * 0.5), true, true)
	front_right = _create_wheel("FrontRight", Vector3(-tuning.track_width * 0.5, tuning.wheel_mount_offset_y, tuning.wheelbase * 0.5), true, true)
	rear_left = _create_wheel("RearLeft", Vector3(tuning.track_width * 0.5, tuning.wheel_mount_offset_y, -tuning.wheelbase * 0.5), false, false)
	rear_right = _create_wheel("RearRight", Vector3(-tuning.track_width * 0.5, tuning.wheel_mount_offset_y, -tuning.wheelbase * 0.5), false, false)
	wheels = [front_left, front_right, rear_left, rear_right]


func _create_wheel(wheel_name: String, wheel_position: Vector3, steering_wheel: bool, traction_wheel: bool) -> VehicleWheel3D:
	var wheel := VehicleWheel3D.new()
	wheel.name = wheel_name
	wheel.position = wheel_position
	wheel.use_as_steering = steering_wheel
	wheel.use_as_traction = traction_wheel
	wheel.wheel_radius = tuning.wheel_radius
	wheel.wheel_rest_length = tuning.wheel_rest_length
	wheel.suspension_travel = tuning.suspension_travel
	wheel.suspension_stiffness = tuning.suspension_stiffness
	wheel.suspension_max_force = tuning.suspension_max_force
	wheel.damping_compression = tuning.suspension_compression_damping
	wheel.damping_relaxation = tuning.suspension_relaxation_damping
	wheel.wheel_friction_slip = tuning.tire_friction_slip
	wheel.wheel_roll_influence = tuning.wheel_roll_influence
	vehicle.add_child(wheel)
	return wheel


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.current = true
	camera.fov = tuning.camera_field_of_view
	camera.far = 200.0
	add_child(camera)
	camera_collision_shape = SphereShape3D.new()
	camera_collision_shape.radius = tuning.camera_collision_radius
	for index in range(3):
		var viewport := SubViewport.new()
		viewport.name = ["LeftMirrorViewport", "RightMirrorViewport", "ReverseCameraViewport"][index]
		viewport.size = tuning.mirror_viewport_size
		viewport.world_3d = get_world_3d()
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		add_child(viewport)
		var auxiliary_camera := Camera3D.new()
		auxiliary_camera.name = "AuxiliaryCamera"
		auxiliary_camera.fov = 78.0
		auxiliary_camera.far = 120.0
		auxiliary_camera.current = true
		viewport.add_child(auxiliary_camera)
		auxiliary_viewports.append(viewport)
		auxiliary_cameras.append(auxiliary_camera)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)
	var backdrop := ColorRect.new()
	backdrop.position = Vector2(12.0, 10.0)
	backdrop.size = Vector2(1180.0, 310.0)
	backdrop.color = Color(0.035, 0.045, 0.055, 0.76)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(backdrop)
	speed_label = Label.new()
	speed_label.position = Vector2(24.0, 18.0)
	speed_label.size = Vector2(1120.0, 92.0)
	speed_label.add_theme_font_size_override("font_size", 17)
	speed_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	speed_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.9))
	speed_label.add_theme_constant_override("shadow_offset_x", 2)
	speed_label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(speed_label)
	challenge_label = Label.new()
	challenge_label.name = "ChallengeStatus"
	challenge_label.position = Vector2(24.0, 116.0)
	challenge_label.size = Vector2(1120.0, 28.0)
	challenge_label.add_theme_font_size_override("font_size", 17)
	challenge_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.37))
	canvas.add_child(challenge_label)
	var buttons := HBoxContainer.new()
	buttons.name = "ChallengeButtons"
	buttons.position = Vector2(22.0, 151.0)
	buttons.size = Vector2(1120.0, 40.0)
	buttons.add_theme_constant_override("separation", 8)
	canvas.add_child(buttons)
	var restart_button := _add_hud_button(buttons, "Restart (R)")
	restart_button.pressed.connect(_restart_challenge)
	var roam_button := _add_hud_button(buttons, "Free roam (F)")
	roam_button.pressed.connect(_enter_free_roam)
	map_action_button = _add_hud_button(buttons, "Next level locked")
	map_action_button.pressed.connect(_on_map_action_pressed)
	collision_label = Label.new()
	collision_label.name = "CollisionLocation"
	collision_label.position = Vector2(24.0, 198.0)
	collision_label.size = Vector2(1120.0, 26.0)
	collision_label.add_theme_font_size_override("font_size", 15)
	collision_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.28))
	collision_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(collision_label)
	assistance_label = Label.new()
	assistance_label.name = "ParkingAssistance"
	assistance_label.position = Vector2(24.0, 220.0)
	assistance_label.size = Vector2(1120.0, 24.0)
	assistance_label.add_theme_font_size_override("font_size", 15)
	assistance_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(assistance_label)
	debug_label = Label.new()
	debug_label.name = "DebugOverlay"
	debug_label.position = Vector2(24.0, 250.0)
	debug_label.add_theme_font_size_override("font_size", 16)
	debug_label.add_theme_color_override("font_color", Color(0.82, 0.94, 1.0))
	debug_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.9))
	debug_label.add_theme_constant_override("shadow_offset_x", 2)
	debug_label.add_theme_constant_override("shadow_offset_y", 2)
	debug_label.visible = false
	canvas.add_child(debug_label)
	for index in range(3):
		var texture_view := TextureRect.new()
		texture_view.name = ["LeftMirror", "RightMirror", "ReverseCamera"][index]
		texture_view.texture = auxiliary_viewports[index].get_texture()
		texture_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture_view.stretch_mode = TextureRect.STRETCH_SCALE
		texture_view.flip_h = index < 2
		texture_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_view.position = Vector2(1300.0 + (index * 275.0), 16.0) if index < 2 else Vector2(1580.0, 850.0)
		texture_view.size = Vector2(256.0, 96.0)
		texture_view.visible = index < 2
		canvas.add_child(texture_view)
		auxiliary_views.append(texture_view)
		var view_label := Label.new()
		view_label.text = ["LEFT MIRROR", "RIGHT MIRROR", "REVERSE CAMERA"][index]
		view_label.position = texture_view.position + Vector2(4.0, -21.0)
		view_label.add_theme_font_size_override("font_size", 13)
		view_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.95))
		view_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view_label.visible = index < 2
		canvas.add_child(view_label)
		auxiliary_labels.append(view_label)
	_update_map_progress_ui()


func _on_map_action_pressed() -> void:
	_continue_to_next_level()


func _build_proximity_audio() -> void:
	proximity_beep_player = AudioStreamPlayer.new()
	proximity_beep_player.name = "ProximityBeep"
	proximity_beep_player.stream = _create_proximity_beep()
	proximity_beep_player.volume_db = -5.0
	add_child(proximity_beep_player)


func _create_proximity_beep() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	var frame_count := 2205
	for frame in range(frame_count):
		var envelope := minf(float(frame) / 160.0, minf(float(frame_count - frame) / 240.0, 1.0))
		var sample := int(sin(TAU * tuning.proximity_beep_frequency_hz * float(frame) / float(stream.mix_rate)) * envelope * 10500.0)
		stream.data.append(sample & 0xFF)
		stream.data.append((sample >> 8) & 0xFF)
	return stream


func _add_hud_button(parent: HBoxContainer, button_text: String) -> Button:
	var button := Button.new()
	button.text = button_text
	button.custom_minimum_size = Vector2(142.0, 36.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	parent.add_child(button)
	return button


func _release_ui_focus() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()


func _build_menus() -> void:
	var canvas := get_node("HUD") as CanvasLayer
	settings_overlay = ColorRect.new()
	settings_overlay.name = "MenuOverlay"
	settings_overlay.color = Color(0.01, 0.015, 0.02, 0.82)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_overlay.visible = false
	canvas.add_child(settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.add_child(center)

	var pause_panel := PanelContainer.new()
	pause_panel.name = "PauseMenu"
	pause_panel.custom_minimum_size = Vector2(420.0, 0.0)
	center.add_child(pause_panel)
	pause_menu = pause_panel
	var pause_content := VBoxContainer.new()
	pause_content.add_theme_constant_override("separation", 14)
	pause_panel.add_child(pause_content)
	var pause_title := Label.new()
	pause_title.text = "PAUSED"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 30)
	pause_content.add_child(pause_title)
	var resume_button := _make_menu_button("Resume")
	pause_first_focus = resume_button
	resume_button.pressed.connect(_resume_game)
	pause_content.add_child(resume_button)
	var open_settings_button := _make_menu_button("Settings")
	open_settings_button.pressed.connect(_open_settings_menu)
	pause_content.add_child(open_settings_button)

	var settings_panel := PanelContainer.new()
	settings_panel.name = "SettingsMenu"
	settings_panel.custom_minimum_size = Vector2(820.0, 760.0)
	settings_panel.visible = false
	center.add_child(settings_panel)
	settings_menu = settings_panel
	var settings_content := VBoxContainer.new()
	settings_content.add_theme_constant_override("separation", 10)
	settings_panel.add_child(settings_content)
	var settings_title := Label.new()
	settings_title.text = "SETTINGS"
	settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_title.add_theme_font_size_override("font_size", 27)
	settings_content.add_child(settings_title)

	var volume_row := HBoxContainer.new()
	settings_content.add_child(volume_row)
	var volume_label := Label.new()
	volume_label.text = "Master volume"
	volume_label.custom_minimum_size.x = 170.0
	volume_row.add_child(volume_label)
	var volume_slider := HSlider.new()
	volume_slider.name = "MasterVolume"
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.01
	volume_slider.value = master_volume
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.value_changed.connect(_on_master_volume_changed)
	volume_row.add_child(volume_slider)
	settings_first_focus = volume_slider

	var rumble_toggle := CheckButton.new()
	rumble_toggle.name = "ControllerVibration"
	rumble_toggle.text = "Controller vibration on impacts"
	rumble_toggle.button_pressed = rumble_enabled
	rumble_toggle.toggled.connect(_on_rumble_toggled)
	settings_content.add_child(rumble_toggle)

	var sensitivity_row := HBoxContainer.new()
	settings_content.add_child(sensitivity_row)
	var sensitivity_label := Label.new()
	sensitivity_label.text = "Mouse look sensitivity"
	sensitivity_label.custom_minimum_size.x = 170.0
	sensitivity_row.add_child(sensitivity_label)
	var sensitivity_slider := HSlider.new()
	sensitivity_slider.name = "MouseSensitivity"
	sensitivity_slider.min_value = 0.25
	sensitivity_slider.max_value = 2.5
	sensitivity_slider.step = 0.05
	sensitivity_slider.value = mouse_sensitivity_scale
	sensitivity_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sensitivity_slider.value_changed.connect(_on_mouse_sensitivity_changed)
	sensitivity_row.add_child(sensitivity_slider)

	var quality_row := HBoxContainer.new()
	settings_content.add_child(quality_row)
	var quality_label := Label.new()
	quality_label.text = "Graphics quality"
	quality_label.custom_minimum_size.x = 170.0
	quality_row.add_child(quality_label)
	graphics_quality_option = OptionButton.new()
	graphics_quality_option.name = "GraphicsQuality"
	graphics_quality_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for preset_name in QUALITY_PRESET_NAMES:
		graphics_quality_option.add_item(preset_name)
	graphics_quality_option.select(quality_preset_index)
	graphics_quality_option.item_selected.connect(_on_graphics_quality_selected)
	quality_row.add_child(graphics_quality_option)

	var controls_title := Label.new()
	controls_title.text = "CONTROLS  |  Select Rebind, then press a key, mouse button, or controller input."
	settings_content.add_child(controls_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760.0, 420.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_content.add_child(scroll)
	var control_grid := GridContainer.new()
	control_grid.columns = 2
	control_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control_grid.add_theme_constant_override("h_separation", 14)
	control_grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(control_grid)
	for action_name in REBIND_ACTIONS:
		var action_label := Label.new()
		action_label.text = action_name.replace("_", " ").capitalize()
		action_label.custom_minimum_size.x = 210.0
		action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		control_grid.add_child(action_label)
		var rebind_button := _make_menu_button(_get_action_binding_text(action_name))
		rebind_button.custom_minimum_size = Vector2(500.0, 36.0)
		rebind_button.pressed.connect(_begin_rebind.bind(action_name))
		control_grid.add_child(rebind_button)
		rebind_buttons[action_name] = rebind_button
		if settings_first_focus == volume_slider:
			settings_first_focus = rumble_toggle

	rebind_status_label = Label.new()
	rebind_status_label.text = "Esc / B: close menu. Controller D-pad / left stick and A: navigate."
	settings_content.add_child(rebind_status_label)
	var back_button := _make_menu_button("Back")
	back_button.pressed.connect(_close_settings_menu)
	settings_content.add_child(back_button)

	home_overlay = _create_fullscreen_overlay(canvas, "HomeScreen")
	var home_center := CenterContainer.new()
	home_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_overlay.add_child(home_center)
	home_menu = PanelContainer.new()
	home_menu.custom_minimum_size = Vector2(520.0, 0.0)
	home_center.add_child(home_menu)
	var home_content := VBoxContainer.new()
	home_content.add_theme_constant_override("separation", 18)
	home_menu.add_child(home_content)
	var home_title := Label.new()
	home_title.text = "PARKING GARAGE"
	home_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_title.add_theme_font_size_override("font_size", 34)
	home_content.add_child(home_title)
	var home_description := Label.new()
	home_description.text = "Six parking levels. Complete each level to unlock the next."
	home_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	home_content.add_child(home_description)
	home_continue_button = _make_menu_button("Continue")
	home_continue_button.name = "HomeContinueButton"
	home_continue_button.pressed.connect(_continue_saved_game)
	home_content.add_child(home_continue_button)
	home_first_focus = _make_menu_button("Start Game - Level 1")
	home_first_focus.name = "StartGameButton"
	home_first_focus.pressed.connect(_start_game)
	home_content.add_child(home_first_focus)
	var home_quit_button := _make_menu_button("Quit")
	home_quit_button.pressed.connect(_quit_game)
	home_content.add_child(home_quit_button)

	level_complete_overlay = _create_fullscreen_overlay(canvas, "LevelComplete")
	var complete_center := CenterContainer.new()
	complete_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	level_complete_overlay.add_child(complete_center)
	level_complete_menu = PanelContainer.new()
	level_complete_menu.custom_minimum_size = Vector2(500.0, 0.0)
	complete_center.add_child(level_complete_menu)
	var complete_content := VBoxContainer.new()
	complete_content.add_theme_constant_override("separation", 16)
	level_complete_menu.add_child(complete_content)
	level_complete_label = Label.new()
	level_complete_label.name = "LevelCompleteMessage"
	level_complete_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_complete_label.add_theme_font_size_override("font_size", 30)
	complete_content.add_child(level_complete_label)
	var complete_description := Label.new()
	complete_description.text = "Your result has been saved."
	complete_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	complete_content.add_child(complete_description)
	level_complete_first_focus = _make_menu_button("Continue")
	level_complete_first_focus.name = "ContinueButton"
	level_complete_first_focus.pressed.connect(_continue_to_next_level)
	complete_content.add_child(level_complete_first_focus)
	var retry_button := _make_menu_button("Retry")
	retry_button.name = "RetryButton"
	retry_button.pressed.connect(_retry_level)
	complete_content.add_child(retry_button)
	var complete_quit_button := _make_menu_button("Quit")
	complete_quit_button.name = "QuitButton"
	complete_quit_button.pressed.connect(_quit_game)
	complete_content.add_child(complete_quit_button)
	home_overlay.visible = false
	level_complete_overlay.visible = false


func _create_fullscreen_overlay(parent: CanvasLayer, overlay_name: String) -> ColorRect:
	var overlay := ColorRect.new()
	overlay.name = overlay_name
	overlay.color = Color(0.01, 0.015, 0.02, 0.88)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(overlay)
	return overlay


func _make_menu_button(button_text: String) -> Button:
	var button := Button.new()
	button.text = button_text
	button.custom_minimum_size.y = 42.0
	button.focus_mode = Control.FOCUS_ALL
	return button


func _toggle_pause_menu() -> void:
	if get_tree().paused:
		_resume_game()
		return
	mouse_was_captured_before_pause = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	settings_overlay.visible = true
	pause_menu.visible = true
	settings_menu.visible = false
	if pause_first_focus != null:
		pause_first_focus.grab_focus()


func _resume_game() -> void:
	get_tree().paused = false
	settings_overlay.visible = false
	pause_menu.visible = false
	settings_menu.visible = false
	_release_ui_focus()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mouse_was_captured_before_pause else Input.MOUSE_MODE_VISIBLE


func _open_settings_menu() -> void:
	pause_menu.visible = false
	settings_menu.visible = true
	if settings_first_focus != null:
		settings_first_focus.grab_focus()


func _close_settings_menu() -> void:
	rebind_action = ""
	settings_menu.visible = false
	pause_menu.visible = true
	if pause_first_focus != null:
		pause_first_focus.grab_focus()


func _begin_rebind(action_name: String) -> void:
	rebind_action = action_name
	rebind_status_label.text = "Waiting for input to rebind %s (Esc / B cancels)." % action_name.replace("_", " ")
	var button := rebind_buttons[action_name] as Button
	button.text = "Press a key / button / axis..."


func _is_rebindable_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo
	if event is InputEventMouseButton:
		return event.pressed
	if event is InputEventJoypadButton:
		return event.pressed
	if event is InputEventJoypadMotion:
		return absf(event.axis_value) >= 0.6
	return false


func _is_joypad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


func _apply_rebind(action_name: String, event: InputEvent) -> void:
	var binding := _deserialize_input_event(_serialize_input_event(event))
	if binding == null:
		return
	var replace_joypad := _is_joypad_event(binding)
	var updated_events: Array[InputEvent] = []
	for existing in InputMap.action_get_events(action_name):
		if _is_joypad_event(existing) != replace_joypad:
			updated_events.append(existing)
	updated_events.append(binding)
	InputMap.action_erase_events(action_name)
	for updated_event in updated_events:
		InputMap.action_add_event(action_name, updated_event)
	var serialized_events: Array[Dictionary] = []
	for updated_event in updated_events:
		serialized_events.append(_serialize_input_event(updated_event))
	var config := _load_settings_config()
	var overrides: Dictionary = config.get_value("controls", "overrides", {})
	overrides[action_name] = serialized_events
	config.set_value("controls", "overrides", overrides)
	_save_settings_config(config)
	var button := rebind_buttons[action_name] as Button
	button.text = _get_action_binding_text(action_name)
	rebind_status_label.text = "%s rebound to %s." % [action_name.replace("_", " ").capitalize(), binding.as_text()]


func _get_action_binding_text(action_name: String) -> String:
	var event_names: PackedStringArray = []
	for event in InputMap.action_get_events(action_name):
		event_names.append(event.as_text())
	return "Rebind  |  " + ", ".join(event_names) if not event_names.is_empty() else "Rebind  |  Unbound"


func _on_master_volume_changed(value: float) -> void:
	master_volume = value
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.001)))
	_save_settings()


func _on_mouse_sensitivity_changed(value: float) -> void:
	mouse_sensitivity_scale = value
	_save_settings()


func _on_graphics_quality_selected(index: int) -> void:
	quality_preset_index = clampi(index, 0, QUALITY_PRESET_NAMES.size() - 1)
	_apply_visual_quality_preset(quality_preset_index)
	_save_settings()


func _apply_visual_quality_preset(index: int) -> void:
	quality_preset_index = clampi(index, 0, QUALITY_PRESET_NAMES.size() - 1)
	var render_scale: float
	var shadow_distance: float
	var shadow_atlas_size: int
	var directional_shadow_mode: int
	var msaa_selection: int
	match quality_preset_index:
		0:
			render_scale = low_quality_render_scale
			shadow_distance = low_quality_shadow_distance_m
			shadow_atlas_size = low_quality_shadow_atlas_size
			directional_shadow_mode = low_quality_directional_shadow_mode
			msaa_selection = low_quality_msaa
		2:
			render_scale = high_quality_render_scale
			shadow_distance = high_quality_shadow_distance_m
			shadow_atlas_size = high_quality_shadow_atlas_size
			directional_shadow_mode = high_quality_directional_shadow_mode
			msaa_selection = high_quality_msaa
		_:
			render_scale = balanced_quality_render_scale
			shadow_distance = balanced_quality_shadow_distance_m
			shadow_atlas_size = balanced_quality_shadow_atlas_size
			directional_shadow_mode = balanced_quality_directional_shadow_mode
			msaa_selection = balanced_quality_msaa

	var viewport := get_viewport()
	viewport.scaling_3d_scale = render_scale
	viewport.positional_shadow_atlas_size = shadow_atlas_size
	match clampi(msaa_selection, 0, 2):
		1:
			viewport.msaa_3d = Viewport.MSAA_2X
		2:
			viewport.msaa_3d = Viewport.MSAA_4X
		_:
			viewport.msaa_3d = Viewport.MSAA_DISABLED
	if directional_light != null:
		directional_light.directional_shadow_max_distance = shadow_distance
		directional_light.directional_shadow_mode = clampi(directional_shadow_mode, 0, 2)
	var use_baked_gi := quality_preset_index > 0
	for map_root in map_roots:
		var voxel_gi := map_root.get_node_or_null("GarageVoxelGI") as VoxelGI
		if voxel_gi != null:
			voxel_gi.visible = use_baked_gi
	if use_baked_gi:
		call_deferred("_bake_active_garage_voxel_gi")


func _on_rumble_toggled(enabled: bool) -> void:
	rumble_enabled = enabled
	if not rumble_enabled:
		for device in Input.get_connected_joypads():
			Input.stop_joy_vibration(device)
	_save_settings()


func _load_settings() -> void:
	quality_preset_index = clampi(default_quality_preset, 0, QUALITY_PRESET_NAMES.size() - 1)
	if not FileAccess.file_exists(SETTINGS_PATH):
		master_volume = db_to_linear(AudioServer.get_bus_volume_db(0))
		return
	var config := _load_settings_config()
	master_volume = clampf(float(config.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	mouse_sensitivity_scale = clampf(float(config.get_value("input", "mouse_sensitivity_scale", 1.0)), 0.25, 2.5)
	rumble_enabled = bool(config.get_value("input", "rumble_enabled", true))
	quality_preset_index = clampi(
		int(config.get_value("graphics", "quality_preset", default_quality_preset)),
		0,
		QUALITY_PRESET_NAMES.size() - 1
	)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.001)))
	var overrides: Dictionary = config.get_value("controls", "overrides", {})
	for action_name in overrides:
		if not InputMap.has_action(action_name):
			continue
		var override_value: Variant = overrides[action_name]
		if override_value is Array:
			var loaded_events: Array[InputEvent] = []
			for entry in override_value:
				var event := _deserialize_input_event(entry)
				if event != null:
					loaded_events.append(event)
			if not loaded_events.is_empty():
				InputMap.action_erase_events(action_name)
				for loaded_event in loaded_events:
					InputMap.action_add_event(action_name, loaded_event)
		else:
			var event := _deserialize_input_event(override_value)
			if event != null:
				InputMap.action_erase_events(action_name)
				InputMap.action_add_event(action_name, event)


func _load_settings_config() -> ConfigFile:
	var config := ConfigFile.new()
	if FileAccess.file_exists(SETTINGS_PATH):
		var result := config.load(SETTINGS_PATH)
		if result != OK:
			push_error("Could not load settings: %s" % error_string(result))
	return config


func _save_settings() -> void:
	var config := _load_settings_config()
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("input", "mouse_sensitivity_scale", mouse_sensitivity_scale)
	config.set_value("input", "rumble_enabled", rumble_enabled)
	config.set_value("graphics", "quality_preset", quality_preset_index)
	_save_settings_config(config)


func _save_settings_config(config: ConfigFile) -> void:
	var result := config.save(SETTINGS_PATH)
	if result != OK:
		push_error("Could not save settings: %s" % error_string(result))


func _serialize_input_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {
			"type": "key",
			"physical_keycode": event.physical_keycode,
			"keycode": event.keycode,
			"unicode": event.unicode
		}
	if event is InputEventMouseButton:
		return {"type": "mouse_button", "button_index": event.button_index}
	if event is InputEventJoypadButton:
		return {"type": "joy_button", "button_index": event.button_index, "device": -1}
	if event is InputEventJoypadMotion:
		var normalized_axis := signf(event.axis_value)
		if is_zero_approx(normalized_axis):
			normalized_axis = 1.0
		return {"type": "joy_motion", "axis": event.axis, "axis_value": normalized_axis, "device": -1}
	return {}


func _deserialize_input_event(data: Variant) -> InputEvent:
	if not data is Dictionary:
		return null
	var event_type: String = data.get("type", "")
	match event_type:
		"key":
			var key_event := InputEventKey.new()
			key_event.physical_keycode = int(data.get("physical_keycode", 0))
			key_event.keycode = int(data.get("keycode", 0))
			key_event.unicode = int(data.get("unicode", 0))
			return key_event
		"mouse_button":
			var mouse_event := InputEventMouseButton.new()
			mouse_event.button_index = int(data.get("button_index", 1))
			return mouse_event
		"joy_button":
			var button_event := InputEventJoypadButton.new()
			button_event.button_index = int(data.get("button_index", 0))
			button_event.device = int(data.get("device", -1))
			return button_event
		"joy_motion":
			var motion_event := InputEventJoypadMotion.new()
			motion_event.axis = int(data.get("axis", 0))
			motion_event.axis_value = float(data.get("axis_value", 1.0))
			motion_event.device = int(data.get("device", -1))
			return motion_event
	return null


func _trigger_controller_rumble() -> void:
	if not rumble_enabled:
		return
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(
			device,
			tuning.collision_rumble_weak_motor,
			tuning.collision_rumble_strong_motor,
			tuning.collision_rumble_duration_s
		)


func _get_box_mesh(size: Vector3) -> BoxMesh:
	if box_mesh_cache.has(size):
		return box_mesh_cache[size] as BoxMesh
	var box := BoxMesh.new()
	box.size = size
	box_mesh_cache[size] = box
	return box


func _add_box_visual(
	parent: Node3D,
	object_name: String,
	size: Vector3,
	object_position: Vector3,
	color: Color,
	surface_material: StandardMaterial3D = null
) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = object_name
	visual.mesh = _get_box_mesh(size)
	visual.position = object_position
	visual.material_override = surface_material if surface_material != null else _make_material(color, 0.82)
	if object_name != "ActiveBayHighlight":
		visual.gi_mode = GeometryInstance3D.GI_MODE_STATIC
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
	var transparent := color.a < 0.999
	var key := "%s|%.3f|%s" % [color.to_html(true), roughness, str(transparent)]
	if material_cache.has(key):
		return material_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_cache[key] = material
	return material


func _create_pbr_material(
	color_texture: Texture2D,
	normal_texture: Texture2D,
	roughness_texture: Texture2D,
	metalness_texture: Texture2D,
	uv_repeat: float
) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = color_texture
	material.normal_texture = normal_texture
	material.normal_enabled = true
	material.roughness_texture = roughness_texture
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	material.uv1_scale = Vector3.ONE * uv_repeat
	if metalness_texture != null:
		material.metallic = 1.0
		material.metallic_texture = metalness_texture
		material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	return material
