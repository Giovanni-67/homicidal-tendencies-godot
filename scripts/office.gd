extends "res://scripts/room_kit.gd"
func _ready() -> void:
	set_meta("reference_layout",true)
	lighting()
	cream = wall_finish()
	var floor_mat := Surfaces.surface("terrazzo",Color("91a79d"))
	box(Vector3(0,-.12,0),Vector3(26,.2,22),floor_mat,true)
	box(Vector3(4,-.014,0),Vector3(15,.015,15.2),Surfaces.surface("terrazzo",Color("e3dfcb")))
	# Continuous circulation border frames the lighter bullpen floor.
	for z in [-8,8]:box(Vector3(4,-.005,z),Vector3(17,.018,.26),material(Color("939f96")))
	for x in [-13,13]:box(Vector3(x,1.65,0),Vector3(.18,3.3,22),cream,true)
	for z in [-11,11]:box(Vector3(0,1.65,z),Vector3(26,3.3,.18),cream,true)
	ceiling(Vector2(26,22))
	for x in [-3.5,4.2,10.7]:
		for z in [-7.1,7.1]:box(Vector3(x,1.5,z),Vector3(.13,3,.13),material(Color("bbc5c1")),true)
	fan(Vector3(3,2.9,-.4))
	fan(Vector3(-8,2.9,-.5))
	var divider := glass_partition(Vector3(-3.5,0,-7.1),7.8,true)
	divider.name = "MainLabDivider"
	glass_partition(Vector3(-3.5,0,6.1),9.8,true)
	# Office fronts: dark glazing and real door gaps, not opaque slabs.
	for x in [0,4.5,9]:
		glass_partition(Vector3(x,0,-8.2),3.25,false,true)
		notice_board(Vector3(x,1.8,-10.7),"case_review","Case review notice",Vector2(2.2,1.1))
		sign_text("MATTHEWS" if x==0 else "LUNDY / CASE REVIEW" if x==4.5 else "CASE REVIEW",Vector3(x,2.55,-8.14),16)
	for x in [0,4.5,9]:
		for z in [-4.3,3.0]:desk(Vector3(x,0,z),"BATISTA" if x==0 and z==-4.3 else "HOMICIDE")
	# Low acoustic workstation dividers. Unsupported floating returns were removed.
	for x in [2.1,6.6]:
		for z in [-4.3,3.0]:
			var divider_panel := box(Vector3(x,.6,z),Vector3(.12,1.2,2.1),material(Color("51635e")),true)
			divider_panel.name = "WorkstationDivider_"+str(x).replace(".","_")+"_"+str(int(z))
			box(Vector3(x,1.205,z),Vector3(.13,.025,2.12),dark)
	var reception := box(Vector3(-.2,.6,8.7),Vector3(5.4,1.2,.85),material(Color("b18b45")),true)
	reception.name = "Reception"
	box(Vector3(-.2,1.23,8.7),Vector3(5.6,.09,1),dark,true)
	sign_text("MIAMI METRO / HOMICIDE",Vector3(-.2,.82,9.14),21)
	# Blue lab benches and yellow rear cabinetry, inferred from the photo set.
	var blue := Surfaces.surface("enamel",Color("39869c"))
	var yellow := Surfaces.surface("enamel",Color("c9ae58"))
	var bench := box(Vector3(-12.15,.46,-1),Vector3(1.35,.92,13),blue,true)
	bench.name = "LabBenchWest"
	box(Vector3(-12.15,.96,-1),Vector3(1.45,.08,13.15),paper,true)
	for z in [-6,-3,0,3]:
		box(Vector3(-11.45,.45,z),Vector3(.025,.8,2.7),blue)
		box(Vector3(-11.41,.75,z),Vector3(.03,.025,.4),dark)
		var stool := imported("res://assets/props/reviewed/metal_stool_01/metal_stool_01_1k.gltf",Vector3(-10.8,0,z),0,.68)
		prop_collision(stool)
	for x in [-11,-9,-7,-5]:
		box(Vector3(x,.46,-10),Vector3(1.8,.92,1.2),yellow,true)
		box(Vector3(x,.96,-10),Vector3(1.9,.08,1.3),paper,true)
		var notices := ["custody","lab_safety","instrument_log","storage"]
		var notice := notice_board(Vector3(x,2,-10.75),notices[int((x+11)/2)],"Lab department notice",Vector2(1.4,.7))
		notice.add_to_group("lab_notice")
	desk(Vector3(-8,0,3),"DEXTER MORGAN")
	desk(Vector3(-8,0,-6),"VINCE MASUKA")
	box(Vector3(-8.5,.823,3.2),Vector3(.47,.045,.35),material(Color("b79962")))
	interact("file","Read chain-of-custody file",Vector3(-8.5,.85,3.2),Vector3(.5,.12,.4))
	box(Vector3(-7.35,.802,-5.8),Vector3(.4,.004,.35),paper)
	interact("sample","Examine dispatch and lab receipt",Vector3(-7.35,.87,-5.8),Vector3(.5,.28,.4))
	actor("batista",Vector3(1.3,0,-1.5))
	actor("masuka",Vector3(-6,0,-4))
	actor("debra",Vector3(6.5,0,1.2),-.35)
	actor("doakes",Vector3(9,0,-1),-PI/2)
	actor("matthews",Vector3(0,0,-9.5))
	actor("quinn",Vector3(4.5,0,-1.5))
	actor("lundy",Vector3(4.5,0,-9.5))
	imported("res://assets/props/chemistry_set/chemistry_set_1k.gltf",Vector3(-12,1.02,-2),.85)
	var industrial := imported("res://assets/props/reviewed/industrial_microscope/industrial_microscope_1k.gltf",Vector3(-12,.99,1),0,.65)
	industrial.rotation.y = PI/2
	industrial.add_to_group("lab_instrument")
	var microscope := imported("res://assets/props/reviewed/vintage_microscope/vintage_microscope_1k.gltf",Vector3(-12,.99,-4.2),0,.48)
	microscope.rotation.y = 0
	microscope.add_to_group("lab_instrument")
	# Small interview room built into the southeastern end of the precinct.
	var room := box(Vector3(8.2,1.65,6.3),Vector3(5.4,3.3,.12),cream,true)
	room.name = "InterviewRoom"
	box(Vector3(5.55,1.65,8.6),Vector3(.12,3.3,4.7),cream,true)
	box(Vector3(12.5,1.65,8.6),Vector3(.12,3.3,4.7),cream,true)
	box(Vector3(9,.8,8.7),Vector3(2.2,.08,1.1),wood,true)
	for x in [8.2,9.8]:
		for z in [8.35,9.05]:box(Vector3(x,.4,z),Vector3(.06,.8,.06),dark)
	chair(Vector3(9,0,7.7),false,0)
	chair(Vector3(9,0,9.8))
	# Reception sits outside the interview room; move its counter to avoid overlap.
	box(Vector3(12.35,1.65,6.3),Vector3(.3,3.3,.12),cream,true)
	# Door and observation window are represented on the room's front-facing wall.
	var hinge := Node3D.new()
	hinge.name = "InterviewDoor"
	hinge.position = Vector3(10.9,0,6.3)
	add_child(hinge)
	var leaf := StaticBody3D.new()
	leaf.name = "Leaf"
	leaf.collision_layer = 19
	leaf.position = Vector3(.6,1.35,0)
	leaf.set_meta("interaction","interview_door")
	leaf.set_meta("label","Open / close interview door")
	hinge.add_child(leaf)
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = Vector3(1.17,2.7,.07)
	shape.shape = cube
	leaf.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = cube.size
	visual.mesh = mesh
	visual.material_override = wood
	leaf.add_child(visual)
	box(Vector3(7.7,1.9,6.21),Vector3(1.6,.85,.035),dark)
	box(Vector3(7.7,1.9,6.18),Vector3(1.4,.65,.02),material(Color("626f67")))
	box(Vector3(3.6,1.35,10.86),Vector3(1.25,2.7,.06),wood)
	for x in [2.91,4.29]:box(Vector3(x,1.4,10.8),Vector3(.08,2.8,.12),dark)
	box(Vector3(3.6,2.85,10.75),Vector3(1.45,.25,.08),dark)
	sign_text("EXIT",Vector3(3.6,2.85,10.69),20,PI)
	box(Vector3(4.07,1.25,10.74),Vector3(.1,.045,.1),cream)
	interact("go_home","Leave for Dexter's apartment",Vector3(3.6,1.3,10.8),Vector3(1.6,2.5,.12))

	# Existing work surfaces carry the new records; no new prop pack is needed.
	for record in [["lab",Vector3(-11.8,1.02,-.5)],["field_lead",Vector3(-11.8,1.02,-2.2)],["transfer",Vector3(-.6,.82,3.0)],["access",Vector3(3.9,.82,3.0)],["duty",Vector3(8.4,.82,3.0)]]:
		box(record[1],Vector3(.35,.012,.27),paper)
		interact(record[0],"Read "+record[0]+" record",record[1]+Vector3(0,.08,0),Vector3(.42,.18,.34))
	box(Vector3(5.2,1.2,10.7),Vector3(.8,.6,.05),paper)
	sign_text("FIELD TRAVEL\nMILE NINE",Vector3(5.2,1.23,10.65),16,PI)
	interact("wetland_travel","Review Mile Nine travel",Vector3(5.2,1.3,10.6),Vector3(.9,.8,.2))
	# Storage stays at the perimeter, clear of authored work points and evidence.
	for z in [-4.6,-2.8]:
		var storage:=furnishing("bookcaseOpen",Vector3(12.35,0,z),1.05,PI/2)
		prop_collision(storage)
		for y in [.45,.9,1.35]:
			var books:=furnishing("books",Vector3(12.25,y,z),.55,PI/2)
			books.name="DepartmentBinders"
	notice_board(Vector3(12.85,2.2,.8),"case_review","Duty and case assignments",Vector2(1.4,.9),-PI/2)
	# Real lamp models and small labelled specimens dress the existing lab bench.
	for z in [-3.5,1.65]:
		furnishing("lampRoundTable",Vector3(-12.35,1.01,z),.3)
		task_light(Vector3(-12.1,1.5,z))
	box(Vector3(-12,1.015,-6),Vector3(.48,.03,.32),dark)
	var glass_sample:=material(Color("95b9ae"))
	for x in range(4):
		for z in range(2):
			cylinder(Vector3(-12.16+x*.105,1.1,-6.07+z*.14),.027,.14,glass_sample)
			cylinder(Vector3(-12.16+x*.105,1.18,-6.07+z*.14),.031,.025,blue)
	for z in [-5.4,-2.7,.1,2.8]:
		box(Vector3(-12.68,2.15,z),Vector3(.44,.7,1.8),blue,true)
		box(Vector3(-12.44,2.15,z),Vector3(.035,.025,.5),dark)
	# A dark skirting rail grounds walls without adding obstacles.
	for x in [-12.85,12.85]:box(Vector3(x,.065,0),Vector3(.04,.13,21.7),dark)
	batch_static_boxes()

func toggle_interview() -> bool:
	var door := get_node("InterviewDoor")
	var target := 0.0 if door.rotation.y < -0.1 else -PI/2
	var leaf := door.get_node("Leaf")
	# Reject a swing into a person; do not trap the capsule by rotating through it.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = leaf.get_child(0).shape
	query.collision_mask = 12
	for step in range(1,13):
		var hinge_transform := Transform3D(Basis(Vector3.UP,lerpf(door.rotation.y,target,step/12.0)),door.position)
		query.transform = global_transform * hinge_transform * leaf.transform
		if not get_world_3d().direct_space_state.intersect_shape(query).is_empty(): return false
	door.rotation.y = target
	return true
