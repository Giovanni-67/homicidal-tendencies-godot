extends SceneTree
var failures:=0
const JURY_IDS: Array[String]=["GalleryObserver2","GalleryObserver3","JurorOlive","JurorCharcoal","JurorOchre","JurorIndigo"]

# Read-only isolated native source fixture; production service mounts offline
# PackedScenes only after an explicit scene-local High request.
class RawCourtPack extends Node:
	var scope:="courtroom"
	var status:="ready"
	var missing_id:=""
	var invalid_id:=""
	var requests:Array[String]=[]
	func make_scene(id:String)->Node3D:
		requests.append(id)
		if id==missing_id:return null
		if id==invalid_id:return Node3D.new()
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		if doc.append_from_file("res://art-source/high_detail/courtroom/"+id+".glb",state)!=OK:return null
		return doc.generate_scene(state) as Node3D
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	var script: Script=load("res://scripts/courtroom_scene.gd")
	check(script!=null and script.can_instantiate(),"Courtroom scene script compiles")
	if failures>0:quit(1);return
	var stage: Node3D=script.new()
	root.add_child(stage)
	await process_frame
	var wide:=stage.get_node_or_null("CourtroomCamera") as Camera3D
	var witness:=stage.get_node_or_null("WitnessCamera") as Camera3D
	var closing:=stage.get_node_or_null("CourtClosingCamera") as Camera3D
	check(closing!=null,"Official closing has a dedicated quiet composition")
	var dexter:=stage.get_node_or_null("DexterWitness") as Node3D
	check(wide!=null and witness!=null and wide.position.distance_to(witness.position)>1.0,"Both distinct courtroom camera views exist")
	check(dexter!=null and dexter.get_meta("cast_id","")=="dexter","Witness uses the existing approved Dexter identity")
	for observer in [["BatistaGallery","batista"],["DebraGallery","debra"]]:
		var actor:=stage.get_node_or_null(observer[0])
		check(actor!=null and actor.get_meta("cast_id","")==observer[1],"Existing quiet gallery attendee is preserved: "+observer[1])
	for id in ["JudgeDesk","WitnessRailFront","WitnessChairSeat","WitnessChairFrame","CourtDoor1","GalleryObserver3","Mercer","JuryBoxSeat","JuryBoxRail","JuryBoxPlaque"]:
		check(stage.get_node_or_null(id)!=null,"Court landmark exists: "+id)
	var writing_ledge:=stage.get_node_or_null("WitnessWritingLedge") as MeshInstance3D
	var witness_folio:=stage.get_node_or_null("WitnessFolio") as MeshInstance3D
	check(writing_ledge!=null and witness_folio!=null,"Witness is staged at a recognizable furnished witness stand, not a bare rail")
	if writing_ledge!=null and witness_folio!=null:
		var ledge:=writing_ledge.transform*writing_ledge.get_aabb()
		var folio:=witness_folio.transform*witness_folio.get_aabb()
		check(absf(folio.position.y-ledge.end.y)<.015 and ledge.grow(.015).has_point(Vector3(folio.get_center().x,ledge.end.y,folio.get_center().z)),"Witness paper physically rests on the authored ledge")
	for id in ["WitnessPlaque","JuryBoxPlaque"]:
		var label:=stage.get_node_or_null(id) as Label3D
		var backing:=stage.get_node_or_null(id+"Backing") as MeshInstance3D
		check(label!=null and backing!=null and label.font_size>=56 and backing.get_aabb().size.x>=.88,"Actual fitted plaque is legible at scenic camera scale: "+id)
	verify_jury_plaque_read_path(stage,wide,witness)
	verify_witness_plaque_read_path(stage,wide,witness)
	var judge_top:=stage.get_node("JudgeDeskTop") as MeshInstance3D
	check((judge_top.transform*judge_top.get_aabb()).end.y<=1.23,"Grounded bench height exposes the seated judge's torso")
	if wide!=null and dexter!=null:check_subject(wide,dexter.global_position+Vector3.UP*1.52,"Expert on the stand")
	if wide!=null and witness!=null:check(not wide.get_cull_mask_value(2) and witness.get_cull_mask_value(2),"Officer is only visible in outcome")
	verify_furniture(stage)
	var triangles:=0
	var surfaces:=0
	for id in ["Judge","CounselAttorney","RespondentAttorney","Mercer","CourtOfficer","GalleryObserver2","GalleryObserver3"]:
		var extra:=stage.get_node_or_null(id) as Node3D
		check(extra!=null,"Original static court extra: "+id)
		if extra==null:continue
		check(extra.find_children("*","Skeleton3D",true,false).is_empty() and extra.find_children("*","AnimationPlayer",true,false).is_empty(),"No active rigs for seated extras")
		var meshes:=extra.find_children("*","MeshInstance3D",true,false)
		if extra is MeshInstance3D:meshes.append(extra)
		check(meshes.size()==1,id+" is one sparse posed mesh, not primitive body parts")
		for node in meshes:
			var actor:=node as MeshInstance3D
			var mesh:=actor.mesh as ArrayMesh
			check(mesh!=null and mesh.get_surface_count()>=4,id+" has shaped geometry and separate clothing/face materials")
			if mesh==null:continue
			check(actor.layers==(2 if id=="CourtOfficer" else 1),"Figure respects camera layer: "+id)
			for i in mesh.get_surface_count():
				triangles+=mesh.surface_get_array_index_len(i)/3
				surfaces+=1
				var mat:=mesh.surface_get_material(i) as StandardMaterial3D
				check(mat!=null,"Imported clothing/skin material: "+id)
				if mat!=null and mat.resource_name in ["skin","eyes","hair"]:
					check(mat.albedo_texture!=null,"Reviewed external texture loaded: "+id+" / "+mat.resource_name)
			var box:=mesh.get_aabb()
			var head:=actor.to_global(Vector3(0,box.end.y-.105,0))
			var floor_y:=.40 if id=="Judge" else 0.0
			check(absf(actor.to_global(box.position).y-floor_y)<=.025,id+" is physically grounded on its floor or dais")
			if id in ["Judge","Mercer","GalleryObserver2","GalleryObserver3"] and wide!=null:check_subject(wide,head,id+" in wide")
			if id in ["Judge","Mercer","CourtOfficer"] and witness!=null:check_subject(witness,head,id+" in outcome")
			if id=="Judge" and wide!=null and witness!=null:
				var upper_torso:=actor.to_global(Vector3(0,box.end.y-.36,0))
				for camera: Camera3D in [wide,witness]:
					var p:Vector2=camera.unproject_position(head)
					var torso:Vector2=camera.unproject_position(upper_torso)
					var proportion:=absf(p.y-torso.y)/root.get_visible_rect().size.y
					print("Judge upper torso normalized height in ",camera.name,": ","%.4f"%proportion)
					check(proportion>=.038,"Judge's upper body is genuinely larger than V14 in "+camera.name)
					var desk_top:=stage.get_node("JudgeDeskTop") as MeshInstance3D
					var desk_bounds:=desk_top.global_transform*desk_top.get_aabb()
					check(desk_bounds.intersects_segment(camera.global_position,upper_torso)==null,"Judge's upper body is not visually sunk behind the bench in "+camera.name)
				if closing!=null:
					check_subject(closing,head,"Judge in closing")
					var closing_height:=absf(closing.unproject_position(head).y-closing.unproject_position(upper_torso).y)/root.get_visible_rect().size.y
					print("Judge upper torso normalized height in closing: ",closing_height)
					check(closing_height>=.070,"Quiet closing composition gives judge and record more readable emphasis than V15")
					var folio:=stage.get_node("JudgeFolio") as MeshInstance3D
					check_subject(closing,folio.global_position,"Court record in closing")
	check(stage.has_method("set_courtroom_pose"),"Witness has distinct standing/seated courtroom presentation states")
	if stage.has_method("set_courtroom_pose") and dexter!=null:
		var chair:=stage.get_node_or_null("WitnessChairSeat") as MeshInstance3D
		if chair!=null:
			stage.set_courtroom_pose("courtroom_outcome")
			check(dexter.seated and Vector2(dexter.position.x,dexter.position.z).distance_to(Vector2(chair.position.x,chair.position.z))<.06,"Dexter sits in the actual witness chair for the outcome")
			stage.set_courtroom_pose("courtroom_closing")
			check(dexter.seated and Vector2(dexter.position.x,dexter.position.z).distance_to(Vector2(chair.position.x,chair.position.z))<.06,"Closing retains seated witness, no unshown story action")
			stage.set_courtroom_pose("courtroom")
			check(not dexter.seated and (dexter.position-chair.position).dot(chair.basis.z)>.25,"Testimony resumes standing at actual witness rail, never on chair")
	check(triangles>0 and triangles<65000 and surfaces<=60,"Seven extras' total geometry and surface budget")
	print("Seven court extras: ",triangles," imported base triangles / ",surfaces," surfaces / seven static meshes")
	check(stage.get_child_count()<=255,"Court scenery has a bounded direct-node budget")
	print("Court direct nodes: ",stage.get_child_count())
	check(stage.get_node_or_null("Player")==null and stage.get_node_or_null("CustodyInteraction")==null,"Scene contains no gameplay or custody mechanics")
	verify_court_hand_staging(stage)
	verify_separate_witness_station(stage,dexter)
	verify_jury_staging(stage,wide,witness,dexter)
	verify_judge_address(stage,[wide,witness,closing])
	verify_clock_separation(stage,[wide,witness,closing])
	verify_optional_cast(stage,wide,witness,dexter)
	stage.free()
	print("COURTROOM SCENERY: %d failures"%failures)
	quit(1 if failures else 0)
