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
	var glazing:=material(Color(.72,.8,.77,.08))
	glazing.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.cull_mode=BaseMaterial3D.CULL_DISABLED
	glazing.roughness=.24
	for window in [[-6.65,4.12],[-2.25,4.32],[2.25,4.32],[6.65,4.12]]:
		var x: float=window[0];var opening: float=window[1]
		box(Vector3(x,.94,-6.95),Vector3(opening+.2,.1,.24),paper)
		for i in range(15):
			var blade:=box(Vector3(x,1.05+i*.115,-6.92),Vector3(opening-.04,.025,.13),paper)
			blade.rotation.x=-.49
		# Paired shutter leaves sit in front of the glass. The stiles meet the
		# sill and header and mask the continuous blades where the leaves meet.
		for offset in [-opening*.5,0.0,opening*.5]:
			box(Vector3(x+offset,1.85,-6.92),Vector3(.075,1.78,.15),paper)
		for offset in [-opening*.25,opening*.25]:
			box(Vector3(x+offset,1.85,-6.855),Vector3(.023,1.64,.025),cream)
		var pane:=box(Vector3(x,1.85,-7.01),Vector3(opening+.05,1.9,.025),glazing,true)
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.get_node("Solid").collision_layer=1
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
	dress_divider()
	# Warm lounge and furniture landmarks from the supplied photograph.
	var media:=interior("modern_wooden_cabinet",Vector3(-8.35,0,-3),2.2,PI/2)
	media.name="LivingMediaCabinet";media.scale.y=.7/media.get_meta("prop_size").y;prop_collision(media)
	furnishing("televisionModern",Vector3(-8.35,.7,-3),1.1,PI/2)
	for i in range(2):
		notice_board(Vector3(-8.88,2.1,-4.6+i*1.4),"coastal_print_"+str(i+1),"Framed coastal print",Vector2(.8,.95),PI/2)
	# A stitched darker edge gives the rug shape without a second collision floor.
	var rug_edge:=box(Vector3(-4.0,-.005,-3.0),Vector3(5.5,.025,4.4),Surfaces.surface("linen",Color("a79b80")))
	rug_edge.name="LivingRugEdge"
	var rug_field:=box(Vector3(-4.0,.007,-3.0),Vector3(5.25,.008,4.15),Surfaces.surface("linen",Color("d8c8a7")))
	rug_field.name="LivingRugField"
	var sofa:=interior("sofa_02",Vector3(-5.2,0,-4.7),2.4)
	sofa.name="LivingSofa";prop_collision(sofa)
	var seat:=interior("modern_arm_chair_01",Vector3(-2.8,0,-4.3),.9,-.8)
	seat.name="loungeChair"
	prop_collision(seat)
	var table:=interior("modern_coffee_table_01",Vector3(-4.8,0,-2.9),0,PI/2,.43)
	table.name="tableCoffee"
	prop_collision(table)
	furnishing("books",Vector3(-4.8,.43,-2.9),.34)
	var side:=interior("side_table_01",Vector3(-7,0,-4.4),.6)
	prop_collision(side)
	var side_top:=top_of(side)
	furnishing("lampRoundTable",Vector3(-7.08,side_top,-4.45),.30)
	interior("potted_plant_04",Vector3(-6.83,side_top,-4.30),.15)
	var console:=interior("modern_wooden_cabinet",Vector3(-5.2,0,-6.3),2.1)
	console.name="WindowConsole";prop_collision(console)
	interior("potted_plant_04",Vector3(-5.8,top_of(console),-6.3),.28)
	furnishing("books",Vector3(-4.7,top_of(console),-6.3),.4)
	furnishing("lampRoundFloor",Vector3(-1.6,0,-5.9),.55)
	task_light(Vector3(-1.6,1.5,-5.9),true)
	task_light(Vector3(-7.9,1.5,-3),true)
	task_light(Vector3(-7,1.2,-4.4),true)
	# A reading corner gives the bedroom partition's lounge face a domestic purpose.
	var reading:=interior("modern_arm_chair_01",Vector3(1.8,0,-4.8),.9,-PI/2)
	prop_collision(reading)
	var reading_table:=interior("side_table_01",Vector3(1.8,0,-3.6),.55)
	prop_collision(reading_table)
	furnishing("books",Vector3(1.70,top_of(reading_table),-3.54),.22)
	furnishing("lampRoundTable",Vector3(1.93,top_of(reading_table),-3.69),.23)
	task_light(Vector3(1.95,1.1,-3.6),true)
	notice_board(Vector3(3.92,1.9,-4.7),"sailing_study.svg","Lounge sailing print",Vector2(1.65,1.2),-PI/2)
	notice_board(Vector3(3.92,1.9,-2.4),"botanical_study.svg","Lounge botanical print",Vector2(.95,1.2),-PI/2)
	# Entry writing desk and chrome visitor chair.
	box(Vector3(-5.5,.78,3),Vector3(2.2,.07,.85),wood,true)
	for x in [-6.4,-4.6]:box(Vector3(x,.39,3),Vector3(.045,.78,.65),dark)
	chair(Vector3(-5.5,0,4))
	personal_notebook()
	interact("home_notes","Review personal case notes",Vector3(-5.5,.92,3.1),Vector3(.5,.18,.4))
	desktop_prop("office-phone",Vector3(-4.8,.82,3),.27)
	interact("home_phone","Check the telephone",Vector3(-4.8,.98,3),Vector3(.35,.25,.3))
	desktop_prop("monitor",Vector3(-6.2,.825,2.75),.5)
	desktop_prop("keyboard-detailed",Vector3(-6.2,.825,3.05),.35)
	interior("desk_lamp_arm_01",Vector3(-4.65,.825,2.83),0,PI/2,.62)
	task_light(Vector3(-4.8,1.25,2.9),true)
	var entry_storage:=interior("modern_wooden_cabinet",Vector3(-8.5,0,3.8),1.7,PI/2)
	prop_collision(entry_storage)
	furnishing("books",Vector3(-8.5,top_of(entry_storage),3.5),.35,PI/2)
	interior("potted_plant_04",Vector3(-8.5,top_of(entry_storage),4.2),.24)
	# A small dining group gives the shelf's south side a purpose; the aisle at z=2 stays clear.
	var dining:=furnishing("tableRound",Vector3(1.5,0,4.75),1.4)
	dining.name="DiningTable";dining.scale.y=.75/dining.get_meta("prop_size").y;prop_collision(dining)
	for spec in [[Vector3(1.5,0,3.55),0.0],[Vector3(1.5,0,5.95),PI],[Vector3(.3,0,4.75),PI/2],[Vector3(2.7,0,4.75),-PI/2]]:
		var seat_dining:=interior("dining_chair_02",spec[0],.45,spec[1])
		seat_dining.add_to_group("dining_chair");prop_collision(seat_dining)
	furnishing("books",Vector3(1.2,.75,4.75),.25)
	interior("potted_plant_04",Vector3(1.7,.75,4.75),.21)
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
	kitchen_splashback()
	# Breakfast preparation occupies the free counter without covering the sink or stove.
	furnishing("books",Vector3(8.55,.95,4.65),.24,-PI/2)
	interior("potted_plant_04",Vector3(8.65,.95,4.17),.19)
	wall_clock(Vector3(8.88,2.6,5.8),-PI/2)
	box(Vector3(4,1.5,-3.08),Vector3(.12,3,7.96),wall,true)
	# A compact double bed with a textile cover, headboard and usable bedside tables.
	box(Vector3(6.4,.23,-4.9),Vector3(2.0,.46,2.5),wood,true)
	box(Vector3(6.4,.5,-4.9),Vector3(1.95,.22,2.45),Surfaces.surface("linen",Color("ccc8b4")))
	var duvet:=Surfaces.surface("linen",Color("66776d"))
	box(Vector3(6.4,.65,-4.45),Vector3(1.98,.08,1.55),duvet)
	# Let the textile wrap over the mattress edge instead of ending as a
	# rigid tabletop. All three hanging sections lie above the solid frame.
	for x in [5.41,7.39]:
		box(Vector3(x,.616,-4.45),Vector3(.035,.138,1.55),duvet)
	box(Vector3(6.4,.616,-3.676),Vector3(1.98,.138,.035),duvet)
	# A folded upper edge and narrow foot seam read as linen rather than a hard slab.
	var folded_blanket:=box(Vector3(6.4,.699,-5.12),Vector3(1.98,.018,.2),Surfaces.surface("linen",Color("86978a")))
	folded_blanket.name="BedLinenFold"
	box(Vector3(6.4,.693,-3.78),Vector3(1.93,.008,.035),Surfaces.surface("linen",Color("53675c")))
	box(Vector3(6.4,.65,-6.2),Vector3(2.1,1.3,.12),wood,true)
	var pillow_mesh:=rounded_pillow_mesh()
	for x in [5.9,6.9]:
		var cushion:=MeshInstance3D.new()
		cushion.name="BedPillow"
		cushion.mesh=pillow_mesh
		cushion.material_override=Surfaces.surface("linen",Color("eee3ca"))
		cushion.position=Vector3(x,.70,-5.8)
		cushion.rotation.y=deg_to_rad(-4.0 if x<6.4 else 2.0)
		add_child(cushion)
	for x in [4.85,7.95]:
		var bedside:=interior("side_table_01",Vector3(x,0,-5.7),.55)
		prop_collision(bedside)
		furnishing("lampRoundTable",Vector3(x,top_of(bedside),-5.7),.3)
		task_light(Vector3(x,1.1,-5.7),true)
	var dresser:=interior("modern_wooden_cabinet",Vector3(8.5,0,-2.3),1.9,-PI/2)
	prop_collision(dresser)
	interior("potted_plant_04",Vector3(8.5,top_of(dresser),-2.8),.25)
	notice_board(Vector3(4.08,1.9,-3.8),"coastal_print_1","Bedroom coastal study",Vector2(1.2,1.35),PI/2)
	notice_board(Vector3(-4.1,1.9,6.88),"coastal_print_2","Entry coastal study",Vector2(1.2,1.4),PI)
	notice_board(Vector3(-.6,1.9,6.88),"sailing_study.svg","Sailing study",Vector2(1.5,1.1),PI)
	notice_board(Vector3(4.6,1.95,6.88),"botanical_study.svg","Botanical study",Vector2(1.0,1.3),PI)
	box(Vector3(-7,1.35,6.9),Vector3(1.25,2.7,.09),wood)
	for x in [-7.67,-6.33]:box(Vector3(x,1.38,6.82),Vector3(.09,2.76,.15),paper)
	box(Vector3(-7,2.8,6.82),Vector3(1.43,.1,.15),paper)
	dress_entry_door()
	interact("return_metro","Return to Miami Metro",Vector3(-7,1.4,6.8),Vector3(1.3,2.6,.1))

	actor("rita",Vector3(-1.6,0,-3.2),.3)
	# Keep all new detail on existing surfaces, out of preparation/travel routes.
	for x in [-.3,.45,2.7,3.4]:furnishing("books",Vector3(x,1.59,.6),.35)
	for x in [-8.88,8.88]:box(Vector3(x,.06,0),Vector3(.06,.12,13.8),paper)
	# Ground the remaining walls with the same painted skirting; no solid geometry.
	for z in [-6.88,6.88]:box(Vector3(0,.06,z),Vector3(17.7,.12,.045),paper)
	for x in [3.91,4.09]:box(Vector3(x,.06,-3.08),Vector3(.025,.12,7.94),paper)
	# A thin painted cornice ties the open-plan ceiling to the same simple
	# white woodwork as the shutters, partition and doorway.
	for x in [-8.88,8.88]:box(Vector3(x,2.965,0),Vector3(.11,.07,13.77),paper)
	for z in [-6.88,6.88]:box(Vector3(0,2.965,z),Vector3(17.77,.07,.11),paper)
	batch_static_boxes()
	batch_static_props()

