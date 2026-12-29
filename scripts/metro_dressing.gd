extends RefCounted
## Compact, original Metro worktop scenery. All geometry is supported by an
## existing collider/desk; nothing is a clue, obstacle, prop-pack dependency,
## light or gameplay state. The coarse, shadow-free models use one shared
## vertex-colour material and a single draw per original assembly.
var paint:StandardMaterial3D

func build(office:Node3D)->void:
	paint=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.roughness=.78
	paint.metallic_specular=.22
	# The public reception desk has a staffed-workstation silhouette, not an
	# empty monolithic counter. Reuse the already vetted desktop model bytes.
	var display:Node3D=existing(office,"MetroReceptionDisplay","monitor",Vector3(-1.66,1.275,8.89),.60)
	# Reception identity is on the south/public fascia. Face working
	# screen and keyboard north, toward staff, instead of visitors.
	display.rotation.y=PI
	office.add_workstation_display(display,.60)
	var keyboard:=existing(office,"MetroReceptionKeyboard","keyboard-detailed",Vector3(-1.66,1.275,8.44),.44)
	keyboard.rotation.y=PI
	var mouse:=existing(office,"MetroReceptionMouse","mouse",Vector3(-2.00,1.275,8.44),.075)
	mouse.rotation.y=PI
	tray(office,"MetroReceptionInTray",Vector3(.43,1.275,8.70),false)
	tray(office,"MetroReceptionOutTray",Vector3(.98,1.275,8.71),true)
	for id in ["MetroReceptionInTray","MetroReceptionOutTray"]:
		office.get_node(id).rotation.y=PI
	# The source phone LCD is vivid lime on all eleven older desk models.
	# One local shared material keeps the subdued gray-green screen finish
	# and the existing material batching without editing the shared GLB.
	finish_phone_screens(office)
	# Spare rear lab working areas, explicitly separate from both optical
	# benches, the protected packet, and every evidence interaction.
	reader(office,Vector3(-11.31,1.0,-10.03))
	supplies(office,Vector3(-7.53,1.0,-10.38))
	# Selected back corners; avoid the identical paper stacks, monitors,
	# phones, active case folders, desk plaques and the walking aisle.
	caddy(office,"MetroDeskCaddyA",Vector3(3.86,.8,-10.65),Color("8e997b"))
	caddy(office,"MetroDeskCaddyB",Vector3(3.86,.8,-4.595),Color("9b7555"))
	caddy(office,"MetroDeskCaddyC",Vector3(8.36,.8,2.705),Color("748a89"))

func finish_phone_screens(office:Node3D)->void:
	var lcd:StandardMaterial3D
	for prop in office.get_children():
		if not str(prop.get_meta("prop_source","")).ends_with("/office-phone.glb"):continue
		for visual:MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
			for surface in visual.mesh.get_surface_count():
				var source:=visual.mesh.surface_get_material(surface) as StandardMaterial3D
				if source==null or source.resource_name!="Screen":continue
				if lcd==null:
					lcd=source.duplicate()
					lcd.albedo_color=Color("3e5347")
					lcd.metallic=0.0
					lcd.roughness=.72
					lcd.emission_enabled=false
				visual.set_surface_override_material(surface,lcd)

func existing(office:Node3D,id:String,asset:String,at:Vector3,width:float)->Node3D:
	var prop:Node3D=office.imported("res://assets/props/reviewed/"+asset+".glb",at,width)
	prop.name=id
	for visual:MeshInstance3D in prop.find_children("*","MeshInstance3D",true,false):
		visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return prop

func start_mesh()->SurfaceTool:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(paint)
	return st

func place(office:Node3D,id:String,at:Vector3,st:SurfaceTool)->void:
	st.index()
	var node:=MeshInstance3D.new()
	node.name=id
	node.mesh=st.commit()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position=at
	office.add_child(node)

# Clockwise Godot face winding, flat normals for the actual folded/painted
# surfaces. Bevelled outline corners give a compact, non-cube silhouette.
func triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
	var normal:Vector3=(c-a).cross(b-a).normalized()
	st.set_normal(normal)
	st.set_color(tint)
	for point in [a,b,c]:st.add_vertex(point)

func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color)->void:
	triangle(st,a,b,c,tint)
	triangle(st,a,c,d,tint)