func check_subject(camera: Camera3D, head: Vector3, id: String) -> void:
	var p:Vector2=camera.unproject_position(head)
	var bounds:=root.get_visible_rect()
	check(not camera.is_position_behind(head) and bounds.has_point(p) and p.x>bounds.size.x*.41,id+" is clear of 100/150% scenic reader")
	print(id," normalized x=", "%.3f"%(p.x/bounds.size.x))


# Six original/added quiet profiles with actual model identity, floor support
# and head visibility. Check the real static triangles for head blockers.
func verify_separate_witness_station(stage:Node3D,dexter:Node3D)->void:
	var platform:=stage.get_node("WitnessPlatform") as MeshInstance3D
	var rail:=stage.get_node("JuryBoxRail") as MeshInstance3D
	var dais:=stage.get_node("JudgeDais") as MeshInstance3D
	var chair:=stage.get_node("WitnessChairSeat") as MeshInstance3D
	var box:AABB=platform.global_transform*platform.get_aabb()
	var jury_box:AABB=rail.global_transform*rail.get_aabb()
	var dais_box:AABB=dais.global_transform*dais.get_aabb()
	check(box.end.z<=jury_box.position.z-.05 and box.position.x>=dais_box.end.x+.025,
		"Witness station is a distinct front-of-court bay beside judge, not a row in jury box")
	check(not box.intersects(jury_box) and not box.intersects(dais_box),"Distinct witness platform does not overlap jury rail or dais")
	var judge:=stage.get_node("Judge") as Node3D
	var counsel:=stage.get_node("CounselAttorney") as Node3D
	for kind:String in ["courtroom","courtroom_outcome"]:
		stage.set_courtroom_pose(kind)
		var forward:=Vector3(dexter.global_basis.z.x,0,dexter.global_basis.z.z).normalized()
		for role:Node3D in [judge,counsel]:
			var toward:=role.global_position-dexter.global_position;toward.y=0
			check(forward.dot(toward.normalized())>.70,"Witness naturally addresses "+str(role.name)+" from separate stand: "+kind)
		check(box.grow(.02).has_point(Vector3(dexter.global_position.x,box.end.y,dexter.global_position.z)),
			"Witness remains grounded inside the actual separate station: "+kind)
		if kind=="courtroom_outcome":
			check(dexter.seated and Vector2(dexter.position.x,dexter.position.z).distance_to(Vector2(chair.position.x,chair.position.z))<.06,"Witness chair supports seated outcome in new bay")
	stage.set_courtroom_pose("courtroom")

