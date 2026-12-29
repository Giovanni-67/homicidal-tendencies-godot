extends "res://scripts/room_kit.gd"
func _ready() -> void:
	set_meta("reference_layout",true)
	lighting()
	_tune_metro_lighting()
	cream = wall_finish()
	# Keep the cooler notes in the enamel and metal, not in every wall.
	cream.albedo_color=Color("c9c6bc")
	_build_flush_precinct_floor()
	for x in [-13,13]:box(Vector3(x,1.65,0),Vector3(.18,3.3,22),cream,true)
	for z in [-11,11]:box(Vector3(0,1.65,z),Vector3(26,3.3,.18),cream,true)
	ceiling(Vector2(26,22))
	_interview_practical()
	for x in [-3.5,4.2,10.7]:
		for z in [-7.1,7.1]:box(Vector3(x,1.5,z),Vector3(.13,3,.13),material(Color("bbc5c1")),true)
	# The bullpen hangs from the ceiling underside; the west lab is a
	# low-profile installation against the existing crossbeam underside.
	fan(Vector3(3,2.9,-.4),3.24,"MetroFanBullpen")
	fan(Vector3(-8,2.9,-.5),2.84,"MetroFanLab")
	var divider := glass_partition(Vector3(-3.5,0,-7.1),7.8,true)
	divider.name = "MainLabDivider"
	glass_partition(Vector3(-3.5,0,6.1),9.8,true)
	box(Vector3(-3.5,3.14,-1),Vector3(.12,.32,4.4),cream,true)
	# The blinds are intentional opaque cover, not a doorway. Mark the existing
	# central opening from the lab side instead of exposing NPCs through them.
	mounted_sign("BullpenAisleIdentity","BULLPEN / EAST DESKS","",Vector3(-3.582,3.14,-1),Vector2(3.05,.27),-PI/2)
	# The overhead label alone falls outside a level or portrait camera. An
	# eye-height directional sign beside the closed glass actually identifies
	# the nearby opening and east desks; it never replaces opaque blinds.
	var route_base:=box(Vector3(-3.70,.022,1.98),Vector3(.26,.044,.22),dark)
	route_base.name="BullpenWayfindingBase"
	var route_post:=box(Vector3(-3.70,.818,1.98),Vector3(.05,1.548,.05),dark)
	route_post.name="BullpenWayfindingPost"
	mounted_sign("BullpenAisleEyeLevel","BULLPEN","LEFT OPENING\nDEBRA / EAST DESKS",Vector3(-3.7475,1.56,1.98),Vector2(1.24,.68),-PI/2)
	mounted_sign("ForensicsLabel","FORENSICS / RECORDS","",Vector3(-3.41,2.35,2.6),Vector2(2.6,.32),PI/2)
	# Office fronts: dark glazing and real door gaps, not opaque slabs.
	for x in [0,4.5,9]:
		glass_partition(Vector3(x,0,-8.2),3.25,false,true)
		var title: String="MATTHEWS / COMMAND" if x==0 else "LUNDY / FEDERAL REVIEW" if x==4.5 else "CASE COORDINATION"
		mounted_sign("OfficeLabel"+str(int(x)),title,"",Vector3(x,2.45,-8.11),Vector2(2.8,.32))
	# Finish the existing suite, retaining its two open circulation doorways.
	for x in [-1.7,2.875,7.375]:box(Vector3(x,1.65,-9.6),Vector3(.12,3.3,2.8),cream,true)
	box(Vector3(5.6,3.14,-8.2),Vector3(14.5,.32,.14),cream,true)
	for door_x in [2.25,6.75]:
		for edge in [-.59,.59]:box(Vector3(door_x+edge,1.37,-8.2),Vector3(.07,2.74,.15),dark,true)
		box(Vector3(door_x,3.0,-8.2),Vector3(1.25,.6,.15),cream,true)
	for x in [0,4.5,9]:
		desk(Vector3(x,0,-10.35),"COMMAND APPROVALS" if x==0 else "FEDERAL LIAISON" if x==4.5 else "CASE ROUTING",false)
		if x == 0: chair(Vector3(0,0,-9.41),false,PI,"matthews")
		else: chair(Vector3(x+1.15,0,-9.35),false,-PI/2)
	room_board("CommandBoard","COMMAND / OVERSIGHT","Shift reports for review\nTransfer approvals\nBook interviews at reception",Vector3(0,1.95,-10.88))
	room_board("FederalBoard","FEDERAL / LIAISON","Witness interview requests\nRetain signed receipt copies\nInteragency follow-up",Vector3(4.5,1.95,-10.88))
	room_board("RoutingBoard","CASE / COORDINATION","Pending laboratory routing\nSeal and receipt checks\nFollow-up dates to confirm",Vector3(9,1.95,-10.88))
	for x in [0,4.5,9]:
		for z in [-4.3,3.0]:desk(Vector3(x,0,z),"BATISTA" if x==0 and z==-4.3 else "HOMICIDE")
	# Low acoustic workstation dividers. Unsupported floating returns were removed.
	var divider_fabric:=Surfaces.surface("linen",Color("667c76"))
	for x in [2.1,6.6]:
		for z in [-4.3,3.0]:
			var divider_panel := box(Vector3(x,.6,z),Vector3(.12,1.2,2.1),divider_fabric,true)
			divider_panel.name = "WorkstationDivider_"+str(x).replace(".","_")+"_"+str(int(z))
			box(Vector3(x,1.205,z),Vector3(.13,.025,2.12),dark)
			box(Vector3(x,.055,z),Vector3(.132,.11,2.1),dark)
			for edge in [-1.035,1.035]:box(Vector3(x,.62,z+edge),Vector3(.132,1.12,.028),dark)
	var reception := box(Vector3(-.2,.6,8.7),Vector3(5.4,1.2,.85),Surfaces.surface("oak",Color("b78f58")),true)
	reception.name = "Reception"
	box(Vector3(-.2,1.23,8.7),Vector3(5.6,.09,1),dark,true)
	# Recessed timber panels, toe-kick and cap make the front feel like fitted furniture.
	var fascia:=box(Vector3(-.2,.61,9.137),Vector3(5.22,.96,.018),Surfaces.surface("oak",Color("ccaa78")))
	fascia.name="ReceptionWoodFascia"
	var joinery:=material(Color("79684d"))
	for x in [-2.72,-1.51,1.11,2.32]:box(Vector3(x,.61,9.152),Vector3(.024,.96,.022),joinery)
	box(Vector3(-.2,.08,9.145),Vector3(5.22,.13,.028),dark)
	mounted_sign("ReceptionIdentity","MIAMI METRO / HOMICIDE","",Vector3(-.2,.78,9.16),Vector2(3.0,.34))
	_shift_exchange()
	# Blue lab benches and yellow rear cabinetry, inferred from the photo set.
	var blue := Surfaces.surface("enamel",Color("39869c"))
	var blue_frame:=Surfaces.surface("enamel",Color("24586a"))
	var yellow := Surfaces.surface("enamel",Color("c9ae58"))
	var yellow_frame:=Surfaces.surface("enamel",Color("938043"))
	var counter_finish:=Surfaces.surface("enamel",Color("d1d7ce"))
	var backsplash_finish:=Surfaces.surface("enamel",Color("b9c6c0"))
	var handle_finish:=material(Color("43555a"));handle_finish.metallic=.35;handle_finish.roughness=.48
	var bench := box(Vector3(-12.15,.46,-1),Vector3(1.35,.92,13),blue_frame,true)
	bench.name = "LabBenchWest"
	var worktop:=box(Vector3(-12.15,.96,-1),Vector3(1.45,.08,13.15),counter_finish,true)
	worktop.name="LabWestWorktop"
	# The original 13m solid stays intact. Ten evenly fitted bays are visual
	# fronts only, using existing materials and the same cabinet envelope.
	var kick:=box(Vector3(-11.458,.075,-1),Vector3(.026,.15,12.96),dark)
	kick.name="LabWestToeKick"
	box(Vector3(-11.427,.936,-1),Vector3(.014,.027,13.12),blue_frame)
	for bay in range(10):
		var z: float=-6.85+bay*1.3
		var drawer:=box(Vector3(-11.458,.765,z),Vector3(.028,.25,1.265),blue)
		drawer.name="LabWestDrawer_"+str(bay)
		drawer.add_to_group("lab_west_front")
		lab_cabinet_pull(Vector3(-11.425,.765,z),.29,Vector3.RIGHT,false,handle_finish)
		for side in [-1,1]:
			var door:=box(Vector3(-11.458,.395,z+side*.325),Vector3(.028,.46,.615),blue)
			door.name="LabWestDoor_"+str(bay)+"_"+str(side)
			door.add_to_group("lab_west_front")
			lab_cabinet_pull(Vector3(-11.425,.535,z+side*.11),.12,Vector3.RIGHT,true,handle_finish)
	# Wall-mounted finish joins the counter's rear edge, not the walking aisle.
	var backsplash:=box(Vector3(-12.891,1.22,-1),Vector3(.04,.44,13.12),backsplash_finish)
	backsplash.name="LabWestBacksplash"
	box(Vector3(-12.867,1.45,-1),Vector3(.033,.035,13.12),handle_finish)
	for z in [-6,-3,0,3]:
		var stool := imported("res://assets/props/reviewed/metal_stool_01/metal_stool_01_1k.gltf",Vector3(-10.8,0,z),0,.68)
		prop_collision(stool)
	for x in [-11,-9,-7,-5]:
		box(Vector3(x,.46,-10),Vector3(1.8,.92,1.2),yellow_frame,true)
		box(Vector3(x,.96,-10),Vector3(1.9,.08,1.3),counter_finish,true)
		box(Vector3(x,.075,-9.384),Vector3(1.76,.15,.025),dark)
		var drawer:=box(Vector3(x,.765,-9.384),Vector3(1.74,.25,.028),yellow)
		drawer.add_to_group("lab_rear_front")
		lab_cabinet_pull(Vector3(x,.765,-9.354),.32,Vector3.BACK,false,handle_finish)
		for side in [-1,1]:
			var door:=box(Vector3(x+side*.445,.395,-9.384),Vector3(.85,.46,.028),yellow)
			door.add_to_group("lab_rear_front")
			lab_cabinet_pull(Vector3(x+side*.15,.535,-9.354),.12,Vector3.BACK,true,handle_finish)
		box(Vector3(x,.936,-9.347),Vector3(1.87,.027,.014),yellow_frame)
		var titles := ["CUSTODY","LAB SAFETY","INSTRUMENTS","STORAGE"]
		var content := ["Signed intake\nSeal check","Clean bench\nSeparate samples","Calibration log\nService requests","Return originals\nLabel duplicates"]
		var index:=int((x+11)/2)
		var notice := mounted_sign("LabNotice"+str(index),titles[index],content[index],Vector3(x,2.0,-10.88),Vector2(1.65,.95))
		notice.add_to_group("lab_notice")
	box(Vector3(-8,1.22,-10.891),Vector3(7.9,.44,.04),backsplash_finish)
	box(Vector3(-8,1.45,-10.867),Vector3(7.9,.035,.033),handle_finish)
	# Two reference binders occupy existing storage counters, away from case surfaces.
	for x in [-10.55,-5.42]:furnishing("books",Vector3(x,1.0,-10.28),.43)
	# Generic non-interactive equipment, fitted only to free rear counter
	# surfaces. The lab's case folders and working optical bench stay clear.
	metro_equipment("officePrinter",Vector3(-9,1.0,-10.04),.46)
	metro_equipment("officeNotepads",Vector3(-7,1.0,-9.91),.40)
	desk(Vector3(-8,0,3),"DEXTER MORGAN")
	desk(Vector3(-8,0,-6),"VINCE MASUKA")
	var folder_finish:=material(Color("b79962"))
	box(Vector3(-8.5,.807,3.2),Vector3(.47,.012,.35),folder_finish)
	box(Vector3(-8.5,.825,3.2),Vector3(.445,.025,.327),paper)
	var folder_cover:=box(Vector3(-8.5,.844,3.2),Vector3(.47,.012,.35),folder_finish)
	folder_cover.name="CustodyFolderCover"
	box(Vector3(-8.61,.844,3.018),Vector3(.16,.012,.045),folder_finish)
	box(Vector3(-8.47,.851,3.13),Vector3(.21,.002,.063),paper)
	evidence_cover_label("file","CUSTODY",Vector3(-8.47,.854,3.13))
	interact("file","Read chain-of-custody file",Vector3(-8.5,.85,3.2),Vector3(.5,.12,.4))
	labeled_evidence_paper("sample","INTAKE\nRECEIPT",Vector3(-7.35,.8,-5.8),Vector2(.40,.35))
	interact("sample","Examine dispatch and lab receipt",Vector3(-7.35,.87,-5.8),Vector3(.5,.28,.4))
	# A shared case table anchors the central space without closing either aisle.
	var shared_case:=furnishing("tableRound",Vector3(1.5,0,-1.1),1.2)
	shared_case.name="SharedCaseTable";shared_case.scale.y=.82/shared_case.get_meta("prop_size").y;prop_collision(shared_case)
	for i in range(3):box(Vector3(1.45+i*.025,.827+i*.006,-1.1),Vector3(.32,.006,.24),paper)
	actor("batista",Vector3(.3,0,-1.5))
	actor("masuka",Vector3(-6,0,-4))
	actor("debra",Vector3(6.5,0,1.2),-.35)
	actor("doakes",Vector3(9,0,-1),-PI/2)
	actor("matthews",Vector3(0,0,-9.5),PI,true)
	actor("quinn",Vector3(4.5,0,-1.5))
	actor("lundy",Vector3(4.5,0,-9.5))
	imported("res://assets/props/chemistry_set/chemistry_set_1k.gltf",Vector3(-12,1.0,-2),.85)
	var industrial := imported("res://assets/props/reviewed/industrial_microscope/industrial_microscope_1k.gltf",Vector3(-12,1.0,1),0,.65)
	industrial.rotation.y = PI/2
	industrial.add_to_group("lab_instrument")
	interact("lab_microscope","Use optical bench (optional)",Vector3(-12,1.3,1),Vector3(.7,.65,.65))
	interact("trace_packet","Examine sealed packet (optional)",Vector3(-12,1.18,-6),Vector3(.6,.45,.5))
	interact("lab_computer","Use laboratory computer",Vector3(-8,1.1,2.78),Vector3(.65,.6,.2))
	var microscope := imported("res://assets/props/reviewed/vintage_microscope/vintage_microscope_1k.gltf",Vector3(-12,1.0,-4.2),0,.48)
	microscope.rotation.y = 0
	microscope.add_to_group("lab_instrument")
	interact("lab_microscope","Use optical bench (optional)",Vector3(-12,1.2,-4.2),Vector3(.6,.5,.6))
	# Small interview room built into the southeastern end of the precinct.
	var room := box(Vector3(8.2,1.65,6.3),Vector3(5.4,3.3,.12),cream,true)
	room.name = "InterviewRoom"
	box(Vector3(5.55,1.65,8.6),Vector3(.12,3.3,4.7),cream,true)
	# The existing exterior wall at x=13 is the room boundary. The former inner
	# wall at x=12.5 created an inaccessible half-metre strip with no purpose.
	box(Vector3(9,.8,8.7),Vector3(2.2,.08,1.1),wood,true)
	interview_documents()
	for x in [8.2,9.8]:
		for z in [8.35,9.05]:box(Vector3(x,.4,z),Vector3(.06,.8,.06),dark)
	chair(Vector3(9,0,7.7),false,0)
	chair(Vector3(9,0,9.8))
	# Reception sits outside the interview room; move its counter to avoid overlap.
	box(Vector3(12.6,1.65,6.3),Vector3(.8,3.3,.12),cream,true)
	box(Vector3(11.55,3.0,6.3),Vector3(1.3,.6,.12),cream,true)
	for x in [10.9,12.14]:box(Vector3(x,1.35,6.3),Vector3(.1,2.7,.22),wood,true)
	box(Vector3(11.52,2.76,6.3),Vector3(1.34,.12,.22),wood,true)
	mounted_sign("InterviewIdentity","INTERVIEW / 01","",Vector3(8.2,2.65,6.21),Vector2(2.0,.32),PI)
	# Door and observation window are represented on the room's front-facing wall.
	var hinge := Node3D.new()
	hinge.name = "InterviewDoor"
	hinge.position = Vector3(10.96,0,6.42)
	add_child(hinge)
	var leaf := StaticBody3D.new()
	leaf.name = "Leaf"
	leaf.collision_layer = 19
	leaf.position = Vector3(.57,1.35,0)
	leaf.set_meta("interaction","interview_door")
	leaf.set_meta("label","Open / close interview door")
	hinge.add_child(leaf)
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = Vector3(1.11,2.64,.07)
	shape.shape = cube
	leaf.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = cube.size
	visual.mesh = mesh
	visual.material_override = wood
	leaf.add_child(visual)
	door_hardware(leaf,1.11)
	for z in [-.038,.038]:
		door_detail(leaf,Vector3(0,.4,z),Vector3(.64,.92,.012),dark,"VisionPanelFrame")
		door_detail(leaf,Vector3(0,.4,z*1.2),Vector3(.55,.82,.012),material(Color("78908c")),"FrostedVisionPanel")
	box(Vector3(7.7,1.9,6.21),Vector3(1.6,.85,.035),dark)
	box(Vector3(7.7,1.9,6.18),Vector3(1.4,.65,.02),material(Color("626f67")))
	# The reference interview room has a muted lower wall. These thin decorative
	# faces stay on the existing walls and stop at the door opening.
	var lower_wall:=material(Color("788981"))
	var wall_cap:=material(Color("586e66"))
	var panel:=box(Vector3(8.2,.54,6.369),Vector3(5.22,1.08,.018),lower_wall)
	panel.name="InterviewLowerWall"
	box(Vector3(8.2,1.1,6.379),Vector3(5.22,.04,.025),wall_cap)
	for x in [5.619,12.901]:
		box(Vector3(x,.54,8.65),Vector3(.018,1.08,4.38),lower_wall)
		box(Vector3(x,1.1,8.65),Vector3(.025,.04,4.38),wall_cap)
	box(Vector3(9.26,.54,10.901),Vector3(7.18,1.08,.018),lower_wall)
	box(Vector3(9.26,1.1,10.889),Vector3(7.18,.04,.025),wall_cap)
	box(Vector3(3.6,1.35,10.86),Vector3(1.25,2.7,.06),wood)
	for x in [2.91,4.29]:box(Vector3(x,1.4,10.8),Vector3(.08,2.8,.12),dark)
	box(Vector3(3.6,2.85,10.75),Vector3(1.45,.25,.08),dark)
	mounted_sign("ExitIdentity","EXIT / APARTMENT","",Vector3(3.6,2.85,10.69),Vector2(1.65,.3),PI)
	box(Vector3(4.07,1.25,10.74),Vector3(.1,.045,.1),cream)
	interact("go_home","Leave for Dexter's apartment",Vector3(3.6,1.3,10.8),Vector3(1.6,2.5,.12))

	# Existing work surfaces carry the new records; no new prop pack is needed.
	# Derive prompts from the same authored document titles as the notebook.
	var record_titles := {}
	for source_path in ["res://data/case.json","res://data/wetland.json"]:
		var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(source_path))
		for id in definition.documents:record_titles[id]=definition.documents[id].title
	var cover_titles:Dictionary={"lab":"ANALYSIS\nREPORT","field_lead":"FIELD\nORIGIN","transfer":"COLD STORAGE\nTRANSFER","access":"ACCESS\nLOG","duty":"DUTY\nSHEET"}
	for record in [["lab",Vector3(-11.8,1.02,-.5)],["field_lead",Vector3(-11.8,1.02,-2.2)],["transfer",Vector3(-.6,.82,3.0)],["access",Vector3(3.9,.82,3.0)],["duty",Vector3(8.4,.82,3.0)]]:
		# Keep the interaction's existing reach/position while seating its
		# physical, titled folder flush with the actual desk or bench.
		var surface:Vector3=record[1]-Vector3(0,.02,0)
		labeled_evidence_paper(record[0],cover_titles[record[0]],surface,Vector2(.35,.27),PI/2 if record[0] in ["lab","field_lead"] else 0.0)
		interact(record[0],"Read "+str(record_titles[record[0]]).to_lower(),record[1]+Vector3(0,.08,0),Vector3(.42,.18,.34))
		# These two formerly flat papers are easy to miss at normal standing
		# pitch. Add a readable upright physical face to the same record body.
		if record[0]=="transfer":
			evidence_upright_holder(get_child(get_child_count()-1) as StaticBody3D,Vector3(-.6,.8,2.79),"COLD STORAGE\nTRANSFER",.43,.49,0.0)
		elif record[0]=="field_lead":
			evidence_upright_holder(get_child(get_child_count()-1) as StaticBody3D,Vector3(-11.51,1.0,-2.2),"FIELD ORIGIN\nSUPPLEMENT",.42,.42,PI/2)
	mounted_sign("FieldTravelIdentity","FIELD TRAVEL","MILE NINE",Vector3(4.95,1.35,10.85),Vector2(.95,.7),PI)
	interact("wetland_travel","Review Mile Nine travel",Vector3(5.2,1.3,10.6),Vector3(.9,.8,.2))
	# Storage stays at the perimeter, clear of authored work points and evidence.
	for z in [-4.6,-2.8]:
		var storage:=furnishing("bookcaseOpen",Vector3(12.35,0,z),1.05,PI/2)
		prop_collision(storage)
		_shelve_binders(storage,12.30,z,.55,PI/2)
	room_board("ShiftBoard","HOMICIDE / SHIFT","Statements to follow up\nCompare notes at shared desks\nPrivate interviews: room 01",Vector3(12.88,2.0,.8),-PI/2)
	for x in [0,4.5,9]:
		var files:=furnishing("cabinetTelevisionDoors",Vector3(x,0,-5.45),1.6)
		files.name="CaseFileCredenza"+str(int(x));files.scale.y=.85/files.get_meta("prop_size").y
		prop_collision(files)
		furnishing("books",Vector3(x+.4,.85,-5.45),.4)
		if x<9:metro_equipment("officeNotepads",Vector3(x-.42,.85,-5.45),.40)
	for x in [-9.4,-7.8]:
		var records:=furnishing("bookcaseOpen",Vector3(x,0,10.35),1.05)
		records.scale.y=2.1/records.get_meta("prop_size").y;prop_collision(records)
		_shelve_binders(records,x,10.35,.45,0.0)
	mounted_sign("RecordsIdentity","RECORDS / ROUTING","",Vector3(-8.6,2.7,10.88),Vector2(3.4,.32),PI)
	wall_clock(Vector3(12.86,2.5,-6.4),-PI/2)
	mounted_sign("LabSafety","LABORATORY PRACTICE","Seal specimens before transfer\nRecord analyst and collection time",Vector3(-12.87,2.55,5.7),Vector2(1.8,.8),PI/2)
	mounted_sign("InterviewProcedure","INTERVIEW RECORD","Log entry and exit times\nConfirm recording and witness",Vector3(8.8,2.1,10.88),Vector2(1.6,.8),PI)
	# Real lamp models and small labelled specimens dress the existing lab bench.
	for z in [-3.5,1.65]:
		furnishing("lampRoundTable",Vector3(-12.35,1.0,z),.3)
	# The lab already has a ceiling pool. Share one of its two fills with
	# the closed interview room, preserving the total number of lights.
	room_fill(Vector3(-12.1,1.5,-3.5),Color("e8eee9"),.24,2.6,false)
	room_fill(Vector3(9,2.94,8.7),Color("e8e4d8"),.39,4.8,false)
	box(Vector3(-12,1.015,-6),Vector3(.48,.03,.32),dark)
	var glass_sample:=material(Color("95b9ae"))
	for x in range(4):
		for z in range(2):
			cylinder(Vector3(-12.16+x*.105,1.1,-6.07+z*.14),.027,.14,glass_sample)
			cylinder(Vector3(-12.16+x*.105,1.18,-6.07+z*.14),.031,.025,blue)
	for z in [-5.4,-2.7,.1,2.8]:
		box(Vector3(-12.68,2.15,z),Vector3(.44,.7,1.8),blue_frame,true)
		for side in [-1,1]:
			var upper_door:=box(Vector3(-12.444,2.15,z+side*.445),Vector3(.028,.65,.85),blue)
			upper_door.add_to_group("lab_upper_front")
			lab_cabinet_pull(Vector3(-12.411,2.04,z+side*.15),.16,Vector3.RIGHT,true,handle_finish)
		for y in [1.81,2.49]:box(Vector3(-12.442,y,z),Vector3(.03,.026,1.77),blue_frame)
		lab_task_strip(Vector3(-12.65,1.774,z),1.45)
	_metro_crest()
	_interview_acoustic_panel()
	# A dark skirting rail grounds walls without adding obstacles.
	for x in [-12.85,12.85]:box(Vector3(x,.065,0),Vector3(.04,.13,21.7),dark)
	# Add only supported, non-interactive local tabletop scenery.
	preload("res://scripts/metro_dressing.gd").new().build(self)
	finish_interior_books()
	batch_static_boxes()
	batch_static_props()

