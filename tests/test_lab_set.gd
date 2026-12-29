extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func verify() -> void:
	var room = load("res://scripts/room_kit.gd").new()
	root.add_child(room)
	var finish: Material=room.material(Color("43555a"))
	# Test the two actual surface orientations, including separate upright pulls.
	room.lab_cabinet_pull(Vector3.ZERO,.29,Vector3.RIGHT,false,finish)
	room.lab_cabinet_pull(Vector3(1,1,1),.16,Vector3.BACK,true,finish)
	room.lab_task_strip(Vector3(3,1.774,1),1.45)
	room.lab_task_strip(Vector3(3,1.774,-1),1.45)
	var grips:=get_nodes_in_group("lab_pull_grip")
	var mounts:=get_nodes_in_group("lab_pull_mount")
	var housings:=get_nodes_in_group("lab_task_strip_housing")
	var lenses:=get_nodes_in_group("lab_task_strip_lens")
	if grips.size()!=2 or mounts.size()!=4 or housings.size()!=2 or lenses.size()!=2:
		fail("Each shallow pull and diffuser must retain its fitted assembly")
		return
	if grips[0].mesh.size!=Vector3(.018,.021,.29) or grips[1].mesh.size!=Vector3(.021,.16,.018):
		fail("West drawer and rear door pull should turn to follow their mounting surface")
		return
	if housings[0].material_override!=housings[1].material_override or lenses[0].material_override!=lenses[1].material_override:
		fail("Repeated task-strip finishes must share their material resources")
		return
	for i in range(2):
		if absf(housings[i].position.y+housings[i].mesh.size.y*.5-1.8)>.001 or lenses[i].position.y>=housings[i].position.y or lenses[i].cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("Under-cabinet fixtures must sit flush to the cabinet bottom")
			return
	for visual in grips+mounts+housings+lenses:
		if visual.get_child_count()!=0:
			fail("Fitted finishes must not alter collision or interaction targets")
			return
	if not room.find_children("*","Light3D").is_empty():
		fail("Task-strip lens must not add expensive local lights")
		return
	room.batch_static_boxes()
	for visual in grips+mounts:
		if visual.visible:
			fail("Repeated handles should be batched in the static room pass")
			return
	if not verify_metro_dressing():return
	print("FITTED LAB PULLS AND TASK STRIPS: PASS")
	quit(0)

# Frozen, millimetre-quantized V10 Metro contact and interaction authority.
# Geometry added for atmosphere is not allowed to alter an original shape,
# layer, label, transform or hit box. Stable sorted signatures exclude node IDs.
func millimetres(v:Vector3)->Array:
	return [roundi(v.x*1000),roundi(v.y*1000),roundi(v.z*1000)]

# V15 explicitly added exactly two upright interaction faces to the
# original record bodies. Validate those separately before excluding their
# actual node identities from the unchanged 128-contact V10 authority.
# No other contact or interaction is allowed to escape the frozen signature.
func approved_document_contacts(office:Node3D)->Array[CollisionShape3D]:
	var expected:Dictionary={
		"transfer":{"label":"Read cold storage transfer","size":[430,490,48],"origin":[-600,1069,2790],"basis":[[1000,0,0],[0,1000,0],[0,0,1000]]},
		"field_lead":{"label":"Read field origin supplement","size":[420,420,48],"origin":[-11510,1234,-2200],"basis":[[0,0,-1000],[0,1000,0],[1000,0,0]]}
	}
	var approved:Array[CollisionShape3D]=[]
	var seen:Array[String]=[]
	for node:CollisionShape3D in office.find_children("*","CollisionShape3D",true,false):
		if node.name!=&"VisibleDocumentHolder":continue
		var body:=node.get_parent() as StaticBody3D
		if body==null or body.get_parent()!=office or body.collision_layer!=2 or body.collision_mask!=1 or node.disabled or not node.shape is BoxShape3D:return []
		var id:String=body.get_meta("interaction","")
		if id not in expected or id in seen:return []
		var spec:Dictionary=expected[id]
		var xf:=node.global_transform
		if body.get_meta("label","")!=spec.label or millimetres(node.shape.size)!=spec.size or millimetres(xf.origin)!=spec.origin or [millimetres(xf.basis.x),millimetres(xf.basis.y),millimetres(xf.basis.z)]!=spec.basis:return []
		var matching_bodies:=0
		for target:StaticBody3D in office.find_children("*","StaticBody3D",true,false):
			if target.get_meta("interaction","")==id:matching_bodies+=1
		if matching_bodies!=1:return []
		seen.append(id);approved.append(node)
	return approved if approved.size()==2 else []