# A conservative actual-animation screen envelope includes the torso, not
# just the head point; the V16 front-left juror was hidden by his body.
func witness_body_projection(camera:Camera3D,dexter:Node3D)->Rect2:
	var head:Vector3=dexter.view_origin()
	var right:=camera.global_basis.x
	var mid:=head-Vector3.UP*.34
	var lower:=head-Vector3.UP*(.65 if dexter.seated else .88)
	var area:=Rect2(camera.unproject_position(head+right*.12+Vector3.UP*.12),Vector2.ZERO)
	for pt:Vector3 in [head-right*.12+Vector3.UP*.12,head-right*.12-Vector3.UP*.10,
		head+right*.12-Vector3.UP*.10,mid+right*.26,mid-right*.26,lower+right*.24,lower-right*.24]:
		area=area.expand(camera.unproject_position(pt))
	return area

func verify_jury_staging(stage:Node3D,wide:Camera3D,outcome:Camera3D,dexter:Node3D)->void:
	var meshes:Array[MeshInstance3D]=[]
	var roles:Array[Node3D]=[]
	var original_meshes:Dictionary={}
	var new_triangles:=0
	var new_surfaces:=0
	for id:String in JURY_IDS:
		var role:=stage.get_node_or_null(id) as Node3D
		check(role!=null,"Six distinct jury roles are present: "+id)
		if role==null:continue
		var mesh:MeshInstance3D=stage.static_court_mesh(role)
		check(mesh!=null and role.find_children("*","Skeleton3D",true,false).is_empty(),"Juror is a static original baked pose: "+id)
		if mesh==null:continue
		original_meshes[id]=mesh.mesh.get_instance_id()
		var rear:=id in ["JurorCharcoal","JurorOchre","JurorIndigo"]
		var seat:=stage.get_node_or_null("JuryRearSeat" if rear else "JuryBoxSeat") as MeshInstance3D
		check(seat!=null,"Three grounded seats in each jury row: "+id)
		if seat!=null:
			var floor_y:=.30 if rear else 0.0
			var box:AABB=mesh.global_transform*mesh.get_aabb()
			var support:=seat.global_transform*seat.get_aabb()
			check(absf(box.position.y-floor_y)<.025 and absf(support.end.y-(floor_y+.515))<.02,
				"Actual juror feet/seat are grounded at one common row height: "+id)
			check(role.position.z>=support.position.z+.24 and role.position.z<=support.end.z-.24,
				"Seated juror center fits the actual bench length: "+id)
		if id.begins_with("Juror"):
			new_triangles+=int(mesh.mesh.get_faces().size()/3)
			new_surfaces+=mesh.mesh.get_surface_count()
		if id=="GalleryObserver2" and stage.high_detail_active:
			role=stage.get_node("HighGalleryObserverVisual")
			mesh=stage.static_court_mesh(role)
		roles.append(role)
		meshes.append(mesh)
	check(original_meshes.values().size()==6 and original_meshes.values().size()==original_meshes.values().filter(func(id):return original_meshes.values().count(id)==1).size(),
		"Six jurors are six distinct original posed meshes, not duplicate clones")
	check(new_triangles>0 and new_triangles<=25000 and new_surfaces<=28,"Four added static juror meshes stay within explicit render geometry budget")
	print("Four added jurors: ",new_triangles," triangles / ",new_surfaces," surfaces")
	if meshes.size()!=6:return
	var was_seated:bool=dexter.seated
	for camera:Camera3D in [wide,outcome]:
		stage.set_courtroom_pose("courtroom" if camera==wide else "courtroom_outcome")
		var rect:=root.get_visible_rect()
		var witness_head:Vector2=camera.unproject_position(dexter.view_origin())/rect.size
		print("Actual posed witness head in ",camera.name,": ",witness_head)
		check(witness_head.x>.44 and witness_head.x<.94 and witness_head.y>.10 and witness_head.y<.68,"Actual posed witness head is clear of the reader and frame")
		var witness_envelope:=witness_body_projection(camera,dexter)
		var centers:Array[Vector2]=[]
		var clear_heads:=0
		var head_ids:Array[String]=[]
		var blockers:Array[String]=[]
		for i in meshes.size():
			var mesh:=meshes[i]
			var head:=mesh.get_aabb().end.y-.105
			var center:=mesh.to_global(Vector3(0,head,0))
			var proj:=camera.unproject_position(center)
			check(not witness_envelope.grow(8).has_point(proj),"Entire posed witness body clears juror head: "+str(roles[i].name)+" / "+str(camera.name))
			var normalized:=proj/rect.size
			check(not camera.is_position_behind(center) and normalized.x>.42 and normalized.x<.965 and normalized.y>.12 and normalized.y<.70,
				"Juror not cut off by reader or frame: "+str(roles[i].name)+" in "+str(camera.name))
			var clear:=0
			for shift:Vector3 in [Vector3.ZERO,Vector3(.04,.025,0),Vector3(-.04,.025,0)]:
				var target:=mesh.to_global(Vector3(0,head,0)+shift)
				var b:=court_sign_blocker(stage,camera,target,mesh)
				if b.is_empty():clear+=1
				else:blockers.append(str(roles[i].name)+" -> "+b)
			if clear>=2:clear_heads+=1;head_ids.append(str(roles[i].name))
			centers.append(normalized)
			var witness_separation:float=((normalized-witness_head)*Vector2(rect.size.x/rect.size.y,1)).length()
			print("Witness to juror center separation ",roles[i].name," / ",camera.name,": ",witness_separation)
			check(witness_separation>.035,"Actual witness head does not obscure a juror head in "+str(camera.name))
		for i in centers.size():
			for j in range(i+1,centers.size()):
				var difference:Vector2=(centers[i]-centers[j])*Vector2(rect.size.x/rect.size.y,1)
				check(difference.length()>.024,"Distinct jury head silhouettes do not stack in "+str(camera.name))
		print("Court jury ",camera.name," exposed heads ",clear_heads,"/6 ",head_ids," static blockers: ",blockers)
		check(clear_heads==6,"All six actual juror heads have clear static sightlines in "+str(camera.name))
	stage.set_courtroom_pose("courtroom_outcome" if was_seated else "courtroom")