# Optional packs do not change the actual Metro, only its decorative
# static furnishing meshes. The inherited helper preserves the Low batches.
func set_high_detail(enabled: bool, pack: Node) -> bool:
	return set_room_high_detail(enabled,pack,["bookcaseOpen","books","lampRoundTable","officePrinter","officeNotepads"])

func metro_equipment(id: String, pos: Vector3, width: float) -> void:
	var prop:=imported("res://assets/props/office_equipment/"+id+".glb",pos,width)
	prop.name=id
	prop.add_to_group("metro_office_equipment")
	prop.set_meta("room_high_shadow_off",true)
	# Existing fixtures generate the room shadows; small desktop equipment
	# casts no extra shadow-pass geometry on the default Low profile.
	for visual in prop.find_children("*","MeshInstance3D",true,false):
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func interview_documents() -> void:
	# Presentation-only paper on the existing table. Keeping this small group
	# separate from static batches lets the authored interview beat show it.
	var documents:=Node3D.new()
	documents.name="InterviewDocuments"
	add_child(documents)
	var kit=preload("res://scripts/scenic_geometry.gd")
	kit.place(documents,"Envelope",kit.boxes([[Vector3(.34,.014,.23),Vector3(9.38,.847,8.58)]]),material(Color("bba87c")),Vector3.ZERO)
	kit.place(documents,"EnvelopeLabel",kit.boxes([
		[Vector3(.16,.001,.07),Vector3(9.39,.8545,8.60)],
		[Vector3(.31,.001,.008),Vector3(9.38,.8545,8.49)]
	]),material(Color("eee7d4")),Vector3.ZERO)
	kit.place(documents,"ReviewCopies",kit.boxes([
		[Vector3(.30,.006,.23),Vector3(8.74,.843,8.69)],
		[Vector3(.30,.006,.23),Vector3(8.68,.849,8.72)],
	]),paper,Vector3.ZERO)
	set_interview_documents(false,0)

