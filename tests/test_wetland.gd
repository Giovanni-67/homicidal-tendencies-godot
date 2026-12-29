extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func verify_supervised_status(swamp:Node3D,player:CharacterBody3D,state:RefCounted) -> void:
	# Use the actual field guard and UI controller, but do not load/save any
	# campaign from this presentation-only fixture.
	var game=load("res://scripts/metro.gd").new()
	game.location="swamp";game.office=swamp;game.player=player;game.wetland=state
	game.canvas=CanvasLayer.new();root.add_child(game.canvas);game.setup_detection()
	var guard:Node3D=swamp.guard
	guard.enabled=true
	guard.authorized=true
	guard.awareness=0
	guard.waypoint=1
	guard.change_mode("Returning")
	await physics_frame;await physics_frame
	check(guard.mode=="Returning" and guard.awareness==0 and state.escorted,"Actual authorized field guard in transient post-permission Returning mode")
	var prior:Dictionary=state.record().duplicate(true)
	game.update_detection(true)
	check(not game.detection_panel.visible,"Authorized inspection must not display a misleading pursuit/observer status indicator")
	check(not guard.label.visible,"Authorized Quinn must not display CLOSED BANK / RETURNING over the actor")
	check(state.record()==prior and guard.authorized and guard.mode=="Returning","Presentation cannot alter actual permission, guard mode or saved state")
	# Before permission, legitimate restriction prompts still appear. The
	# separate archive observer's existing visual status remains intact.
	guard.enabled=false;guard.authorized=false;state.escorted=false;guard.change_mode("Suspicious");guard.awareness=22;guard.sensor.can_see=false
	game.update_detection(true)
	check(game.detection_panel.visible and game.detection_text.text=="QUINN / SUSPICIOUS / 22%" and "Supervised access required" in game.detection_detail.text and "East Bank sign" in game.detection_detail.text,"Unsupervised field warning reflects real observer state and explains the legitimate access route")
	game.location="archive";state.escorted=true
	game.update_detection(true)
	check(game.detection_panel.visible and game.detection_text.text=="OBSERVER / SUSPICIOUS / 22%" and "observer checks the last seen area" in game.detection_detail.text,"Separate archive exercise detection UI is not suppressed by field permission")
	game.update_detection(false)
	check(not game.detection_panel.visible,"Reading a panel still hides gameplay detection")
	game.canvas.free();game.free()
	guard.enabled=false;guard.authorized=false;guard.awareness=0;guard.change_mode("Patrolling")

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
	state.location="swamp";state.escorted=true;check(state.save_to("user://wetland-test.json"),"Native save works and carries existing supervised permission")
	var restored=load("res://scripts/wetland_state.gd").new()
	check(restored.load_from("user://wetland-test.json") and restored.record()==state.record(),"All new state survives reload")
	var file=FileAccess.open("user://wetland-test.json",FileAccess.WRITE);file.store_string('{"version":1,"evidence":[],"completed":true}');file.close()
	check(not restored.load_from("user://wetland-test.json") and restored.finding,"Malformed state rejected atomically")
	check(original.stage==2,"Follow-up does not mutate original case")
	var swamp=load("res://scripts/wetland.gd").new();root.add_child(swamp)
	await physics_frame;await physics_frame
	var Profile=preload("res://scripts/graphics_profile.gd")
	for profile in ["low","full","safe","software","full","low"]:
		Profile.apply_stage_profile(swamp,profile)
		var shadow:=Profile.measure_shadow_state(swamp)
		var splits:=0 if profile=="software" else 1 if profile=="safe" else 2
		check(shadow.directional_splits==splits and shadow.omni==0 and shadow.spot==0,"Marsh retains its same bounded key-shadow profile, including High, while safe/software remain conservative")
	var space=swamp.get_world_3d().direct_space_state
	var bark_batches:=0
	var leaf_batches:=0
	var water_surfaces:=0
	var reed_batches:=0
	var backdrop_batches:=0
	var backdrop_triangles:=0
	var foliage_instances:Dictionary={}
	var foliage_triangles:=0
	var foliage_batches:=0
	var water_material: ShaderMaterial
	for child in swamp.get_children():
		if child is MeshInstance3D and child.get_meta("surface_kind","")=="marsh_water":
			water_surfaces+=1
			check(child.mesh is BoxMesh and child.mesh.size.is_equal_approx(Vector3(12,.012,35.8)) and child.get_child_count()==0,"Water stays shallow, opaque geometry without collision")
			check(child.material_override is ShaderMaterial,"Water retains the shared ripple shader")
			var shader: ShaderMaterial=child.material_override
			if water_material==null:water_material=shader
			check(shader==water_material and is_equal_approx(float(shader.get_shader_parameter("ripple_strength")),.023) and is_equal_approx(float(shader.get_shader_parameter("sky_reflection")),.63),"Both water surfaces share bounded ripple and reflection settings")
		if child is MultiMeshInstance3D:
			var kind:String=child.get_meta("vegetation_kind","")
			if kind in swamp.LOW_FOLIAGE:
				foliage_batches+=1
				var mat:BaseMaterial3D=child.material_override
				var surface:String=child.get_meta("foliage_surface","")
				var asset:String=child.get_meta("foliage_asset","")
				check(asset==swamp.LOW_FOLIAGE[kind] and not child.get_meta("high_detail",false) and child.get_child_count()==0,"Low foliage selects only the new shared base model, never optional High or collision children: "+kind)
				check(not mat.normal_enabled and mat.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED,BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR],"Low foliage keeps bounded opaque/cutout materials without normal maps: "+kind)
				if "bark" in surface.to_lower():
					bark_batches+=1;check(mat.albedo_texture!=null,"Artist bark retains a small actual diffuse map")
				if "foliage" in surface.to_lower() or "leaflets" in surface.to_lower():leaf_batches+=1
				var count:int=child.multimesh.instance_count
				if not foliage_instances.has(kind):foliage_instances[kind]=count
				else:check(foliage_instances[kind]==count,"All surfaces share the same placement count")
				var data:Array=child.multimesh.mesh.surface_get_arrays(0)
				var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
				var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
				foliage_triangles+=int((indices.size() if not indices.is_empty() else points.size())/3.0)*count
			if child.get_meta("vegetation_kind","")=="grass_leafsLarge":
				reed_batches+=1
				check(child.multimesh.instance_count==190 and child.get_child_count()==0 and child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"New shoreline reeds remain decoration in the existing non-solid batch")
			if child.get_meta("backdrop_layer",false):
				backdrop_batches+=1
				check(child.material_override.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and child.material_override.albedo_texture!=null and child.material_override.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED,"Far canopy preserves actual baked cutout texture without extra dynamic shading")
				var multi: MultiMesh=child.multimesh
				var geometry:=multi.mesh.surface_get_arrays(0)
				var elements: PackedInt32Array=geometry[Mesh.ARRAY_INDEX]
				var points: PackedVector3Array=geometry[Mesh.ARRAY_VERTEX]
				backdrop_triangles+=int((elements.size() if not elements.is_empty() else points.size())/3.0)*multi.instance_count
				check(child.get_meta("vegetation_kind","")=="tree_oak_dark" and multi.instance_count==56 and child.get_child_count()==0 and child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Distant hammock uses source-derived six-triangle views without physics or shadow draws")
	check(bark_batches>=2 and leaf_batches>=2,"Bark and leaves retain separate surface materials in both tree families")
	check(water_surfaces==2 and reed_batches>0,"Wetland polish adds no layered water surfaces")
	# A tiny, data-only shoreline field samples the exact original terrain,
	# never adds a surface/collider or changes the walkable footprint.
	check(water_material!=null,"Water material is available for real shore depth")
	if water_material!=null:
		var fields:=water_material.get_shader_parameter("marsh_fields") as Texture2D
		var depth:=water_material.get_shader_parameter("terrain_depth") as Texture2D
		check(fields!=null and fields.get_size()==Vector2(256,256),"Bounded packed organic/grain texture")
		check(depth!=null and depth.get_size()==Vector2(224,288),"Depth texture matches original 28x36m bed at eight texels per metre")
		if depth!=null:
			var depth_pixels:=depth.get_image()
			var largest_error:=0.0
			for pixel_z in range(0,288,7):
				for pixel_x in range(0,224,7):
					var x:float=-14.0+(pixel_x+.5)/8.0
					var z:float=-18.0+(pixel_z+.5)/8.0
					var decoded:float=depth_pixels.get_pixel(pixel_x,pixel_z).r*.18-.04
					largest_error=maxf(largest_error,absf(decoded-swamp.marsh_surface_height(x,z)))
			check(largest_error<.0015,"Depth texture follows actual rendered/collider triangles to millimetre precision: "+str(largest_error))
		var mud_node:=swamp.get_node_or_null("ShallowMudBed") as MeshInstance3D
		var mud_material:=mud_node.material_override as ShaderMaterial if mud_node!=null else null
		check(mud_material!=null and mud_material.get_shader_parameter("marsh_fields")==fields,"Mud and water use the same tiny organic/silt data; no duplicate resource")
		var environment_count:=0
		var sunlight_count:=0
		for child in swamp.get_children():
			if child is DirectionalLight3D:sunlight_count+=1
			if child is WorldEnvironment:
				environment_count+=1
				var sky_material:=child.environment.sky.sky_material as ProceduralSkyMaterial
				check(sky_material!=null and sky_material.sky_cover!=null and sky_material.sky_cover.get_size()==Vector2(512,256),"Static low-resolution cloud cover on the existing sky")
				check(child.environment.fog_enabled and child.environment.fog_density<=.02,"Humidity does not hide the navigable foreground")
		check(environment_count==1 and sunlight_count==1,"No additional lighting or reflection pass")

	check(backdrop_batches>0 and backdrop_batches<=3 and backdrop_triangles<=7200,"Distant canopy stays within its small draw and triangle budget")
	check(backdrop_batches==1 and backdrop_triangles==56*6,"Entire distant canopy is one shared batch and just 336 triangles")
	check(foliage_batches==9 and foliage_triangles<=120000,"All Low marsh foliage keeps nine material batches and a bounded total triangle count")
	check(foliage_instances=={"tree_oak_dark":56,"tree_oak_soft":21,"tree_palmDetailedTall":11,"plant_bushDetailed":67,"grass_large":155,"grass_leafsLarge":190},"Only nonphysical far backdrop count changes; every original foreground placement count stays exact")
	# The headless renderer need not retain GPU instance transforms; verify the
	# same placement data supplied to each batch instead.
	var exterior:=true
	for placement in swamp.distant_hammock_placements():
		if absf(placement.origin.x)<19.0 and absf(placement.origin.z)<23.0:exterior=false
	check(exterior,"Distant trees remain well outside the authored marsh enclosure")
	var skirt:=swamp.get_node_or_null("MarshDistantGround") as MeshInstance3D
	check(skirt!=null and skirt.get_child_count()==0 and skirt.position.y+skirt.mesh.size.y/2.0<-.02 and skirt.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Distant ground is visual-only and below the existing shallow bed")
	# No decorative trail slabs over a different invisible floor: every
	# shoreline, dry route and shallow bed is one real terrain surface.
	var bed:=swamp.get_node_or_null("ShallowMudBed") as MeshInstance3D
	check(bed!=null and bed.mesh is ArrayMesh,"Mile Nine has continuous, triangulated ground")
	if bed!=null and bed.mesh is ArrayMesh:
		check(swamp.get_node_or_null("MarshBankMargins")==null and bed.mesh.get_surface_count()==1,"No separate floating bank or overlapping trail surfaces")
		var arrays:=bed.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var all_up:=true
		var inner_clearance:=true
		for normal in normals:
			if normal.y<.95:all_up=false;break
		for vertex in vertices:
			if absf(vertex.x)<=10.8 and vertex.y>.023:inner_clearance=false
		check(vertices.size()==2009 and indices.size()==11520 and all_up and inner_clearance,"Terrain uses at most 3840 gentle triangles and preserves interior navigation clearance")
		var bounds:=bed.mesh.get_aabb()
		check(bounds.position.y<-.02 and bounds.end.y>.05 and bounds.end.y<.16 and is_equal_approx(bounds.size.x,28.0) and is_equal_approx(bounds.size.z,36.0),"Continuous peat grade meets shallow water within the original field footprint")
		var body:=bed.get_node_or_null("Solid") as StaticBody3D
		var ground_shape:=body.get_child(0).shape as ConcavePolygonShape3D if body!=null else null
		check(body!=null and body.collision_layer==17 and ground_shape!=null and ground_shape.get_faces()==bed.mesh.get_faces(),"Physics triangles exactly match visible earth, with original movement and cover layers")
		# Former slab boundaries, evidence approaches, central and outer
		# shallows. Compare real physics queries to the rendered triangle
		# interpolation, including dry land around the cabinet and tracks.
		for spot in [Vector2(-4,5.6),Vector2(-4.25,6.7),Vector2(-3.52,3),Vector2(-3.48,3),Vector2(-2,-4.5),Vector2(-.52,0),Vector2(-.48,0),Vector2(-2,-8.4),Vector2(7,-9.2),Vector2(7,-12.5),Vector2(-5.5,5.5),Vector2(10.4,3)]:
			var ground_ray:=PhysicsRayQueryParameters3D.create(Vector3(spot.x,.30,spot.y),Vector3(spot.x,-.3,spot.y),1)
			var ground_hit: Dictionary=space.intersect_ray(ground_ray)
			check(not ground_hit.is_empty() and ground_hit.get("collider")==body and absf(ground_hit.position.y-swamp.marsh_surface_height(spot.x,spot.y))<.002,"Ground contact exactly matches surface at "+str(spot))
		for dry in [Vector2(-4,5.6),Vector2(-4.25,6.7),Vector2(-2,-8.4),Vector2(7,-9.2),Vector2(7,-12.5)]:
			check(swamp.marsh_surface_height(dry.x,dry.y)>.004,"Evidence approach is exposed earth, not submerged beneath opaque water: "+str(dry))
		var track_count:=0
		for child in swamp.get_children():
			if child.get_meta("ground_track",false):
				track_count+=1
				check(absf(child.position.y-child.mesh.size.y*.5-swamp.marsh_surface_height(child.position.x,child.position.z))<.002,"Track marks rest on the real ground instead of hovering")
		check(track_count==12,"The existing visible track markers are preserved")
	var deck: StaticBody3D=swamp.get_node("ContinuousDeckCollision")
	var deck_collision: CollisionShape3D=deck.get_child(0)
	var deck_shape: BoxShape3D=deck_collision.shape
	check(deck.position.is_equal_approx(Vector3(0,0,10.37)) and deck_shape.size.is_equal_approx(Vector3(2.4,.3,7.46)) and deck.collision_layer==17,"Existing boardwalk collision is unchanged")
	# The existing access information must be visible ahead of the arrival,
	# rather than only behind the player. Signs are mounted outside the clear route.
	var arrival:=Vector3(0,1.78,12)
	check(get_nodes_in_group("field_wayfinding").size()==2,"Two physical directional markers at the boardwalk fork")
	for spec in [["WestPathMarker","← WEST PATH","OPEN",-1.0],["EastBankMarker","EAST BANK →","CLOSED\nASK QUINN",1.0]]:
		var marker:=swamp.get_node_or_null(spec[0]) as Node3D
		var mount:=swamp.get_node_or_null(spec[0]+"Mount") as MeshInstance3D
		check(marker!=null and mount!=null,"Each sign is attached to an existing rail endpoint")
		if marker==null or mount==null:continue
		var board:=marker.get_child(0) as MeshInstance3D
		var heading:=marker.get_child(1) as Label3D
		var status:=marker.get_child(2) as Label3D
		var side: float=spec[3]
		check(heading.text==spec[1] and status.text==spec[2] and not heading.shaded and heading.font_size*heading.pixel_size>=.14,"Route sign has clear world-space direction and access status")
		var header:=marker.get_node("SignHeader") as MeshInstance3D
		var heading_bounds: AABB=heading.transform*heading.get_aabb()
		var header_bounds: AABB=header.transform*header.get_aabb()
		check(heading_bounds.position.y>=header_bounds.position.y+.005 and heading_bounds.end.y<=header_bounds.end.y-.005,"Directional glyphs stay fully over the dark contrast strip")
		var status_bounds:AABB=status.transform*status.get_aabb()
		var board_bounds: AABB=board.transform*board.get_aabb()
		check(status_bounds.position.x>=-board.mesh.size.x*.5+.03 and status_bounds.end.x<=board.mesh.size.x*.5-.03 and status_bounds.position.y>=board_bounds.position.y+.02 and status_bounds.end.y<=header_bounds.position.y-.012,"Larger access text fits its lower visual panel without overlapping the directional header")
		var heading_ink:float=heading.modulate.srgb_to_linear().get_luminance()
		var header_ink:float=header.material_override.albedo_color.srgb_to_linear().get_luminance()
		var status_ink:float=status.modulate.srgb_to_linear().get_luminance()
		var backing_ink:float=board.material_override.albedo_color.srgb_to_linear().get_luminance()
		check((maxf(heading_ink,header_ink)+.05)/(minf(heading_ink,header_ink)+.05)>4.5 and (maxf(status_ink,backing_ink)+.05)/(minf(status_ink,backing_ink)+.05)>4.5,"Primary and secondary route text both meet contrast")
		# At the actual arrival camera, preserve a useful world-space type
		# angle even when the browser scales the game into a narrow portrait.
		# Old secondary em=.08 m (roughly 0.86 degrees). The revised status
		# is at least .129 m and no closer to the player or route.
		var heading_angle:=rad_to_deg(atan2(heading.font_size*heading.pixel_size,arrival.distance_to(heading.global_position)))
		var status_angle:=rad_to_deg(atan2(status.font_size*status.pixel_size,arrival.distance_to(status.global_position)))
		check(heading_angle>=1.50 and status_angle>=1.35,"Arrival view has materially larger directional and access text")
		check(absf(board_bounds.end.y-.20)<.002 and absf(board.mesh.size.x-1.12)<.002,"Visual panel only extends downward, original upper edge/width and route preserved")
		check(marker.global_basis.z.dot((arrival-marker.global_position).normalized())>.9 and marker.position.z<arrival.z,"Route sign faces the arriving player")
		check(absf(marker.position.x)-board.mesh.size.x*.5>=1.12 and signf(marker.position.x)==side,"Sign stays outside the clear boardwalk")
		check(mount.position.is_equal_approx(Vector3(side*1.15,1.0,7)) and mount.get_child_count()==0,"Visual upright continues the original end post without new collision")
		check(board.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mount.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No added shadow passes for the route information")
		for part in marker.get_children():
			check(part.get_child_count()==0 and not part is CollisionObject3D,"Wayfinding never adds movement or vision blockers")
		var sight:=PhysicsRayQueryParameters3D.create(arrival,heading.global_position,16)
		check(space.intersect_ray(sight).is_empty(),"Arrival sightline reaches each directional placard")
	verify_field_dressing(swamp)
	var request:=swamp.get_node_or_null("EastBankAccessRequest") as StaticBody3D
	check(request!=null and request.collision_layer==2 and request.get_meta("interaction","")=="wetland_escort","The legitimate escort action is available at the public-side mark, not just attached to the moving guard")
	if request!=null:
		check(not Rect2(2,-14,9,12).has_point(Vector2(request.position.x,request.position.z)),"Request point lies outside the unchanged restricted bank")
		check(request.position.is_equal_approx(Vector3(1.70,1.05,7.0725)) and request.position.is_equal_approx(swamp.get_node("EastBankMarker").position) and (request.get_child(0).shape as BoxShape3D).size.is_equal_approx(Vector3(1.12,.40,.13)),"Original interaction position and box remain exact despite enlarged visual panel")
	check(swamp.has_method("set_access_guidance"),"Visible wayfinding follows saved permission")
	if swamp.has_method("set_access_guidance"):
		swamp.set_access_guidance(restored.escorted)
		var granted:Label3D=swamp.get_node("EastBankMarker").get_child(2)
		check(granted.text=="SUPERVISED\nACCESS" and request!=null and request.get_meta("label","")=="Review supervised bank access","Reloaded authorized state updates sign and interaction label, not the public closure boundary")
		await process_frame
		var granted_bounds:AABB=granted.transform*granted.get_aabb()
		var granted_board:MeshInstance3D=swamp.get_node("EastBankMarker").get_child(0)
		var granted_header:MeshInstance3D=swamp.get_node("EastBankMarker/SignHeader")
		var board_bounds:AABB=granted_board.transform*granted_board.get_aabb()
		var header_bounds:AABB=granted_header.transform*granted_header.get_aabb()
		check(granted.font_size*granted.pixel_size>=.129 and granted_bounds.position.x>=board_bounds.position.x+.03 and granted_bounds.end.x<=board_bounds.end.x-.03 and granted_bounds.position.y>=board_bounds.position.y+.02 and granted_bounds.end.y<=header_bounds.position.y-.012,"Authorized text uses the same large clear lower panel and fully fits")
		swamp.set_access_guidance(false)
		check(granted.text=="CLOSED\nASK QUINN","A new not-yet-authorized inspection shows the request again")
	var deck_route:=PhysicsRayQueryParameters3D.create(Vector3(0,.8,12),Vector3(0,.8,5.6),1)
	check(space.intersect_ray(deck_route).is_empty(),"Existing boardwalk route stays clear through the fork")
	var ground=PhysicsRayQueryParameters3D.create(Vector3(0,2,12),Vector3(0,-1,12),1)
	check(not space.intersect_ray(ground).is_empty(),"Arrival boardwalk has solid collision")
	var cover=PhysicsRayQueryParameters3D.create(Vector3(5.3,.8,-4),Vector3(5.3,.8,-9),16)
	check(not space.intersect_ray(cover).is_empty(),"Natural cover blocks sight at crouch height")
	var player=load("res://scripts/player.gd").new();player.settings=load("res://scripts/game_settings.gd").new("user://wetland-test-controls.cfg");root.add_child(player);player.position=Vector3(0,.2,12)
	await swamp.initialize(player,state)
	check(swamp.initialized and swamp.navigation.path(Vector3(4,0,-4),Vector3(7,0,-10)).size()>0,"Survey patrol has physical navigation")
	check(swamp.guard.restricted_bounds==Rect2(2,-14,9,12) and swamp.guard.route.size()==5,"Public request guidance does not expand or remove the original guard restriction")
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
	# Walk both directions over the original west slab edge and across the
	# old trail/pad junction. The ground is now real collision, so checking
	# the capsule catches seam snag, wrong normals or raised floor blockers.
	player.position=Vector3(-2,.10,5.6);player.velocity=Vector3.ZERO
	for i in range(10):await physics_frame
	Input.action_press("left")
	for i in range(44):await physics_frame
	Input.action_release("left")
	check(player.position.x< -4.0 and absf(player.position.y-swamp.marsh_surface_height(player.position.x,player.position.z))<.02,"Walk across old west slab edge without a lip or hovering")
	Input.action_press("right")
	for i in range(44):await physics_frame
	Input.action_release("right")
	check(absf(player.position.x+2.0)<.25,"Walk back across the same grade")
	player.position=Vector3(-2,.10,-2);player.velocity=Vector3.ZERO
	for i in range(10):await physics_frame
	Input.action_press("forward")
	for i in range(120):await physics_frame
	Input.action_release("forward")
	check(player.position.z< -7.8 and absf(player.position.y-swamp.marsh_surface_height(player.position.x,player.position.z))<.02,"Walk continuously through the old northern trail/pad seam")
	# Geometry fixtures supplement, not replace, the fresh browser input route.
	for fixture in [[Vector3(-4,.03,5.6),0.0,-.35,false,"screening"],[Vector3(-2,.03,-8.4),0.0,-.55,false,"cooler_tag"],[Vector3(7,.03,-12.5),PI,-.06,true,"survey_log"],[Vector3(7,.03,-9.2),0.0,-.35,false,"survey_log"],[Vector3(0,.16,13.1),PI,-.2,false,"wetland_return"],[Vector3(0,.16,8.7),-.82,-.30,false,"wetland_escort"]]:
		player.position=fixture[0];player.yaw=fixture[1];player.pitch=fixture[2];player.set_crouched(fixture[3]);player.velocity=Vector3.ZERO
		for i in range(5):await physics_frame
		check(player.focus_hit().get("id")==fixture[4],"Physical interaction reachable: "+fixture[4])
	await verify_supervised_status(swamp,player,state)
	print("WETLAND PASS / failures ",failures)
	quit(0 if failures==0 else 1)

# The physical sample/return volumes remain exactly the original boxes.
# Dressing must make a location recognizable without changing gameplay.
func verify_field_dressing(swamp: Node3D) -> void:
	for marker_id in ["WestPathMarker","EastBankMarker"]:
		var marker:=swamp.get_node(marker_id) as Node3D
		var post:=swamp.get_node_or_null(marker_id+"OuterPost") as MeshInstance3D
		var cross:=swamp.get_node_or_null(marker_id+"BackBrace") as MeshInstance3D
		check(post!=null and cross!=null,"Cantilever placard has an actual outer support and backing: "+marker_id)
		if post!=null and cross!=null:
			var a:=post.global_transform*post.get_aabb()
			var b:=cross.global_transform*cross.get_aabb()
			var board:=marker.get_child(0) as MeshInstance3D
			var c:=board.global_transform*board.get_aabb()
			check(absf(a.position.y-swamp.marsh_surface_height(post.position.x,post.position.z))<.002 and absf(a.end.y-c.end.y)<.002,"Outer sign post touches actual earth and full board height")
			check(b.intersects(a) and b.intersects(c) and post.get_child_count()==0 and cross.get_child_count()==0,"Sign backing connects visibly with no new movement blockers")
			check(absf(post.position.x)-post.mesh.size.x*.5>1.2,"Outer ground support stays beyond the walking route")
	var cooler:=swamp.get_node_or_null("R3Cooler") as MeshInstance3D
	var cooler_lid:=swamp.get_node_or_null("R3CoolerLid") as MeshInstance3D
	var tag:=swamp.get_node_or_null("R3ProtectedTag") as MeshInstance3D
	check(cooler!=null and cooler_lid!=null and tag!=null,"Cooler parts individually identifiable with readable tag")
	if cooler!=null and cooler_lid!=null:
		var hinge_world:=cooler_lid.to_global(Vector3(0,0,-cooler_lid.mesh.size.z*.5))
		check(absf(hinge_world.y-.483)<.002 and absf(hinge_world.z+10.245)<.002,"Actual rotated lid back edge meets the physical hinge")
		for id in ["R3CoolerHingeLeft","R3CoolerHingeRight"]:
			var hinge:=swamp.get_node_or_null(id) as MeshInstance3D
			check(hinge!=null,"cooler_lid hardware physically attaches to cooler: "+id)
			if hinge!=null:
				var h:=hinge.global_transform*hinge.get_aabb()
				check(h.has_point(Vector3(hinge.position.x,hinge_world.y,hinge_world.z)) and hinge.get_child_count()==0,"Hinge encloses lid pivot without new collider")
		var solid:=cooler.get_node("Solid") as StaticBody3D
		check(cooler.position.is_equal_approx(Vector3(-2,.23,-10)) and solid.get_child(0).shape.size.is_equal_approx(Vector3(.9,.42,.5)),"Original cooler body collision unchanged")
		var tag_print:=swamp.get_node_or_null("R3ProtectedTagPrint") as Label3D
		var body_label:=swamp.get_node_or_null("R3CoolerBodyLabel") as Label3D
		check(tag_print!=null and body_label!=null,"Physical tag and body are visibly identified")
		if tag!=null and tag_print!=null:
			var bounds:=tag_print.get_aabb()
			check(bounds.size.x<tag.mesh.size.x and bounds.size.y<tag.mesh.size.z and absf(tag_print.position.y-(tag.position.y+tag.mesh.size.y*.5))<.003 and not tag_print.shaded,"Readable tag print sits flush and fits entirely on physical paper")
	for spec in [["SurveyDeskCollision",Vector3(7,.4,-11),Vector3(1.4,.8,.7)],["ScreeningCollision",Vector3(-4,.44,4),Vector3(1,.88,.6)]]:
		var proxy:=swamp.get_node_or_null(spec[0]) as MeshInstance3D
		check(proxy!=null and not proxy.visible,"Unchanged field prop collider is distinct from detailed visible furniture: "+spec[0])
		if proxy==null:continue
		var solid:=proxy.get_node_or_null("Solid") as StaticBody3D
		check(proxy.position.is_equal_approx(spec[1]) and solid!=null and solid.collision_layer==17 and solid.get_child(0).shape.size.is_equal_approx(spec[2]),"Field furniture retains exact movement and cover volume: "+spec[0])
	for id in ["SurveyDeskLeg0","SurveyDeskLeg1","SurveyDeskLeg2","SurveyDeskLeg3","ScreeningFoot0","ScreeningFoot1","ScreeningFoot2","ScreeningFoot3"]:
		var leg:=swamp.get_node_or_null(id) as MeshInstance3D
		check(leg!=null,"Field furniture has a real ground-contact support: "+id)
		if leg!=null:
			var bottom: float=leg.position.y-leg.mesh.size.y*.5
			check(absf(bottom-swamp.marsh_surface_height(leg.position.x,leg.position.z))<.004,"Support is grounded on the physical marsh mesh: "+id)
	var tabletop:=swamp.get_node_or_null("SurveyDeskTop") as MeshInstance3D
	var clip:=swamp.get_node_or_null("SurveyClipboardBase") as MeshInstance3D
	var log:=swamp.get_node_or_null("SurveyClipboardPaper") as MeshInstance3D
	var lid:=swamp.get_node_or_null("ScreeningCaseTop") as MeshInstance3D
	var packet:=swamp.get_node_or_null("ScreeningPacket") as MeshInstance3D
	for contact in [[tabletop,clip],[clip,log],[lid,packet]]:
		var support: MeshInstance3D=contact[0]
		var item: MeshInstance3D=contact[1]
		check(support!=null and item!=null,"Readable records have an actual support surface")
		if support!=null and item!=null:
			check(absf((support.position.y+support.mesh.size.y*.5)-(item.position.y-item.mesh.size.y*.5))<.002,"Clipboard or packet physically rests on its supporting surface")
	# Existing field return is visible on both backs of the boardwalk signs.
	# Each plate's actual text faces the approach, fits the board, and remains
	# readable even if the terrain light or tree shadow changes.
	var targets=[
		["SurveyDeskSign","SURVEY LOG",Vector3(7,1.78,-9.2)],
		["SurveyDeskSignBack","SURVEY LOG",Vector3(7,1.30,-12.5)],
		["ScreeningFaceFront","SCREENING / 09",Vector3(-4,1.78,5.6)],
		["ScreeningFaceBack","SCREENING / 09",Vector3(-4,1.78,2.4)],
		["ScreeningFaceSide","SCENE 09",Vector3(-2.6,1.78,4)],
		["ScreeningFaceOtherSide","SCENE 09",Vector3(-5.4,1.78,4)],
		["MetroReturnBoard","RETURN TO METRO",Vector3(0,1.78,13.1)],
		["MileNineEntranceBoard","MILE NINE / MARSH ACCESS",Vector3(0,1.78,12.5)],
	]
	for spec in targets:
		var board:=swamp.get_node_or_null(spec[0]) as MeshInstance3D
		check(board!=null,"A readable plate identifies the destination: "+spec[0])
		if board==null:continue
		var label:=board.get_node_or_null("FaceText") as Label3D
		check(label!=null and label.text.begins_with(spec[1]),"Field plate has actual visible, descriptive text: "+spec[0])
		if label==null:continue
		var a: float=label.modulate.srgb_to_linear().get_luminance()
		var b: float=board.material_override.albedo_color.srgb_to_linear().get_luminance()
		check(not label.shaded and board.material_override.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and (maxf(a,b)+.05)/(minf(a,b)+.05)>4.5,"Field label retains strong contrast without a new light source: "+spec[0])
		var bounds: AABB=label.get_aabb()
		check(bounds.size.x<board.mesh.size.x-.025 and bounds.size.y<board.mesh.size.y-.015,"Field label fits its physical plate: "+spec[0])
		check(label.font_size*label.pixel_size>=.097,"Field plate has enlarged physical type: "+spec[0])
		check(label.global_basis.z.dot((spec[2]-label.global_position).normalized())>.55,"Field plate faces its physical approach: "+spec[0])
	# The native AABB fit is not enough: support posts and brace are in
	# front of the rear label, as observed with actual player camera input.
	# Check projected line-of-sight from the normal approach, including
	# the physical frame and nearby original handrail boxes.
	var eyes: Array[Vector3]=[Vector3(0,1.78,4.8),Vector3(0,1.78,4.0),Vector3(-.45,1.72,5.25),Vector3(.45,1.72,5.25)]
	var rail_boxes: Array[MeshInstance3D]=[]
	for mesh in swamp.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh is BoxMesh and (mesh.mesh.size.is_equal_approx(Vector3(.08,.08,6)) or mesh.mesh.size.is_equal_approx(Vector3(.12,.75,.12))):rail_boxes.append(mesh)
	for marker_id in ["WestPathMarker","EastBankMarker"]:
		var marker:=swamp.get_node_or_null(marker_id) as Node3D
		var board:=marker.get_child(0) as MeshInstance3D
		var blockers: Array[MeshInstance3D]=rail_boxes.duplicate()
		for suffix in ["Mount","OuterPost","BackBrace"]:blockers.append(swamp.get_node(marker_id+suffix) as MeshInstance3D)
		for line in [["ReturnFace","RETURN",.155],["ReturnDestination","MIAMI METRO",.105]]:
			var label:=marker.get_node_or_null(line[0]) as Label3D
			check(label!=null and label.text==line[1] and not label.shaded and label.global_basis.z.dot(Vector3.FORWARD)>.99,"Reverse marker text faces the return path: "+marker_id+" / "+line[0])
			if label==null:continue
			var bounds:=label.transform*label.get_aabb()
			var panel:=board.transform*board.get_aabb()
			check(bounds.position.x>=panel.position.x+.03 and bounds.end.x<=panel.end.x-.03 and bounds.position.y>=panel.position.y+.02 and bounds.end.y<=panel.end.y-.015 and label.font_size*label.pixel_size>=line[2],"Return line is large and contained by the existing placard: "+marker_id+" / "+line[0])
			var a:=label.modulate.srgb_to_linear().get_luminance()
			var b: float=board.material_override.albedo_color.srgb_to_linear().get_luminance()
			check((maxf(a,b)+.05)/(minf(a,b)+.05)>4.5,"Reverse direction has sufficient contrast on both pale and ochre placards")
			check(label_clear_from_views(label,blockers,eyes),"Projected rear lettering clears actual posts/brace/rails: "+marker_id+" / "+line[0])
	var entrance:Label3D=swamp.get_node("MileNineEntranceBoard/FaceText")
	var return_board:MeshInstance3D=swamp.get_node("MetroReturnBoard")
	var entrance_board:MeshInstance3D=swamp.get_node("MileNineEntranceBoard")
	var entrance_bounds:=entrance.transform*entrance.get_aabb()
	check(entrance_bounds.position.y>=-entrance_board.mesh.size.y*.5+.02 and entrance_bounds.end.y<=entrance_board.mesh.size.y*.5-.012,"Entrance lettering fits within its existing support board")
	check(label_clear_from_views(entrance,[return_board],[Vector3(0,1.78,4.8),Vector3(0,1.78,12.5),Vector3(0,1.78,13.1)]),"Both concise entrance lines clear the physically nearer return plaque from normal crossing/return views")
	var triangles:=0
	for part in get_nodes_in_group("field_dressing"):
		if part is MeshInstance3D:
			triangles+=int(part.mesh.get_faces().size()/3.0)
			check(part.mesh is BoxMesh and part.material_override is StandardMaterial3D,"Field dressing stays within lightweight opaque boxes and reusable materials")
	check(triangles>0 and triangles<=420,"Prop and wayfinding source geometry stays within 420 triangles before batching")
	for spec in [["SurveyDeskSign",-10.66],["SurveyDeskSignBack",-11.34]]:
		var board:=swamp.get_node_or_null(spec[0]) as MeshInstance3D
		if board!=null:
			var rear: float=(board.global_transform*Vector3(0,0,-board.mesh.size.z*.5)).z
			check(absf(rear-spec[1])<.002,"Survey sign is attached flush to the supported apron: "+spec[0])
	check(swamp.find_children("*","Light3D",true,false).size()==1,"Field dressing adds no light or shadow-rendering source")

# Conservatively project the entire glyph rectangle into the player's view.
# A mesh AABB intersection before a sampled point means its solid visual
# frame can obscure that part of the text, even if no collider was changed.
func label_clear_from_views(label:Label3D,blockers:Array[MeshInstance3D],eyes:Array[Vector3])->bool:
	var bounds:=label.get_aabb()
	for eye in eyes:
		for u in [0.0,.5,1.0]:
			for v in [0.0,.5,1.0]:
				var local_point:=Vector3(bounds.position.x+bounds.size.x*u,bounds.position.y+bounds.size.y*v,0)
				var point:Vector3=label.global_transform*local_point
				for blocker in blockers:
					var volume:AABB=blocker.global_transform*blocker.get_aabb()
					if volume.intersects_segment(eye,point)!=null:return false
	return true
