extends SceneTree

var progress_path: String = ""
var progress_existed: bool = false
var progress_backup := PackedByteArray()
var prototype: Node3D


func _initialize() -> void:
	call_deferred("_run_parking_test")


func _run_parking_test() -> void:
	progress_path = ProjectSettings.globalize_path("user://parking_progress.cfg")
	progress_existed = FileAccess.file_exists(progress_path)
	if progress_existed:
		progress_backup = FileAccess.get_file_as_bytes(progress_path)

	var packed_scene := load("res://main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the main scene.")
		return
	prototype = packed_scene.instantiate() as Node3D
	root.add_child(prototype)
	await physics_frame

	if prototype.get_node_or_null("TestGround") != null:
		_fail("The old open test ground is still present.")
		return
	if prototype.get_node_or_null("UpperLevelSlab") == null:
		_fail("The garage upper level is missing.")
		return
	var ramp_count := prototype.get_tree().get_nodes_in_group("garage_access_ramps").size()
	var pillar_count := prototype.get_tree().get_nodes_in_group("garage_support_pillars").size()
	if ramp_count != 2 or pillar_count < 4:
		_fail("The multi-storey garage is missing ramps or support pillars.")
		return

	for action_name in ["restart_challenge", "next_challenge", "free_roam", "challenge_forward", "challenge_reverse", "challenge_parallel"]:
		if not InputMap.has_action(action_name):
			_fail("Missing challenge input action: " + action_name)
			return
	var buttons := prototype.get_node_or_null("HUD/ChallengeButtons") as HBoxContainer
	if buttons == null or buttons.get_child_count() != 6:
		_fail("Challenge and free-roam HUD buttons are missing.")
		return

	prototype.call("_start_challenge", 0)
	if not bool(prototype.get("challenge_active")) or int(prototype.get("challenge_index")) != 0:
		_fail("The forward parking challenge did not start.")
		return
	var vehicle := prototype.get_node("Sedan") as VehicleBody3D
	vehicle.global_position = Vector3(-10.0, 1.0, -13.0)
	vehicle.global_rotation = Vector3.ZERO
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO

	prototype.set("gear_index", 1)
	prototype.call("_check_parking_success")
	if bool(prototype.get("challenge_completed")):
		_fail("Parking in Reverse was incorrectly accepted.")
		return
	prototype.set("gear_index", 0)
	vehicle.global_position.x = -12.4
	prototype.call("_check_parking_success")
	if bool(prototype.get("challenge_completed")):
		_fail("A car outside the bay was incorrectly accepted.")
		return
	vehicle.global_position = Vector3(-10.0, 1.0, -13.0)
	vehicle.global_rotation.y = 0.3
	prototype.call("_check_parking_success")
	if bool(prototype.get("challenge_completed")):
		_fail("A misaligned car was incorrectly accepted.")
		return
	vehicle.global_rotation = Vector3.ZERO
	vehicle.linear_velocity = Vector3(1.0, 0.0, 0.0)
	prototype.call("_check_parking_success")
	if bool(prototype.get("challenge_completed")):
		_fail("A moving car was incorrectly accepted.")
		return
	vehicle.linear_velocity = Vector3.ZERO
	prototype.call("_check_parking_success")
	if not bool(prototype.get("challenge_completed")):
		_fail("A stopped, aligned car in P was not accepted.")
		return

	var saved_progress := ConfigFile.new()
	if saved_progress.load("user://parking_progress.cfg") != OK or not bool(saved_progress.get_value("parking", "completed", {}).get("0", false)):
		_fail("Challenge completion was not saved.")
		return
	var challenge_list: Array = prototype.get("challenges")
	for challenge_index in [1, 2]:
		prototype.call("_start_challenge", challenge_index)
		var challenge: Dictionary = challenge_list[challenge_index]
		var target_center: Vector3 = challenge["center"]
		vehicle.global_position = target_center + Vector3(0.0, 1.0, 0.0)
		vehicle.global_rotation = Vector3(0.0, float(challenge["yaw"]), 0.0)
		vehicle.linear_velocity = Vector3.ZERO
		vehicle.angular_velocity = Vector3.ZERO
		prototype.set("gear_index", 0)
		prototype.call("_check_parking_success")
		if not bool(prototype.get("challenge_completed")):
			_fail("A correctly parked vehicle was not accepted for challenge %d." % challenge_index)
			return
	saved_progress = ConfigFile.new()
	if saved_progress.load("user://parking_progress.cfg") != OK:
		_fail("Challenge progress could not be reloaded.")
		return
	var saved_completions: Dictionary = saved_progress.get_value("parking", "completed", {})
	if not bool(saved_completions.get("1", false)) or not bool(saved_completions.get("2", false)):
		_fail("Reverse or parallel completion was not saved.")
		return
	var obstacle := StaticBody3D.new()
	obstacle.name = "CollisionTestObstacle"
	root.add_child(obstacle)
	obstacle.global_position = Vector3(2.0, 0.0, 3.0)
	prototype.call("_on_vehicle_body_entered", obstacle)
	if not bool(prototype.get_node("CollisionLocation").visible):
		_fail("The collision location marker was not shown.")
		return
	prototype.call("_clear_collision_feedback")
	if bool(prototype.get_node("CollisionLocation").visible):
		_fail("The collision marker did not clear.")
		return

	prototype.call("_start_challenge", 0)
	prototype.call("_next_challenge")
	if int(prototype.get("challenge_index")) != 1:
		_fail("Next did not advance to the reverse challenge.")
		return
	prototype.call("_enter_free_roam")
	if bool(prototype.get("challenge_active")):
		_fail("Free-roam did not disable challenge checks.")
		return

	_restore_progress()
	print("Parking challenge test passed: garage geometry, controls, success rules, saved progress, collision marker, next challenge, and free-roam.")
	quit(0)


func _restore_progress() -> void:
	if progress_existed:
		var backup_file := FileAccess.open(progress_path, FileAccess.WRITE)
		if backup_file == null:
			push_error("Could not restore the previous parking progress file.")
			return
		backup_file.store_buffer(progress_backup)
		backup_file.close()
	else:
		DirAccess.remove_absolute(progress_path)


func _fail(message: String) -> void:
	_restore_progress()
	push_error(message)
	quit(1)
