extends SceneTree


func _initialize() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	if ProjectSettings.get_setting("physics/3d/physics_engine") != "Jolt Physics":
		_fail("The project is not configured to use Jolt Physics.")
		return

	var packed_scene := load("res://main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the main scene.")
		return
	var prototype := packed_scene.instantiate()
	root.add_child(prototype)
	await process_frame
	prototype.call("_start_game")
	var tuning := prototype.get("tuning") as VehicleTuning
	if tuning == null:
		_fail("The vehicle tuning resource was not assigned.")
		return
	var debug_key_events := InputMap.action_get_events("toggle_debug")
	if debug_key_events.is_empty():
		_fail("The debug overlay action has no input binding.")
		return
	var debug_key_event := debug_key_events[0] as InputEventKey
	if debug_key_event == null or debug_key_event.physical_keycode != KEY_F3:
		_fail("The debug overlay is not bound to F3.")
		return
	var debug_overlay := prototype.get_node("HUD/DebugOverlay") as Label
	if debug_overlay == null or debug_overlay.visible:
		_fail("The debug overlay should exist and start hidden.")
		return
	await _tap_action("toggle_debug")
	if not debug_overlay.visible:
		_fail("The debug overlay input action did not show the overlay.")
		return
	await _tap_action("toggle_debug")

	Input.action_press("throttle")
	for _frame in range(3):
		await physics_frame
	var ramped_throttle := float(prototype.get("smoothed_throttle_input"))
	if ramped_throttle <= 0.0 or ramped_throttle >= 1.0:
		_fail("Throttle input was not smoothed.")
		return
	Input.action_release("throttle")
	for _frame in range(20):
		await physics_frame

	Input.action_press("throttle", 0.08)
	if float(prototype.call("_get_input_strength", "throttle", tuning.pedal_deadzone)) != 0.0:
		_fail("Pedal input below its configured deadzone was not ignored.")
		return
	Input.action_release("throttle")
	prototype.set("local_acceleration", Vector3(0.0, 0.0, tuning.maximum_transfer_acceleration))
	prototype.call("_update_tire_grip", 0.0)
	var front_left := prototype.get("front_left") as VehicleWheel3D
	var rear_left := prototype.get("rear_left") as VehicleWheel3D
	if front_left.wheel_friction_slip >= rear_left.wheel_friction_slip:
		_fail("Acceleration did not transfer tyre grip rearward.")
		return
	prototype.set("local_acceleration", Vector3(tuning.maximum_transfer_acceleration, 0.0, 0.0))
	prototype.call("_update_tire_grip", 0.0)
	var front_right := prototype.get("front_right") as VehicleWheel3D
	if front_left.wheel_friction_slip >= front_right.wheel_friction_slip:
		_fail("Leftward centripetal acceleration did not transfer tyre grip to the outer right wheel.")
		return
	prototype.set("local_acceleration", Vector3.ZERO)
	prototype.call("_update_tire_grip", 0.0)
	for _frame in range(120):
		await physics_frame

	for _shift in range(3):
		await _tap_action("shift_up")
	if int(prototype.get("gear_index")) != 3:
		_fail("Shift-up did not reach Drive.")
		return
	var vehicle := prototype.get_node("Sedan") as VehicleBody3D

	Input.action_press("steer_left")
	for _frame in range(24):
		await physics_frame
	Input.action_release("steer_left")
	front_left = prototype.get("front_left") as VehicleWheel3D
	front_right = prototype.get("front_right") as VehicleWheel3D
	var rear_right := prototype.get("rear_right") as VehicleWheel3D
	if front_left.position.x <= 0.0 or rear_left.position.x <= 0.0 or front_right.position.x >= 0.0 or rear_right.position.x >= 0.0:
		_fail("Left/right wheel naming does not match Godot +X=left, -X=right when facing +Z.")
		return
	var aux_cameras: Array = prototype.get("auxiliary_cameras")
	var aux_views: Array = prototype.get("auxiliary_views")
	if vehicle.to_local((aux_cameras[0] as Camera3D).global_position).x <= 0.0 or vehicle.to_local((aux_cameras[1] as Camera3D).global_position).x >= 0.0:
		_fail("Left/right mirror cameras are swapped.")
		return
	if not (aux_views[0] as TextureRect).flip_h or not (aux_views[1] as TextureRect).flip_h:
		_fail("Side mirror feeds are not horizontally flipped.")
		return
	if front_left.steering <= 0.0 or front_right.steering <= 0.0 or absf(front_left.steering) <= absf(front_right.steering):
		_fail("A did not steer left with the left wheel as the Ackermann inner wheel.")
		return
	Input.action_press("steer_right")
	for _frame in range(24):
		await physics_frame
	Input.action_release("steer_right")
	if front_left.steering >= 0.0 or front_right.steering >= 0.0 or absf(front_right.steering) <= absf(front_left.steering):
		_fail("D did not steer right with the right wheel as the Ackermann inner wheel.")
		return
	var initial_x := vehicle.global_position.x
	Input.action_press("steer_left")
	Input.action_press("throttle")
	for _frame in range(60):
		await physics_frame
	Input.action_release("steer_left")
	Input.action_release("throttle")
	if vehicle.global_position.x <= initial_x:
		_fail("A did not move the sedan left while driving.")
		return
	if float(prototype.get("local_acceleration").x) <= 0.05:
		_fail("Cornering left did not register positive leftward centripetal acceleration.")
		return
	for _frame in range(60):
		await physics_frame
	vehicle.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, -8.0))
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	prototype.set("smoothed_steering_input", 0.0)
	prototype.set("smoothed_throttle_input", 0.0)
	for _frame in range(60):
		await physics_frame
	initial_x = vehicle.global_position.x
	Input.action_press("steer_right")
	Input.action_press("throttle")
	for _frame in range(60):
		await physics_frame
	Input.action_release("steer_right")
	Input.action_release("throttle")
	if vehicle.global_position.x >= initial_x:
		_fail("D did not move the sedan right while driving.")
		return
	for _frame in range(60):
		await physics_frame

	Input.action_press("throttle")
	for _frame in range(240):
		await physics_frame
	Input.action_release("throttle")
	var forward_speed_before_braking := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	if forward_speed_before_braking < 5.0:
		_fail("The sedan acceleration is still too weak under throttle.")
		return
	for _frame in range(20):
		await physics_frame
	if vehicle.brake < tuning.engine_braking_force:
		_fail("Engine braking was not applied after releasing the throttle.")
		return

	Input.action_press("brake")
	for _frame in range(36):
		await physics_frame
	Input.action_release("brake")
	if vehicle.linear_velocity.dot(vehicle.global_basis.z) >= forward_speed_before_braking:
		_fail("The service brake did not reduce speed.")
		return

	for _shift in range(3):
		await _tap_action("shift_down")
	for _frame in range(60):
		await physics_frame
	if vehicle.linear_velocity.length() > 0.8:
		_fail("Park did not hold the vehicle at rest.")
		return

	await _tap_action("shift_up")
	for _frame in range(180):
		await physics_frame
	var reverse_creep_speed := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	if reverse_creep_speed > -0.3:
		_fail("Reverse did not provide automatic creep.")
		return

	Input.action_press("throttle")
	for _frame in range(150):
		await physics_frame
	Input.action_release("throttle")
	var reverse_speed_before_handbrake := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	if reverse_speed_before_handbrake > -1.0:
		_fail("Reverse throttle did not propel the sedan.")
		return
	Input.action_press("handbrake")
	for _frame in range(36):
		await physics_frame
	Input.action_release("handbrake")
	if absf(vehicle.linear_velocity.dot(vehicle.global_basis.z)) >= absf(reverse_speed_before_handbrake):
		_fail("Handbrake did not slow the sedan.")
		return

	await _tap_action("shift_up")
	var neutral_speed := vehicle.linear_velocity.length()
	for _frame in range(60):
		await physics_frame
	if absf(vehicle.engine_force) > 0.01 or absf(vehicle.brake) > 0.01:
		_fail("Neutral should not apply engine or parking brake force.")
		return
	if vehicle.linear_velocity.length() > neutral_speed + 0.2:
		_fail("Neutral unexpectedly applied drive force.")
		return

	await _tap_action("shift_up")
	for _frame in range(150):
		await physics_frame
	if vehicle.linear_velocity.dot(vehicle.global_basis.z) < 0.2:
		_fail("Drive did not provide automatic creep.")
		return

	for _camera in range(2):
		await _tap_action("change_camera")
	if int(prototype.get("camera_index")) != 2:
		_fail("Camera cycling did not reach the top-down view.")
		return
	var camera_yaw_before := float(prototype.get("camera_yaw"))
	Input.action_press("look_right")
	for _frame in range(12):
		await process_frame
	Input.action_release("look_right")
	if float(prototype.get("camera_yaw")) == camera_yaw_before:
		_fail("The top-down camera did not respond to right-stick look input.")
		return
	camera_yaw_before = float(prototype.get("camera_yaw"))
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var mouse_motion := InputEventMouseMotion.new()
		mouse_motion.relative = Vector2(12.0, -6.0)
		prototype.call("_input", mouse_motion)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if float(prototype.get("camera_yaw")) == camera_yaw_before:
			_fail("Captured mouse movement did not rotate the camera.")
			return

	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(5.0, 4.0, 0.2)
	wall_collision.shape = wall_shape
	wall.position = Vector3(0.0, 1.0, -12.0)
	wall.add_child(wall_collision)
	prototype.add_child(wall)
	await physics_frame
	var safe_camera_position: Vector3 = prototype.call(
		"_resolve_camera_collision",
		Vector3(0.0, 1.0, -8.0),
		Vector3(0.0, 1.0, -16.0)
	)
	if safe_camera_position.z <= -11.9:
		_fail("The camera collision sweep did not stop before the wall.")
		return

	print("Smoke test passed: Jolt, gears, Ackermann steering, D/R creep, throttle, brakes, camera look, and collision.")
	quit(0)


func _tap_action(action_name: String) -> void:
	Input.action_press(action_name)
	await process_frame
	Input.action_release(action_name)
	await process_frame


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