func verify_judge_address(stage:Node3D,cameras:Array)->void:
	var judge:=stage.get_node("Judge") as Node3D
	var forward:=Vector3(judge.global_basis.z.x,0,judge.global_basis.z.z).normalized()
	var counsel:=stage.get_node("CounselAttorney") as Node3D
	var address:=counsel.global_position-judge.global_position;address.y=0
	check(forward.dot(address.normalized())>.87,"Judge naturally addresses counsel rather than staring past the court")
	var top:=stage.get_node("JudgeDeskTop") as MeshInstance3D
	var bounds:=top.global_transform*top.get_aabb()
	var hand_points:=posed_material_points(stage,"Judge")
	var supported:=0
	for point:Vector3 in hand_points:
		if point.y>.815 and point.y<.832 and point.z>.27 and point.z<.53 and absf(point.x)>.05:
			var at:=judge.to_global(Vector3(point.x,0,point.z))
			if at.x>=bounds.position.x-.01 and at.x<=bounds.end.x+.01 and at.z>=bounds.position.z-.01 and at.z<=bounds.end.z+.01:supported+=1
	check(supported>=30,"Reoriented judge hands still contact the real desk's horizontal envelope")
	for camera:Camera3D in cameras:
		if camera==null:continue
		var toward:=camera.global_position-judge.global_position;toward.y=0
		var facing:=forward.dot(toward.normalized())
		print("Judge camera face alignment ",camera.name,": ",facing)
		check(facing>.69,"Judge face is frontal/3-quarter rather than side-on in "+str(camera.name))

# The alleged clock overlap is not assumed. Inspect its actual world bounds
# at each ordinary official view and ensure it never projects over witness.
func verify_clock_separation(stage:Node3D,cameras:Array)->void:
	var clock:=stage.get_node("GalleryClockCase") as MeshInstance3D
	var witness:=stage.get_node("DexterWitness") as Node3D
	var was_seated:bool=witness.seated
	for camera:Camera3D in cameras:
		if camera==null:continue
		stage.set_courtroom_pose("courtroom" if camera.name=="CourtroomCamera" else "courtroom_outcome")
		var center:Vector3=witness.view_origin()
		var p:=camera.unproject_position(center)
		var clock_bounds:=clock.get_aabb()
		var projected:=Rect2()
		var points:=0
		for i in 8:
			var pt:=clock.to_global(clock_bounds.get_endpoint(i))
			if camera.is_position_behind(pt):continue
			var xy:=camera.unproject_position(pt)
			projected=Rect2(xy,Vector2.ZERO) if points==0 else projected.expand(xy)
			points+=1
		var covered:=points>0 and projected.grow(36).has_point(p)
		print("Actual posed witness/clock separation ",camera.name," projected clock corners ",points," covered ",covered)
		check(not covered,"No projected rear wall clock rectangle overlaps the actual witness head in "+str(camera.name))
	stage.set_courtroom_pose("courtroom_outcome" if was_seated else "courtroom")

