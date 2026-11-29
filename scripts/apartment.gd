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
	for x in [-6.7,-2.2,2.2,6.7]:
		box(Vector3(x,.94,-6.95),Vector3(4.1,.1,.24),paper)
		for i in range(15):
			box(Vector3(x,1.05+i*.115,-6.98),Vector3(4,.055,.08),paper)
	box(Vector3(0,3.1,0),Vector3(18,.15,14),cream)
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
	box(Vector3(-6,.55,-3),Vector3(2.2,1.1,.6),wood,true)
	box(Vector3(-6,1.12,-3),Vector3(2.25,.06,.68),wood)
	cylinder(Vector3(-6,1.35,-3),.06,.4,dark)
	cylinder(Vector3(-6,1.68,-3),.28,.32,material(Color("f0dfaf"),true))
	for i in range(2):
		notice_board(Vector3(-7.2+i*1.4,2.1,-6.86),"coastal_print_"+str(i+1),"Framed coastal print",Vector2(.8,.95))
	box(Vector3(-3.5,-.005,-2.2),Vector3(4.5,.025,3.3),material(Color("c9bba1")))
	var seat:=furnishing("loungeChair",Vector3(-2.7,0,-4.8),1.05,PI)
	prop_collision(seat)
	var table:=furnishing("tableCoffee",Vector3(-3.7,0,-2.3),2.2)
	prop_collision(table)
	furnishing("books",Vector3(-3.7,table.get_meta("prop_size").y,-2.3),.34)
	furnishing("lampRoundFloor",Vector3(-1.6,0,-5.9),.55)
	task_light(Vector3(-1.6,1.5,-5.9),true)
	task_light(Vector3(-6,1.65,-3),true)
	# Entry writing desk and chrome visitor chair.
	box(Vector3(-5.5,.78,3),Vector3(2.2,.07,.85),wood,true)
	for x in [-6.4,-4.6]:box(Vector3(x,.39,3),Vector3(.045,.78,.65),dark)
	chair(Vector3(-5.5,0,4))
	box(Vector3(-5.5,.84,3.1),Vector3(.45,.04,.3),paper)
	interact("home_notes","Review personal case notes",Vector3(-5.5,.92,3.1),Vector3(.5,.18,.4))
	desktop_prop("office-phone",Vector3(-4.8,.82,3),.27)
	interact("home_phone","Check the telephone",Vector3(-4.8,.98,3),Vector3(.35,.25,.3))
	# Separate compact kitchen and bedroom areas, with open walking connections.
	for item in [["kitchenSink",2.5],["kitchenStove",4.5]]:
		var unit:=furnishing(item[0],Vector3(8,0,item[1]),1.45,-PI/2)
		var unit_size: Vector3=unit.get_meta("prop_size")
		unit.scale.y=.94/unit_size.y
		prop_collision(unit)
	furnishing("kitchenCoffeeMachine",Vector3(7.6,.95,2.95),.28,-PI/2)
	box(Vector3(7.1,1.1,5.8),Vector3(1.1,2.2,.8),paper,true)
	box(Vector3(4,1.5,-3),Vector3(.12,3,7.8),wall,true)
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