func set_interview_documents(present: bool, beat: int) -> void:
	var documents:=get_node_or_null("InterviewDocuments") as Node3D
	if documents==null:return
	documents.visible=present
	documents.get_node("ReviewCopies").visible=present and beat>=1

# Short cover titles identify otherwise identical document props. The original
# interactions own their collider and evidence; the titles are visual only.
func evidence_cover_label(id: String, title: String, pos: Vector3, yaw: float = 0.0) -> Label3D:
	var label:=Label3D.new()
	label.name="EvidenceCover_"+id
	label.text=title
	label.position=pos
	label.rotation=Vector3(-PI/2,yaw,0)
	label.font_size=26
	label.pixel_size=.0012
	label.modulate=Color("263a3a")
	label.outline_size=0
	label.shaded=false
	label.no_depth_test=false
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end=5.0
	label.add_to_group("interaction_document_cover")
	add_child(label)
	return label

func labeled_evidence_paper(id: String, title: String, surface: Vector3, extent: Vector2, yaw: float = 0.0) -> void:
	var backing:=box(surface+Vector3.UP*.006,Vector3(extent.x,.012,extent.y),material(Color("a4b3a3")))
	backing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var face:=box(surface+Vector3.UP*.015,Vector3(extent.x-.03,.006,extent.y-.03),paper)
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	evidence_cover_label(id,title,surface+Vector3.UP*.020,yaw)