func verify_optional_cast(stage:Node3D, wide:Camera3D, outcome:Camera3D, dexter:Node3D) -> void:
	var judge:=stage.get_node_or_null("Judge") as Node3D
	var visitor:=stage.get_node_or_null("GalleryObserver2") as Node3D
	var other:=stage.get_node_or_null("GalleryObserver3") as Node3D
	var counsel:=stage.get_node_or_null("CounselAttorney") as Node3D
	var bench:=stage.get_node_or_null("JudgeDeskTop") as MeshInstance3D
	check(is_instance_valid(judge) and is_instance_valid(visitor) and is_instance_valid(other),"Both original static roles present before opt-in")
	if not is_instance_valid(judge) or not is_instance_valid(visitor) or not is_instance_valid(other):return
	var count:=stage.get_child_count()
	var low_signature:=court_low_signature(stage)
	var originals:Dictionary={"judge":judge.transform,"visitor":visitor.transform,"other":other.transform,"bench":bench.transform,"wide":wide.transform,"outcome":outcome.transform,"dexter":dexter.transform}
	var pack:=RawCourtPack.new()
	root.add_child(pack)
	check(not stage.high_detail_active and judge.visible and visitor.visible and counsel.visible and pack.requests.is_empty() and stage.get_node_or_null("CourtFurnitureHigh")==null,"Default Low scene never requests or builds optional characters")
	pack.scope="wetland"
	check(not stage.set_high_detail(true,pack) and pack.requests.is_empty(),"Reject pack outside its scene-local courtroom scope")
	pack.scope="courtroom";pack.status="loading"
	check(not stage.set_high_detail(true,pack) and pack.requests.is_empty(),"No visual activation while pack incomplete")
	pack.status="ready";pack.missing_id="gallery_observer_high"
	check(not stage.set_high_detail(true,pack) and judge.visible and visitor.visible and stage.get_child_count()==count and stage.get_node_or_null("CourtFurnitureHigh")==null,"Missing second model rolls back staged first; both Low originals remain visible")
	pack.missing_id="";pack.invalid_id="gallery_observer_high"
	check(not stage.set_high_detail(true,pack) and judge.visible and visitor.visible and stage.get_child_count()==count and stage.get_node_or_null("CourtFurnitureHigh")==null,"Invalid second mesh cannot partially replace Low or leave an orphan")
	pack.invalid_id="";pack.missing_id="counsel_attorney_high"
	check(not stage.set_high_detail(true,pack) and judge.visible and visitor.visible and counsel.visible and stage.get_child_count()==count and stage.get_node_or_null("CourtFurnitureHigh")==null,"Missing third geometry-only model rolls back both staged original variants")
	pack.missing_id=""
	check(stage.set_high_detail(true,pack) and stage.high_detail_active,"Actual reviewed self-contained High court set activates atomically")
	var hj:=stage.get_node_or_null("HighJudgeVisual") as Node3D
	var hv:=stage.get_node_or_null("HighGalleryObserverVisual") as Node3D
	var hc:=stage.get_node_or_null("HighCounselAttorneyVisual") as Node3D
	check(is_instance_valid(hj) and is_instance_valid(hv) and is_instance_valid(hc) and stage.get_child_count()==count+4 and not judge.visible and not visitor.visible and not counsel.visible and other.visible and stage.get_node_or_null("CourtFurnitureHigh")!=null,"Matched characters and furniture activate together; unchanged third attendee remains")
	if is_instance_valid(hj) and is_instance_valid(hv):
		for spec in [[judge,hj,21704,8,5],[visitor,hv,15186,7,7],[counsel,hc,20026,6,0]]:
			var base_mesh:MeshInstance3D=stage.static_court_mesh(spec[0])
			var high_mesh:MeshInstance3D=stage.static_court_mesh(spec[1])
			check(is_instance_valid(base_mesh) and is_instance_valid(high_mesh),"Raw High models and Low originals are both baked static mesh instances")
			if not is_instance_valid(base_mesh) or not is_instance_valid(high_mesh):continue
			var tris:=0;var textured:=0
			var mesh:=high_mesh.mesh as ArrayMesh
			for i in mesh.get_surface_count():
				tris+=int(mesh.surface_get_array_index_len(i)/3.0)
				var mat:=mesh.surface_get_material(i) as StandardMaterial3D
				if mat.albedo_texture:textured+=1
				if spec[1]==hc:check(not mat.albedo_texture and high_mesh.get_surface_override_material(i)==base_mesh.mesh.surface_get_material(i),"Geometry-only foreground counsel reuses exact original material, without new texture")
			check(tris==spec[2] and mesh.get_surface_count()==spec[3] and textured==spec[4],"Exact raw High triangles, material surfaces, embedded images: "+str(spec[1].name))
			var low_box:AABB=base_mesh.global_transform*base_mesh.get_aabb()
			var high_box:AABB=high_mesh.global_transform*high_mesh.get_aabb()
			check(absf(low_box.position.y-high_box.position.y)<.001 and (low_box.end-high_box.end).length()<.005,"Matched floor/seated pose and furniture envelope on actual models")
			check(high_mesh.layers==base_mesh.layers and high_mesh.cast_shadow==base_mesh.cast_shadow,"Exact existing camera layer/shadow behavior")
			var low_head:=base_mesh.to_global(Vector3(0,base_mesh.get_aabb().end.y-.105,0))
			var high_head:=high_mesh.to_global(Vector3(0,high_mesh.get_aabb().end.y-.105,0))
			check(wide.unproject_position(low_head).distance_to(wide.unproject_position(high_head))<2.0,"Actual High head retains original camera framing")
			print(spec[1].name," actual ",tris," tris / ",mesh.get_surface_count()," surfaces / ",textured," embedded textures / floor ",high_box.position.y)
	if is_instance_valid(hj):
		var high_judge:=posed_material_points(stage,"HighJudgeVisual")
		hand_support(high_judge,1.0,.82,"High Judge left")
		hand_support(high_judge,-1.0,.82,"High Judge right")
	verify_jury_plaque_read_path(stage,wide,outcome)
	verify_witness_plaque_read_path(stage,wide,outcome)
	verify_jury_staging(stage,wide,outcome,dexter)
	verify_high_court_art(stage)
	check(judge.transform==originals.judge and visitor.transform==originals.visitor and other.transform==originals.other and bench.transform==originals.bench and wide.transform==originals.wide and outcome.transform==originals.outcome and dexter.transform==originals.dexter,"Visual swap does not change any original pose, furniture, witness rig or camera")
	var request_count:=pack.requests.size()
	check(stage.set_high_detail(true,pack) and pack.requests.size()==request_count and stage.get_child_count()==count+4,"Idempotent High request creates no duplicates")
	check(stage.set_high_detail(false,null) and not stage.high_detail_active and judge.visible and visitor.visible and counsel.visible and stage.get_child_count()==count and stage.get_node_or_null("HighCounselAttorneyVisual")==null and stage.get_node_or_null("HighJudgeVisual")==null and stage.get_node_or_null("CourtFurnitureHigh")==null,"Low removes all High nodes and restores exact original visibility")
	check(stage.set_high_detail(true,pack) and stage.set_high_detail(false,null) and stage.get_child_count()==count and stage.get_node_or_null("CourtFurnitureHigh")==null,"Repeated High/Low transitions leave no orphan visuals")
	check(court_low_signature(stage)==low_signature,"Reversible High furnishings leave original Low geometry, transform, material and visible state exact")
	root.remove_child(pack);pack.free()

