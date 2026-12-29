extends SceneTree
func _initialize() -> void:
	call_deferred("verify")
# Check the actual imported shelf triangles, not the y values in the room
# builder. The same model is used at different scales and rotations.
func shelf_supports(binder: Node3D, unit: Node3D) -> bool:
	var foot:=binder.global_position
	for visual in unit.find_children("*","MeshInstance3D",true,false):
		for n in visual.mesh.get_surface_count():
			var arrays=visual.mesh.surface_get_arrays(n)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var count:=ids.size() if not ids.is_empty() else verts.size()
			for k in range(0,count,3):
				var pts: Array[Vector3]=[]
				for j in 3:
					pts.append(visual.to_global(verts[ids[k+j] if not ids.is_empty() else k+j]))
				if absf(pts[0].y-foot.y)>.001 or absf(pts[1].y-foot.y)>.001 or absf(pts[2].y-foot.y)>.001:continue
				if Geometry2D.point_is_inside_triangle(Vector2(foot.x,foot.z),Vector2(pts[0].x,pts[0].z),Vector2(pts[1].x,pts[1].z),Vector2(pts[2].x,pts[2].z)):return true
	return false

func precinct_grounded(office:Node3D) -> bool:
	var slab:=office.get_node_or_null("PrecinctFloorSolid") as MeshInstance3D
	var inlay:=office.get_node_or_null("FlushTerrazzoInlay") as MeshInstance3D
	if slab==null or inlay==null or slab.visible or not is_zero_approx(slab.position.y+slab.get_node("Solid").get_child(0).shape.size.y*.5):return false
	if inlay.mesh.get_surface_count()!=3 or not inlay.visible:return false
	var coverage:=0.0
	for n in inlay.mesh.get_surface_count():
		var vertices:PackedVector3Array=inlay.mesh.surface_get_arrays(n)[Mesh.ARRAY_VERTEX]
		for i in range(0,vertices.size(),3):
			var a:=vertices[i];var b:=vertices[i+1];var c:=vertices[i+2]
			if not is_zero_approx(a.y) or not is_zero_approx(b.y) or not is_zero_approx(c.y):return false
			var twice_area:float=(c-a).cross(b-a).y
			if twice_area<=0.0:return false
			coverage+=twice_area*.5
	if absf(coverage-26.0*22.0)>.01:return false
	var binders:=get_nodes_in_group("shelved_binders")
	if binders.size()!=12:return false
	var found:=0
	for binder in binders:
		for unit in office.get_children():
			if not unit is Node3D or not str(unit.get_meta("prop_source","")).ends_with("/bookcaseOpen.glb"):continue
			if Vector2(unit.position.x-binder.position.x,unit.position.z-binder.position.z).length()>.35:continue
			if shelf_supports(binder,unit):found+=1;break
	return found==binders.size()

# Contact is tested at mesh vertices, not merely at the placement root. A
# monitor whose real base hovers or hangs over the source desktop fails.
func lowest_contact(prop:Node3D, surface:AABB) -> bool:
	var floor_y:=INF
	var floor_xz:=Rect2(Vector2(surface.position.x,surface.position.z),Vector2(surface.size.x,surface.size.z))
	var contact:=PackedVector2Array()
	for visual in prop.find_children("*","MeshInstance3D",true,false):
		if visual.name=="WorkstationDisplay":continue
		for n in visual.mesh.get_surface_count():
			var vertices:PackedVector3Array=visual.mesh.surface_get_arrays(n)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				var world_point:Vector3=visual.to_global(point)
				if world_point.y<floor_y-.001:
					floor_y=world_point.y;contact.clear()
				if absf(world_point.y-floor_y)<=.001:
					contact.append(Vector2(world_point.x,world_point.z))
	if not is_equal_approx(floor_y,surface.end.y) and absf(floor_y-surface.end.y)>.001:return false
	var hull:=Geometry2D.convex_hull(contact)
	if hull.size()<4:return false
	for point in hull:
		if not floor_xz.has_point(point):return false
	return true

func desk_contact(home:Node3D) -> bool:
	var top:=home.get_node_or_null("HomeDeskTop") as MeshInstance3D
	var hull:=home.get_node_or_null("HomeDeskEnvelope") as MeshInstance3D
	var pad:=home.get_node_or_null("HomeDeskPad") as MeshInstance3D
	if top==null or hull==null or pad==null:return false
	var surface:=top.global_transform*top.get_aabb()
	var solid:=hull.get_node_or_null("Solid") as StaticBody3D
	if solid==null or hull.visible:return false
	var shape:=solid.get_child(0) as CollisionShape3D
	var size:Vector3=shape.shape.size
	var collider:=shape.global_transform*AABB(-size*.5,size)
	if absf(collider.position.y)>.001 or absf(collider.end.y-surface.end.y)>.001 or collider.size.x!=surface.size.x or collider.size.z!=surface.size.z:return false
	for item in ["HomeMonitor","HomeTelephone"]:
		var prop:=home.get_node_or_null(item) as Node3D
		if prop==null or not lowest_contact(prop,surface):return false
	for item in ["HomeKeyboard","HomeMouse"]:
		var prop:=home.get_node_or_null(item) as Node3D
		if prop==null or not lowest_contact(prop,pad.global_transform*pad.get_aabb()):return false
	var spot:=home.get_node_or_null("HomeDeskDaylight") as SpotLight3D
	return spot!=null and spot.shadow_enabled and asin(-(-spot.basis.z).y)>deg_to_rad(spot.spot_angle)

