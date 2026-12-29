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
	var map_roots: Array = prototype.get("map_roots")
	if map_roots.size() != 2:
		_fail("Expected 2 shared garage layouts (LowerGarage and UpperGarage).")
		return
	var lower_garage := map_roots[0] as Node3D
	var upper_garage := map_roots[1] as Node3D
	if lower_garage.get_parent() == null or upper_garage.get_parent() != null:
		_fail("Only the active garage layout should be attached to the scene tree.")
		return
	var map_one_ground := lower_garage.get_node("Map1Ground") as StaticBody3D
	var upper_slab := upper_garage.get_node("UpperLevelSlab") as StaticBody3D
	var slab_top_y := upper_slab.position.y + 0.225
	var slab_front_z := upper_slab.position.z - 7.0
	var slab_back_z := upper_slab.position.z + 7.0
	var upper_kerb := upper_garage.get_node("UpperLevelKerb") as StaticBody3D
	if absf((upper_kerb.position.y - 0.11) - slab_top_y) > 0.01 or absf((upper_kerb.position.z + 0.125) - slab_back_z) > 0.01:
		_fail("UpperLevelKerb is not flush with UpperLevelSlab.")
		return
	var side_wall_count := 0
	var has_right_side_wall := false
	for child in upper_garage.get_children():
		if not (child is StaticBody3D):
			continue
		var body := child as StaticBody3D
		var shape := body.find_children("*", "CollisionShape3D", false, false)[0].shape as BoxShape3D
		if body.is_in_group("garage_access_ramps"):
			var ramp_half_h: float = shape.size.y * 0.5
			var ramp_half_l: float = shape.size.z * 0.5
			var bottom_top_edge: Vector3 = body.transform * Vector3(0.0, ramp_half_h, -ramp_half_l)
			var upper_top_edge: Vector3 = body.transform * Vector3(0.0, ramp_half_h, ramp_half_l)
			if absf(bottom_top_edge.y) > 0.01:
				_fail("AccessRamp bottom top surface is not flush with ground.")
				return
			if absf(upper_top_edge.y - slab_top_y) > 0.01 or absf(upper_top_edge.z - slab_front_z) > 0.01:
				_fail("AccessRamp upper top surface is not flush with UpperLevelSlab.")
				return
		elif absf(shape.size.x - 0.3) < 0.01 and absf(shape.size.z - 14.0) < 0.01 and absf(body.position.z - 24.5) < 0.01:
			side_wall_count += 1
			if body.position.x > 26.0:
				has_right_side_wall = true
		elif absf(shape.size.z - 0.3) < 0.01 and absf(body.position.z - 17.4) < 0.01 and body.position.x > 20.0:
			var wall_left_x: float = body.position.x - shape.size.x * 0.5
			if wall_left_x < 24.75:
				_fail("UpperLevelFrontWall overlaps Ramp 2.")
				return
	if side_wall_count != 2 or not has_right_side_wall:
		_fail("UpperLevelSideWall is missing on the +X side.")
		return
	var pillar_count := prototype.get_tree().get_nodes_in_group("garage_support_pillars").size()
	if pillar_count < 8:
		_fail("The active garage layout is missing its support pillars.")
		return
	var box_cache: Dictionary = prototype.get("box_mesh_cache")
	var mat_cache: Dictionary = prototype.get("material_cache")
	if box_cache.is_empty() or mat_cache.is_empty():
		_fail("Shared mesh/material caches were not populated.")
		return
	var parked_kerb_overlap := false
	for child in lower_garage.get_children():
		if child is StaticBody3D and (child as Node3D).position.z < -20.0 and (child as Node3D).position.x < -15.0:
			if absf((child as Node3D).position.x - (-18.0)) < 1.1:
				parked_kerb_overlap = true
	if parked_kerb_overlap:
		_fail("A parked car overlaps AisleKerb on LowerGarage.")
		return

	var challenge_list_check: Array = prototype.get("challenges")
	for parallel_idx in [2, 5]:
		var p_challenge: Dictionary = challenge_list_check[parallel_idx]
		var lateral_offset := absf((p_challenge["spawn"] as Vector3).z - (p_challenge["center"] as Vector3).z)
		if lateral_offset < 2.5:
			_fail("Parallel park level %d does not have a real lateral offset at spawn." % (parallel_idx + 1))
			return
	for upper_idx in [3, 4]:
		var u_challenge: Dictionary = challenge_list_check[upper_idx]
		var u_spawn := u_challenge["spawn"] as Vector3
		var u_center := u_challenge["center"] as Vector3
		var u_half_depth := float(u_challenge["depth"]) * 0.5
		if absf(u_spawn.z - u_center.z) <= u_half_depth + 2.22:
			_fail("Upper-level level %d spawns overlapping or too close to its bay." % (upper_idx + 1))
			return

	for action_name in ["restart_challenge", "next_challenge", "free_roam", "challenge_forward", "challenge_reverse", "challenge_parallel"]:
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
	if lower_garage.get_parent() == null or upper_garage.get_parent() != null:
		_fail("Level 2 should remain on LowerGarage with UpperGarage detached.")
		return

	prototype.call("_select_map_challenge", 0)
	if int(prototype.get("current_map_index")) != 0:
		_fail("Shortcut 1 did not switch back to unlocked Level 1.")
		return
	prototype.call("_select_map_challenge", 1)
	if int(prototype.get("current_map_index")) != 1:
		_fail("Shortcut 2 did not switch back to unlocked Level 2.")
		return

	var challenge_list: Array = prototype.get("challenges")
	for challenge_index in range(1, challenge_list.size()):
		var challenge: Dictionary = challenge_list[challenge_index]
		var target_center: Vector3 = challenge["center"]
		if int(prototype.get("current_map_index")) != challenge_index:
			_fail("Level progression skipped or repeated a map.")
			return
		var expected_layout: Node3D = lower_garage if challenge_index < 3 else upper_garage
		var inactive_layout: Node3D = upper_garage if challenge_index < 3 else lower_garage
		if expected_layout.get_parent() == null or inactive_layout.get_parent() != null:
			_fail("Level %d is not using the expected active garage layout." % (challenge_index + 1))
			return
		if challenge_index >= 3 and prototype.get_tree().get_nodes_in_group("garage_access_ramps").size() != 2:
			_fail("UpperGarage should provide 2 active access ramps.")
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
	prototype.call("_start_game")
	prototype.call("_on_vehicle_body_entered", vehicle)
	if bool(prototype.get_node("CollisionLocation").visible):
		_fail("Self-collision should not trigger the collision marker.")
		return
	prototype.call("_on_vehicle_body_entered", map_one_ground)
	if bool(prototype.get_node("CollisionLocation").visible):
		_fail("Ground contact should not trigger the collision marker.")
		return
	var test_wall := StaticBody3D.new()
	test_wall.name = "TestImpactWall"
	var test_wall_collision := CollisionShape3D.new()
	var test_wall_shape := BoxShape3D.new()
	test_wall_shape.size = Vector3(20.0, 4.0, 0.5)
	test_wall_collision.shape = test_wall_shape
	test_wall.add_child(test_wall_collision)
	test_wall.position = Vector3(0.0, 1.0, -20.0)
	prototype.add_child(test_wall)
	vehicle.global_position = Vector3(4.0, 1.0, -17.3)
	vehicle.global_rotation = Vector3.ZERO
	vehicle.linear_velocity = Vector3(0.0, 0.0, -5.0)
	vehicle.angular_velocity = Vector3.ZERO
	for _frame in range(10):
		await physics_frame
		if bool(prototype.get_node("CollisionLocation").visible):
			break
	if not bool(prototype.get_node("CollisionLocation").visible):
		_fail("A real wall impact did not show the collision location marker.")
		return
	var impact_pos: Vector3 = (prototype.get_node("CollisionLocation") as MeshInstance3D).global_position
	if absf(impact_pos.x - 4.0) > 1.5 or absf(impact_pos.z - (-19.75)) > 0.6:
		_fail("Collision marker did not appear at the actual wall contact position: %s" % str(impact_pos))
		return
	test_wall.queue_free()
	prototype.call("_clear_collision_feedback")
	if bool(prototype.get_node("CollisionLocation").visible):
		_fail("The collision marker did not clear.")
		return

	prototype.call("_enter_free_roam")
	if bool(prototype.get("challenge_active")):
		_fail("Free-roam did not disable challenge checks.")
		return
	if upper_garage.get_parent() == null or prototype.get_tree().get_nodes_in_group("garage_access_ramps").size() != 2:
		_fail("Free-roam did not activate the ramp-equipped garage layout.")
		return
	for highlight in prototype.get("bay_highlights"):
		if (highlight as MeshInstance3D).visible:
			_fail("Free-roam left an active bay highlight visible.")
			return

	# Verify saved progress at Level 2 is preserved on launch and reachable from Home Continue button.
	var resume_progress := ConfigFile.new()
	resume_progress.set_value("parking", "challenge_index", 1)
	resume_progress.set_value("parking", "current_map_index", 1)
	resume_progress.set_value("parking", "completed", {"0": true})
	if resume_progress.save("user://parking_progress.cfg") != OK:
		_fail("Could not write test progress for launch resume verification.")
		return
	prototype.free()
	prototype = null
	await process_frame
	var reloaded := packed_scene.instantiate() as Node3D
	root.add_child(reloaded)
	await physics_frame
	if int(reloaded.get("current_map_index")) != 1:
		reloaded.free()
		_fail("Saved current_map_index was overwritten on launch.")
		return
	var home_continue := reloaded.find_child("HomeContinueButton", true, false) as Button
	if home_continue == null or not home_continue.visible or home_continue.disabled:
		reloaded.free()
		_fail("Home Continue button is missing or disabled when saved progress exists.")
		return
	home_continue.pressed.emit()
	if int(reloaded.get("current_map_index")) != 1 or paused:
		reloaded.free()
		_fail("Home Continue button did not resume at the saved level.")
		return
	reloaded.free()
	await process_frame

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