func personal_notebook() -> void:
	# The existing personal-notes interaction stays in exactly the same spot.
	# A flat bound notebook communicates the interaction through its silhouette
	# and ruled, blank pages without baking any case information into the art.
	var cover:=box(Vector3(-5.5,.827,3.1),Vector3(.45,.024,.30),material(Color("43544c")))
	cover.name="HomeNotesCover"
	box(Vector3(-5.5,.846,3.1),Vector3(.428,.018,.278),paper)
	var page:=Image.create(192,128,false,Image.FORMAT_RGB8)
	page.fill(Color("e2dec9"))
	for y in range(15,116,10):
		page.fill_rect(Rect2i(9,y,174,1),Color("b3b8af"))
	page.fill_rect(Rect2i(95,4,2,120),Color("aca99a"))
	page.fill_rect(Rect2i(92,4,2,120),Color("d1cbb7"))
	page.generate_mipmaps()
	var ruled:=material(Color.WHITE)
	ruled.albedo_texture=ImageTexture.create_from_image(page)
	var spread:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(.428,.278)
	spread.name="HomeNotesRuledPages"
	spread.mesh=quad
	spread.material_override=ruled
	spread.position=Vector3(-5.5,.856,3.1)
	spread.rotation.x=-PI/2
	spread.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spread)

