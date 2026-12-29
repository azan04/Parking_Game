extends SceneTree


func _initialize() -> void:
	call_deferred("_run_visuals_test")


func _run_visuals_test() -> void:
	var packed_scene := load("res://main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Could not load the main scene.")
		return
	var prototype := packed_scene.instantiate() as Node3D
	root.add_child(prototype)
	await physics_frame

	var sedan_visual := prototype.get_node_or_null("Sedan/SedanVisual") as Node3D
	if sedan_visual == null:
		_fail("The player sedan model was not added.")
		return
	if not is_equal_approx(absf(sedan_visual.rotation.y), PI) or not is_equal_approx(sedan_visual.position.z, float(prototype.get("sedan_model_center_z_offset_m"))):
		_fail("The imported sedan transform is not aligned to the game's forward direction.")
		return
	var visible_player_meshes := 0
	var imported_wheel_mesh := sedan_visual.find_child("wheels_M_Wheel_0", true, false) as MeshInstance3D
	for mesh_node in sedan_visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		var mesh_name := mesh.name.to_lower()
		if mesh_name.contains("ground") and mesh.visible:
			_fail("The sedan model's ground mesh should be hidden.")
			return
		if mesh.visible:
			visible_player_meshes += 1
	if visible_player_meshes == 0:
		_fail("The player sedan has no visible imported body meshes.")
		return
	if imported_wheel_mesh == null or not imported_wheel_mesh.visible:
		_fail("The player sedan must show the imported tire and wheel mesh.")
		return
	var physics_wheels: Array = prototype.get("wheels")
	if physics_wheels.size() != 4:
		_fail("The imported wheels must retain all four physics wheel nodes.")
		return
	for physics_wheel in physics_wheels:
		if (physics_wheel as VehicleWheel3D).find_child("PlaceholderTire", false, false) != null:
			_fail("Procedural cylinder tires should not be used with the imported sedan.")
			return
	var map_roots: Array = prototype.get("map_roots")
	if map_roots.size() != 2:
		_fail("Both garage layouts should be built.")
		return
	var current_map_index := int(prototype.get("current_map_index"))
	var active_layout_index := 0 if current_map_index < 3 else 1
	var parked_car := (map_roots[0] as Node3D).find_child("ParkedPlaceholderCar", true, false) as StaticBody3D
	if parked_car == null or parked_car.get_node_or_null("SedanVisual") == null:
		_fail("The imported sedan model was not added to the parked cars.")
		return

	var asphalt_mesh := (map_roots[0] as Node3D).get_node("Map1Ground/PlaceholderMesh") as MeshInstance3D
	var asphalt_material := asphalt_mesh.material_override as StandardMaterial3D
	if asphalt_material == null or asphalt_material.albedo_texture == null or asphalt_material.normal_texture == null or asphalt_material.roughness_texture == null:
		_fail("The asphalt PBR material is missing one or more textures.")
		return
	var ramp := (map_roots[1] as Node3D).find_child("AccessRamp", true, false) as Node3D
	var ramp_mesh := ramp.get_node("PlaceholderMesh") as MeshInstance3D
	var ramp_material := ramp_mesh.material_override as StandardMaterial3D
	if ramp_material == null or ramp_material.albedo_texture == null or ramp_material.normal_texture == null or ramp_material.roughness_texture == null or ramp_material.metallic_texture == null:
		_fail("The garage metal PBR material is missing one or more textures.")
		return
	var concrete_body := (map_roots[0] as Node3D).find_child("PerimeterWall", true, false) as Node3D
	var concrete_mesh := concrete_body.get_node("PlaceholderMesh") as MeshInstance3D
	var concrete_material := concrete_mesh.material_override as StandardMaterial3D
	if concrete_material == null or concrete_material.normal_texture == null or concrete_material.roughness_texture == null:
		_fail("The concrete PBR material is missing its normal or roughness texture.")
		return

	var environment_node := prototype.get_node_or_null("GarageWorldEnvironment") as WorldEnvironment
	if environment_node == null or environment_node.environment == null or environment_node.environment.sky == null:
		_fail("The garage HDRI environment is missing.")
		return
	var sky_material := environment_node.environment.sky.sky_material as PanoramaSkyMaterial
	if sky_material == null or sky_material.panorama == null:
		_fail("The garage environment does not use the supplied panorama texture.")
		return
	var light := prototype.get_node_or_null("GarageKeyLight") as DirectionalLight3D
	if light == null or not light.shadow_enabled:
		_fail("The garage directional light or its shadows are missing.")
		return
	var reflection_probe_count := 0
	var voxel_gi_count := 0
	for map_root in map_roots:
		var garage_voxel_gi := (map_root as Node3D).get_node_or_null("GarageVoxelGI") as VoxelGI
		if garage_voxel_gi == null:
			_fail("A garage layout is missing its VoxelGI bake volume.")
			return
		voxel_gi_count += 1
		for mesh_node in (map_root as Node3D).find_children("*", "MeshInstance3D", true, false):
			var mesh := mesh_node as MeshInstance3D
			if mesh.name != "ActiveBayHighlight" and mesh.gi_mode != GeometryInstance3D.GI_MODE_STATIC:
				_fail("A baked static garage mesh is not marked for indirect lighting.")
				return
		for probe_node in (map_root as Node3D).find_children("*", "ReflectionProbe", true, false):
			var probe := probe_node as ReflectionProbe
			if probe.update_mode != ReflectionProbe.UPDATE_ONCE:
				_fail("Garage reflection probes should capture once instead of rendering continuously.")
				return
			reflection_probe_count += 1
	if reflection_probe_count < 3:
		_fail("The garage reflection probes are missing.")
		return
	if voxel_gi_count != 2:
		_fail("Both garage layouts must have their own VoxelGI bake volume.")
		return
	prototype.call("_apply_visual_quality_preset", 1)
	await physics_frame
	if RenderingServer.get_rendering_device() != null:
		var active_voxel_gi := (map_roots[active_layout_index] as Node3D).get_node("GarageVoxelGI") as VoxelGI
		if active_voxel_gi.data == null:
			_fail("VoxelGI did not produce baked data for the active garage layout.")
			return

	var quality_option := prototype.get("graphics_quality_option") as OptionButton
	if quality_option == null or quality_option.item_count != 3:
		_fail("Low, Balanced, and High graphics quality presets are not available.")
		return
	var viewport := prototype.get_viewport()
	var preset_data: Array[Dictionary] = [
		{
			"scale": float(prototype.get("low_quality_render_scale")),
			"atlas": int(prototype.get("low_quality_shadow_atlas_size")),
			"distance": float(prototype.get("low_quality_shadow_distance_m")),
			"shadow_mode": int(prototype.get("low_quality_directional_shadow_mode")),
			"msaa": int(prototype.get("low_quality_msaa"))
		},
		{
			"scale": float(prototype.get("balanced_quality_render_scale")),
			"atlas": int(prototype.get("balanced_quality_shadow_atlas_size")),
			"distance": float(prototype.get("balanced_quality_shadow_distance_m")),
			"shadow_mode": int(prototype.get("balanced_quality_directional_shadow_mode")),
			"msaa": int(prototype.get("balanced_quality_msaa"))
		},
		{
			"scale": float(prototype.get("high_quality_render_scale")),
			"atlas": int(prototype.get("high_quality_shadow_atlas_size")),
			"distance": float(prototype.get("high_quality_shadow_distance_m")),
			"shadow_mode": int(prototype.get("high_quality_directional_shadow_mode")),
			"msaa": int(prototype.get("high_quality_msaa"))
		}
	]
	for index in range(preset_data.size()):
		prototype.call("_apply_visual_quality_preset", index)
		var preset: Dictionary = preset_data[index]
		var active_voxel_gi := (map_roots[active_layout_index] as Node3D).get_node("GarageVoxelGI") as VoxelGI
		if active_voxel_gi.visible != (index > 0):
			_fail("The quality preset did not correctly enable or disable baked indirect lighting.")
			return
		if not is_equal_approx(viewport.scaling_3d_scale, float(preset["scale"])):
			_fail("A quality preset did not apply its configured render scale.")
			return
		if viewport.positional_shadow_atlas_size != int(preset["atlas"]):
			_fail("A quality preset did not apply its configured shadow atlas size.")
			return
		if not is_equal_approx(light.directional_shadow_max_distance, float(preset["distance"])):
			_fail("A quality preset did not apply its configured shadow distance.")
			return
		if light.directional_shadow_mode != clampi(int(preset["shadow_mode"]), 0, 2):
			_fail("A quality preset did not apply its configured directional shadow mode.")
			return
		var msaa_values: Array[int] = [
			Viewport.MSAA_DISABLED,
			Viewport.MSAA_2X,
			Viewport.MSAA_4X
		]
		if viewport.msaa_3d != msaa_values[clampi(int(preset["msaa"]), 0, msaa_values.size() - 1)]:
			_fail("A quality preset did not apply its configured MSAA level.")
			return

	prototype.queue_free()
	await process_frame
	print("Parking visuals test passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error("Parking visuals test failed: " + message)
	quit(1)
