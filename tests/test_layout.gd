extends SceneTree
var failures:=0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func ray(room: Node3D, start: Vector3, end: Vector3) -> Dictionary:
	return room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1))
func verify() -> void:
	var office=load("res://scripts/office.gd").new();root.add_child(office)
	await physics_frame;await physics_frame
	check(get_nodes_in_group("static_prop_batch").size()>0,"Repeated Metro props use bounded static batches")
	for spec in [["lab_west_front",30],["lab_rear_front",12],["lab_upper_front",8]]:
		var fronts:=get_nodes_in_group(spec[0])
		check(fronts.size()==spec[1],"Lab cabinetry has a complete, consistently fitted front: "+spec[0])
		for front in fronts:
			check(front is MeshInstance3D and front.get_node_or_null("Solid")==null,"Cabinet trim is cosmetic and must not change movement or interactions")
			if spec[0]=="lab_west_front":
				var a: AABB=front.global_transform*front.get_aabb()
				check(a.position.z>=-7.5 and a.end.z<=5.5 and a.end.y<.92 and a.position.y>=.15,"West fronts remain supported by the original 13m cabinet body")
	var contents: Array[String]=[]
	for board in get_nodes_in_group("purpose_board"):
		var content: String=board.get_meta("content")
		check(not content.is_empty() and not contents.has(content),"Room boards must have distinct authored purposes")
		contents.append(content)
	check(contents.size()==4,"Command, federal, case routing and homicide shift boards exist")
	for sign_node in get_nodes_in_group("readable_sign"):
		check(sign_node.get_child(0) is MeshInstance3D,"Signage has a mounted physical backing")
		var title: Label3D=sign_node.get_child(1)
		check(not title.shaded and title.font_size*title.pixel_size>=.1,"Identity text has stable contrast and physical height")
		var header:=sign_node.get_node_or_null("SignHeader") as MeshInstance3D
		if header!=null:
			var title_bounds: AABB=title.transform*title.get_aabb()
			var header_bounds: AABB=header.transform*header.get_aabb()
			check(title_bounds.position.y>=header_bounds.position.y+.005 and title_bounds.end.y<=header_bounds.end.y-.005,"Full heading glyph height fits its contrasting backing: "+str(sign_node.name))
	var aisle:=office.get_node_or_null("BullpenAisleIdentity") as Node3D
	check(is_instance_valid(aisle) and aisle.get_meta("title","")=="BULLPEN / EAST DESKS" and aisle.global_basis.z.dot(Vector3.LEFT)>.99 and aisle.position.y>=2.98 and aisle.find_children("*","CollisionObject3D",true,false).is_empty(),"Lab-facing sign is fitted above the real hallway, without a collider or interaction")
	var closed:=PhysicsRayQueryParameters3D.create(Vector3(-4,1.6,-6),Vector3(-3,1.6,-6),16)
	check(not office.get_world_3d().direct_space_state.intersect_ray(closed).is_empty(),"Original lab blinds still block opaque sight, preserving perception")
	check(ray(office,Vector3(-4,1.6,-1),Vector3(-3,1.6,-1)).is_empty(),"Real central opening remains physically traversable")
	var wayfinding:=office.get_node_or_null("BullpenAisleEyeLevel") as Node3D
	var post:=office.get_node_or_null("BullpenWayfindingPost") as MeshInstance3D
	var foot:=office.get_node_or_null("BullpenWayfindingBase") as MeshInstance3D
	check(wayfinding!=null and post!=null and foot!=null,"Lab has a visible eye-level path marker with actual supports")
	if wayfinding!=null and post!=null and foot!=null:
		var sign_bounds:AABB=wayfinding.global_transform*wayfinding.get_child(0).get_aabb()
		var post_bounds:AABB=post.global_transform*post.get_aabb()
		var foot_bounds:AABB=foot.global_transform*foot.get_aabb()
		check(absf(foot_bounds.position.y)<.002 and absf(post_bounds.position.y-foot_bounds.end.y)<.002 and absf(sign_bounds.end.x-post_bounds.position.x)<.002,"Eye-level marker stands on the floor and physical post, not in the air")
		check(sign_bounds.position.z>=1.2 and wayfinding.position.y>1.3 and wayfinding.position.y<1.8 and wayfinding.global_basis.z.dot(Vector3.LEFT)>.99,"Lab-facing label beside closed partition stays clear of open aisle")
		check("DEBRA / EAST DESKS" in wayfinding.get_meta("content","") and wayfinding.find_children("*","CollisionObject3D",true,false).is_empty(),"Label tells player where to go, not how to interact through blinds")
	check(ray(office,Vector3(-5.3,1.4,-.4),Vector3(1.3,1.4,-.4)).is_empty(),"New wayfinding never blocks the existing lab exit")
	for height in [.08,3.14]:check(not ray(office,Vector3(0,height,-7.5),Vector3(0,height,-8.7)).is_empty(),"Glass front plinth/header closes the former strip gap")
	check(not ray(office,Vector3(2.4,1.4,-9.3),Vector3(3.4,1.4,-9.3)).is_empty(),"Command and federal rooms have a proper side boundary")
	for x in [2.25,6.75]:check(ray(office,Vector3(x,1.4,-7.4),Vector3(x,1.4,-8.9)).is_empty(),"Office entries remain open")
	check(not ray(office,Vector3(11.5,3.0,6),Vector3(11.5,3.0,6.6)).is_empty(),"Interview door has a closed header")
	# The obsolete east wall created a 0.5m strip too narrow for the player.
	check(ray(office,Vector3(12.0,1.4,9),Vector3(12.8,1.4,9)).is_empty(),"Interview room uses its exterior boundary without an inaccessible strip")
	check(not ray(office,Vector3(12.8,1.4,9),Vector3(13.2,1.4,9)).is_empty(),"Exterior interview boundary remains solid")
	var door=office.get_node("InterviewDoor")
	var leaf=door.get_node("Leaf")
	var sweep:=PhysicsShapeQueryParameters3D.new()
	sweep.shape=leaf.get_child(0).shape;sweep.collision_mask=1;sweep.exclude=[leaf.get_rid()]
	for step in range(13):
		var hinge_transform:=Transform3D(Basis(Vector3.UP,-PI/2*step/12.0),door.position)
		sweep.transform=office.global_transform*hinge_transform*leaf.transform
		check(office.get_world_3d().direct_space_state.intersect_shape(sweep).is_empty(),"Door leaf clears walls, frame and furniture throughout its swing")
	check(leaf.find_children("HingeKnuckle*","MeshInstance3D",true,false).size()==3,"Door has three hinge knuckles on the pivot edge")
	check(leaf.find_children("LeverHandle*","MeshInstance3D",true,false).size()==2,"Door has a latch-side lever on both faces")
	check(office.toggle_interview(),"Correctly framed door opens without hitting architecture")
	await physics_frame;await physics_frame
	check(ray(office,Vector3(11.5,1.4,5.7),Vector3(11.5,1.4,7.4)).is_empty(),"Open door leaves a navigable entry")
	var travel_sign=office.get_node("FieldTravelIdentity")
	var half_width: float=travel_sign.get_child(0).mesh.size.x/2
	check(travel_sign.position.x-half_width>4.33 and travel_sign.position.x+half_width<5.49,"Travel placard stays between exit trim and interview wall, without occlusion")
	office.free()
	var home=load("res://scripts/apartment.gd").new();root.add_child(home)
	await physics_frame;await physics_frame
	for node_name in ["LivingSofa","LivingMediaCabinet","DiningTable"]:check(home.get_node_or_null(node_name)!=null,"Apartment has a purposeful "+node_name)
	var floor_lamp:=home.get_node_or_null("lampRoundFloor") as Node3D
	check(floor_lamp!=null and floor_lamp.get_meta("prop_size").y>1.5 and floor_lamp.get_meta("prop_size").y<1.8,"Living floor lamp is proportionate and clears the ceiling")
	if floor_lamp!=null:
		var shades:=0
		var shade_low:=Vector3.INF;var shade_high:=-Vector3.INF
		for visual in floor_lamp.find_children("*","MeshInstance3D",true,false):
			for index in range(visual.mesh.get_surface_count()):
				var original:Material=visual.mesh.surface_get_material(index)
				var finish:=visual.get_active_material(index) as StandardMaterial3D
				if original.resource_name.to_lower()=="lamp":
					shades+=1
					check(finish!=null and finish.emission_enabled and finish.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"Only the original shade receives warm opaque emission")
					var arrays:Array=visual.mesh.surface_get_arrays(index)
					for vertex_index in arrays[Mesh.ARRAY_INDEX]:
						var point:Vector3=visual.to_global(arrays[Mesh.ARRAY_VERTEX][vertex_index]);shade_low=shade_low.min(point);shade_high=shade_high.max(point)
				else:check(finish!=null and not finish.emission_enabled,"Lamp stem and base remain non-emissive")
		check(shades==1 and shade_high.y<1.8 and shade_low.y>1.2,"Actual imported lamp shade is clear of ceiling and floor")
		var shade_center:Vector3=(shade_low+shade_high)*.5
		var nearby:=0
		for light in home.find_children("*","OmniLight3D",true,false):
			if Vector2(light.position.x-floor_lamp.position.x,light.position.z-floor_lamp.position.z).length()<.02:
				nearby+=1
				check(light.global_position.distance_to(shade_center)<.06 and not light.shadow_enabled,"Existing practical light is centered in the real shade without a shadow pass")
		check(nearby==1,"No duplicate practical light")
	check(get_nodes_in_group("reviewed_interior").size()>=18,"Apartment uses the reviewed textured furniture collection across residential zones")
	for node_name in ["LivingSofa","LivingMediaCabinet","loungeChair","tableCoffee"]:
		check(home.get_node(node_name).get_meta("prop_source").begins_with("res://assets/props/interiors/"),"Hero furniture retains its reviewed PBR source")
	var coffee=home.get_node("tableCoffee")
	var book_colors: Dictionary={}
	for visual in home.get_node("books").find_children("*","MeshInstance3D",true,false):
		for surface in range(visual.mesh.get_surface_count()):
			book_colors[visual.get_active_material(surface).albedo_color]=true
	check(book_colors.size()>=3,"Books retain distinct covers and pages rather than a shared white override")
	for node_name in ["LivingSofa","loungeChair"]:
		var seating=home.get_node(node_name)
		check(seating.global_basis.z.normalized().dot((coffee.global_position-seating.global_position).normalized())>.7,"Living seating faces into the conversation group")
	check(get_nodes_in_group("dining_chair").size()==4,"Dining group has four usable seats")
	var units=get_nodes_in_group("kitchen_base_unit")
	check(units.size()==4,"Continuous kitchen includes sink, prep cabinets and stove")
	for unit in units:
		var body: StaticBody3D=unit.get_meta("collision_body")
		check(absf(body.get_child(0).shape.size.z-.68)<.001,"Base collision matches the 68cm visible cabinet depth")
	for z in [.7,1.9,3.1,3.9]:check(not ray(home,Vector3(7.8,.6,z),Vector3(8.88,.6,z)).is_empty(),"Kitchen cabinet joins do not leave gaps")
	# The breakfast details are attached to existing counter tops, not route obstacles.
	for detail_name in ["KitchenPrepBoard","KitchenCoffeeMug","KitchenCoffeeSurface","KitchenMugHandle"]:
		var detail:=home.get_node_or_null(detail_name) as MeshInstance3D
		check(detail!=null and detail.get_child_count()==0,"Kitchen breakfast detail is visual-only: "+detail_name)
		if detail!=null:
			var bounds: AABB=detail.global_transform*detail.get_aabb()
			check(bounds.position.y>=.939 and bounds.end.y<=1.08 and bounds.position.x>=8.23 and bounds.end.x<=8.91,"Kitchen details remain supported within the original countertop")
	for fixture_group in ["kitchen_task_housing","kitchen_task_lens"]:
		var fixtures:=get_nodes_in_group(fixture_group)
		check(fixtures.size()==3,"Each upper cupboard has one low-profile task-light fitting")
		for fixture in fixtures:
			var bounds: AABB=fixture.global_transform*fixture.get_aabb()
			check(fixture.get_child_count()==0 and bounds.end.y<=1.701 and bounds.position.y>1.65,"Kitchen fittings remain beneath the cupboards and do not add collisions")
			check(fixture.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Kitchen fittings do not add shadow passes")
	for height in [.94,2.75]:check(not ray(home,Vector3(-6.7,height,-6.7),Vector3(-6.7,height,-7.3)).is_empty(),"Window sill and upper rail have continuous closure")
	for x in [-4.32,4.32]:check(not ray(home,Vector3(x,1.5,-6.7),Vector3(x,1.5,-7.3)).is_empty(),"Window panes close the former side-of-mullion gaps")
	var nav=load("res://scripts/navigation_grid.gd").new()
	nav.build(home.get_world_3d().direct_space_state,Rect2(-8.5,-6.5,17,13))
	for destination in [Vector3(-1.6,0,-1.5),Vector3(5.6,0,3.5),Vector3(-7,0,3.1),Vector3(6,0,-1.6)]:check(not nav.path(Vector3(-7,0,5.4),destination).is_empty(),"Travel entry reaches Rita, kitchen, preparation desk and bedroom")
	print("LAYOUT BOUNDARIES, ROLE BOARDS, KITCHEN JOINS AND ACCESS: "+("PASS" if failures==0 else "FAIL"))
	quit(1 if failures else 0)
