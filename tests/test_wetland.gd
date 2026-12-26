extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	var state=load("res://scripts/wetland_state.gd").new()
	var original=load("res://scripts/case_state.gd").new()
	check(not state.lead_ready(original),"Travel is evidence gated")
	check(not state.collect("unknown"),"Unknown clue rejected")
	for id in ["survey_log","tracks","field_lead","cooler_tag"]:check(state.collect(id),"Nonlinear clue accepted")
	check(not state.collect("cooler_tag"),"Duplicate evidence is idempotent")
	check(not state.lead_ready(original),"Supplement alone does not supply the source chain")
	original.collect("file");original.collect("lab")
	check(state.lead_ready(original),"Physical records unlock travel")
	check(not state.conclude(),"Uncompared evidence does not resolve case")
	check(state.compare(),"Two independent clues support comparison")
	state.premature=true
	check(not state.conclude(),"Premature allegation requires extra verification")
	state.collect("screening");check(state.conclude(),"Wrong deduction remains recoverable")
	state.location="swamp";check(state.save_to("user://wetland-test.json"),"Native save works")
	var restored=load("res://scripts/wetland_state.gd").new()
	check(restored.load_from("user://wetland-test.json") and restored.record()==state.record(),"All new state survives reload")
	var file=FileAccess.open("user://wetland-test.json",FileAccess.WRITE);file.store_string('{"version":1,"evidence":[],"completed":true}');file.close()
	check(not restored.load_from("user://wetland-test.json") and restored.finding,"Malformed state rejected atomically")
	check(original.stage==2,"Follow-up does not mutate original case")
	var swamp=load("res://scripts/wetland.gd").new();root.add_child(swamp)
	await physics_frame;await physics_frame
	var space=swamp.get_world_3d().direct_space_state
	var bark_batches:=0
	var leaf_batches:=0
	var water_surfaces:=0
	var reed_batches:=0
	var backdrop_batches:=0
	var backdrop_triangles:=0
	var water_material: ShaderMaterial
	for child in swamp.get_children():
		if child is MeshInstance3D and child.get_meta("surface_kind","")=="marsh_water":
			water_surfaces+=1
			check(child.mesh is BoxMesh and child.mesh.size.is_equal_approx(Vector3(12,.012,35.8)) and child.get_child_count()==0,"Water stays shallow, opaque geometry without collision")
			check(child.material_override is ShaderMaterial,"Water retains the shared ripple shader")
			var shader: ShaderMaterial=child.material_override
			if water_material==null:water_material=shader
			check(shader==water_material and is_equal_approx(float(shader.get_shader_parameter("ripple_strength")),.035) and is_equal_approx(float(shader.get_shader_parameter("sky_reflection")),.63),"Both water surfaces share bounded ripple and reflection settings")
		if child is MultiMeshInstance3D:
			var color: Color=child.material_override.albedo_color
			if color==Color("65533c"):bark_batches+=1
			if color==Color("3e552f"):leaf_batches+=1
			if child.get_meta("vegetation_kind","")=="grass_leafsLarge":
				reed_batches+=1
				check(child.multimesh.instance_count==190 and child.get_child_count()==0 and child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"New shoreline reeds remain decoration in the existing non-solid batch")
			if child.get_meta("backdrop_layer",false):
				backdrop_batches+=1
				var multi: MultiMesh=child.multimesh
				var geometry:=multi.mesh.surface_get_arrays(0)
				var elements: PackedInt32Array=geometry[Mesh.ARRAY_INDEX]
				var points: PackedVector3Array=geometry[Mesh.ARRAY_VERTEX]
				backdrop_triangles+=int((elements.size() if not elements.is_empty() else points.size())/3.0)*multi.instance_count
				check(child.get_meta("vegetation_kind","")=="tree_oak_dark" and multi.instance_count==36 and child.get_child_count()==0 and child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Distant hammock uses existing lightweight trees without physics or shadow draws")
	check(bark_batches>=2 and leaf_batches>=2,"Bark and leaves retain separate surface materials in both tree families")
	check(water_surfaces==2 and reed_batches>0,"Wetland polish adds no layered water surfaces")
	check(backdrop_batches>0 and backdrop_batches<=3 and backdrop_triangles<=7200,"Distant canopy stays within its small draw and triangle budget")
	# The headless renderer need not retain GPU instance transforms; verify the
	# same placement data supplied to each batch instead.
	var exterior:=true
	for placement in swamp.distant_hammock_placements():
		if absf(placement.origin.x)<19.0 and absf(placement.origin.z)<23.0:exterior=false
	check(exterior,"Distant trees remain well outside the authored marsh enclosure")
	var skirt:=swamp.get_node_or_null("MarshDistantGround") as MeshInstance3D
	check(skirt!=null and skirt.get_child_count()==0 and skirt.position.y+skirt.mesh.size.y/2.0<-.02 and skirt.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Distant ground is visual-only and below the existing shallow bed")
	var margins:=swamp.get_node_or_null("MarshBankMargins") as MeshInstance3D
	check(margins!=null,"Mile Nine has modeled shoreline margins")
	if margins!=null:
		check(margins.mesh.get_surface_count()==1 and margins.get_child_count()==0 and margins.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Both banks and the center margin share one non-solid, shadow-free surface")
		var arrays:=margins.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var ink: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var all_up:=true
		for normal in normals:
			if normal.y<.65:all_up=false;break
		check(vertices.size()<1400 and indices.size()<6000 and ink.size()==vertices.size() and all_up,"Shore profiles remain small, colored and front-facing from the trail")
		var bounds:=margins.mesh.get_aabb()
		check(bounds.position.y<0 and bounds.end.y>.05 and bounds.end.y<.16,"Peat slopes meet the water instead of floating above the shallows")
	var deck: StaticBody3D=swamp.get_node("ContinuousDeckCollision")
	var deck_collision: CollisionShape3D=deck.get_child(0)
	var deck_shape: BoxShape3D=deck_collision.shape
	check(deck.position.is_equal_approx(Vector3(0,0,10.37)) and deck_shape.size.is_equal_approx(Vector3(2.4,.3,7.46)) and deck.collision_layer==17,"Existing boardwalk collision is unchanged")
	# The existing access information must be visible ahead of the arrival,
	# rather than only behind the player. Signs are mounted outside the clear route.
	var arrival:=Vector3(0,1.78,12)
	check(get_nodes_in_group("field_wayfinding").size()==2,"Two physical directional markers at the boardwalk fork")
	for spec in [["WestPathMarker","← WEST PATH","OPEN",-1.0],["EastBankMarker","EAST BANK →","CLOSED",1.0]]:
		var marker:=swamp.get_node_or_null(spec[0]) as Node3D
		var mount:=swamp.get_node_or_null(spec[0]+"Mount") as MeshInstance3D
		check(marker!=null and mount!=null,"Each sign is attached to an existing rail endpoint")
		if marker==null or mount==null:continue
		var board:=marker.get_child(0) as MeshInstance3D
		var heading:=marker.get_child(1) as Label3D
		var status:=marker.get_child(2) as Label3D
		var side: float=spec[3]
		check(heading.text==spec[1] and status.text==spec[2] and not heading.shaded and heading.font_size*heading.pixel_size>=.1,"Route sign has clear world-space direction and access status")
		var header:=marker.get_node("SignHeader") as MeshInstance3D
		var heading_bounds: AABB=heading.transform*heading.get_aabb()
		var header_bounds: AABB=header.transform*header.get_aabb()
		check(heading_bounds.position.y>=header_bounds.position.y+.005 and heading_bounds.end.y<=header_bounds.end.y-.005,"Directional glyphs stay fully over the dark contrast strip")
		check(marker.global_basis.z.dot((arrival-marker.global_position).normalized())>.9 and marker.position.z<arrival.z,"Route sign faces the arriving player")
		check(absf(marker.position.x)-board.mesh.size.x*.5>=1.12 and signf(marker.position.x)==side,"Sign stays outside the clear boardwalk")
		check(mount.position.is_equal_approx(Vector3(side*1.15,1.0,7)) and mount.get_child_count()==0,"Visual upright continues the original end post without new collision")
		check(board.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mount.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No added shadow passes for the route information")
		for part in marker.get_children():
			check(part.get_child_count()==0 and not part is CollisionObject3D,"Wayfinding never adds movement or vision blockers")
		var sight:=PhysicsRayQueryParameters3D.create(arrival,heading.global_position,16)
		check(space.intersect_ray(sight).is_empty(),"Arrival sightline reaches each directional placard")
	var deck_route:=PhysicsRayQueryParameters3D.create(Vector3(0,.8,12),Vector3(0,.8,5.6),1)
	check(space.intersect_ray(deck_route).is_empty(),"Existing boardwalk route stays clear through the fork")
	var ground=PhysicsRayQueryParameters3D.create(Vector3(0,2,12),Vector3(0,-1,12),1)
	check(not space.intersect_ray(ground).is_empty(),"Arrival boardwalk has solid collision")
	var cover=PhysicsRayQueryParameters3D.create(Vector3(5.3,.8,-4),Vector3(5.3,.8,-9),16)
	check(not space.intersect_ray(cover).is_empty(),"Natural cover blocks sight at crouch height")
	var player=load("res://scripts/player.gd").new();player.settings=load("res://scripts/game_settings.gd").new("user://wetland-test-controls.cfg");root.add_child(player);player.position=Vector3(0,.2,12)
	await swamp.initialize(player,state)
	check(swamp.initialized and swamp.navigation.path(Vector3(4,0,-4),Vector3(7,0,-10)).size()>0,"Survey patrol has physical navigation")
	check(swamp.ambience.size()==4 and swamp.footsteps.stream!=null,"All credited sound streams load")
	player.active=true
	Input.action_press("forward")
	for i in range(180):await physics_frame
	Input.action_release("forward")
	check(player.position.z<5.5,"Continuous boardwalk must not snag the capsule at plank seams")
	Input.action_press("back")
	for i in range(180):await physics_frame
	Input.action_release("back")
	check(player.position.z>10,"Ramp must allow returning to the boardwalk")
	# Geometry fixtures supplement, not replace, the fresh browser input route.
	for fixture in [[Vector3(-4,.03,5.6),0.0,-.35,false,"screening"],[Vector3(-2,.03,-8.4),0.0,-.55,false,"cooler_tag"],[Vector3(7,.03,-12.5),PI,-.06,true,"survey_log"],[Vector3(7,.03,-9.2),0.0,-.35,false,"survey_log"],[Vector3(0,.16,13.1),PI,-.2,false,"wetland_return"]]:
		player.position=fixture[0];player.yaw=fixture[1];player.pitch=fixture[2];player.set_crouched(fixture[3]);player.velocity=Vector3.ZERO
		for i in range(5):await physics_frame
		check(player.focus_hit().get("id")==fixture[4],"Physical interaction reachable: "+fixture[4])
	print("WETLAND PASS / failures ",failures)
	quit(0 if failures==0 else 1)