# This new dressing layer must be anchored to actual furniture/floor heights,
# not a set of floating decals. It must leave the same old-save routes open.
# Direct mesh contact and containment checks for the room's visible
# fixture construction, not only case-note/travel hit volumes.
# Inspect actual two fixture assemblies, including distinct overhead
# support planes and complete continuous attachment chain.
func verify_metro_fans(office:Node3D)->bool:
	var ok:=true
	for pair:Array in [["MetroFanBullpen",3.24],["MetroFanLab",2.84]]:
		var fixture:=office.get_node_or_null(pair[0]) as Node3D
		if fixture==null:return false
		var chain:Array[MeshInstance3D]=[]
		for part:String in ["Canopy","Stem","Motor","Rotor/Hub"]:
			var mesh:=fixture.get_node_or_null(part) as MeshInstance3D
			if mesh==null:return false
			chain.append(mesh)
		var actual:=chain[0].global_transform*chain[0].get_aabb()
		if absf(actual.end.y-float(pair[1]))>.006:return false
		for i in range(3):
			var upper:=chain[i].global_transform*chain[i].get_aabb()
			var lower:=chain[i+1].global_transform*chain[i+1].get_aabb()
			if lower.end.y<upper.position.y-.008 or lower.end.y>upper.position.y+.045:return false
		var blade:=fixture.get_node_or_null("Rotor/Blades") as MeshInstance3D
		if blade==null:return false
		var b:=blade.get_aabb()
		if not blade.mesh is ArrayMesh or b.size.x<1.70 or b.size.z<1.70 or b.size.x>2.05 or b.size.z>2.05:return false
		var total:=0
		var surfaces:=0
		for item in fixture.find_children("*","MeshInstance3D",true,false):
			total+=item.mesh.get_faces().size()/3;surfaces+=item.mesh.get_surface_count()
			if (item.global_transform*item.get_aabb()).position.y<2.43:return false
		if total>336 or surfaces>6 or not fixture.find_children("*","CollisionObject3D",true,false).is_empty() or not fixture.find_children("*","Light3D",true,false).is_empty():return false
		print("Metro fitted fan ",pair[0],": ",total," triangles / ",surfaces," surfaces")
	return ok

func verify_home_visual_contacts(home: Node3D) -> bool:
	var canopy:=home.get_node_or_null("HomeCeilingFanCanopy") as MeshInstance3D
	var stem:=home.get_node_or_null("HomeCeilingFanStem") as MeshInstance3D
	var motor:=home.get_node_or_null("HomeCeilingFanMotor") as MeshInstance3D
	var rotor:=home.get_node_or_null("HomeCeilingFanRotor") as Node3D
	if canopy==null or stem==null or motor==null or rotor==null:return false
	var hub:=rotor.get_node_or_null("HomeCeilingFanHub") as MeshInstance3D
	if hub==null:return false
	var chain: Array[MeshInstance3D]=[canopy,stem,motor,hub]
	if absf((canopy.global_transform*canopy.get_aabb()).end.y-3.0)>.001:return false
	for i in range(chain.size()-1):
		var a:=chain[i].global_transform*chain[i].get_aabb()
		var b:=chain[i+1].global_transform*chain[i+1].get_aabb()
		if absf(a.position.y-b.end.y)>.05 or chain[i].get_child_count()!=0:return false
	if rotor.get_child_count()!=5 or (hub.global_transform*hub.get_aabb()).position.y<2.35:return false
	var fixture_triangles:=0
	for mesh in [canopy,stem,motor,hub]:fixture_triangles+=mesh.mesh.get_faces().size()/3
	for child in rotor.get_children():
		if child!=hub and child is MeshInstance3D:fixture_triangles+=child.mesh.get_faces().size()/3
	for prefix in ["HomeWork","HomeDining"]:
		var parts:Array[MeshInstance3D]=[]
		for suffix in ["CeilingCanopy","CeilingStem","CeilingCollar","CeilingShade","CeilingDiffuser"]:
			var item:=home.get_node_or_null(prefix+suffix) as MeshInstance3D
			if item==null or item.get_child_count()!=0 or item.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:return false
			parts.append(item)
			fixture_triangles+=item.mesh.get_faces().size()/3
		if absf((parts[0].global_transform*parts[0].get_aabb()).end.y-3.0)>.001:return false
		for i in range(parts.size()-1):
			var a:=parts[i].global_transform*parts[i].get_aabb()
			var b:=parts[i+1].global_transform*parts[i+1].get_aabb()
			if absf(a.position.y-b.end.y)>.06:return false
	# New fittings are more readable and cheaper than the old 1488-source-
	# triangle fixtures; the three practical light sources stay unchanged.
	if fixture_triangles>800:return false
	var telephone:=home.get_node_or_null("HomeTelephone") as Node3D
	if telephone==null:return false
	var local_screen:=false
	for part:MeshInstance3D in telephone.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var original:=part.mesh.surface_get_material(i) as StandardMaterial3D
			if original==null or original.resource_name!="Screen":continue
			var finish:=part.get_active_material(i) as StandardMaterial3D
			local_screen=finish!=null and finish!=original and not finish.emission_enabled and finish.albedo_color.g<.40 and finish.roughness>=.55 and original.albedo_color.g>.80
	if not local_screen:return false
	var envelope:=home.get_node_or_null("DividerEnvelope") as MeshInstance3D
	var cap:=home.get_node_or_null("DividerTopRail") as MeshInstance3D
	if envelope==null or cap==null or envelope.visible:return false
	var e:=envelope.global_transform*envelope.get_aabb()
	if e.position.distance_to(Vector3(-.9,0,.35))>.001 or e.size.distance_to(Vector3(4.84,2.4,.5))>.001:return false
	for id in ["DividerUprightLeft","DividerUprightCenter","DividerUprightRight"]:
		var post:=home.get_node_or_null(id) as MeshInstance3D
		if post==null or post.get_child_count()!=0 or not post.rotation.is_zero_approx():return false
		var a:=post.global_transform*post.get_aabb()
		if absf(a.position.y)>.001 or absf(a.end.y-e.end.y)>.001 or a.position.x<e.position.x-.001 or a.end.x>e.end.x+.001:return false
	var cap_bounds:=cap.global_transform*cap.get_aabb()
	if absf(cap_bounds.end.y-e.end.y)>.001 or absf(cap_bounds.position.x-e.position.x)>.001 or absf(cap_bounds.end.x-e.end.x)>.001:return false
	# The imported entry bookcase does not clip the actual inner wall;
	# preserve that verified placement and keep all stored books contained.
	var bookcase:=home.get_node_or_null("bookcaseOpen") as Node3D
	if bookcase==null or not bookcase.has_meta("collision_body"):return false
	var b:=AABB()
	for visual in bookcase.find_children("*","MeshInstance3D",true,false):
		b=b.merge(visual.global_transform*visual.get_aabb()) if b.size.length_squared()>0 else visual.global_transform*visual.get_aabb()
	if b.end.z>6.925 or absf(b.position.y)>.001:return false
	for id in ["HomeShelfBooksLower","HomeShelfBooksUpper"]:
		var books:=home.get_node_or_null(id) as Node3D
		if books==null:return false
		for v in books.find_children("*","MeshInstance3D",true,false):
			var a:AABB=v.global_transform*v.get_aabb()
			if a.position.x<b.position.x or a.end.x>b.end.x or a.position.z<b.position.z or a.end.z>b.end.z:return false
	return true