# A small desk clipboard holder identifies the real physical record. Its
# additional shape matches the visible face, remains on the original
# interaction-only body, and retains the same reach/occlusion/ID contract.
func evidence_upright_holder(target:StaticBody3D, surface:Vector3, title:String, width:float, height:float, yaw:float)->void:
	var holder:=Node3D.new()
	holder.name="EvidenceHolder_"+str(target.get_meta("interaction"))
	holder.position=surface
	holder.rotation.y=yaw
	add_child(holder)
	var base:=door_detail(holder,Vector3(0,.012,0),Vector3(width+.025,.024,.12),dark,"HolderBase")
	base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var center:=Vector3(0,.024+height*.5,0)
	var board:=door_detail(holder,center,Vector3(width,height,.025),dark,"HolderBoard")
	board.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var face:=door_detail(holder,center+Vector3(0,0,.016),Vector3(width-.024,height-.024,.006),paper,"HolderPaper")
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label:=Label3D.new()
	label.name="HolderTitle"
	label.text=title
	label.font_size=32;label.pixel_size=.0017
	label.modulate=Color("263a3a");label.outline_size=0;label.shaded=false
	label.position=center+Vector3(0,0,.022)
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end=5.0
	holder.add_child(label)
	var hit:=CollisionShape3D.new()
	hit.name="VisibleDocumentHolder"
	var shape:=BoxShape3D.new();shape.size=Vector3(width,height,.048);hit.shape=shape
	hit.position=target.to_local(holder.to_global(center))
	hit.rotation.y=yaw
	target.add_child(hit)