func chamfer_ring(center:Vector3,width:float,depth:float,corner:float)->PackedVector3Array:
	var x:=width*.5
	var z:=depth*.5
	var c:=minf(corner,minf(x,z)*.8)
	var ring:=PackedVector3Array()
	var outline:Array[Vector2]
	if c<=.0001:
		outline=[Vector2(-x,-z),Vector2(x,-z),Vector2(x,z),Vector2(-x,z)]
	else:
		outline=[Vector2(-x+c,-z),Vector2(x-c,-z),Vector2(x,-z+c),Vector2(x,z-c),Vector2(x-c,z),Vector2(-x+c,z),Vector2(-x,z-c),Vector2(-x,-z+c)]
	for pt:Vector2 in outline:ring.append(center+Vector3(pt.x,0,pt.y))
	return ring

func prism(st:SurfaceTool,at:Vector3,size:Vector3,corner:float,tint:Color,top_inset:float=0.0)->void:
	var lower_center:=at-Vector3.UP*size.y*.5
	var upper_center:=at+Vector3.UP*size.y*.5
	var lower:=chamfer_ring(lower_center,size.x,size.z,corner)
	var upper:=chamfer_ring(upper_center,size.x-top_inset*2,size.z-top_inset*2,corner)
	for i in lower.size():
		var j:=(i+1)%lower.size()
		quad(st,lower[i],lower[j],upper[j],upper[i],tint)
		triangle(st,upper_center,upper[i],upper[j],tint.lightened(.035))
		triangle(st,lower_center,lower[j],lower[i],tint.darkened(.10))

func block(st:SurfaceTool,at:Vector3,size:Vector3,tint:Color)->void:
	prism(st,at,size,0.0,tint)

func round_piece(st:SurfaceTool,at:Vector3,radius:float,depth:float,tint:Color,segments:int=16,top_radius:float=-1.0)->void:
	var lo:=at-Vector3.UP*depth*.5
	var hi:=at+Vector3.UP*depth*.5
	var upper_radius:=radius if top_radius<=0.0 else top_radius
	for i in segments:
		var a:=float(i)*TAU/segments
		var b:=float(i+1)*TAU/segments
		var va:=Vector3(cos(a),0,sin(a))
		var vb:=Vector3(cos(b),0,sin(b))
		quad(st,lo+va*radius,lo+vb*radius,hi+vb*upper_radius,hi+va*upper_radius,tint)
		triangle(st,hi,hi+va*upper_radius,hi+vb*upper_radius,tint.lightened(.035))
		triangle(st,lo,lo+vb*radius,lo+va*radius,tint.darkened(.10))

func printed_rules(st:SurfaceTool,at:Vector3,width:float,depth:float,tint:Color)->void:
	var a:=at+Vector3(-width*.5,0,-depth*.5)
	var b:=at+Vector3(width*.5,0,-depth*.5)
	var c:=at+Vector3(width*.5,0,depth*.5)
	var d:=at+Vector3(-width*.5,0,depth*.5)
	quad(st,a,b,c,d,tint)

func tray(office:Node3D,id:String,at:Vector3,empty:bool)->void:
	var st:=start_mesh()
	var steel:=Color("4d5c60")
	var lining:=Color("36464b")
	# Real open-ended bent tray, with lower finger access and raised lips.
	# One thin base plate is seated flush on the countertop.
	prism(st,Vector3(0,.007,0),Vector3(.36,.014,.275),.018,steel)
	for side in [-1,1]:
		prism(st,Vector3(side*.169,.037,0),Vector3(.018,.061,.252),.006,steel)
	prism(st,Vector3(0,.037,-.126),Vector3(.34,.061,.018),.006,steel)
	for side in [-1,1]:
		prism(st,Vector3(side*.118,.023,.125),Vector3(.105,.031,.020),.006,steel)
	block(st,Vector3(0,.015,0),Vector3(.31,.004,.23),lining)
	# Paper edges and the physical folder tab, not another square evidence prop.
	if not empty:
		block(st,Vector3(.002,.022,-.015),Vector3(.295,.010,.207),Color("c39c63"))
		block(st,Vector3(-.097,.026,.092),Vector3(.08,.009,.023),Color("c39c63"))
		block(st,Vector3(.0,.034,-.011),Vector3(.280,.014,.197),Color("e5dfc9"))
		for n in range(5):
			printed_rules(st,Vector3(-.024,.0414,.027-n*.022),.177-(n%3)*.025,.003,Color("a3aca3"))
	else:
		block(st,Vector3(-.015,.020,-.018),Vector3(.281,.006,.203),Color("d9d1b9"))
		printed_rules(st,Vector3(-.015,.0234,-.079),.22,.006,Color("7a918c"))
		for n in range(3):
			printed_rules(st,Vector3(-.05,.0234,-.049+n*.023),.14,.003,Color("a8aca0"))
	place(office,id,at,st)