func apartment_dressing(home:Node3D) -> bool:
	for zone in ["WorkRug","DiningRug","BedroomRunner","EntryMat","KitchenMat"]:
		var edge:=home.get_node_or_null(zone+"Edge") as MeshInstance3D
		var field:=home.get_node_or_null(zone+"Field") as MeshInstance3D
		if edge==null or field==null:return false
		var a:=edge.global_transform*edge.get_aabb()
		var b:=field.global_transform*field.get_aabb()
		if edge.get_node_or_null("Solid")!=null or field.get_node_or_null("Solid")!=null:return false
		if absf(a.position.y)>.0001 or absf(a.end.y-b.position.y)>.0001:return false
		if b.position.x<=a.position.x or b.end.x>=a.end.x or b.position.z<=a.position.z or b.end.z>=a.end.z:return false
	var shelving:=home.get_node_or_null("bookcaseOpen") as Node3D
	if shelving==null:return false
	for id in ["HomeShelfBooksLower","HomeShelfBooksUpper"]:
		var books:=home.get_node_or_null(id) as Node3D
		if books==null or books.has_meta("collision_body") or not shelf_supports(books,shelving):return false
	var bench:=home.get_node_or_null("HomeEntryBenchEnvelope") as MeshInstance3D
	var seat:=home.get_node_or_null("HomeEntryBenchSeat") as MeshInstance3D
	if bench==null or seat==null or bench.visible or bench.get_node_or_null("Solid")==null:return false
	var envelope:=bench.global_transform*bench.get_aabb()
	if absf(envelope.position.y)>.001 or absf(envelope.end.y-(seat.global_transform*seat.get_aabb()).end.y)>.001:return false
	var sideboard:=home.get_node_or_null("HomeDiningSideboard") as Node3D
	if sideboard==null or not sideboard.has_meta("collision_body") or not is_zero_approx(sideboard.position.y):return false
	# A reused 25k-triangle photo-scan cabinet participates in every shadow
	# pass, including distant kitchen views. The decorative sideboard has a
	# deliberate low-poly silhouette and must not reintroduce that cost.
	var furniture_triangles:=0
	for visual in sideboard.find_children("*","MeshInstance3D",true,false):
		for i in visual.mesh.get_surface_count():
			var arrays=visual.mesh.surface_get_arrays(i)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			furniture_triangles+=(indices.size() if not indices.is_empty() else vertices.size())/3
	if furniture_triangles>1000:return false
	var sofa:=home.get_node_or_null("LivingSofa") as Node3D
	var sofa_seat:=sofa.find_child("sofa_02_Seat",true,false) as MeshInstance3D
	if sofa_seat==null:return false
	var cushion_surface:=sofa_seat.global_transform*sofa_seat.get_aabb()
	for id in ["HomeSofaCushion1","HomeSofaCushion2"]:
		var pillow:=home.get_node_or_null(id) as MeshInstance3D
		if pillow==null or pillow.get_node_or_null("Solid")!=null:return false
		var bounds:=pillow.global_transform*pillow.get_aabb()
		if absf(bounds.position.y-cushion_surface.end.y)>.001 or bounds.position.x<cushion_surface.position.x or bounds.end.x>cushion_surface.end.x or bounds.position.z<cushion_surface.position.z or bounds.end.z>cushion_surface.end.z:return false
	for spec in [["HomeCoffeeMagazine",.43],["HomeDiningMat1",.75],["HomeDiningMat2",.75],["HomeDiningPlate1",.754],["HomeDiningPlate2",.754]]:
		var prop:=home.get_node_or_null(spec[0]) as MeshInstance3D
		if prop==null or prop.get_node_or_null("Solid")!=null:return false
		if absf((prop.global_transform*prop.get_aabb()).position.y-float(spec[1]))>.001:return false
	for name in ["HomeDiningCeilingShade","HomeWorkCeilingShade"]:
		var shade:=home.get_node_or_null(name) as MeshInstance3D
		if shade==null or shade.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:return false
		if (shade.global_transform*shade.get_aabb()).position.y<2.25:return false
	# The apartment retains exactly the existing grounded directional/spot
	# lighting; the decorative fixture shades are emissive geometry only.
	var shadow_count:=0
	for light:Light3D in home.find_children("*","Light3D",true,false):
		if light.shadow_enabled:shadow_count+=1
	return shadow_count==3