# Actual courtroom furniture silhouettes, not an imported character or route.
func verify_furniture(stage: Node3D) -> void:
	for prefix in ["Counsel","Respondent"]:
		for i in 2:
			var seat:=stage.get_node(prefix+"ChairSeat%d"%i) as MeshInstance3D
			var back:=stage.get_node(prefix+"ChairBack%d"%i) as MeshInstance3D
			check(seat.mesh is ArrayMesh and has_bevel_normals(seat.mesh),"Rounded cushion, not a flat cube: "+seat.name)
			check(back.mesh is ArrayMesh and has_bevel_normals(back.mesh),"Framed chair back, not a blank plank: "+back.name)
			check(absf(seat.get_aabb().size.y-.12)<.001 and absf(seat.get_aabb().size.z-.58)<.001,"Chair cushion retains seat datum and depth")
			check(absf(back.get_aabb().size.x-.62)<.001 and absf(back.get_aabb().size.y-.67)<.001,"Chair frame retains original actor envelope")
			var from:=back.to_global(Vector3(0,0,.12))
			var to:=back.to_global(Vector3(0,0,-.12))
			check(not furniture_hit(back,from,to),"Chair frame leaves a true fitted center opening")
			for id in ["ChairBackPanels","ChairBackPadding"]:
				var inset:=stage.get_node_or_null(id) as MeshInstance3D
				check(inset!=null and furniture_hit(inset,from,to),"Actual facing inset spans the chair frame opening: "+id)
	var top:=stage.get_node("JudgeDeskTop") as MeshInstance3D
	check(top.mesh is ArrayMesh and has_bevel_normals(top.mesh),"Bench has real beveled edge, not a cube")
	check(top.get_aabb().size.is_equal_approx(Vector3(4.15,.12,1.08)),"Judicial bench still preserves same sightline envelope")
	for i in 3:
		var trim:=stage.get_node("JudgeDeskPanel%d"%i) as MeshInstance3D
		check(trim.mesh is ArrayMesh and has_bevel_normals(trim.mesh),"Recessed bench frame has beveled timber joint")
		var from:=trim.to_global(Vector3(0,0,.12))
		var to:=trim.to_global(Vector3(0,0,-.12))
		var insert:=stage.get_node_or_null("JudgeDeskPanelInserts") as MeshInstance3D
		check(not furniture_hit(trim,from,to) and insert!=null and furniture_hit(insert,from,to),"Bench panel is recessed within an actual frame opening")
	for id in ["ChairBackPanels","ChairBackPadding","JudgeDeskPanelInserts"]:
		var part:=stage.get_node_or_null(id) as MeshInstance3D
		check(part!=null and part.mesh is ArrayMesh,"Fitted distinct-material inset batch: "+id)
	var low_triangles:=0
	for id in ["CounselChairSeat0","CounselChairSeat1","CounselChairBack0","CounselChairBack1","RespondentChairSeat0","RespondentChairSeat1","RespondentChairBack0","RespondentChairBack1","ChairBackPanels","ChairBackPadding","JudgeDeskTop","JudgeDeskPanel0","JudgeDeskPanel1","JudgeDeskPanel2","JudgeDeskPanelInserts"]:
		var mesh:=stage.get_node_or_null(id) as MeshInstance3D
		if mesh!=null:low_triangles+=mesh.mesh.get_faces().size()/3
	check(low_triangles>0 and low_triangles<4000,"Low furniture draw geometry remains bounded")
	print("Court Low furniture triangles: ",low_triangles)
	check(stage.get_node_or_null("CourtFurnitureHigh")==null,"Default Low constructs no optional furniture accent geometry")
	check(stage.has_method("set_courtroom_furniture_detail"),"Explicit furniture detail method exists")
	if not stage.has_method("set_courtroom_furniture_detail"):return
	var before:=stage.get_child_count()
	check(stage.set_courtroom_furniture_detail(true),"Explicit High accents prepare successfully")
	var accents:=stage.get_node_or_null("CourtFurnitureHigh") as Node3D
	check(accents!=null and accents.visible and accents.get_child_count()<=7,"Optional embellishments are grouped in bounded batches")
	if accents!=null:
		check(accents.find_children("*","CollisionObject3D",true,false).is_empty(),"Optional accents remain visual only")
		var meshes:=accents.find_children("*","MeshInstance3D",true,false)
		var triangles:=0
		for mesh:MeshInstance3D in meshes:
			check(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"High static trim does not add shadows")
			for surface in mesh.mesh.get_surface_count():
				var arrays:=mesh.mesh.surface_get_arrays(surface)
				triangles+=(arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX]!=null else arrays[Mesh.ARRAY_VERTEX].size())/3
		check(triangles>0 and triangles<=5000,"Bounded scene-scale High art triangle budget")
		print("Court High accent triangles: ",triangles)
	check(stage.set_courtroom_furniture_detail(true) and stage.get_child_count()==before+1,"Repeat High request never duplicates optional accent nodes")
	check(stage.set_courtroom_furniture_detail(false) and stage.get_node_or_null("CourtFurnitureHigh")==null and stage.get_child_count()==before,"Low restores original scene and frees optional embellishments")

func has_bevel_normals(mesh: Mesh) -> bool:
	for i in mesh.get_surface_count():
		for n: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_NORMAL]:
			if int(absf(n.x)>.05)+int(absf(n.y)>.05)+int(absf(n.z)>.05)>1:return true
	return false