func set_lab_record_label(title: String) -> void:
	var label:=get_node_or_null("EvidenceCover_lab") as Label3D
	if label!=null and label.text!=title:label.text=title

# The outside band, narrow inlay and lighter bullpen are cut from one slab.
# Coplanar faces share edges instead of covering each other. Only the original
# full-width slab is solid; a player never steps onto a decorative ledge.
func _build_flush_precinct_floor() -> void:
	var exterior:=Surfaces.surface("terrazzo",Color("adaea7"))
	var inside:=Surfaces.surface("terrazzo",Color("d9d5c8"))
	var border:=material(Color("969c94"))
	var slab:=box(Vector3(0,-.1,0),Vector3(26,.2,22),exterior,true)
	slab.name="PrecinctFloorSolid"
	slab.visible=false
	var mesh:=ArrayMesh.new()
	var x0:=-3.63;var x1:=-3.37;var x2:=11.37;var x3:=11.63
	var z0:=-7.78;var z1:=-7.52;var z2:=7.52;var z3:=7.78
	# Each Vector4 is xmin, zmin, xmax, zmax; triangle winding faces up.
	var finishes: Array[Material]=[exterior,border,inside]
	var patches: Array=[
		[Vector4(-13,-11,13,z0),Vector4(-13,z3,13,11),Vector4(-13,z0,x0,z3),Vector4(x3,z0,13,z3)],
		[Vector4(x0,z0,x3,z1),Vector4(x0,z2,x3,z3),Vector4(x0,z1,x1,z2),Vector4(x2,z1,x3,z2)],
		[Vector4(x1,z1,x2,z2)]
	]
	for n in patches.size():
		var face:=SurfaceTool.new();face.begin(Mesh.PRIMITIVE_TRIANGLES)
		face.set_material(finishes[n])
		for rect: Vector4 in patches[n]:
			var a:=Vector3(rect.x,0,rect.y);var b:=Vector3(rect.z,0,rect.y)
			var c:=Vector3(rect.z,0,rect.w);var d:=Vector3(rect.x,0,rect.w)
			for corner in [a,b,c,a,c,d]:
				face.set_normal(Vector3.UP);face.add_vertex(corner)
		face.commit(mesh)
	var finish:=MeshInstance3D.new()
	finish.name="FlushTerrazzoInlay";finish.mesh=mesh
	add_child(finish)