# High models do not require costly four-split directional shadows in a compact
# interior. Keep the real authored sun and existing grounded spotlights;
# another authored environment still gets its original full profile.
func verify_room_shadow_budget(stage:Node3D, full_splits:int) -> bool:
	var profile=preload("res://scripts/graphics_profile.gd")
	profile.apply_stage_profile(stage,"full")
	var authored:Dictionary=profile.measure_shadow_state(stage)
	profile.apply_stage_profile(stage,"low")
	var low:Dictionary=profile.measure_shadow_state(stage)
	profile.apply_stage_profile(stage,"full")
	return authored.directional==1 and authored.directional_splits==full_splits and authored.spot==low.spot and low.directional==1 and low.directional_splits==2 and profile.measure_shadow_state(stage)==authored

# Read authored fixture geometry from the source-only asset directory. This
# keeps the actual eight High surfaces in the deterministic preparation test
# without adding any materials, models or test helpers to the Low export.
class ApartmentWarmupPack extends Node:
	var missing_id:=""
	var malformed_id:=""
	func make_scene(id:String)->Node3D:
		if id==missing_id:return null
		if id==malformed_id:return Node3D.new()
		var path:="res://art-source/high_detail/apartment/"+id+".glb"
		var document:=GLTFDocument.new();var imported:=GLTFState.new()
		if document.append_from_buffer(FileAccess.get_file_as_bytes(path),"",imported)!=OK:return null
		return document.generate_scene(imported)

func verify_apartment_high_preview(home:Node3D)->bool:
	if home.make_high_material_preview()!=null:return false
	var pack:=ApartmentWarmupPack.new()
	root.add_child(pack)
	var original_contacts:=home.find_children("*","CollisionObject3D",true,false)
	var original_visuals:Array[Node3D]=[]
	if home.apartment_dressing_targets.size()!=10:return false
	for holder:Node3D in home.apartment_dressing_targets:
		for visual:MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
			if visual.visible:original_visuals.append(visual)
	if original_visuals.size()<19:return false
	# Missing/invalid new art and a failed old swap both leave original Low
	# visuals and the original physical room untouched, never a partial High.
	for fail_id in ["apartment_lounge_dressing","bookcaseOpen"]:
		pack.missing_id=fail_id
		if home.set_high_detail(true,pack) or home.high_detail_active or not home.room_high_batches.is_empty():return false
		for visual in original_visuals:
			if not visual.visible:return false
	pack.missing_id=""
	pack.malformed_id="apartment_lounge_dressing"
	if home.set_high_detail(true,pack) or home.high_detail_active or not home.room_high_batches.is_empty():return false
	for visual in original_visuals:
		if not visual.visible:return false
	pack.malformed_id=""
	var ok:bool=home.set_high_detail(true,pack)
	for visual in original_visuals:
		ok=ok and not visual.visible
	var dressing:=home.get_node_or_null("HighApartmentLoungeDressing") as MultiMeshInstance3D
	ok=ok and dressing!=null and dressing.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and dressing.multimesh.instance_count==1
	if dressing!=null:
		var bound:AABB=dressing.multimesh.get_instance_transform(0)*dressing.multimesh.mesh.get_aabb()
		var mat:=dressing.material_override as StandardMaterial3D
		ok=ok and bound.position.distance_to(Vector3(-21,-3.18,-33))<.01 and bound.end.distance_to(Vector3(21,5.88,6.902))<.01 and dressing.multimesh.mesh.get_surface_count()==1 and mat!=null and mat.albedo_texture!=null and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED
	var preview:Node3D=home.make_high_material_preview() if ok else null
	if not is_instance_valid(preview):ok=false
	else:
		var batches:Array=home.room_high_batches
		ok=preview.get_parent()==null and preview.get_child_count()==9 and batches.size()==9 and preview.find_children("*","CollisionObject3D",true,false).is_empty()
		for i in mini(preview.get_child_count(),batches.size()):
			var copy:MultiMeshInstance3D=preview.get_child(i)
			var original:MultiMeshInstance3D=batches[i]
			var fit:Transform3D=copy.transform
			var bound:AABB=fit*copy.multimesh.mesh.get_aabb()
			ok=ok and copy.multimesh.mesh==original.multimesh.mesh and copy.multimesh.instance_count==1 and copy.material_override==original.material_override and copy.cast_shadow==original.cast_shadow and copy.layers==original.layers and bound.size.length()<.36 and bound.get_center().z< -1.4 and absf(bound.get_center().x)<.6 and absf(bound.get_center().y)<.5
		preview.free()
	ok=home.set_high_detail(true,pack) and ok and home.room_high_batches.size()==9
	ok=home.set_high_detail(false,pack) and ok and home.make_high_material_preview()==null and home.find_children("*","CollisionObject3D",true,false)==original_contacts and home.room_high_batches.is_empty() and home.get_node_or_null("HighApartmentLoungeDressing")==null
	for visual in original_visuals:
		ok=ok and visual.visible
	pack.free()
	return ok

