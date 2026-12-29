extends SceneTree
# A local deterministic model provider exercises the exact optional visual
# replacement contract without a network request or mounting an unrelated pack.
class MockRoomPack extends Node:
	var rejected: String=""
	func make_scene(id: String) -> Node3D:
		if id==rejected:return null
		var path: String="res://assets/props/office_equipment/" if id.begins_with("office") else "res://assets/props/furniture/"
		return load(path+id+".glb").instantiate()

func _initialize() -> void:
	call_deferred("verify")
func fail(message: String) -> void:
	push_error(message)
	quit(1)
func bounds(node: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = mesh.global_transform * mesh.get_aabb()
		if first: result = a; first = false
		else: result = result.merge(a)
	return result
func verify() -> void:
	var office = load("res://scripts/office.gd").new()
	root.add_child(office)
	var lenses: MultiMeshInstance3D=office.get_node_or_null("TrofferLenses")
	if lenses==null or lenses.multimesh.instance_count!=9 or not lenses.multimesh.mesh is QuadMesh or lenses.material_override.albedo_texture==null or lenses.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		fail("The Metro's nine ceiling diffusers should share one textured, unshadowed batch")
		return
	# Dummy rendering backends do not preserve GPU instance transforms.
	if DisplayServer.get_name()!="headless":
		for i in range(lenses.multimesh.instance_count):
			var xf:=lenses.multimesh.get_instance_transform(i)
			if xf.basis.z.dot(Vector3.DOWN)<.99 or absf(xf.origin.y-3.146)>.002:
				fail("Diffusers must face into the room, immediately below their casings")
				return
	var slats:=get_nodes_in_group("metro_blind_slat")
	var rails:=get_nodes_in_group("metro_blind_rail")
	if slats.size()!=70 or rails.size()!=10:
		fail("The five Metro blind runs must retain their fourteen slats and two rails apiece")
		return
	for slat: MeshInstance3D in slats:
		if slat.visible or slat.get_child_count()!=0 or slat.basis.y.dot(Vector3.UP)>.95 or slat.material_override.albedo_texture!=null:
			fail("Blind slats should be tilted, batched, untextured metal, never movement or interaction targets")
			return
	var monitors := get_nodes_in_group("office_monitor")
	if monitors.size() != 11:
		fail("All eleven bullpen, lab and command monitors must use the reviewed complete assembly")
		return
	var display_mat: Material
	for monitor in monitors:
		var a := bounds(monitor)
		if absf(a.size.x - .64) > .015 or a.size.y < .3 or a.size.y > .5:
			fail("Monitor scale/pivot no longer rests correctly on the desk: "+str(a))
			return
		var display: MeshInstance3D=monitor.get_node_or_null("WorkstationDisplay")
		if display==null or not display.material_override is StandardMaterial3D or display.material_override.albedo_texture==null:
			fail("Monitor should have a decorative, textured screen rather than a blank face")
			return
		if display_mat==null:display_mat=display.material_override
		if display.material_override!=display_mat or display.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("Workstation displays should share a lightweight unshadowed material")
			return
		var source_bounds:=bounds(monitor.get_child(0))
		var screen_bounds:=display.global_transform*display.get_aabb()
		if not source_bounds.grow(.001).encloses(screen_bounds) or display.get_child_count()!=0:
			fail("Display must stay within its reviewed monitor geometry and remain non-interactive")
			return
		var supported := false
		for table in office.get_children():
			if not String(table.get_meta("prop_source","")).ends_with("metal_office_desk_1k.gltf"): continue
			var top := bounds(table)
			if a.get_center().x > top.position.x and a.get_center().x < top.end.x and a.get_center().z > top.position.z and a.get_center().z < top.end.z and absf(a.position.y-top.end.y) < .015:
				supported = true
		if not supported:
			fail("Monitor floats above the real imported desk surface")
			return
		for other in get_nodes_in_group("desktop_prop"):
			if other == monitor: continue
			if a.grow(-.003).intersects(bounds(other).grow(-.003)):
				fail("A desktop prop intersects a monitor: "+other.name)
				return
	if get_nodes_in_group("lab_notice").size() != 4:
		fail("Replace the four abstract lab panels with identifiable notices")
		return
	if get_nodes_in_group("lab_instrument").size() != 2:
		fail("Both lab instrument silhouettes must be replaced")
		return
	var top:MeshInstance3D=office.get_node("LabWestWorktop")
	var worktop_y:float=top.position.y+top.get_aabb().end.y
	for instrument in get_nodes_in_group("lab_instrument"):
		var a := bounds(instrument)
		if a.size.y < .4 or a.size.y > .7 or absf(a.position.y-worktop_y) > .001:
			fail("Tabletop microscopes must fit a standing operator: "+str(a))
			return
	# The active receipt sits on Masuka's desk at this fixed world location.
	var receipt := AABB(Vector3(-7.55,.80,-5.975),Vector3(.4,.3,.35))
	for prop in get_nodes_in_group("desktop_prop"):
		if String(prop.get_meta("prop_source")).ends_with("office-phone.glb") and receipt.intersects(bounds(prop)):
			fail("Desk telephone overlaps the case receipt")
			return
	for prop in office.get_children():
		if not prop.has_meta("prop_source"): continue
		var path: String = prop.get_meta("prop_source")
		var a := bounds(prop)
		if "metal_stool_01" in path and (a.size.y < .6 or a.size.y > .75 or absf(a.position.y) > .01):
			fail("Lab stool seat must sit below the 1m bench: "+str(a))
			return
		if "metal_stool_01" in path:
			var visual: MeshInstance3D=prop.find_children("*","MeshInstance3D",true,false)[0]
			var finish: StandardMaterial3D=visual.get_active_material(0)
			if finish.metallic>.5 or finish.albedo_texture==null or not finish.normal_enabled:
				fail("Stool finish must retain its reviewed texture and normal maps with a softer metal response")
				return
	# Printer and the three note groups sit on the existing supports. They are
	# not case clues, solids, markers, or newly shadow-casting scenery.
	var equipment:=get_nodes_in_group("metro_office_equipment")
	if equipment.size()!=4:
		fail("Four small, fitted office equipment placements expected");return
	for prop: Node3D in equipment:
		var a:=bounds(prop)
		if a.size.x<.39 or a.size.x>.48 or absf(a.position.y-prop.position.y)>.002 or not prop.find_children("*","CollisionObject3D",true,false).is_empty() or prop.has_meta("interaction"):
			fail("Equipment must keep a grounded, non-interactive tabletop envelope: "+str(a));return
		if prop.position.x<-3.5:
			var support:=Vector3(-9,1.0,-10) if prop.name=="officePrinter" else Vector3(-7,1.0,-10)
			if absf(a.position.y-1.0)>.002 or a.position.x<support.x-.95 or a.end.x>support.x+.95 or a.position.z<support.z-.65 or a.end.z>support.z+.65:
				fail("Rear worktop equipment protrudes from the original counter");return
		else:
			var credenza: Node3D=office.get_node_or_null("CaseFileCredenza0" if prop.position.x<1.0 else "CaseFileCredenza4")
			var support:=bounds(credenza)
			if absf(a.position.y-.85)>.002 or a.position.x<support.position.x-.002 or a.end.x>support.end.x+.002 or a.position.z<support.position.z-.002 or a.end.z>support.end.z+.002:
				fail("Bullpen notepad does not fit the existing credenza");return
		for visual: MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
			if visual.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				fail("Small desktop decor must not add a shadow pass");return
	var pack:=MockRoomPack.new()
	root.add_child(pack)
	var states: Dictionary={}
	for node in office.find_children("*","GeometryInstance3D",true,false):states[node]=node.visible
	var contacts: Array=office.find_children("*","CollisionObject3D",true,false)
	var transforms: Array=[]
	for node in contacts:transforms.append(node.transform)
	pack.rejected="officeNotepads"
	if office.set_high_detail(true,pack) or office.high_detail_active or not office.room_high_batches.is_empty():
		fail("Failed optional asset must leave all Low visuals active");return
	for node in states:
		if node.visible!=states[node]:fail("Failed optional swap altered a Low visual");return
	pack.rejected=""
	if not office.set_high_detail(true,pack) or not office.high_detail_active:
		fail("Complete registered room asset set must swap atomically");return
	var counts: Dictionary={}
	for batch in office.room_high_batches:
		var id: String=batch.get_meta("room_high_id")
		counts[id]=batch.multimesh.instance_count
		if id.begins_with("office") and batch.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("High tabletop meshes may not add shadow passes");return
	if counts.get("officePrinter")!=1 or counts.get("officeNotepads")!=3 or counts.size()!=5:
		fail("High replacement must preserve every model placement and draw shared instances");return
	for node in office.room_high_hidden:
		if node.visible or not states.get(node,false):
			fail("Only originally visible Low batches or leaves should be hidden");return
	if office.find_children("*","CollisionObject3D",true,false)!=contacts:
		fail("Optional decoration recreated or removed original contact nodes");return
	for i in contacts.size():
		if contacts[i].transform!=transforms[i]:fail("Optional decoration moved an original contact");return
	if not office.set_high_detail(false,pack) or office.high_detail_active or not office.room_high_batches.is_empty():
		fail("Switching back must remove every optional mesh");return
	for node in states:
		if node.visible!=states[node]:fail("Returning to Low must restore exact prior leaf/batch visibility");return
	pack.free()
	print("REPEATED PROP SCALE, GROUNDING AND SEPARATION: PASS")
	quit(0)