func rounded_pillow_mesh() -> ArrayMesh:
	# Bevel a subdivided local box at its edges while retaining face UVs.
	# One reusable mesh gives both pillows a soft highlight at a low poly cost.
	var form:=BoxMesh.new()
	form.size=Vector3(.8,.18,.48)
	form.subdivide_width=16
	form.subdivide_height=4
	form.subdivide_depth=10
	var arrays:=form.surface_get_arrays(0)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var inner:=form.size*.5-Vector3.ONE*.07
	for i in vertices.size():
		var corner:=vertices[i].clamp(-inner,inner)
		var n: Vector3=(vertices[i]-corner).normalized()
		vertices[i]=corner+n*.07
		normals[i]=n
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	# The original box tangents no longer match the bevel normals.
	arrays[Mesh.ARRAY_TANGENT]=null
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func dress_entry_door() -> void:
	var stain:=Surfaces.surface("oak",Color("b69671"))
	var panel:=Surfaces.surface("oak",Color("c8ab83"))
	for spec in [[1.96,1.22],[.70,.88]]:
		# The flush decorative veneer and raised rail perimeter remain on the
		# door's visible face; nothing projects into the movement corridor.
		box(Vector3(-7,spec[0],6.847),Vector3(.93,spec[1],.019),panel)
		for x in [-7.49,-6.51]:
			box(Vector3(x,spec[0],6.835),Vector3(.042,spec[1]+.09,.025),stain)
		for y in [spec[0]-spec[1]*.5-.025,spec[0]+spec[1]*.5+.025]:
			box(Vector3(-7,y,6.835),Vector3(1.02,.04,.025),stain)
	var hardware:=material(Color("8b8d7d"))
	hardware.metallic=.5
	hardware.roughness=.42
	box(Vector3(-6.55,1.2,6.805),Vector3(.10,.17,.028),hardware)
	box(Vector3(-6.61,1.2,6.768),Vector3(.16,.035,.05),hardware)

