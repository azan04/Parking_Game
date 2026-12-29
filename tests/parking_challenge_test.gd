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
	var home_screen := prototype.get_node_or_null("HUD/HomeScreen") as Control
	if home_screen == null or not home_screen.visible or not paused:
		_fail("The game did not open on its paused startup screen.")
		return
	var home_start := prototype.find_child("StartGameButton", true, false) as Button
	if home_start == null:
		_fail("The startup screen does not have a Start Game button.")
		return
	prototype.set("completed_challenges", {})
	prototype.call("_update_map_progress_ui")
	home_start.pressed.emit()

	if prototype.get_node_or_null("TestGround") != null:
		_fail("The old open test ground is still present.")
		return
	var map_one := prototype.get_node_or_null("Map1") as Node3D
	var map_two := prototype.get_node_or_null("Map2") as Node3D
	if map_one == null or map_two == null or prototype.get_node_or_null("Map6") == null:
		_fail("The six separate parking maps are missing.")
		return
	if not map_one.visible or map_two.visible:
		_fail("Map 1 should be active while Map 2 remains separate and inactive.")
		return
	var map_one_ground := map_one.get_node("Map1Ground") as StaticBody3D
	var map_two_ground := map_two.get_node("Map1Ground") as StaticBody3D
	if map_one_ground.collision_layer == 0 or map_two_ground.collision_layer != 0:
		_fail("Inactive map collision was not disabled.")
		return
	var ramp_count := prototype.get_tree().get_nodes_in_group("garage_access_ramps").size()
	var pillar_count := prototype.get_tree().get_nodes_in_group("garage_support_pillars").size()
	if ramp_count != 6 or pillar_count < 24:
		_fail("The separate maps are missing their parking garage geometry.")
		return

	for action_name in ["restart_challenge", "next_challenge", "continue_map", "free_roam", "challenge_forward", "challenge_reverse", "challenge_parallel"]:
		if not InputMap.has_action(action_name):
			_fail("Missing challenge input action: " + action_name)
			return
	var buttons := prototype.get_node_or_null("HUD/ChallengeButtons") as HBoxContainer
	if buttons == null or buttons.get_child_count() != 3:
		_fail("Restart, free-roam, and level progression HUD buttons are missing.")
		return
	var map_button := buttons.get_child(2) as Button
	if not map_button.disabled or int(prototype.get("current_map_index")) != 0:
		_fail("Next level should be locked before the current level is completed.")
		return
	prototype.call("_continue_to_next_level")
	if int(prototype.get("current_map_index")) != 0:
		_fail("The next level became accessible before the first level was completed.")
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
	if map_button.disabled:
		_fail("Continuing to Level 2 did not unlock after Level 1 was completed.")
		return
	var completion_overlay := prototype.get_node_or_null("HUD/LevelComplete") as Control
	var continue_button := prototype.find_child("ContinueButton", true, false) as Button
	var retry_button := prototype.find_child("RetryButton", true, false) as Button
	var quit_button := prototype.find_child("QuitButton", true, false) as Button
	if completion_overlay == null or not completion_overlay.visible or not paused:
		_fail("Successful parking did not display the paused level-complete popup.")
		return
	if continue_button == null or retry_button == null or quit_button == null:
		_fail("The completion popup is missing Continue, Retry, or Quit.")
		return
	var completion_message := prototype.find_child("LevelCompleteMessage", true, false) as Label
	if completion_message == null or not completion_message.text.contains("LEVEL 1 COMPLETE"):
		_fail("The completion popup does not identify the completed level.")
		return

	var saved_progress := ConfigFile.new()
	if saved_progress.load("user://parking_progress.cfg") != OK or not bool(saved_progress.get_value("parking", "completed", {}).get("0", false)):
		_fail("Challenge completion was not saved.")
		return

	retry_button.pressed.emit()
	if paused or completion_overlay.visible or bool(prototype.get("challenge_completed")):
		_fail("Retry did not restart the current level.")
		return
	vehicle.global_position = Vector3(-10.0, 1.0, -13.0)
	vehicle.global_rotation = Vector3.ZERO
	vehicle.linear_velocity = Vector3.ZERO
	vehicle.angular_velocity = Vector3.ZERO
	prototype.call("_check_parking_success")
	if not bool(prototype.get("challenge_completed")) or not completion_overlay.visible:
		_fail("Retry did not allow the level to be completed again.")
		return
	continue_button.pressed.emit()
	if int(prototype.get("current_map_index")) != 1 or int(prototype.get("challenge_index")) != 1:
		_fail("Continue did not load Level 2 after Level 1 completion.")
		return
	if map_one.visible or not map_two.visible or map_two_ground.collision_layer == 0:
		_fail("Level 2 did not activate its own map.")
		return

	var challenge_list: Array = prototype.get("challenges")
	for challenge_index in range(1, challenge_list.size()):
		var challenge: Dictionary = challenge_list[challenge_index]
		var target_center: Vector3 = challenge["center"]
		if int(prototype.get("current_map_index")) != challenge_index:
			_fail("Level progression skipped or repeated a map.")
			return
		if map_one.visible or not (prototype.get_node("Map%d" % (challenge_index + 1)) as Node3D).visible:
			_fail("Level %d is not using its own active map." % (challenge_index + 1))
			return
		vehicle.global_position = target_center + Vector3(0.0, 1.0, 0.0)
		vehicle.global_rotation = Vector3(0.0, float(challenge["yaw"]), 0.0)
		vehicle.linear_velocity = Vector3.ZERO
		vehicle.angular_velocity = Vector3.ZERO
		prototype.set("gear_index", 0)
		prototype.call("_check_parking_success")
		if not bool(prototype.get("challenge_completed")):
			_fail("A correctly parked vehicle was not accepted for challenge %d." % challenge_index)
			return
		if not completion_overlay.visible or not paused:
			_fail("Level %d completion did not show the GUI popup." % (challenge_index + 1))
			return
		if challenge_index < challenge_list.size() - 1:
			continue_button.pressed.emit()
			if int(prototype.get("current_map_index")) != challenge_index + 1 or paused:
				_fail("Continue did not unlock the next level.")
				return
		else:
			continue_button.pressed.emit()
			if not bool(prototype.get("home_overlay").visible) or not paused:
				_fail("Continue after the final level did not return to the startup screen.")
				return
	saved_progress = ConfigFile.new()
	if saved_progress.load("user://parking_progress.cfg") != OK:
		_fail("Level progress could not be reloaded.")
		return
	var saved_completions: Dictionary = saved_progress.get_value("parking", "completed", {})
	for challenge_index in range(challenge_list.size()):
		if not bool(saved_completions.get(str(challenge_index), false)):
			_fail("Level %d completion was not saved." % (challenge_index + 1))
			return
	prototype.call("_on_vehicle_body_entered", vehicle)
	if not bool(prototype.get_node("CollisionLocation").visible):
		_fail("The collision location marker was not shown.")
		return
	prototype.call("_clear_collision_feedback")
	if bool(prototype.get_node("CollisionLocation").visible):
		_fail("The collision marker did not clear.")
		return

	prototype.call("_start_game")
	prototype.call("_enter_free_roam")
	if bool(prototype.get("challenge_active")):
		_fail("Free-roam did not disable challenge checks.")
		return

	_restore_progress()
	print("Level flow test passed: startup screen, separate maps, locked progression, completion popup, continue, retry, quit control, saved progress, and free-roam.")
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
