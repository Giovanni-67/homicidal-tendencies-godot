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
	var monitors := get_nodes_in_group("office_monitor")
	if monitors.size() != 11:
		fail("All eleven bullpen, lab and command monitors must use the reviewed complete assembly")
		return
	for monitor in monitors:
		var a := bounds(monitor)
		if absf(a.size.x - .64) > .015 or a.size.y < .3 or a.size.y > .5:
			fail("Monitor scale/pivot no longer rests correctly on the desk: "+str(a))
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
	print("REPEATED PROP SCALE, GROUNDING AND SEPARATION: PASS")
	quit(0)
