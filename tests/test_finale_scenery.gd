extends SceneTree
var failures:=0

# The checked-in original artist source is deliberately outside the base
# export. Import it here only to test geometry and the scoped scene hook;
# the optional-pack integration separately proves PCK mounting.
class HarborArtFixture extends Node:
	var bad:=false
	var calls:=0
	func make_scene(id: String) -> Node3D:
		calls+=1
		if id!="harbor_waterfront_facades":return null
		if bad:
			var rejected:=Node3D.new()
			rejected.add_child(Camera3D.new())
			return rejected
		var file:="res://art-source/high_detail/harbor/harbor_waterfront_facades.glb"
		var document:=GLTFDocument.new()
		var state:=GLTFState.new()
		if document.append_from_buffer(FileAccess.get_file_as_bytes(file),"",state)!=OK:return null
		return document.generate_scene(state)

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
			check(stage.get_node_or_null("CoveredFigure")==null and stage.get_node_or_null("FigureHead")==null,"Dialogue scene removes both abstract figure primitives")
			var mercer:=stage.get_node_or_null("MercerDialogue") as Node3D
			check(mercer!=null,"Neutral dialogue scene uses the original recognizable Mercer")
			if mercer!=null and camera!=null:
				var visuals:=mercer.find_children("*","MeshInstance3D",true,false)
				if mercer is MeshInstance3D:visuals.append(mercer)
				var triangles:=0
				var bounds:=AABB()
				var first:=true
				for visual:MeshInstance3D in visuals:
					triangles+=visual.mesh.get_faces().size()/3
					var current:=visual.global_transform*visual.mesh.get_aabb()
					bounds=current if first else bounds.merge(current)
					first=false
				check(triangles>=10000 and triangles<=12000,"Dialogue uses one bounded static existing Mercer mesh")
				check(absf(bounds.position.y)<.02 and bounds.end.y>1.2 and bounds.end.y<1.5,"Seated original character is grounded at plausible height")
				var face:=Vector3(bounds.get_center().x,bounds.end.y-.12,bounds.get_center().z-.18)
				var point:=camera.unproject_position(face)/root.get_visible_rect().size
				check(not camera.is_position_behind(face) and point.x>.46 and point.x<.93 and point.y>.12 and point.y<.72,"Recognizable face stays in view beyond the left reader")
				check(mercer.find_children("*","CollisionObject3D",true,false).is_empty() and mercer.find_children("*","AnimationPlayer",true,false).is_empty(),"Neutral original pose has no gameplay interaction or animation controller")
				check(stage.find_children("*","Light3D",true,false).size()==3,"Dialogue uses original three-light budget")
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
				check(stage.has_method("board_camera_pose"),"Harbor provides a real authored multi-frame cinematic camera path")
				if stage.has_method("board_camera_pose"):
					var previous: Vector3=camera.position
					var traveled:=0.0
					for sample in range(25):
						var pose: Transform3D=stage.board_camera_pose(sample/24.0)
						traveled+=pose.origin.distance_to(previous)
						previous=pose.origin
						check(pose.origin.y>1.45 and pose.basis.is_finite(),"Boarding motion stays in a stable scenic camera volume")
						for child in stage.get_children():
							if child is MeshInstance3D and child.name not in ["HarborTwilight","Water"]:
								var bounds: AABB=child.transform*child.mesh.get_aabb()
								# Batched lamp caps span empty space between separate
								# posts; test physical triangle clearance only if the
								# coarse combined bounding box intersects.
								if bounds.grow(.15).has_point(pose.origin):
									var vertices: PackedVector3Array=child.mesh.get_faces()
									for v in range(0,vertices.size(),3):
										var a: Vector3=child.transform*vertices[v]
										var b: Vector3=child.transform*vertices[v+1]
										var c: Vector3=child.transform*vertices[v+2]
										check(point_triangle_distance(pose.origin,a,b,c)>.14,"Cinematic camera clears actual scenic triangle: "+str(child.name))
					check(traveled>5.0 and stage.board_camera_pose(0).is_equal_approx(camera.transform) and stage.board_camera_pose(1).is_equal_approx(boat_camera.transform),"Continuous scenic movement connects original views exactly")
			# Reflection deliberately frames its own deck and rail, not blank
			# water. Check actual rays against the boat triangles, avoiding the
			# previous cabin face occupying the camera near plane.
			if boat_camera!=null:
				check(boat_camera.position.y>=stage_bounds(stage,"BoatSilhouette").end.y+.35,"Boat reflection eye clears the hull")
				var screen_rect:=root.get_visible_rect()
				var cue_count:=0
				var visible_cues: Dictionary={}
				for id: String in ["BoatSafetyRails","CabinWindowFrames","AftDeckInsert"]:
					var part:=stage.get_node_or_null(id) as MeshInstance3D
					if part==null:check(false,"Missing scenic landmark: "+id);continue
					for vertex: Vector3 in part.mesh.get_faces():
						var world:=part.global_transform*vertex
						if not boat_camera.is_position_behind(world):
							var p:=boat_camera.unproject_position(world)/screen_rect.size
							if p.x>.40 and p.x<.98 and p.y>.40 and p.y<.98:
								visible_cues[id]=visible_cues.get(id,0)+1
								cue_count+=1
				check(visible_cues.get("BoatSafetyRails",0)>12 and visible_cues.get("CabinWindowFrames",0)>12,"Aboard view includes both fitted rail and cabin framing")
				check(cue_count>6,"Aboard view has actual rail/deck/cabin landmarks visible beyond the story reader")
				for cue: Vector2 in [Vector2(.5,.5),Vector2(.15,.15),Vector2(.85,.15),Vector2(.15,.85),Vector2(.85,.85),Vector2(.45,.9),Vector2(.95,.55)]:
					var origin:=boat_camera.global_position
					var direction:=boat_camera.project_ray_normal(screen_rect.size*cue)
					for id: String in ["BoatSilhouette","BoatPaleCabin","CabinWindow","CabinOverhang","CabinWindowFrames","BoatSafetyRails","CockpitBenchBase","CockpitBenchCushions","AftCockpitRim"]:
						var m:=stage.get_node(id) as MeshInstance3D
						var verts: PackedVector3Array=m.mesh.get_faces()
						for i in range(0,verts.size(),3):
							var hit=Geometry3D.ray_intersects_triangle(origin,direction,m.global_transform*verts[i],m.global_transform*verts[i+1],m.global_transform*verts[i+2])
							if hit is Vector3:check(origin.distance_to(hit)>.22,"Reflection camera clears nearby geometry: "+id)
				check(not boat_camera.is_position_behind(Vector3(8,1,-20)),"Reflection looks outward toward the skyline")

			var harbor_lights:=0
			for child in stage.get_children():
				if child is Light3D:harbor_lights+=1
			check(harbor_lights==4,"Visibility improvements reuse all four original harbor lights")
		for child in stage.get_children():
			check(child is MeshInstance3D or child is Light3D or child is Camera3D or (child.name=="MercerDialogue" and child is Node3D),"Scenic stage is static and contains no gameplay nodes")
		check(stage.get_node_or_null("Player")==null,"Scene does not create controls or travel")
		stage.free()
	verify_set_contact()
	verify_harbor_dock_detail()
	verify_optional_waterfront()
	print("FINALE / HARBOR SCENERY: %d failures"%failures)
	quit(1 if failures else 0)