func furniture_hit(part: MeshInstance3D, world_from: Vector3, world_to: Vector3) -> bool:
	var vertices:=part.mesh.get_faces()
	var from:=part.to_local(world_from)
	var to:=part.to_local(world_to)
	for i in range(0,vertices.size(),3):
		if Geometry3D.segment_intersects_triangle(from,to,vertices[i],vertices[i+1],vertices[i+2])!=null:return true
	return false

# Actual imported skin vertices, not a stored pose label. Judge and counsel
# deliberately rest one or both hands on the table; the officer's arms should
# read as resting at the sides instead of extended together in front.
func posed_material_points(stage:Node3D,id:String,material_name:String="skin")->PackedVector3Array:
	var fig:=stage.get_node(id) as Node3D
	var mesh:MeshInstance3D=stage.static_court_mesh(fig)
	var result:=PackedVector3Array()
	for index in mesh.mesh.get_surface_count():
		if mesh.mesh.surface_get_material(index).resource_name!=material_name:continue
		for vertex:Vector3 in mesh.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]:
			result.append(fig.to_local(mesh.to_global(vertex)))
	# Ground the local baked coordinates exactly as court_extra does.
	var ground:float=stage.court_mesh_bounds(fig,mesh).position.y
	for i in result.size():result[i].y-=ground
	return result

func hand_region(points:PackedVector3Array,region:AABB)->int:
	var count:=0
	for p in points:
		if region.has_point(p):count+=1
	return count

func lowest_hand_vertex(points:PackedVector3Array,side:float)->float:
	var min_y:=INF
	for p in points:
		if p.x*side>.05 and p.z>.27 and p.z<.53 and p.y>.76 and p.y<1.05:min_y=minf(min_y,p.y)
	return min_y

func hand_support(points:PackedVector3Array,side:float,top:float,id:String)->void:
	var low:=lowest_hand_vertex(points,side)
	check(is_finite(low) and low>=top-.007 and low<=top+.012,"Hand physically meets the working surface without floating or penetrating: "+id)
	print("Court working-surface check ",id," lowest ",low,", tabletop ",top)
func verify_court_hand_staging(stage:Node3D)->void:
	var judge:=posed_material_points(stage,"Judge")
	var judge_left:=hand_region(judge,AABB(Vector3(.10,.82,.25),Vector3(.24,.12,.27)))
	var judge_right:=hand_region(judge,AABB(Vector3(-.35,.82,.25),Vector3(.25,.12,.27)))
	check(judge_left>=30 and judge_right>=30,"Judge has two physically readable hands at the lowered bench, not arms disappearing below it")
	hand_support(judge,1.0,.82,"Judge left")
	hand_support(judge,-1.0,.82,"Judge right")
	# Compare actual gathered robe geometry at chest/upper-arm level.
	# The V10 tight jacket is ~.477m wide in this band; room/furniture
	# and actual floor pose stay unchanged.
	var robe:=posed_material_points(stage,"Judge","formal-suit")
	var left:=INF;var right:=-INF
	for p in robe:
		if p.y>=.90 and p.y<.98 and p.z>-.13 and p.z<.19:
			left=minf(left,p.x);right=maxf(right,p.x)
	var width:=right-left
	check(width>.56 and width<.66,"Judge has a bounded gathered robe silhouette, not a thin fitted suit recolor")
	print("Judge actual upper robe width: ",width)
	var counsel:=posed_material_points(stage,"CounselAttorney")
	var counsel_hand:=hand_region(counsel,AABB(Vector3(.06,.83,.25),Vector3(.26,.12,.25)))
	check(counsel_hand>=30,"State counsel has an actual hand resting on the working surface")
	hand_support(counsel,1.0,.83,"Counsel left")
	hand_support(posed_material_points(stage,"RespondentAttorney"),-1.0,.83,"Defense counsel right")
	var officer:=posed_material_points(stage,"CourtOfficer")
	var officer_left:=hand_region(officer,AABB(Vector3(.13,.73,-.06),Vector3(.18,.32,.25)))
	var officer_right:=hand_region(officer,AABB(Vector3(-.31,.73,-.06),Vector3(.18,.32,.25)))
	var forward:=hand_region(officer,AABB(Vector3(-.18,.72,.23),Vector3(.36,.35,.30)))
	check(officer_left>=30 and officer_right>=30 and forward<12,"Officer stands at ease, hands lowered at the sides rather than hovering forward")
	print("Court hand pose proof: judge left/right ",judge_left,"/",judge_right,", counsel desk ",counsel_hand,", officer sides ",officer_left,"/",officer_right,", officer forward ",forward)

# Actual posed static cast/furniture triangles, not an AABB-only occlusion
# guess. Check the caption region in both original cameras, right of reader.
func court_sign_blocker(stage:Node3D,camera:Camera3D,point:Vector3,skip:MeshInstance3D)->String:
	var nearest:=INF
	var result:=""
	for node in stage.find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		if mesh==skip or not mesh.is_visible_in_tree() or mesh.mesh==null or mesh.skin!=null or (mesh.layers&camera.cull_mask)==0:continue
		var from:=mesh.to_local(camera.global_position)
		var to:=mesh.to_local(point)
		if mesh.get_aabb().intersects_segment(from,to)==null:continue
		var faces:=mesh.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(from,to,faces[i],faces[i+1],faces[i+2])
			if hit==null:continue
			var world_hit:Vector3=mesh.to_global(hit)
			var distance:=camera.global_position.distance_to(world_hit)
			if distance<nearest and world_hit.distance_to(point)>.010:
				nearest=distance;result=str(stage.get_path_to(mesh))
	return result

