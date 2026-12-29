extends SceneTree

var settings_path: String = ""
var settings_existed: bool = false
var settings_backup := PackedByteArray()
var prototype: Node3D
var original_steer_bindings: Array[InputEvent] = []


func _initialize() -> void:
	call_deferred("_run_hud_test")


func _run_hud_test() -> void:
	settings_path = ProjectSettings.globalize_path("user://parking_settings.cfg")
	settings_existed = FileAccess.file_exists(settings_path)
	if settings_existed:
		settings_backup = FileAccess.get_file_as_bytes(settings_path)

	var packed_scene := load("res://main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the main scene.")
		return
	prototype = packed_scene.instantiate() as Node3D
	root.add_child(prototype)
	await physics_frame
	prototype.call("_start_game")
	original_steer_bindings.assign(InputMap.action_get_events("steer_left"))

	var viewports: Array = prototype.get("auxiliary_viewports")
	var tuning := prototype.get("tuning") as VehicleTuning
	if viewports.size() != 3 or tuning == null:
		_fail("Three auxiliary camera viewports or vehicle tuning are missing.")
		return
	for viewport in viewports:
		if viewport.size != tuning.mirror_viewport_size:
			_fail("A mirror or reverse camera viewport is not using the configured low resolution.")
			return
		if viewport.msaa_3d != Viewport.MSAA_DISABLED:
			_fail("Low-resolution mirror/reverse viewports should not enable MSAA.")
			return
	var aux_cameras: Array = prototype.get("auxiliary_cameras")
	if (aux_cameras[0] as Camera3D).far > 200.0:
		_fail("Auxiliary camera far clip plane was not reduced.")
		return
	if prototype.get_node_or_null("HUD/LeftMirror") == null or prototype.get_node_or_null("HUD/RightMirror") == null:
		_fail("The side mirror feeds are missing from the HUD.")
		return
	var reverse_view := prototype.get_node("HUD/ReverseCamera") as TextureRect
	if reverse_view.visible:
		_fail("The reverse camera should be hidden outside Reverse.")
		return
	prototype.set("gear_index", 1)
	prototype.call("_update_auxiliary_cameras")
	prototype.call("_update_auxiliary_viewports", tuning.mirror_refresh_interval_s)
	if not reverse_view.visible:
		_fail("The reverse camera did not activate in Reverse.")
		return
	if (viewports[2] as SubViewport).render_target_update_mode != SubViewport.UPDATE_ONCE:
		_fail("The reverse camera viewport was not scheduled to render in Reverse.")
		return
	var active_renders := 0
	for viewport in viewports:
		if (viewport as SubViewport).render_target_update_mode == SubViewport.UPDATE_ONCE:
			active_renders += 1
	if active_renders != 1:
		_fail("Auxiliary viewports should render staggered (1 per tick), not all on the same frame.")
		return

	var pause_menu := prototype.find_child("PauseMenu", true, false) as Control
	var settings_menu := prototype.find_child("SettingsMenu", true, false) as Control
	if pause_menu == null or settings_menu == null:
		_fail("Pause or settings menus are missing.")
		return
	var rebind_buttons: Dictionary = prototype.get("rebind_buttons")
	if rebind_buttons.size() < 20:
		_fail("Not all game and camera actions are available for rebinding.")
		return
	for action_name in ["ui_accept", "ui_up", "ui_down", "ui_left", "ui_right"]:
		if not InputMap.has_action(action_name) or InputMap.action_get_events(action_name).is_empty():
			_fail("Controller menu navigation is missing the %s input action." % action_name)
			return
	prototype.call("_toggle_pause_menu")
	if not paused or not pause_menu.visible:
		_fail("The pause menu did not pause the game.")
		return
	prototype.call("_open_settings_menu")
	if not settings_menu.visible:
		_fail("The settings menu did not open from the pause menu.")
		return
	prototype.call("_close_settings_menu")
	prototype.call("_resume_game")
	if paused or pause_menu.visible:
		_fail("Resuming did not close the menus and unpause the game.")
		return

	var vehicle := prototype.get_node("Sedan") as VehicleBody3D
	var obstacle := StaticBody3D.new()
	obstacle.name = "ProximityTestObstacle"
	var obstacle_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.28
	obstacle_shape.shape = sphere
	obstacle_shape.position.y = 0.28
	obstacle.add_child(obstacle_shape)
	prototype.add_child(obstacle)
	var rear_probe := vehicle.to_global(Vector3(0.0, 0.0, -2.75))
	obstacle.global_position = Vector3(rear_probe.x, 0.0, rear_probe.z)
	await physics_frame
	prototype.call("_update_proximity_assistance", 1.0)
	if float(prototype.get("proximity_distance_m")) < 0.0:
		_fail("The reverse parking sensor did not detect a nearby ground-level obstacle.")
		return
	var beep_player := prototype.get_node("ProximityBeep") as AudioStreamPlayer
	if not beep_player.playing:
		_fail("A close obstacle did not trigger the proximity beep.")
		return

	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_K
	prototype.call("_apply_rebind", "steer_left", key_event)
	var current_bindings := InputMap.action_get_events("steer_left")
	var has_rebound_key := false
	var preserved_joypad := false
	for binding in current_bindings:
		if binding is InputEventKey and (binding as InputEventKey).physical_keycode == KEY_K:
			has_rebound_key = true
		elif binding is InputEventJoypadMotion:
			preserved_joypad = true
	if not has_rebound_key or not preserved_joypad:
		_fail("Control rebinding did not replace only the keyboard binding while preserving the controller axis.")
		return
	var saved_settings := ConfigFile.new()
	if saved_settings.load("user://parking_settings.cfg") != OK:
		_fail("Control rebinding was not saved.")
		return
	var saved_overrides: Dictionary = saved_settings.get_value("controls", "overrides", {})
	if not saved_overrides.has("steer_left"):
		_fail("The saved settings do not contain the rebound action.")
		return

	var axis_event := InputEventJoypadMotion.new()
	axis_event.axis = JOY_AXIS_LEFT_X
	axis_event.axis_value = -0.85
	axis_event.device = 2
	var decoded_axis := prototype.call(
		"_deserialize_input_event",
		prototype.call("_serialize_input_event", axis_event)
	) as InputEventJoypadMotion
	if decoded_axis == null or decoded_axis.axis != JOY_AXIS_LEFT_X or decoded_axis.axis_value != -1.0 or decoded_axis.device != -1:
		_fail("Controller axis bindings did not normalize device/axis_value during serialization.")
		return
	var mouse_event := InputEventMouseButton.new()
	mouse_event.button_index = MOUSE_BUTTON_RIGHT
	var decoded_mouse := prototype.call(
		"_deserialize_input_event",
		prototype.call("_serialize_input_event", mouse_event)
	) as InputEventMouseButton
	if decoded_mouse == null or decoded_mouse.button_index != MOUSE_BUTTON_RIGHT:
		_fail("Mouse-button bindings did not survive serialization.")
		return
	var joy_button := InputEventJoypadButton.new()
	joy_button.button_index = JOY_BUTTON_A
	var decoded_button := prototype.call(
		"_deserialize_input_event",
		prototype.call("_serialize_input_event", joy_button)
	) as InputEventJoypadButton
	if decoded_button == null or decoded_button.button_index != JOY_BUTTON_A:
		_fail("Controller-button bindings did not survive serialization.")
		return

	_restore_state()
	print("HUD systems test passed: low-resolution views, reverse camera, menus, parking sensors, audio alert, and persistent rebinding.")
	beep_player.stop()
	await create_timer(0.25).timeout
	prototype.free()
	await process_frame
	quit(0)


func _restore_state() -> void:
	InputMap.action_erase_events("steer_left")
	for event in original_steer_bindings:
		InputMap.action_add_event("steer_left", event)
	if settings_existed:
		var backup_file := FileAccess.open(settings_path, FileAccess.WRITE)
		if backup_file == null:
			push_error("Could not restore the previous settings file.")
			return
		backup_file.store_buffer(settings_backup)
		backup_file.close()
	else:
		DirAccess.remove_absolute(settings_path)


func _fail(message: String) -> void:
	_restore_state()
	if prototype != null and is_instance_valid(prototype):
		var beep_player := prototype.get_node_or_null("ProximityBeep") as AudioStreamPlayer
		if beep_player != null:
			beep_player.stop()
		prototype.free()
	push_error(message)
	quit(1)