const MARINA_PARTS: Array[String]=["MarinaTimber","MarinaIron","MarinaBumpers","MarinaPaint","MarinaGlass","MarinaFarMass","MarinaPracticalDetail"]
func marina_nodes(stage:Node3D)->Array[int]:
	var result:Array[int]=[]
	for id:String in MARINA_PARTS:
		var part:=stage.get_node_or_null(id) as MeshInstance3D
		if is_instance_valid(part):result.append(part.get_instance_id())
	return result

# Actual V15 capture exposed an aerial floating mast and a visually empty
# quayside. The additions must be visibly grounded scenery, not new game nodes.
func verify_harbor_dock_detail() -> void:
	var stage:Node3D=preload("res://scripts/harbor_epilogue_scene.gd").new()
	root.add_child(stage)
	var quay:=stage_bounds(stage,"Quayside")
	var arrival:Camera3D=stage.get_node("HarborCamera")
	# Antenna bottoms attach to the roof/cap of the actual numbered towers.
	for spec:Array in [[-7.5,10.3,3,-37.4],[4.3,10.9,5,-37.1],[16.3,9.8,7,-38.0]]:
		var i:int=spec[2]
		var cap:float=0.0 if i%3==0 else .50+.22*float(i%3)
		var roof:float=.145+float(spec[1])+cap
		var z:float=float(spec[3])-.06
		check(near_vertex(stage,"MarinaFarMass",Vector3(float(spec[0])+.06,roof-.005,z+.06),.012),"Tower %d antenna base touches its actual roof, not the sky"%i)
	# The actual far skyline should have separated depth tiers, and its
	# opaque single batch must contain genuinely differing facade colors.
	var far:=stage.get_node("MarinaFarMass") as MeshInstance3D
	var arrays:Array=far.mesh.surface_get_arrays(0)
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
	var distinct:Dictionary={}
	for color in colors:distinct[color]=true
	check(far.get_aabb().size.z>=8.5 and distinct.size()>=7 and colors.size()==arrays[Mesh.ARRAY_VERTEX].size(),"Far skyline uses genuinely staggered depth and multiple opaque facade tones rather than a silhouette slab")
	check(far.material_override is StandardMaterial3D and far.material_override.vertex_color_use_as_albedo and far.mesh.get_surface_count()==1,"Depth and front/side facade articulation reuse one original non-shadowing draw")
	# Validate actual triangle indices, not merely unreferenced vertex data
	# left when an indexed box batch is combined with direct-written quads.
	for spec:Array in [[-24.2,4.3,5.8,-33.6,2.7],[-18.2,2.7,9.1,-36.9,3.1],[-12.8,4.1,7.0,-34.8,2.3],[-7.5,2.5,10.3,-37.4,3.2],[-1.9,5.1,7.6,-33.3,2.4],[4.3,2.9,10.9,-37.1,2.8],[10.5,4.4,6.6,-34.6,2.6],[16.3,2.6,9.8,-38.0,3.2],[22.3,4.6,7.2,-33.7,2.2]]:
		for side:float in [-1.0,1.0]:
			var x:float=spec[0]+side*spec[1]*.36-spec[1]*(.077 if side<0 else .055)*.5
			var floor_y:float=.145+spec[2]*.11
			var front_z:float=spec[3]+spec[4]*.5+.008
			check(near_vertex(stage,"MarinaFarMass",Vector3(x,floor_y,front_z),.003),"Actual skyline triangle surfaces include each physical facade strip: "+str(x))
	# The two original material batches already contain distant geometry.
	# Count only triangles in the actual new quayside detail envelope, not
	# a guessed model budget, with original camera and deck bounds.
	var mesh_triangles:=0
	var names:Array[String]=["MarinaTimber","MarinaIron","QuayUtilityPaint"]
	var detail_region:=AABB(Vector3(-1.30,.088,2.51),Vector3(4.91,1.01,2.15))
	for id in names:
		var part:=stage.get_node_or_null(id) as MeshInstance3D
		if part==null:check(false,"Visible functional quay detail missing: "+id);continue
		check(part.mesh.get_surface_count()==1 and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"New props reuse the existing matte and unshadowed dock material draws: "+id)
		var vertices:PackedVector3Array=part.mesh.get_faces()
		for i in range(0,vertices.size(),3):
			var within:=true
			for j in 3:within=within and detail_region.has_point(part.transform*vertices[i+j])
			if within:
				mesh_triangles+=1
				for j in 3:
					var v:Vector3=part.transform*vertices[i+j]
					check(v.y>=quay.end.y-.006 and v.y<1.10 and v.x>quay.position.x and v.x<quay.end.x and v.z>quay.position.z and v.z<quay.end.z,"Local deck detail remains supported within original dock")
	check(mesh_triangles>180 and mesh_triangles<=600,"Visible local detail remains under 600 triangles without extra shadow draws")
	print("V16 actual quay detail: ",mesh_triangles," triangles in 2 existing batches + 1 new material batch")
	# Actual visual feet for bench frame, supply crate and locker support each
	# meet the authored top. Camera is not modified just to display them.
	for detail:Array in [["MarinaIron",Vector3(.6-.55,quay.end.y,3.75-.18)],["MarinaTimber",Vector3(-1.215,quay.end.y,4.235)],["MarinaIron",Vector3(2.91,quay.end.y,2.55)]]:
		check(near_vertex(stage,detail[0],detail[1],.10),"Functional deck item has physical visible contact with the original deck: "+detail[0])
	for point:Vector3 in [Vector3(.6,.60,3.75),Vector3(-.95,.35,4.43),Vector3(3.25,.55,2.78)]:
		var uv:=arrival.unproject_position(point)/root.get_visible_rect().size
		check(not arrival.is_position_behind(point) and uv.x>.48 and uv.x<.98 and uv.y>.44 and uv.y<.97,"New deck composition is actually readable in existing arrival camera")
	# Every accessible pose is in front of the remote boxes, and above
	# ordinary dock-side geometry. Bezier controls are also >=.56 Z/1.55 Y
	# by source contract; convex interpolation cannot cross those minima.
	for i in 25:
		var pose:Transform3D=stage.board_camera_pose(float(i)/24.0)
		check(pose.origin.z>=.55 and pose.origin.y>=1.54,"All cinematic camera poses keep omitted distant rear/low underside faces invisible")
	var dressing=preload("res://scripts/harbor_marina_dressing.gd")
	var unsup:SurfaceTool=dressing.batch();var sup:SurfaceTool=dressing.batch();var near:SurfaceTool=dressing.batch()
	var high_at:=Vector3(0,2.25,-12);var high_size:=Vector3(.5,.50,.5)
	dressing.box(unsup,high_size,high_at)
	dressing.box(sup,high_size,high_at,AABB(Vector3(-.5,0,-12.5),Vector3(1,2,1)))
	dressing.box(near,high_size,Vector3(0,2.25,2.0))
	check(unsup.commit().get_faces().size()/3==10 and sup.commit().get_faces().size()/3==8 and near.commit().get_faces().size()/3==12,"Only distant invisible rear and actually supported high underside are removed; near/unsupported geometry retained")
	var water:=stage.get_node("Water") as MeshInstance3D
	var code:String=water.material_override.shader.code
	check("fine_crest" in code and "dock_shadow" in code and "fwidth" in code and "TIME" in code,"Water now contains localized, antialiased moving short crest and dock contact detail")
	check(stage.find_children("*","CollisionObject3D",true,false).is_empty() and stage.find_children("*","Light3D",true,false).size()==4,"Deck dressing leaves gameplay and existing light budget unchanged")
	var label:=stage.get_node_or_null("QuayUtilityPaint/MarinaServiceLabel") as Label3D
	check(label!=null and label.text=="MARINA SERVICE\nPIER 04" and label.position.z>2.98 and label.position.z<3.05 and label.position.y>.35 and label.position.y<.80,"Service label sits on the actual grounded cabinet front")
	stage.free()

