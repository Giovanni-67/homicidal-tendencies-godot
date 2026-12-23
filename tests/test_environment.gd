extends SceneTree
func _initialize() -> void:
	call_deferred("verify")
func verify() -> void:
	var office = load("res://scripts/office.gd").new()
	root.add_child(office)
	if not office.has_meta("reference_layout"):
		push_error("Office is missing reference-driven architecture")
		quit(1)
		return
	for name in ["MainLabDivider", "LabBenchWest", "BullpenBeam_0", "InterviewRoom", "Reception"]:
		if office.get_node_or_null(name) == null:
			push_error("Missing environment landmark: "+name)
			quit(1)
			return
	for name in ["ReceptionWoodFascia", "InterviewLowerWall", "LabWestToeKick", "LabWestBacksplash", "CustodyFolderCover"]:
		var finish=office.get_node_or_null(name)
		if finish == null or finish.get_node_or_null("Solid") != null:
			push_error("Interior detail is missing or introduced a solid: "+name)
			quit(1)
			return
	# Six physical-looking handoff pockets cost one mesh draw, and add no
	# blockers around the original reception counter or exit door.
	var pockets:=office.get_node_or_null("ShiftExchangePockets") as MultiMeshInstance3D
	var back:=office.get_node_or_null("ShiftExchangeBack") as MeshInstance3D
	if pockets==null or back==null or office.get_node_or_null("ShiftExchangeTitle")==null:
		push_error("Reception handoff station missing")
		quit(1)
		return
	if pockets.multimesh.instance_count!=6 or pockets.multimesh.mesh.get_surface_count()!=1 or pockets.get_child_count()!=0 or back.get_node_or_null("Solid")!=null:
		push_error("Handoff rack must be instanced and visual only")
		quit(1)
		return
	var pocket_bounds:=pockets.multimesh.mesh.get_aabb()
	if pocket_bounds.size.z>.16 or pocket_bounds.size.z<.1 or pockets.position.y<1.27 or pockets.position.z+pocket_bounds.position.z<10.6:
		push_error("Handoff pockets must fit flush behind the reception counter")
		quit(1)
		return
	if office.get_node("LabBenchWest/Solid").get_child(0).shape.size != Vector3(1.35,.92,13) or office.get_node("LabWestWorktop/Solid").get_child(0).shape.size != Vector3(1.45,.08,13.15):
		push_error("Fitted cabinet fronts must preserve the original bench and countertop collisions")
		quit(1)
		return
	await physics_frame
	await physics_frame
	var world = office.get_world_3d().direct_space_state
	var route := PhysicsRayQueryParameters3D.create(Vector3(-5.3,1.4,-0.4),Vector3(1.3,1.4,-0.4),1)
	if not world.intersect_ray(route).is_empty():
		push_error("Lab-to-bullpen route was blocked")
		quit(1)
		return
	var office_entry := PhysicsRayQueryParameters3D.create(Vector3(2.25,1.4,-7),Vector3(2.25,1.4,-9),1)
	if not world.intersect_ray(office_entry).is_empty():
		push_error("Command office entry must remain reachable around the glazing")
		quit(1)
		return
	var window := PhysicsRayQueryParameters3D.create(Vector3(-5.3,1.4,5),Vector3(0,1.4,5),1)
	if world.intersect_ray(window).is_empty():
		push_error("Glass partition must have collision")
		quit(1)
		return
	var doorway := PhysicsRayQueryParameters3D.create(Vector3(11.5,1.4,5.2),Vector3(11.5,1.4,8),1)
	if world.intersect_ray(doorway).is_empty():
		push_error("Closed interview door must block passage")
		quit(1)
		return
	office.toggle_interview()
	await physics_frame
	await physics_frame
	if not world.intersect_ray(doorway).is_empty():
		push_error("Open interview door must leave passage clear")
		quit(1)
		return
	if not ResourceLoader.exists("res://scripts/apartment.gd"):
		push_error("Apartment reconstruction missing")
		quit(1)
		return
	var apartment = load("res://scripts/apartment.gd").new()
	root.add_child(apartment)
	if apartment.get_node_or_null("WhiteShelfDivider") == null:
		push_error("Apartment shelving landmark missing")
		quit(1)
		return
	for name in ["LivingRugEdge", "LivingRugField", "BedLinenFold"]:
		var finish=apartment.get_node_or_null(name)
		if finish == null or finish.get_node_or_null("Solid") != null:
			push_error("Apartment finish is missing or introduced a solid: "+name)
			quit(1)
			return
	var surfaces=load("res://scripts/surface_palette.gd")
	if surfaces.surface("enamel").roughness >= surfaces.surface("linen").roughness:
		push_error("Painted enamel and textile finishes must respond differently to light")
		quit(1)
		return
	print("ENVIRONMENT ROUTES AND LANDMARKS: PASS")
	quit(0)
