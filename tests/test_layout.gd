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
	for height in [.08,3.14]:check(not ray(office,Vector3(0,height,-7.5),Vector3(0,height,-8.7)).is_empty(),"Glass front plinth/header closes the former strip gap")
	check(not ray(office,Vector3(2.4,1.4,-9.3),Vector3(3.4,1.4,-9.3)).is_empty(),"Command and federal rooms have a proper side boundary")
	for x in [2.25,6.75]:check(ray(office,Vector3(x,1.4,-7.4),Vector3(x,1.4,-8.9)).is_empty(),"Office entries remain open")
	check(not ray(office,Vector3(11.5,3.0,6),Vector3(11.5,3.0,6.6)).is_empty(),"Interview door has a closed header")
	var travel_sign=office.get_node("FieldTravelIdentity")
	var half_width: float=travel_sign.get_child(0).mesh.size.x/2
	check(travel_sign.position.x-half_width>4.33 and travel_sign.position.x+half_width<5.49,"Travel placard stays between exit trim and interview wall, without occlusion")
	office.free()
	var home=load("res://scripts/apartment.gd").new();root.add_child(home)
	await physics_frame;await physics_frame
	for node_name in ["LivingSofa","LivingMediaCabinet","DiningTable"]:check(home.get_node_or_null(node_name)!=null,"Apartment has a purposeful "+node_name)
	var coffee=home.get_node("tableCoffee")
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
	for height in [.94,2.75]:check(not ray(home,Vector3(-6.7,height,-6.7),Vector3(-6.7,height,-7.3)).is_empty(),"Window sill and upper rail have continuous closure")
	for x in [-4.32,4.32]:check(not ray(home,Vector3(x,1.5,-6.7),Vector3(x,1.5,-7.3)).is_empty(),"Window panes close the former side-of-mullion gaps")
	var nav=load("res://scripts/navigation_grid.gd").new()
	nav.build(home.get_world_3d().direct_space_state,Rect2(-8.5,-6.5,17,13))
	for destination in [Vector3(-1.6,0,-1.5),Vector3(5.6,0,3.5),Vector3(-7,0,3.1)]:check(not nav.path(Vector3(-7,0,5.4),destination).is_empty(),"Travel entry reaches Rita, kitchen and preparation desk")
	print("LAYOUT BOUNDARIES, ROLE BOARDS, KITCHEN JOINS AND ACCESS: "+("PASS" if failures==0 else "FAIL"))
	quit(1 if failures else 0)