# The readable home target stays physically mounted on the existing desk and
# carries no movement collision or alternate case record; the lamp retains its
# real contact while abandoning the bright orange artifact finish.
func verify_home_task_card(home:Node3D)->bool:
	var top:MeshInstance3D=home.get_node_or_null("HomeDeskTop")
	var foot:MeshInstance3D=home.get_node_or_null("HomeNotesCardBase")
	var card:MeshInstance3D=home.get_node_or_null("HomeNotesTaskCard")
	var lamp:Node3D=home.get_node_or_null("HomeTaskLamp")
	if top==null or foot==null or card==null or lamp==null:return false
	var desk:AABB=top.global_transform*top.get_aabb()
	var base:AABB=foot.global_transform*foot.get_aabb()
	var face:AABB=card.global_transform*card.get_aabb()
	var title:Label3D=card.get_node_or_null("HomeNotesCardLabel")
	if title==null or not title.text.contains("PERSONAL\nNOTES"):return false
	# Resize the actual prop and glyphs, not just its collision or a screenshot.
	if face.size.x>.54 or face.size.y>.23 or title.font_size*title.pixel_size>.058:return false
	var glyphs:AABB=title.transform*title.get_aabb()
	if absf(base.position.y-desk.end.y)>.002 or absf(base.end.y-face.position.y)>.002 or base.position.x<desk.position.x or base.end.x>desk.end.x or base.position.z<desk.position.z or base.end.z>desk.end.z:return false
	if glyphs.position.x< -face.size.x*.5 or glyphs.end.x>face.size.x*.5 or glyphs.position.y< -face.size.y*.5 or glyphs.end.y>face.size.y*.5:return false
	var notes:Array=[];var phone:Array=[];var rita:StaticBody3D
	for body in home.find_children("*","StaticBody3D",true,false):
		match body.get_meta("interaction",""):
			"home_notes":notes.append(body)
			"home_phone":phone.append(body)
			"rita":rita=body
	if notes.size()!=1 or phone.size()!=1 or rita==null:return false
	var target:StaticBody3D=notes[0]
	var shape:CollisionShape3D=target.get_node_or_null("VisibleNotesCard")
	if shape==null or target.collision_layer!=2 or phone[0].collision_layer!=2 or target.get_child_count()!=2 or not target.is_in_group("apartment_task_target") or not phone[0].is_in_group("apartment_task_target"):return false
	if (target.global_transform*shape.position).distance_to(face.get_center())>.002:return false
	if not shape.shape is BoxShape3D or not is_equal_approx(shape.shape.size.x,face.size.x) or not is_equal_approx(shape.shape.size.y,face.size.y):return false
	if not lowest_contact(lamp,desk) or lamp.get_meta("prop_size").y>.50:return false
	var metal:=0
	for visual in lamp.find_children("*","MeshInstance3D",true,false):
		for i in visual.mesh.get_surface_count():
			var source:Material=visual.mesh.surface_get_material(i)
			var finish:StandardMaterial3D=visual.get_active_material(i)
			if source.resource_name=="desk_lamp_arm_01":
				metal+=1
				if finish.albedo_color!=Color("4d5653") or finish.emission_enabled or finish.roughness<.8:return false
	var capsule:=CapsuleShape3D.new();capsule.radius=.37;capsule.height=1.7
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=capsule;query.transform=Transform3D(Basis.IDENTITY,rita.global_position-Vector3(0,.08,0));query.collision_mask=1;query.exclude=[rita.get_rid()]
	# The room's nearby arrival-to-lounge aisle remains unobstructed.
	var aisle:=PhysicsRayQueryParameters3D.create(Vector3(-3.5,.8,3.7),Vector3(-3.5,.8,-.9),1)
	return metal>0 and home.get_world_3d().direct_space_state.intersect_shape(query).is_empty() and home.get_world_3d().direct_space_state.intersect_ray(aisle).is_empty()