func contact_signature(office:Node3D,approved: Array[CollisionShape3D])->Array:
	var rows:Array[String]=[]
	for shape_node:CollisionShape3D in office.find_children("*","CollisionShape3D",true,false):
		if shape_node in approved:continue
		var body:=shape_node.get_parent() as CollisionObject3D
		if body==null:continue
		var shape:=shape_node.shape
		var dimensions:Array=[]
		for property in ["size","radius","height"]:
			if property in shape:
				var value=shape.get(property)
				dimensions.append(millimetres(value) if value is Vector3 else roundi(float(value)*1000))
		var xf:=shape_node.global_transform
		rows.append(str([body.get_class(),body.collision_layer,body.collision_mask,body.get_meta("interaction",""),body.get_meta("label",""),shape.get_class(),dimensions,[millimetres(xf.origin),millimetres(xf.basis.x),millimetres(xf.basis.y),millimetres(xf.basis.z)]]))
	rows.sort()
	return [rows.size(),str(rows).sha256_text()]

func decoration_meshes(prop:Node3D)->Array[MeshInstance3D]:
	var meshes:Array[MeshInstance3D]=[]
	if prop is MeshInstance3D:meshes.append(prop)
	for child:MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):meshes.append(child)
	return meshes

func actual_bounds(meshes:Array[MeshInstance3D])->AABB:
	var bounds:=AABB()
	for visual in meshes:
		var a:=visual.global_transform*visual.get_aabb()
		bounds=a if bounds.size==Vector3.ZERO else bounds.merge(a)
	return bounds