func jury_sign_metrics(stage:Node3D,camera:Camera3D,label:Label3D,backing:MeshInstance3D)->Dictionary:
	var blockers:Array[String]=[]
	var rect:=root.get_visible_rect()
	var outside:=0
	var point_left:=camera.unproject_position(label.to_global(Vector3(-.34,0,0)))
	var point_right:=camera.unproject_position(label.to_global(Vector3(.34,0,0)))
	for x in [-.34,-.23,-.11,0.0,.11,.23,.34]:
		for y in [-.038,0.038]:
			var p:Vector3=label.to_global(Vector3(x,y,0))
			var projected:=camera.unproject_position(p)
			if camera.is_position_behind(p) or not rect.has_point(projected) or projected.x<rect.size.x*.41:outside+=1
			var hit:=court_sign_blocker(stage,camera,p,backing)
			if not hit.is_empty():blockers.append(hit)
	return {"blocked":blockers.size(),"outside":outside,"projected_width":absf(point_right.x-point_left.x),"blockers":blockers}

func verify_witness_plaque_read_path(stage:Node3D,wide:Camera3D,outcome:Camera3D)->void:
	var label:=stage.get_node("WitnessPlaque") as Label3D
	var backing:=stage.get_node("WitnessPlaqueBacking") as MeshInstance3D
	var ledge:=stage.get_node("WitnessWritingLedge") as MeshInstance3D
	var board:AABB=backing.transform*backing.get_aabb()
	var support:AABB=ledge.transform*ledge.get_aabb()
	check(absf(board.position.y-support.end.y)<.008 and support.grow(.012).has_point(Vector3(board.get_center().x,support.end.y,board.get_center().z)),
		"Witness plaque rests on actual writing ledge, not floating")
	for cam:Camera3D in [wide,outcome]:
		var metrics:=jury_sign_metrics(stage,cam,label,backing)
		print("Witness station actual caption visibility ",cam.name,": ",metrics)
		check(metrics.blocked==0 and metrics.outside==0 and metrics.projected_width>=36.0,"Readable whole WITNESS plaque beside judge in "+str(cam.name))

func verify_jury_plaque_read_path(stage:Node3D,wide:Camera3D,outcome:Camera3D)->void:
	var label:=stage.get_node("JuryBoxPlaque") as Label3D
	var backing:=stage.get_node("JuryBoxPlaqueBacking") as MeshInstance3D
	if label==null or backing==null or wide==null or outcome==null:return
	for cam:Camera3D in [wide,outcome]:
		var m:=jury_sign_metrics(stage,cam,label,backing)
		print("Jury plaque actual caption visibility ",cam.name,": ",m)
		check(m.blocked==0 and m.outside==0 and m.projected_width>=36.0,"Both fixed court cameras expose the entire jury caption above opaque foreground cast: "+str(cam.name))
	var wall:=stage.get_node("CourtSide1") as MeshInstance3D
	var backing_bounds:=backing.global_transform*backing.get_aabb()
	var wall_bounds:=wall.global_transform*wall.get_aabb()
	check(absf(backing_bounds.end.x-wall_bounds.position.x)<.006 and backing_bounds.end.y<1.705,"Jury plaque is flush to wall beneath the existing window sill, not floating or overlapping it")

# High authored geometry must represent meaningful scene-scale fittings,
# not just a few barely visible strips. No extra game nodes or shadows.
func verify_high_court_art(stage:Node3D)->void:
	var high:=stage.get_node_or_null("CourtFurnitureHigh") as Node3D
	check(high!=null,"Verified High court has dedicated art layer")
	if high==null:return
	var mesh_count:=0
	var tris:=0
	for node in high.find_children("*","",true,false):
		check(node is MeshInstance3D and node.get_script()==null,"New High elements are only fused static art meshes")
		if not node is MeshInstance3D:continue
		var mesh:=node as MeshInstance3D
		mesh_count+=mesh.mesh.get_surface_count()
		tris+=mesh.mesh.get_faces().size()/3
		check(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mesh.layers==1,"High joinery never adds a shadow caster or changes camera layers")
	check(mesh_count<=7 and tris<=5000,"High courtroom joinery has a bounded surface/triangle budget")
	for id in ["PanelFields","PanelMouldings","CourtMillwork","DeskLeather","MetalFittings"]:
		var item:=high.get_node_or_null(id) as MeshInstance3D
		check(item!=null and item.mesh.get_faces().size()>=36,"Substantial named High-only court visual batch: "+id)
	var fields:=high.get_node_or_null("PanelFields") as MeshInstance3D
	if fields!=null:check(fields.get_aabb().size.x>10 and fields.get_aabb().size.z>10,"High architecture spans the actual room rather than a tiny prop")
	var robe:=stage.get_node_or_null("HighJudgeVisual") as Node3D
	if robe!=null:
		var m:MeshInstance3D=stage.static_court_mesh(robe)
		if m!=null:
			for i in m.mesh.get_surface_count():
				var material:=m.mesh.surface_get_material(i) as StandardMaterial3D
				if material!=null and material.resource_name=="formal-suit":
					var revised:=m.get_surface_override_material(i) as StandardMaterial3D
					check(revised!=null and revised.albedo_color.get_luminance()<material.albedo_color.get_luminance()*.75 and revised.roughness>=.9,"Judge High garment reads as dark matte robe without changing source texture or pose")
	print("High added court art: ",tris," triangles / ",mesh_count," batched surfaces")

func court_low_signature(stage:Node3D)->Array:
	var snapshot:Array=[]
	for node in stage.find_children("*","MeshInstance3D",true,false):
		var m:=node as MeshInstance3D
		var overrides:Array=[]
		for i in m.get_surface_override_material_count():overrides.append(m.get_surface_override_material(i))
		snapshot.append([str(stage.get_path_to(m)),m.transform,m.mesh,m.material_override,overrides,m.visible,m.layers,m.cast_shadow])
	return snapshot