# V11 residential finish: change only surfaces and lightweight contact decor.
# Keep legacy mission/routing anchors, the 55 collision objects and High swap
# verifier intact. New material must cover the visible cushions, not the frames.
func verify_apartment_residential_finish(home:Node3D)->bool:
	var ok:=true
	var sofa:=home.get_node("LivingSofa") as Node3D
	var armchair:=home.get_node("loungeChair") as Node3D
	var sofa_seat:=sofa.find_child("sofa_02_Seat",true,false) as MeshInstance3D
	var sofa_base:=sofa.find_child("sofa_02_Base",true,false) as MeshInstance3D
	var surfaces:=0
	for prop in [sofa,armchair]:
		for visual in prop.find_children("*","MeshInstance3D",true,false):
			for i in visual.mesh.get_surface_count():
				var source:=visual.mesh.surface_get_material(i) as StandardMaterial3D
				var actual:=visual.get_active_material(i) as StandardMaterial3D
				if visual==sofa_seat or visual==sofa_base or "pillow" in source.resource_name:
					surfaces+=1
					var file: String="home_sofa_taupe.jpg" if prop==sofa else "home_chair_sage.jpg"
					if actual.albedo_texture==null or not actual.albedo_texture.resource_path.ends_with(file) or actual.normal_texture!=source.normal_texture or actual.roughness<.88 or actual.roughness_texture!=null or actual.metallic_texture!=null or actual.metallic!=0.0 or actual.metallic_specular>.25:
						push_error("Residential upholstery must preserve UV/normal details and use a genuinely matte, coherent upholstery finish: "+file);ok=false
				elif "legs" in source.resource_name and actual.albedo_texture!=source.albedo_texture:
					push_error("Upholstery recolor must not replace wooden frames");ok=false
	if surfaces!=3:push_error("Expected sofa seat/back-arm shared atlas and lounge-chair cushion surfaces");ok=false
	var rug:=home.get_node("LivingRugField") as MeshInstance3D
	var textile:=home.get_node_or_null("LivingRugWovenTop") as MeshInstance3D
	if textile==null:
		push_error("Residential rug needs its own legible fitted woven design");ok=false
	else:
		var base:=rug.global_transform*rug.get_aabb()
		var top:=textile.global_transform*textile.get_aabb()
		var finish:=textile.material_override as StandardMaterial3D
		if rug.visible or textile.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or textile.get_child_count()!=0 or not textile.mesh is PlaneMesh or absf(top.position.y-base.end.y)>.0003 or absf(top.size.x-base.size.x)>.001 or absf(top.size.z-base.size.z)>.001 or absf(top.get_center().x-base.get_center().x)>.001 or absf(top.get_center().z-base.get_center().z)>.001 or finish==null or finish.albedo_texture==null or not finish.albedo_texture.resource_path.ends_with("home_living_rug.jpg") or finish.texture_filter!=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
			push_error("Woven rug must be flush and full-sized, one nonshadowing plane with mipmapped texture");ok=false
	var partition:=home.get_node_or_null("HomeLoungeAccentPartition") as MeshInstance3D
	if partition==null or partition.position!=Vector3(4,1.5,-3.08) or partition.mesh.size!=Vector3(.12,3,7.96) or partition.get_node("Solid").get_child(0).shape.size!=partition.mesh.size or partition.material_override.albedo_color!=Color("c6d2bf"):
		push_error("Lounge accent is paint on the existing collision partition, never a second wall");ok=false
	var console:=home.get_node("WindowConsole") as Node3D
	var plant:=home.get_node_or_null("HomeWindowPlant") as Node3D
	if plant==null:
		push_error("Window console needs a purposeful houseplant silhouette");ok=false
	else:
		var size:Vector3=plant.get_meta("prop_size")
		var support:=AABB()
		var first:=true
		for visual in console.find_children("*","MeshInstance3D",true,false):
			var b:AABB=visual.global_transform*visual.get_aabb()
			support=b if first else support.merge(b);first=false
		if size.y<.52 or size.y>.65 or size.x>.38 or size.z>support.size.z or not lowest_contact(plant,support) or not shelf_supports(plant,console) or plant.has_meta("collision_body"):
			push_error("Houseplant must be naturally scaled and grounded on the actual console top, without a collider");ok=false
	var table:=home.get_node("tableCoffee") as Node3D
	var table_bounds:=AABB()
	var first:=true
	for visual in table.find_children("*","MeshInstance3D",true,false):
		var b:AABB=visual.global_transform*visual.get_aabb()
		table_bounds=b if first else table_bounds.merge(b);first=false
	var coaster:=home.get_node_or_null("HomeCoffeeCoaster") as MeshInstance3D
	var mug:=home.get_node_or_null("HomeLoungeMug") as MeshInstance3D
	var handle:=home.get_node_or_null("HomeLoungeMugHandle") as MeshInstance3D
	if coaster==null or mug==null or handle==null:
		push_error("An ordinary coffee cup and coaster should be present on the actual lounge table");ok=false
	else:
		var foot:=coaster.global_transform*coaster.get_aabb()
		var body:=mug.global_transform*mug.get_aabb()
		var grip:=handle.global_transform*handle.get_aabb()
		var cup_bounds:=body.merge(grip)
		if absf(foot.position.y-table_bounds.end.y)>.001 or absf(body.position.y-foot.end.y)>.001 or not body.intersects(grip) or absf(body.size.y-.086)>.002 or foot.position.x<table_bounds.position.x or foot.end.x>table_bounds.end.x or foot.position.z<table_bounds.position.z or foot.end.z>table_bounds.end.z or cup_bounds.position.x<foot.position.x or cup_bounds.end.x>foot.end.x or cup_bounds.position.z<foot.position.z or cup_bounds.end.z>foot.end.z:
			push_error("Cup, handle, and coaster must be properly seated and contained on the coffee table");ok=false
		for item in [coaster,mug,handle]:
			if item.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or item.get_child_count()!=0:ok=false
		var triangles:=0
		for item in [coaster,mug,handle]:
			var arrays:Array=item.mesh.surface_get_arrays(0)
			triangles+=arrays[Mesh.ARRAY_INDEX].size()/3
		if triangles>530:
			push_error("Tiny tabletop cup/coaster must remain under 530 triangles");ok=false
		var mug_arrays:Array=mug.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=mug_arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=mug_arrays[Mesh.ARRAY_NORMAL]
		var rim_open:=true
		for i in verts.size():
			var point:=verts[i]
			var radial:=Vector2(point.x,point.z)
			if point.y>.077 and radial.length()<.035:rim_open=false
			if point.y<.077 and point.y>.001 and radial.length()>.039 and radial.dot(Vector2(normals[i].x,normals[i].z))<=0:rim_open=false
		if not rim_open:
			push_error("The cup has proper outward-facing side normals and an open rim, not a solid cap");ok=false
		if foot.intersects(AABB(Vector3(-4.97,.43,-3.007),Vector3(.34,.235,.215))) or foot.intersects(AABB(Vector3(-4.389,.43,-2.975),Vector3(.058,.029,.19))):
			push_error("Cup and coaster must clear existing books and TV remote");ok=false
	if home.find_children("*","CollisionObject3D",true,false).size()!=55:
		push_error("Residential visual dressing must preserve all baseline apartment collision objects");ok=false
	return ok