func verify_metro_dressing()->bool:
	var office:=load("res://scripts/office.gd").new() as Node3D
	root.add_child(office)
	var approved:=approved_document_contacts(office)
	if approved.size()!=2:
		fail("V15 must add exactly the two reviewed interaction-only document faces, including exact ID, layer, mask, size and transform");return false
	if contact_signature(office,approved)!=[128,"3b7f12693eb5db6ff140d62eb9b7401dfe84f679000edc9ebdaf82bfea5a8876"]:
		fail("Metro original collision/interaction signature changed");return false
	var specs:Dictionary={
		"MetroReceptionDisplay":AABB(Vector3(-3.0,1.275,8.2),Vector3(5.6,.02,1.0)),
		"MetroReceptionKeyboard":AABB(Vector3(-3.0,1.275,8.2),Vector3(5.6,.02,1.0)),
		"MetroReceptionMouse":AABB(Vector3(-3.0,1.275,8.2),Vector3(5.6,.02,1.0)),
		"MetroReceptionInTray":AABB(Vector3(-3.0,1.275,8.2),Vector3(5.6,.02,1.0)),
		"MetroReceptionOutTray":AABB(Vector3(-3.0,1.275,8.2),Vector3(5.6,.02,1.0)),
		"MetroRearBenchReader":AABB(Vector3(-11.95,1.0,-10.65),Vector3(1.90,.02,1.30)),
		"MetroRearSupplyRack":AABB(Vector3(-7.95,1.0,-10.65),Vector3(1.90,.02,1.30)),
		"MetroDeskCaddyA":AABB(Vector3(3.6,.8,-10.77625),Vector3(1.8,.02,.852492)),
		"MetroDeskCaddyB":AABB(Vector3(3.6,.8,-4.726246),Vector3(1.8,.02,.852492)),
		"MetroDeskCaddyC":AABB(Vector3(8.1,.8,2.573754),Vector3(1.8,.02,.852492))}
	var triangles:=0
	var surfaces:=0
	var new_bounds:Dictionary={}
	for id in specs:
		var prop:=office.get_node_or_null(id) as Node3D
		if prop==null:
			fail("Missing Metro dressing: "+id);return false
		var meshes:=decoration_meshes(prop)
		var a:=actual_bounds(meshes)
		var support:AABB=specs[id]
		if meshes.is_empty() or a.size.y<=.008 or absf(a.position.y-support.position.y)>.002 or a.position.x<support.position.x-.001 or a.end.x>support.end.x+.001 or a.position.z<support.position.z-.001 or a.end.z>support.end.z+.001:
			fail("Metro decor must meet its existing counter or desk: "+id+" "+str(a));return false
		if prop.has_meta("interaction") or not prop.find_children("*","CollisionObject3D",true,false).is_empty() or not prop.find_children("*","Light3D",true,false).is_empty():
			fail("New decor must remain visual only: "+id);return false
		for visual in meshes:
			if visual.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				fail("New Metro small decor must not add a shadow pass: "+id);return false
			# Imported reviewed keyboard retains authored leaf nodes but renders
			# the existing compact equivalent instead; do not count both.
			if not visual.visible and visual.name!="WorkstationDisplay":continue
			for surface in visual.mesh.get_surface_count():
				var arrays:=visual.mesh.surface_get_arrays(surface)
				var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
				triangles+=int((indices.size() if not indices.is_empty() else vertices.size())/3.0)
				surfaces+=1
		for other in new_bounds:
			if a.grow(-.002).intersects(new_bounds[other].grow(-.002)):
				fail("New tabletop decor overlaps "+id+" and "+other);return false
		for shape_node:CollisionShape3D in office.find_children("*","CollisionShape3D",true,false):
			var body:=shape_node.get_parent() as CollisionObject3D
			if body==null or not body.has_meta("interaction") or not shape_node.shape is BoxShape3D:continue
			var extent:Vector3=shape_node.shape.size
			var target:=shape_node.global_transform*AABB(-extent*.5,extent)
			if a.grow(-.002).intersects(target.grow(-.002)):
				fail("Decor intrudes into real interaction "+str(body.get_meta("interaction"))+": "+id);return false
		new_bounds[id]=a
	# Reception visitor identity faces +Z; working display and keyboard
	# must face the staff side, away from that public-facing sign.
	var display:=office.get_node("MetroReceptionDisplay") as Node3D
	var keyboard:=office.get_node("MetroReceptionKeyboard") as Node3D
	var visitor_sign:=office.get_node("ReceptionIdentity") as Node3D
	if display.global_basis.z.dot(visitor_sign.global_basis.z)>-.99 or keyboard.global_basis.z.dot(display.global_basis.z)<.99 or display.position.z<=keyboard.position.z:
		fail("The reception workspace faces visitors instead of staff");return false
	for id in ["MetroReceptionInTray","MetroReceptionOutTray"]:
		var tray:=office.get_node(id) as Node3D
		if tray.global_basis.z.dot(display.global_basis.z)<.99:
			fail("Document tray opening faces away from reception staff");return false
	var lcd:StandardMaterial3D
	var screen_count:=0
	for prop in office.get_children():
		if not str(prop.get_meta("prop_source","")).ends_with("/office-phone.glb"):continue
		for visual:MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
			for surface in visual.mesh.get_surface_count():
				var original:=visual.mesh.surface_get_material(surface) as StandardMaterial3D
				if original==null or original.resource_name!="Screen":continue
				var finish:=visual.get_active_material(surface) as StandardMaterial3D
				if lcd==null:lcd=finish
				if finish==null or finish!=lcd or finish==original or finish.emission_enabled or finish.albedo_color.g>=.4 or finish.roughness<.65 or original.albedo_color.g<=.8:
					fail("Metro telephone LCD must share a muted local finish, not alter source art");return false
				screen_count+=1
	if screen_count!=11:
		fail("All eleven original Metro phone screens must remain present");return false
	if triangles>4500 or surfaces>28:
		fail("Metro visual dressing exceeds modest triangle/surface budget "+str([triangles,surfaces]));return false
	print("METRO DRESSING: 128 original contact signatures, "+str(triangles)+" new source triangles / "+str(surfaces)+" surfaces; exact supports, no shadow/interaction overlap PASS")
	return true