# The approved bookcaseOpen mesh has horizontal shelf tops at 0.13, 0.37
# and 0.61 in its original 0.88-high asset. Anchor bottom-pivoted binders
# to the modeled surfaces after each cabinet's individual scale is set.
func _shelve_binders(unit: Node3D, x: float, z: float, width: float, yaw: float) -> void:
	var source_height:float=unit.get_meta("prop_size").y*unit.scale.y/.88
	for level: float in [.13,.37,.61]:
		var books:=furnishing("books",Vector3(x,unit.position.y+level*source_height,z),width,yaw)
		books.add_to_group("shelved_binders")
		books.name="DepartmentBinders"

# Color and intensity tuning applies only to the precinct. Retain the
# inherited rig's shadow settings and four ceiling-linked local pools.
func _tune_metro_lighting() -> void:
	for light in get_children():
		if light is WorldEnvironment:
			light.environment.ambient_light_color=Color("e5e1d9")
			light.environment.ambient_light_energy=.36
		elif light is DirectionalLight3D:
			light.light_color=Color("f1eddf")
			light.light_energy=.44
		elif light is OmniLight3D:
			if light.position.x < -8:
				light.light_color=Color("e8f1f6")
			elif light.position.z < -8:
				light.light_color=Color("f3eee0")
			elif light.position.x > 6:
				light.light_color=Color("f5f0df")
				light.light_energy=.54
			else:
				light.light_color=Color("f4e9d3")

