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
	for _frame in range(120):
		await physics_frame

	for _shift in range(3):
		await _tap_action("shift_up")
	if int(prototype.get("gear_index")) != 3:
		_fail("Shift-up did not reach Drive.")
		return

	Input.action_press("steer_left")
	for _frame in range(24):
		await physics_frame
	Input.action_release("steer_left")
	var front_left := prototype.get("front_left") as VehicleWheel3D
	var front_right := prototype.get("front_right") as VehicleWheel3D
	if front_left.steering >= front_right.steering or absf(front_left.steering) <= absf(front_right.steering):
		_fail("Left steering did not apply Ackermann inner/outer wheel angles.")
		return
	for _frame in range(60):
		await physics_frame

	Input.action_press("throttle")
	for _frame in range(240):
		await physics_frame
	Input.action_release("throttle")
	var vehicle := prototype.get_node("Sedan") as VehicleBody3D
	var forward_speed_before_braking := vehicle.linear_velocity.dot(vehicle.global_basis.z)
	if forward_speed_before_braking < 1.0:
		_fail("The sedan did not move under throttle.")
		return
	await physics_frame
	if vehicle.brake < float(prototype.get("engine_braking_force")):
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

	print("Smoke test passed: Jolt, gears, Ackermann steering, D/R creep, throttle, brakes, and cameras.")
	quit(0)


func _tap_action(action_name: String) -> void:
	Input.action_press(action_name)
	await process_frame
	Input.action_release(action_name)
	await process_frame


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