func verify() -> void:
	var office = load("res://scripts/office.gd").new()
	root.add_child(office)
	if not verify_metro_fans(office):
		push_error("Metro ceiling fans must be attached to their actual ceiling or beam, use a connected rotor and stay within old visual budget")
		quit(1);return
	if not verify_room_shadow_budget(office,4):
		push_error("Metro must retain its original full/Low directional profile")
		quit(1);return
	if not precinct_grounded(office):
		push_error("The terrazzo and binder groups must sit flush with their actual supports")
		quit(1);return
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
	# Only the actual interactable papers receive a small physical title.
	# The labels are not extra colliders or world-space reveals of content.
	var covers:=get_nodes_in_group("interaction_document_cover")
	if covers.size()!=7 or not office.has_method("set_lab_record_label"):
		push_error("Actual evidence papers require distinct, fitted title covers")
		quit(1);return
	for cover in covers:
		if not cover is Label3D or cover.get_child_count()!=0 or cover.no_depth_test or cover.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or cover.text.is_empty():
			push_error("Each evidence cover is a non-colliding physical title, not an in-world reveal")
			quit(1);return
	var lab_title:=office.get_node_or_null("EvidenceCover_lab") as Label3D
	if lab_title==null or lab_title.text!="ANALYSIS\nREPORT":
		push_error("The laboratory paper starts as the original analysis report")
		quit(1);return
	office.set_lab_record_label("RETAINED\nRECORDS")
	if lab_title.text!="RETAINED\nRECORDS" or get_nodes_in_group("interaction_document_cover").size()!=7:
		push_error("Chapter-specific title must replace the existing paper label without creating a new marker")
		quit(1);return
	office.set_lab_record_label("ANALYSIS\nREPORT")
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
	var crest:=office.get_node_or_null("MetroDivisionCrest") as Node3D
	if crest==null or office.get_node_or_null("MetroDivisionCrestCaption")==null or crest.position!=Vector3(12.885,2.10,4.12) or crest.get_child_count()!=3:
		push_error("Metro identity crest must remain wall-mounted")
		quit(1)
		return
	for layer in crest.get_children():
		if not layer is MeshInstance3D or layer.mesh.get_surface_count()!=1 or layer.get_aabb().end.z>.07 or layer.get_child_count()!=0:
			push_error("Metro crest must use shallow, visual-only relief meshes")
			quit(1)
			return
	var panels:=get_nodes_in_group("interview_acoustic_finish")
	var acoustic_frame=office.get_node_or_null("InterviewAcousticFrame")
	if panels.size()!=3 or acoustic_frame==null or acoustic_frame.get_child_count()!=0:
		push_error("Visual-only interview wall finish missing")
		quit(1)
		return
	for surface in panels:
		if surface.get_child_count()!=0 or surface.position.x+surface.mesh.size.x*.5>5.7:
			push_error("Interview finish cannot intrude on the room")
			quit(1)
			return
	var pocket_bounds:=pockets.multimesh.mesh.get_aabb()
	if pocket_bounds.size.z>.16 or pocket_bounds.size.z<.1 or pockets.position.y<1.27 or pockets.position.z+pocket_bounds.position.z<10.6:
		push_error("Handoff pockets must fit flush behind the reception counter")
		quit(1)
		return
	for expected in [["lab_pull_grip",50],["lab_pull_mount",100],["lab_task_strip_housing",4],["lab_task_strip_lens",4]]:
		var fixtures:=get_nodes_in_group(expected[0])
		if fixtures.size()!=expected[1]:
			push_error("Incomplete fitted lab fixture installation: "+expected[0])
			quit(1)
			return
		for fixture in fixtures:
			if fixture.get_node_or_null("Solid")!=null:
				push_error("Fitted lab fixtures cannot add collisions")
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
	# Separate worlds for the physics contact checks below.
	root.remove_child(office);office.queue_free()
	var apartment = load("res://scripts/apartment.gd").new()
	root.add_child(apartment)
	if not verify_apartment_high_preview(apartment):
		push_error("Apartment preparation must use each actual High surface once, without changing scene geometry or leaving temporary models")
		quit(1);return
	if not verify_room_shadow_budget(apartment,2):
		push_error("Apartment High must retain the proven two-split sun silhouette and Low spotlight budget")
		quit(1);return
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
	for fill in apartment.find_children("*","OmniLight3D",true,false):
		if fill.shadow_enabled:
			push_error("Indirect room fill must not project duplicate shadows onto the ceiling")
			quit(1);return
	var window_light:=apartment.get_node_or_null("LoungeWindowDaylight") as SpotLight3D
	if window_light==null or not window_light.shadow_enabled or asin(-(-window_light.basis.z).y)<=deg_to_rad(window_light.spot_angle):
		push_error("Window daylight cone must ground the furniture without reaching the ceiling")
		quit(1);return
	var coffee:=apartment.get_node_or_null("kitchenCoffeeMachine") as Node3D
	var machine_colors:Dictionary={}
	if coffee!=null:
		for visual in coffee.find_children("*","MeshInstance3D",true,false):
			for n in visual.mesh.get_surface_count():
				var mat:StandardMaterial3D=visual.get_active_material(n)
				machine_colors[mat.albedo_color]=true
	if machine_colors.size()<3:
		push_error("Coffee maker housing, steel trim and ceramic cup must remain visually distinct")
		quit(1);return
	var floor_slab:=apartment.get_node("ApartmentFloor") as MeshInstance3D
	var rug_edge:=apartment.get_node("LivingRugEdge") as MeshInstance3D
	var rug:=apartment.get_node("LivingRugField") as MeshInstance3D
	var floor_top:float=floor_slab.position.y+floor_slab.get_node("Solid").get_child(0).shape.size.y*.5
	var shelf:=apartment.get_node("WhiteShelfDivider") as MeshInstance3D
	var envelope:=apartment.get_node("DividerEnvelope") as MeshInstance3D
	if not is_zero_approx(floor_top) or absf(rug_edge.position.y+rug_edge.get_aabb().position.y-floor_top)>.0001 or absf(rug_edge.position.y+rug_edge.get_aabb().end.y-rug.position.y-rug.get_aabb().position.y)>.0001:
		push_error("The apartment rug layers must meet the finished floor without floating")
		quit(1);return
	if absf(shelf.position.x+shelf.get_aabb().end.x-3.94)>.001 or absf(envelope.position.x+envelope.get_node("Solid").get_child(0).shape.size.x*.5-3.94)>.001:
		push_error("Divider boards and their solid must end against the lounge side of the bedroom wall")
		quit(1);return
	if not desk_contact(apartment):
		push_error("Home monitor, desktop items and desk collision must be physically grounded")
		quit(1);return
	await physics_frame;await physics_frame
	if not verify_home_task_card(apartment):
		push_error("Personal notes marker, matte real task lamp and nearby Rita must stay grounded and preserve the walking route")
		quit(1);return
	if not verify_home_visual_contacts(apartment):
		push_error("Visible home fixtures, divider, LCD and bookshelf must be grounded, fitted and within budget")
		quit(1);return
	if not verify_apartment_residential_finish(apartment):
		quit(1);return
	if not apartment_dressing(apartment):
		push_error("Lived-in apartment dressing must be supported, fitted, and cheap to render")
		quit(1);return
	await physics_frame
	await physics_frame
	var home_space=apartment.get_world_3d().direct_space_state
	var body:=CapsuleShape3D.new();body.radius=.28;body.height=1.7
	var entry:=PhysicsShapeQueryParameters3D.new();entry.shape=body;entry.collision_mask=1
	# The same entry position used for old records and ordinary travel
	# must leave a capsule-wide path toward the centered notebook.
	for step in range(17):
		entry.transform.origin=Vector3(-5.5,.88,5.4-step*.10)
		if not home_space.intersect_shape(entry).is_empty():
			push_error("Home entry path intersects the desk or chair")
			quit(1);return
	for y in [.18,.52,.79]:
		var desk_ray:=PhysicsRayQueryParameters3D.create(Vector3(-5.5,y,3.65),Vector3(-5.5,y,2.9),1)
		if home_space.intersect_ray(desk_ray).is_empty():
			push_error("Home writing desk cannot be traversed through an uncollidable apron or legs")
			quit(1);return
	# Repeat the old review path around dining/kitchen/bedroom with the
	# standing capsule, not just a thin line through new furniture.
	var route_points:Array[Vector2]=[Vector2(-5.5,5.4),Vector2(-7,5.4),Vector2(-7,0),Vector2(-7,2),Vector2(5.6,2),Vector2(5.6,3.5),Vector2(5.6,1.8),Vector2(6,1.8),Vector2(6,-1.6)]
	for i in range(route_points.size()-1):
		var steps:=ceili(route_points[i].distance_to(route_points[i+1])/.12)
		for step in range(steps+1):
			var point:=route_points[i].lerp(route_points[i+1],float(step)/steps)
			entry.transform.origin=Vector3(point.x,.88,point.y)
			if not home_space.intersect_shape(entry).is_empty():
				push_error("Apartment walk connection blocked near "+str(point))
				quit(1);return
	var surfaces=load("res://scripts/surface_palette.gd")
	if surfaces.surface("enamel").roughness >= surfaces.surface("linen").roughness:
		push_error("Painted enamel and textile finishes must respond differently to light")
		quit(1)
		return
	print("ENVIRONMENT ROUTES AND LANDMARKS: PASS")
	quit(0)