# The room was missing a visible overhead practical. Reuse the established
# printed reflector mesh and finish from the bullpen rather than adding a
# second texture or introducing an extra dynamic shadow map.
func _interview_practical() -> void:
	var panel:=get_node_or_null("TrofferLenses") as MultiMeshInstance3D
	if panel==null:return
	var casing:=box(Vector3(9,3.20,8.7),Vector3(1.9,.07,.8),material(Color("9ba7a2")))
	casing.name="InterviewTrofferHousing"
	var lens:=MeshInstance3D.new()
	lens.name="InterviewTrofferLens"
	lens.mesh=panel.multimesh.mesh
	lens.material_override=panel.material_override
	lens.position=Vector3(9,3.161,8.7)
	lens.rotation.x=PI*.5
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)

# Formed-steel pockets are open at the top; the shallow finger cutout in the
# lip exposes the paper behind it. The same mesh serves the entire rack.
func _shift_pocket_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: Array[Vector2]=[
		Vector2(-.25,.24),Vector2(-.085,.24),Vector2(-.056,.203),
		Vector2(-.034,.19),Vector2(.034,.19),Vector2(.056,.203),
		Vector2(.085,.24),Vector2(.25,.24)]
	var outline:=PackedVector3Array()
	for pt in profile:
		outline.append(Vector3(pt.x,pt.y,-.027-.44*pt.y))
	for i in range(outline.size()-1):
		var a:=outline[i]
		var b:=outline[i+1]
		var low_a:=Vector3(a.x,0,-.027)
		var low_b:=Vector3(b.x,0,-.027)
		# Continuous lip and a folded edge; no translucent materials or decals.
		_shift_quad(st,low_a,low_b,b,a)
		_shift_quad(st,a,b,b+Vector3.BACK*.009,a+Vector3.BACK*.009)
	for side in [-1,1]:
		var x:float=.25*side
		var cheek:=[Vector3(x,0,-.027),Vector3(x,.24,-.1326),Vector3(x,.24,0),Vector3(x,0,0)]
		if side>0:cheek.reverse()
		_shift_quad(st,cheek[0],cheek[1],cheek[2],cheek[3])
	return st.commit()

func _shift_quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	# Godot uses clockwise winding for front faces.
	var normal:=(c-a).cross(b-a).normalized()
	for point in [a,b,c,a,c,d]:
		st.set_normal(normal)
		st.add_vertex(point)

func _shift_exchange() -> void:
	# South wall behind reception, well above the counter and clear of the exit.
	var board:=box(Vector3(-.2,1.97,10.884),Vector3(2.04,1.23,.048),dark)
	board.name="ShiftExchangeBack"
	box(Vector3(-.2,1.97,10.85),Vector3(1.99,1.18,.028),Surfaces.surface("oak",Color("ac9069")))
	mounted_sign("ShiftExchangeTitle","SHIFT HANDOFF","",Vector3(-.2,2.455,10.818),Vector2(1.86,.17),PI)
	var rack:=MultiMeshInstance3D.new()
	rack.name="ShiftExchangePockets"
	rack.position=Vector3(-.2,1.425,10.831)
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=_shift_pocket_mesh()
	instances.instance_count=6
	rack.multimesh=instances
	var enamel:=material(Color("597978"))
	enamel.metallic=.22
	enamel.roughness=.42
	enamel.cull_mode=BaseMaterial3D.CULL_DISABLED
	rack.material_override=enamel
	add_child(rack)
	var folder:=material(Color("cfac72"))
	for slot in range(6):
		var offset:=Vector3((slot%3-1)*.63,floori(slot/3.0)*.47,0)
		instances.set_instance_transform(slot,Transform3D(Basis.IDENTITY,offset))
		# Leave one pocket empty so its construction reads at a glance. On
		# the others the tab and two contrasting stocks sit inside the lip.
		if slot==4:continue
		var origin:=rack.position+offset
		var h:float=.30+(slot%3)*.017
		var tab_x:float=-.14 if slot%2==0 else .14
		box(origin+Vector3(0,h*.5,-.043),Vector3(.435,h,.012),folder)
		box(origin+Vector3(tab_x,h+.013,-.043),Vector3(.12,.028,.012),folder)
		box(origin+Vector3(.008,.151,-.052),Vector3(.407,.27,.007),paper)

# A raised, original shield identifies the department from across the
# bullpen. Local relief layers use solid silhouettes, not a flat web image.
# Shape coordinates are counterclockwise on the local XY plane.
func _crest_shape(st:SurfaceTool,points:PackedVector2Array,depth:float,bevel:float=0.0) -> void:
	var center:=Vector2.ZERO
	for pt in points:center+=pt
	center/=points.size()
	var loop:=PackedVector3Array()
	for pt in points:
		var tip:=pt.lerp(center,bevel)
		loop.append(Vector3(tip.x,tip.y,depth))
	for i in range(points.size()):
		var j:=(i+1)%points.size()
		# Culling is disabled for the small relief; clockwise winding still
		# gives the right normal in the front-facing shading direction.
		st.set_normal(Vector3.BACK)
		for v in [Vector3(center.x,center.y,depth),loop[j],loop[i]]:
			st.add_vertex(v)
		if bevel>0:
			var a:=Vector3(points[i].x,points[i].y,0)
			var b:=Vector3(points[j].x,points[j].y,0)
			_shift_quad(st,a,loop[i],loop[j],b)

