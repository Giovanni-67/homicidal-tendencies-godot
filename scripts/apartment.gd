extends "res://scripts/room_kit.gd"
func _ready() -> void:
	lighting(true)
	var floor_mat := Surfaces.surface("oak",Color("e2cda4"))
	box(Vector3(0,-.12,0),Vector3(18,.2,14),floor_mat,true)
	var wall := wall_finish()
	wall.albedo_color=Color("c3c0ab")
	for x in [-9,9]:box(Vector3(x,1.5,0),Vector3(.15,3,14),wall,true)
	box(Vector3(0,1.5,7),Vector3(18,3,.15),wall,true)
	# North windows are actual wall openings so the shutters cast sunlight.
	box(Vector3(0,.45,-7),Vector3(18,.9,.15),wall,true)
	box(Vector3(0,2.9,-7),Vector3(18,.2,.15),wall,true)
	for x in [-8.8,-4.5,0,4.5,8.8]:box(Vector3(x,1.8,-7),Vector3(.18,2.1,.16),cream,true)
	for window in [[-6.65,4.12],[-2.25,4.32],[2.25,4.32],[6.65,4.12]]:
		var x: float=window[0];var opening: float=window[1]
		box(Vector3(x,.94,-6.95),Vector3(opening+.2,.1,.24),paper)
		for i in range(15):
			box(Vector3(x,1.05+i*.115,-6.98),Vector3(opening-.02,.055,.08),paper)
		var glazing:=material(Color(.72,.8,.77,.08))
		glazing.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		glazing.cull_mode=BaseMaterial3D.CULL_DISABLED
		box(Vector3(x,1.85,-7.01),Vector3(opening+.05,1.9,.025),glazing,true).get_node("Solid").collision_layer=1
		box(Vector3(x,2.76,-6.96),Vector3(opening+.2,.12,.12),paper)
	for x in [-8.94,8.94]:box(Vector3(x,1.5,-6.97),Vector3(.2,3,.16),paper,true)
	box(Vector3(0,3.075,0),Vector3(18,.15,14),cream)
	fan(Vector3(-3,2.8,-1.8))
	# Signature white open divider; the unseen apartment layout is inferred.
	var shelf := box(Vector3(1.8,.2,.6),Vector3(5.4,.07,.52),paper)
	shelf.name = "WhiteShelfDivider"
	var shelf_collision := box(Vector3(1.8,1.2,.6),Vector3(5.4,2.4,.5),paper,true)
	shelf_collision.visible = false
	for y in [.65,1.1,1.55,2.0]:box(Vector3(1.8,y,.6),Vector3(5.4,.065,.52),paper)
	for x in [-.7,1.8,4.3]:
		var upright := box(Vector3(x,1.2,.6),Vector3(.1,2.5,.45),paper)
		upright.rotation.z = -.13
	for x in [-.3,.05,.4,.75,1.1,2.3,2.65,3,3.35]:
		box(Vector3(x,.89,.6),Vector3(.13,.4,.32),material(Color(.27+x*.03,.32,.25)))
	for x in [-.25,1.4,3.6]:cylinder(Vector3(x,2.2,.6),.1,.35,material(Color("809f9d")))
	# Warm lounge and furniture landmarks from the supplied photograph.
	var media:=furnishing("cabinetTelevisionDoors",Vector3(-8.35,0,-3),1.8,PI/2)
	media.name="LivingMediaCabinet";media.scale.y=.7/media.get_meta("prop_size").y;prop_collision(media)
	furnishing("televisionModern",Vector3(-8.35,.7,-3),1.1,PI/2)
	for i in range(2):
		notice_board(Vector3(-8.88,2.1,-4.6+i*1.4),"coastal_print_"+str(i+1),"Framed coastal print",Vector2(.8,.95),PI/2)
	box(Vector3(-4.0,-.005,-3.0),Vector3(5.5,.025,4.4),Surfaces.surface("linen",Color("d8c8a7")))
	var sofa:=furnishing("loungeSofaLong",Vector3(-5.5,0,-5.4),2.3)
	sofa.name="LivingSofa";sofa.scale.y=.88/sofa.get_meta("prop_size").y;prop_collision(sofa)
	var seat:=furnishing("loungeChair",Vector3(-2.7,0,-4.8),1.05)
	prop_collision(seat)
	var table:=furnishing("tableCoffee",Vector3(-3.7,0,-2.3),1.45)
	table.scale.y=.43/table.get_meta("prop_size").y
	prop_collision(table)
	furnishing("books",Vector3(-3.7,.43,-2.3),.34)
	furnishing("lampRoundFloor",Vector3(-1.6,0,-5.9),.55)
	task_light(Vector3(-1.6,1.5,-5.9),true)
	task_light(Vector3(-7.9,1.5,-3),true)
	# Entry writing desk and chrome visitor chair.
	box(Vector3(-5.5,.78,3),Vector3(2.2,.07,.85),wood,true)
	for x in [-6.4,-4.6]:box(Vector3(x,.39,3),Vector3(.045,.78,.65),dark)
	chair(Vector3(-5.5,0,4))
	box(Vector3(-5.5,.84,3.1),Vector3(.45,.04,.3),paper)
	interact("home_notes","Review personal case notes",Vector3(-5.5,.92,3.1),Vector3(.5,.18,.4))
	desktop_prop("office-phone",Vector3(-4.8,.82,3),.27)
	interact("home_phone","Check the telephone",Vector3(-4.8,.98,3),Vector3(.35,.25,.3))
	desktop_prop("monitor",Vector3(-6.2,.825,2.75),.5)
	desktop_prop("keyboard-detailed",Vector3(-6.2,.825,3.05),.35)
	# A small dining group gives the shelf's south side a purpose; the aisle at z=2 stays clear.
	var dining:=furnishing("tableRound",Vector3(1.5,0,4.75),1.4)
	dining.name="DiningTable";dining.scale.y=.75/dining.get_meta("prop_size").y;prop_collision(dining)
	for spec in [[Vector3(1.5,0,3.55),0.0],[Vector3(1.5,0,5.95),PI],[Vector3(.3,0,4.75),PI/2],[Vector3(2.7,0,4.75),-PI/2]]:
		var seat_dining:=furnishing("chairModernCushion",spec[0],.48,spec[1])
		seat_dining.scale.y=.85/seat_dining.get_meta("prop_size").y
		seat_dining.add_to_group("dining_chair");prop_collision(seat_dining)
	var work_storage:=furnishing("bookcaseOpen",Vector3(-3.4,0,6.5),1.0)
	work_storage.scale.y=2.05/work_storage.get_meta("prop_size").y;prop_collision(work_storage)
	# Separate compact kitchen and bedroom areas, with open walking connections.
	for item in [["kitchenSink",1.3,1.2],["kitchenCabinetDrawer",2.5,1.2],["kitchenStove",3.5,.8],["kitchenCabinetDrawer",4.5,1.2]]:
		var unit:=furnishing(item[0],Vector3(8.57,0,item[1]),item[2],-PI/2)
		var unit_size: Vector3=unit.get_meta("prop_size")
		# The sink's source bounds include its tap; align the .45m source worktop,
		# rather than flattening the tap to the same height as the other cabinets.
		var total_height: float=.94*(.49/.45) if item[0]=="kitchenSink" else .94
		unit.scale.y=total_height/unit_size.y
		unit.scale.z=.68/unit_size.z
		unit.set_meta("working_height",.94);unit.add_to_group("kitchen_base_unit")
		prop_collision(unit)
	furnishing("kitchenCoffeeMachine",Vector3(8.5,.95,2.5),.28,-PI/2)
	var refrigerator:=furnishing("kitchenFridge",Vector3(8.56,0,.25),.9,-PI/2)
	var fridge_size: Vector3=refrigerator.get_meta("prop_size")
	refrigerator.scale.y=1.95/fridge_size.y;refrigerator.scale.z=.7/fridge_size.z;prop_collision(refrigerator)
	for z in [1.3,2.5,4.5]:
		var upper:=furnishing("kitchenCabinetUpper",Vector3(8.74,1.7,z),1.2,-PI/2)
		var upper_size: Vector3=upper.get_meta("prop_size")
		upper.scale.y=.65/upper_size.y;upper.scale.z=.34/upper_size.z;prop_collision(upper)
	box(Vector3(8.9,1.22,2.9),Vector3(.025,.5,4.4),Surfaces.surface("enamel",Color("b8c5bb")))
	box(Vector3(4,1.5,-3.08),Vector3(.12,3,7.96),wall,true)
	box(Vector3(6,.25,-5),Vector3(2.4,.5,3),wood,true)
	box(Vector3(6,.55,-5),Vector3(2.3,.18,2.9),paper)
	for x in [5.4,6.6]:box(Vector3(x,.7,-6),Vector3(.85,.22,.6),cream)
	box(Vector3(-7,1.35,6.9),Vector3(1.25,2.7,.09),wood)
	interact("return_metro","Return to Miami Metro",Vector3(-7,1.4,6.8),Vector3(1.3,2.6,.1))

	actor("rita",Vector3(-1.6,0,-3.2),.3)
	# Keep all new detail on existing surfaces, out of preparation/travel routes.
	for x in [-.3,.45,2.7,3.4]:furnishing("books",Vector3(x,1.59,.6),.35)
	for x in [-8.88,8.88]:box(Vector3(x,.06,0),Vector3(.06,.12,13.8),paper)
	batch_static_boxes()