# A compact generic inactive bench reader: enamel housing, feet, rolled lid,
# front panel and vent details. No operational content or simulated procedure.
func reader(office:Node3D,at:Vector3)->void:
	var st:=start_mesh()
	var rubber:=Color("303c3d")
	var enamel:=Color("c2c6bd")
	var steel:=Color("848f8e")
	for x in [-.185,.185]:
		for z in [-.14,.14]:
			round_piece(st,Vector3(x,.010,z),.032,.020,rubber,12,.028)
	prism(st,Vector3(0,.035,0),Vector3(.482,.038,.390),.031,Color("526467"))
	prism(st,Vector3(0,.124,0),Vector3(.50,.142,.40),.035,enamel,.018)
	# Rolled metal seam and shallow domed lid on the actual upper housing.
	round_piece(st,Vector3(0,.198,-.035),.144,.019,steel,24,.142)
	round_piece(st,Vector3(0,.217,-.035),.132,.021,Color("526267"),24,.120)
	prism(st,Vector3(0,.233,-.035),Vector3(.085,.022,.045),.010,Color("8c9290"))
	# The front face stays flush with the housing and faces the work aisle.
	prism(st,Vector3(0,.106,.202),Vector3(.355,.081,.019),.006,Color("44585b"))
	prism(st,Vector3(-.064,.106,.215),Vector3(.196,.047,.010),.004,Color("253b3b"))
	block(st,Vector3(-.064,.110,.2205),Vector3(.119,.003,.001),Color("799c90"))
	for n in range(3):
		round_piece(st,Vector3(.072+n*.035,.131,.212),.009,.012,Color("a4b0a7") if n!=1 else Color("b3a16b"),10)
	for side in [-1,1]:
		for n in range(5):
			block(st,Vector3(.243*side,.085,-.106+n*.031),Vector3(.009,.032,.015),Color("596462"))
	place(office,"MetroRearBenchReader",at,st)

func supplies(office:Node3D,at:Vector3)->void:
	var st:=start_mesh()
	var frame:=Color("536d72")
	prism(st,Vector3(0,.008,0),Vector3(.38,.016,.22),.018,frame)
	for side in [-1,1]:
		prism(st,Vector3(side*.178,.030,0),Vector3(.018,.05,.20),.006,frame)
	block(st,Vector3(0,.03,-.10),Vector3(.34,.05,.016),frame)
	# Ordinary capped consumables in a recessed tray, plus a small wipe carton.
	for n in range(3):
		var x:float=-.126+n*.067
		var h:float=.115+.012*(n%2)
		var bottle:=Color("96aaa7") if n!=1 else Color("c2c7b4")
		round_piece(st,Vector3(x,.016+h*.5,-.026),.025,h,bottle,14,.022)
		round_piece(st,Vector3(x,.016+h+.011,-.026),.021,.022,Color("586f75"),14)
		prism(st,Vector3(x,.073,-.0005),Vector3(.034,.026,.006),.001,Color("dbd7c4"))
	prism(st,Vector3(.112,.057,.016),Vector3(.108,.082,.142),.005,Color("b9c9c2"))
	prism(st,Vector3(.112,.100,.016),Vector3(.083,.006,.047),.004,Color("7b928c"))
	prism(st,Vector3(.112,.110,.016),Vector3(.057,.014,.028),.004,Color("e0e1d2"))
	place(office,"MetroRearSupplyRack",at,st)

func caddy(office:Node3D,id:String,at:Vector3,accent:Color)->void:
	var st:=start_mesh()
	var metal:=Color("4b5b60")
	prism(st,Vector3(0,.0075,0),Vector3(.24,.015,.166),.006,metal)
	for side in [-1,1]:
		prism(st,Vector3(side*.112,.052,0),Vector3(.011,.09,.151),.003,metal)
	# Real vertical rails and separated tabbed files. The space between
	# them is genuinely open, never a solid painted block.
	for n in range(3):
		var z:float=-.052+n*.047
		var h:float=.137+.018*(2-n)
		block(st,Vector3(0,.048,z-.011),Vector3(.213,.067,.008),metal)
		var cover:=accent if n==1 else Color("bcaa80") if n==0 else Color("8b9e96")
		prism(st,Vector3(0,.015+h*.5,z),Vector3(.188,h,.016),.002,cover)
		block(st,Vector3(-.055 if n%2==0 else .055,.015+h+.009,z),Vector3(.055,.018,.016),cover)
		block(st,Vector3(.002,.015+h*.5,z+.006),Vector3(.168,h-.016,.005),Color("ded9c4"))
	place(office,id,at,st)