func verify_optional_waterfront() -> void:
	var harbor: Node3D=preload("res://scripts/harbor_epilogue_scene.gd").new()
	root.add_child(harbor)
	var pack:=HarborArtFixture.new()
	var anchor:=harbor.get_node("DistantBlock9") as MeshInstance3D
	var camera:=harbor.get_node("BoatCamera") as Camera3D
	var camera_pose:=camera.transform
	var origin:=anchor.position
	var common:=marina_nodes(harbor)
	var quay_detail:MeshInstance3D=harbor.get_node("QuayUtilityPaint")
	check(common.size()==MARINA_PARTS.size(),"All marina scenery is lightweight shared base art, not optional High models")
	check(not harbor.high_detail_active and pack.calls==0 and anchor.visible,"Ordinary Low starts with original skyline and no High scene construction")
	pack.bad=true
	check(not harbor.set_high_detail(true,pack) and anchor.visible and not harbor.high_detail_active,"Invalid nonvisual High scene leaves the complete Low skyline intact")
	pack.bad=false
	var accepted: bool=harbor.set_high_detail(true,pack)
	check(accepted and harbor.high_detail_active and not anchor.visible and anchor.position==origin and camera.transform==camera_pose,"Actual original GLB stages High atomically without replacing camera or named skyline landmark")
	if accepted:
		var detailed:=harbor.get_node_or_null("HighHarborWaterfront") as Node3D
		check(marina_nodes(harbor)==common and harbor.get_node("QuayUtilityPaint")==quay_detail and quay_detail.visible,"High retains same common marina and quay surroundings")
		check(detailed!=null and detailed.find_children("*","CollisionObject3D",true,false).is_empty() and detailed.find_children("*","AnimationPlayer",true,false).is_empty() and detailed.find_children("*","Camera3D",true,false).is_empty(),"High art is scenery only, with no collision, camera or animation")
		var stats={"triangles":0,"surfaces":0,"bounds":AABB(),"first":true}
		check(harbor.inspect_waterfront(detailed,Transform3D.IDENTITY,stats) and harbor.valid_waterfront(stats),"Actual imported material-batched art fits the same distant waterfront volume")
		print("Harbor High optional art: ",stats.triangles," triangles / ",stats.surfaces," surfaces / bounds ",stats.bounds)
		var visible_triangles: int=stats.triangles
		var visible_surfaces: int=stats.surfaces
		for child in harbor.get_children():
			if child is MeshInstance3D and child.visible:
				visible_triangles+=child.mesh.get_faces().size()/3
				visible_surfaces+=child.mesh.get_surface_count()
		check(visible_triangles<=10000 and visible_surfaces<=61,"High replaces Low facade draws under a bounded total scene budget")
		print("Harbor High visible stage: ",visible_triangles," triangles / ",visible_surfaces," surfaces")
		check(harbor.set_high_detail(true,pack) and pack.calls==2,"Repeated High application does not instantiate duplicates")
	check(harbor.set_high_detail(false,pack) and not harbor.high_detail_active and anchor.visible and harbor.get_node_or_null("HighHarborWaterfront")==null and camera.transform==camera_pose,"Low opt-out restores authored scene with no residual High visuals")
	check(harbor.get_node("HarborFoundation").visible,"Common waterfront foundation is independent of optional model swapping")
	check(marina_nodes(harbor)==common and harbor.get_node("QuayUtilityPaint")==quay_detail and quay_detail.visible,"Low restores without duplicating or dropping common marina/quay scenery")
	pack.free()
	harbor.free()