# The prop importer gives furniture a bottom-centred pivot and records its
# normalized bounds; use the actual model top instead of assuming width = height.
func top_of(prop: Node3D) -> float:
	var size: Vector3=prop.get_meta("prop_size")
	return prop.position.y+size.y*prop.scale.y

func dress_divider() -> void:
	# Books sit on the .65 shelf, gathered into two unequal groups. The empty
	# bays keep sightlines through the white divider instead of filling it in.
	var covers: Array[Material]=[material(Color("4a6057")),material(Color("8d6b51")),material(Color("526572"))]
	var spines: Array[float]=[.085,.11,.075,.105,.09,.075]
	for start in [-.29,2.55]:
		var left: float=start
		var count:=6 if left<0.0 else 4
		for i in count:
			var height: float=[.30,.34,.28,.32][i%4]
			var w:=spines[i]
			box(Vector3(left+w*.5,.6825+height*.5,.60),Vector3(w,height,.28),covers[i%3])
			left+=w+.006
	# One grouped pair of glazed vessels rather than identical objects placed
	# across every bay. Both seats coincide with the upper shelf surface.
	var ceramic:=material(Color("799590"))
	ceramic.roughness=.35
	for form in [[-.12,.11,.23],[.105,.075,.32]]:
		cylinder(Vector3(form[0],2.0325+form[2]*.5,.6),form[1],form[2],ceramic)

func kitchen_splashback() -> void:
	# A single tiled plane spans the back of the counter up to the cupboards.
	# Bake the staggered grout pattern once, not one mesh or light per tile.
	var tile:=Image.create(96,96,false,Image.FORMAT_RGB8)
	tile.fill(Color("c5c8b8"))
	tile.fill_rect(Rect2i(1,1,94,46),Color("a8b9b1"))
	tile.fill_rect(Rect2i(0,49,47,46),Color("a2b5ac"))
	tile.fill_rect(Rect2i(49,49,47,46),Color("a2b5ac"))
	tile.generate_mipmaps()
	var glaze:=material(Color.WHITE)
	glaze.albedo_texture=ImageTexture.create_from_image(tile)
	glaze.texture_repeat=true
	glaze.uv1_scale=Vector3(11.0,1.9,1.0)
	glaze.roughness=.41
	var face:=MeshInstance3D.new()
	face.name="KitchenTiledSplashback"
	var quad:=QuadMesh.new()
	quad.size=Vector2(4.4,.76)
	face.mesh=quad
	face.material_override=glaze
	face.rotation.y=-PI/2
	face.position=Vector3(8.916,1.32,2.9)
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
