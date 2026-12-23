extends SceneTree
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
	for instrument in get_nodes_in_group("lab_instrument"):
		var a := bounds(instrument)
		if a.size.y < .4 or a.size.y > .7 or absf(a.position.y-.99) > .01:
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
	print("REPEATED PROP SCALE, GROUNDING AND SEPARATION: PASS")
	quit(0)