# Verify the *rendered* mesh bounds and vertices, not constants copied from the art.
func stage_bounds(stage: Node, path: String) -> AABB:
	var part:=stage.get_node_or_null(path) as MeshInstance3D
	check(part!=null and part.mesh!=null,"Visible set piece missing: "+path)
	if part==null or part.mesh==null:return AABB()
	return part.transform*part.mesh.get_aabb()

func point_triangle_distance(p: Vector3,a: Vector3,b: Vector3,c: Vector3)->float:
	var n: Vector3=(b-a).cross(c-a).normalized()
	var plane_distance: float=(p-a).dot(n)
	var q: Vector3=p-n*plane_distance
	var inside: bool=(b-a).cross(q-a).dot(n)>=-.00001 and (c-b).cross(q-b).dot(n)>=-.00001 and (a-c).cross(q-c).dot(n)>=-.00001
	if inside:return absf(plane_distance)
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b)),minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p,b,c)),p.distance_to(Geometry3D.get_closest_point_to_segment(p,c,a))))

func near_vertex(stage: Node, path: String, near: Vector3, reach: float) -> bool:
	var part:=stage.get_node_or_null(path) as MeshInstance3D
	if part==null or part.mesh==null:return false
	for vertex: Vector3 in part.mesh.get_faces():
		if (part.transform*vertex).distance_to(near)<=reach:return true
	return false

