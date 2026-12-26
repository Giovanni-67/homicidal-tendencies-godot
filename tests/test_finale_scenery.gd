extends SceneTree
var failures:=0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures+=1

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	for spec in [
		["res://scripts/finale_scene.gd","FinaleCamera","Table"],
		["res://scripts/harbor_epilogue_scene.gd","HarborCamera","BoatSilhouette"],
	]:
		var stage: Node3D=load(spec[0]).new()
		root.add_child(stage)
		await process_frame
		var camera:=stage.get_node_or_null(spec[1]) as Camera3D
		check(camera!=null,"Scene provides its named fixed overview camera")
		if camera!=null:
			check(camera.environment!=null and camera.fov==52.0,"Camera owns the scene color and framing")
			var landmark:=stage.get_node_or_null(spec[2]) as MeshInstance3D
			check(landmark!=null and not camera.is_position_behind(landmark.global_position),"Cinematic landmark is visible to the camera")
			if landmark!=null:
				var point:=camera.unproject_position(landmark.global_position)
				var bounds:=root.get_visible_rect().grow(-10)
				check(bounds.has_point(point),"Cinematic landmark remains within viewport")
		check(stage.get_child_count()<100,"Scenery has a bounded primitive budget")
		if spec[1]=="FinaleCamera":
			var panel:=stage.get_node_or_null("FrostedStagePanel") as MeshInstance3D
			check(panel!=null and panel.material_override is StandardMaterial3D and panel.material_override.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"Finale has the translucent scenic panel")
			check(stage.get_node_or_null("CoveredFigure") is MeshInstance3D and stage.get_node_or_null("FigureHead") is MeshInstance3D,"Finale contains only a static abstract figure")
		else:
			check(stage.get_node_or_null("Water")!=null and stage.get_node_or_null("Quayside")!=null,"Harbor stage has both water and dock")
			var water:=stage.get_node_or_null("Water") as MeshInstance3D
			check(water!=null and water.material_override is ShaderMaterial,"Harbor uses one procedural ripple material on its original water surface")
			check(stage.get_node_or_null("WaterGlint0")==null,"Reflected glints replace separate flat line meshes")
			if water!=null and water.material_override is ShaderMaterial:
				var code:String=water.material_override.shader.code
				check("TIME" in code and "NORMAL" in code and "EMISSION" in code,"Water material contains moving normal and reflected-light detail")
				check("hint_screen_texture" not in code and "hint_depth_texture" not in code and "ALPHA" not in code,"Water stays opaque without screen/depth texture passes")
			check(stage.get_node_or_null("ClosedStoryProp")==null,"Ordinary harbor arrival has no body or bag prop")
			var boat_camera:=stage.get_node_or_null("BoatCamera") as Camera3D
			check(boat_camera!=null and boat_camera.position.distance_to(camera.position)>3.0,"Boarding switches to a separate scenic viewpoint")
			if boat_camera!=null:
				check(not boat_camera.is_position_behind(Vector3(3,2,-20)),"Boat view looks outward to the skyline")
		for child in stage.get_children():
			check(child is MeshInstance3D or child is Light3D or child is Camera3D,"Scenic stage is static and contains no gameplay nodes")
		check(stage.get_node_or_null("Player")==null,"Scene does not create controls or travel")
		stage.free()
	print("FINALE / HARBOR SCENERY: %d failures"%failures)
	quit(1 if failures else 0)