func _crest_mesh(holder:Node3D,id:String,st:SurfaceTool,finish:Material) -> void:
	var mesh_node:=MeshInstance3D.new()
	mesh_node.name=id
	mesh_node.mesh=st.commit()
	mesh_node.material_override=finish
	holder.add_child(mesh_node)

func _metro_crest() -> void:
	var holder:=Node3D.new()
	holder.name="MetroDivisionCrest"
	holder.position=Vector3(12.885,2.10,4.12)
	holder.rotation.y=-PI/2
	add_child(holder)
	var outline:=PackedVector2Array([Vector2(0,-.64),Vector2(.39,-.43),Vector2(.60,-.14),Vector2(.65,.46),Vector2(.32,.51),Vector2(0,.67),Vector2(-.32,.51),Vector2(-.65,.46),Vector2(-.60,-.14),Vector2(-.39,-.43)])
	var bronze:=material(Color("b69a61"))
	bronze.metallic=.38
	bronze.roughness=.5
	bronze.cull_mode=BaseMaterial3D.CULL_DISABLED
	var metal_st:=SurfaceTool.new();metal_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_crest_shape(metal_st,outline,.038,.025)
	_crest_mesh(holder,"BeveledRim",metal_st,bronze)
	var blue_finish:=material(Color("304c58"))
	blue_finish.metallic=.08
	blue_finish.roughness=.51
	blue_finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	var enamel_st:=SurfaceTool.new();enamel_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset:=PackedVector2Array()
	for pt in outline:inset.append(pt*.86)
	_crest_shape(enamel_st,inset,.042)
	_crest_mesh(holder,"EnamelInset",enamel_st,blue_finish)
	# Stylized sun, palm and waterfront use an original geometric motif.
	# The sun and fronds are all joined into one relief mesh.
	var motif:=SurfaceTool.new();motif.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sun:=PackedVector2Array()
	for i in range(20):
		var angle:=TAU*i/20.0
		sun.append(Vector2(.17,.15)+Vector2(cos(angle),sin(angle))*.124)
	_crest_shape(motif,sun,.052)
	# Tapered trunk leans to the right.
	_crest_shape(motif,PackedVector2Array([Vector2(-.14,-.33),Vector2(-.075,-.33),Vector2(.014,.32),Vector2(-.026,.34)]),.052)
	for direction in [-1,1]:
		_crest_shape(motif,PackedVector2Array([Vector2(-.012,.30),Vector2(direction*.20,.38),Vector2(direction*.34,.26),Vector2(direction*.18,.30)]),.052)
		_crest_shape(motif,PackedVector2Array([Vector2(-.012,.30),Vector2(direction*.115,.42),Vector2(direction*.19,.44),Vector2(direction*.093,.34)]),.052)
		_crest_shape(motif,PackedVector2Array([Vector2(-.012,.30),Vector2(direction*.11,.27),Vector2(direction*.215,.12),Vector2(direction*.105,.18)]),.052)
	for row in range(2):
		var y:float=-.36-row*.067
		var span:float=.34-row*.1
		_crest_shape(motif,PackedVector2Array([Vector2(-span,y),Vector2(span,y),Vector2(span-.04,y+.027),Vector2(-span+.04,y+.027)]),.052)
	_crest_mesh(holder,"PalmAndWaterfront",motif,bronze)
	mounted_sign("MetroDivisionCrestCaption","MIAMI METRO","HOMICIDE DIVISION",Vector3(12.821,1.18,4.12),Vector2(1.75,.42),-PI/2)

func _interview_acoustic_panel() -> void:
	# Wall mounted on the interior of the opaque sidewall, clear of the
	# door, table and chairs. The seams and narrow end caps read as furniture.
	var frame:=box(Vector3(5.628,1.84,8.67),Vector3(.042,1.06,2.28),material(Color("555f59")))
	frame.name="InterviewAcousticFrame"
	var panel_finish:=Surfaces.surface("linen",Color("979a8b"))
	for column in range(3):
		var inset:=box(Vector3(5.655,1.84,7.934+column*.738),Vector3(.024,.96,.714),panel_finish)
		inset.name="InterviewAcousticPanel_"+str(column)
		inset.add_to_group("interview_acoustic_finish")
	for y in [1.34,2.34]:box(Vector3(5.659,y,8.67),Vector3(.023,.036,2.24),dark)
	for z in [7.549,9.791]:box(Vector3(5.659,1.84,z),Vector3(.023,1.02,.036),dark)

func toggle_interview() -> bool:
	var door := get_node("InterviewDoor")
	var target := 0.0 if door.rotation.y < -0.1 else -PI/2
	var leaf := door.get_node("Leaf")
	# Reject a swing into a person; do not trap the capsule by rotating through it.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = leaf.get_child(0).shape
	query.collision_mask = 13
	query.exclude = [leaf.get_rid()]
	for step in range(1,13):
		var hinge_transform := Transform3D(Basis(Vector3.UP,lerpf(door.rotation.y,target,step/12.0)),door.position)
		query.transform = global_transform * hinge_transform * leaf.transform
		if not get_world_3d().direct_space_state.intersect_shape(query).is_empty(): return false
	door.rotation.y = target
	return true