func touch(upper_base: float, lower_top: float, name: String) -> void:
	check(absf(upper_base-lower_top)<=.006,"No visible air gap/penetration at "+name)

func verify_set_contact() -> void:
	var court: Node3D=preload("res://scripts/courtroom_scene.gd").new()
	root.add_child(court)
	for prefix: String in ["Counsel","Respondent"]:
		var top:=stage_bounds(court,prefix+"Top").end.y
		for i in 2:
			var frame:=stage_bounds(court,prefix+"ChairFrame%d"%i)
			var seat:=stage_bounds(court,prefix+"ChairSeat%d"%i)
			touch(frame.position.y,stage_bounds(court,"CourtFloor").end.y,"chair feet")
			touch(seat.position.y,frame.end.y,"seat on frame")
			touch(stage_bounds(court,prefix+"Paper%d"%i).position.y,top,"papers on desk")
		touch(stage_bounds(court,prefix+"Folder").position.y,top,"folder on desk")
	var judge:=stage_bounds(court,"JudgeChairFrame")
	touch(judge.position.y,stage_bounds(court,"JudgeDais").end.y,"judge frame to dais")
	touch(stage_bounds(court,"JudgeChairSeat").position.y,judge.end.y,"judge seat")
	var witness_frame:=stage_bounds(court,"WitnessChairFrame")
	touch(witness_frame.position.y,stage_bounds(court,"WitnessPlatform").end.y,"witness chair frame to platform")
	touch(stage_bounds(court,"WitnessChairSeat").position.y,witness_frame.end.y,"witness chair seat")
	touch(stage_bounds(court,"JuryBoxBase").position.y,stage_bounds(court,"CourtFloor").end.y,"jury bench feet")
	touch(stage_bounds(court,"JuryBoxSeat").position.y,stage_bounds(court,"JuryBoxBase").end.y,"jury bench cushion")
	for row in 2:
		for side: int in [-1,1]:
			var base:=stage_bounds(court,"GalleryBase%d_%d"%[row,side])
			touch(base.position.y,0,"bench feet")
			touch(stage_bounds(court,"GallerySeat%d_%d"%[row,side]).position.y,base.end.y,"gallery cushion")
	touch(stage_bounds(court,"CourtLightHousings").end.y,stage_bounds(court,"CourtCeiling").position.y,"court light housings")
	var clock:=stage_bounds(court,"GalleryClockCase")
	check(clock.end.z>=stage_bounds(court,"CourtFront").position.z,"Clock case mounts against wall")
	court.free()
	var room: Node3D=preload("res://scripts/finale_scene.gd").new()
	root.add_child(room)
	var ceiling:=stage_bounds(room,"Ceiling").position.y
	var lamp:=stage_bounds(room,"OverheadLamp")
	for side: int in [-1,1]:
		check(near_vertex(room,"CeilingHardware",Vector3(side*1.18,ceiling,-.7),.055),"Ceiling suspension meets slab")
		check(near_vertex(room,"CeilingHardware",Vector3(side*1.18,lamp.end.y+.06,-.7),.055),"Ceiling suspension reaches lamp fixture")
	touch(stage_bounds(room,"Table").position.y,stage_bounds(room,"TablePedestal").end.y,"table supported")
	var frame:=stage_bounds(room,"DialogueChairFrame")
	var seat:=stage_bounds(room,"DialogueChairSeat")
	touch(frame.position.y,stage_bounds(room,"Floor").end.y,"dialogue chair feet")
	touch(frame.end.y,seat.position.y,"dialogue chair seat rests on frame")
	room.free()
	var harbor: Node3D=preload("res://scripts/harbor_epilogue_scene.gd").new()
	root.add_child(harbor)
	var hull:=stage_bounds(harbor,"BoatSilhouette")
	var water:=stage_bounds(harbor,"Water").end.y
	check(hull.position.y<water and hull.end.y>water,"Hull actually crosses the waterline")
	var boat:=harbor.get_node_or_null("BoatSilhouette") as MeshInstance3D
	check(boat!=null and boat.mesh is ArrayMesh,"Harbor landmark uses a shaped hull, not a scaled sphere")
	if boat!=null:
		var corners: PackedVector3Array=boat.mesh.get_faces()
		var narrow:=0.0
		var widest:=0.0
		for v: Vector3 in corners:
			widest=maxf(widest,absf(v.z))
			if v.x>2.50:narrow=maxf(narrow,absf(v.z))
		check(narrow>0 and narrow<widest*.1 and widest>.7,"Bow tapers to a distinctly narrower stem")
		check(corners.size()/3<=180,"Primary boat silhouette stays under 180 painted-hull triangles")
	touch(stage_bounds(harbor,"CabinWindow").position.y,stage_bounds(harbor,"BoatPaleCabin").end.y,"canopy at cabin sill")
	touch(stage_bounds(harbor,"CabinOverhang").position.y,stage_bounds(harbor,"CabinWindow").end.y,"cabin roof")
	# Boat rests alongside the quay; the narrow water gap and waterline
	# stripe ground the hull without adding transport mechanics.
	var quay:=stage_bounds(harbor,"Quayside")
	var dock_mesh:MeshInstance3D=harbor.get_node("Quayside")
	check(dock_mesh.material_override is ShaderMaterial,"Quay has weathered timber, not a grey floor/slab material")
	if dock_mesh.material_override is ShaderMaterial:
		var wood:ShaderMaterial=dock_mesh.material_override
		var grain:=wood.get_shader_parameter("grain_tex") as Texture2D
		var code:String=wood.shader.code
		check(grain!=null and grain.get_size()==Vector2(256,256) and "cross_board" in code and "lengthwise" in code and "fwidth" in code and not "TIME" in code and not "hint_screen_texture" in code and not "ALPHA" in code,"One original small texture, staggered meter-scale static matte deck, antialiased seams; no overlap or extra render pass")
	check(harbor.get_node_or_null("QuaysideSeam0")==null,"The former overlaid slab seams are gone")
	var marina_triangles:=0
	for id:String in MARINA_PARTS:
		var item:=harbor.get_node_or_null(id) as MeshInstance3D
		check(item!=null and item.mesh.get_surface_count()==1 and item.get_child_count()==0 and item.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Marina material batch is static, one surface: "+id)
		if item!=null:marina_triangles+=item.mesh.get_faces().size()/3
	check(marina_triangles<=1600,"Shared marina set dressing uses a bounded triangle budget")
	check(harbor.find_children("*","CollisionObject3D",true,false).is_empty() and harbor.find_children("*","AnimationPlayer",true,false).is_empty(),"Marina set dressing creates no gameplay, transport or animation nodes")
	# Check the actual authored vertices, not the props' nominal dimensions.
	for x:float in [-8.40,-3.55,4.35]:
		check(near_vertex(harbor,"MarinaTimber",Vector3(x,.17-.93*.5,1.18),.14) and near_vertex(harbor,"MarinaTimber",Vector3(x,.17+.93*.5,1.18),.14),"Dock pile passes through visible waterline and reaches its cap")
	for x:float in [-2.85,2.15,4.18]:
		check(near_vertex(harbor,"MarinaIron",Vector3(x,quay.end.y,1.74),.17),"Dock furniture base is visibly grounded on existing quay")
	for x:float in [-9.6,.8,10.75,17.0]:
		check(near_vertex(harbor,"MarinaPaint",Vector3(x,-.16,-13.6),.8),"Distant vessel hull crosses water instead of floating")
	var dock_cam:Camera3D=harbor.get_node("HarborCamera")
	var boat_cam:Camera3D=harbor.get_node("BoatCamera")
	for view_camera:Camera3D in [dock_cam,boat_cam]:
		var seen:=0
		for point:Vector3 in [Vector3(-9.6,2.85,-13.6),Vector3(.8,2.85,-13.4),Vector3(17.0,2.85,-13.8),Vector3(10.75,.73,-13.4)]:
			if not view_camera.is_position_behind(point) and root.get_visible_rect().has_point(view_camera.unproject_position(point)):seen+=1
		check(seen>=2,"Both original harbor camera views include recognizable marina craft and mast silhouettes")
	var gap:=quay.position.z-hull.end.z
	check(gap>.10 and gap<.55,"Scenic launch is alongside quay, not stranded offshore")
	check(boat.mesh.get_surface_count()==3 and harbor.get_node_or_null("WaterlineStripe")==null,"Three adjacent painted hull surfaces, never coplanar stripe overlays")
	var boot: PackedVector3Array=boat.mesh.surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
	var bottom:=INF
	var top:=-INF
	for vertex in boot:bottom=minf(bottom,vertex.y);top=maxf(top,vertex.y)
	check(bottom<.0 and top>.10 and top<.35,"Painted boot/bilge skin crosses the waterline")
	var geometry=preload("res://scripts/harbor_launch.gd")
	for side: int in [-1,1]:
		for x: float in [-2.42,-1.92,-1.43]:
			var a: Vector3=geometry.station_at(x)
			var point: Vector3=geometry.AT+Vector3(x,a.z+.09,side*(a.y-.065))
			check(near_vertex(harbor,"BoatSafetyRails",point,.025),"Rail base contacts authored gunwale")
	var triangles:=0
	var surfaces:=0
	for child in harbor.get_children():
		if child is MeshInstance3D:
			triangles+=child.mesh.get_faces().size()/3
			surfaces+=child.mesh.get_surface_count()
	check(triangles<=6500,"Harbor geometry remains below bounded 6,500 direct triangles")
	check(surfaces<=61,"Low harbor remains within a bounded direct material-surface budget")
	print("Harbor direct geometry: ",triangles," triangles / ",surfaces," surfaces")
	var bays:=harbor.get_node_or_null("HarborWindowBays") as MeshInstance3D
	var bands:=harbor.get_node_or_null("HarborFacadeBands") as MeshInstance3D
	var panes:=harbor.get_node_or_null("HarborWindows") as MeshInstance3D
	check(bays!=null and bands!=null and panes!=null,"Low skyline has organized dark window bays, facade articulation and warm occupied windows")
	if bays!=null and bands!=null and panes!=null:
		check(bays.mesh.get_surface_count()==1 and bands.mesh.get_surface_count()==1 and panes.mesh.get_surface_count()==1,"Low facade detail is batched, not hundreds of individual window nodes")
		check(bays.mesh.get_faces().size()>panes.mesh.get_faces().size(),"Not all architecture windows are illuminated")
		check(stage_bounds(harbor,"HarborWindowBays").position.z<stage_bounds(harbor,"HarborWindows").position.z,"Warm panes sit just in front of dark recesses, no coplanar overlap")
	var foundation:=stage_bounds(harbor,"HarborFoundation")
	var first:=stage_bounds(harbor,"DistantBlock0")
	var last:=stage_bounds(harbor,"DistantBlock11")
	check(foundation.position.y<water and foundation.end.y>.08 and foundation.position.x<first.position.x and foundation.end.x>last.end.x and foundation.position.z<first.end.z and foundation.end.z>first.end.z,"Shared distant retaining ledge meets water and grounds the full frontage")
	var glazing:=harbor.get_node("CabinWindow") as MeshInstance3D
	check(glazing.material_override is ShaderMaterial,"Cabin glazing gains an original opaque sky sheen rather than flat solid color")
	if glazing.material_override is ShaderMaterial:
		var code:String=glazing.material_override.shader.code
		check("fresnel" in code and "pane_height" in code and "ALPHA" not in code and "hint_screen_texture" not in code,"Glazing uses simple height and view-angle variation without transparency or screen passes")
	var sky:=harbor.get_node_or_null("HarborTwilight") as MeshInstance3D
	check(sky!=null and sky.mesh.get_faces().size()==288 and sky.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Horizon wraps both fixed views in 96 unlit triangles")
	harbor.free()
