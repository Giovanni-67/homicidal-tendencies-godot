extends RefCounted
## Original fictional marina set dressing. Everything is static visual art;
## no collision, interaction, transport, animation controller or new light.
const Geo=preload("res://scripts/scenic_geometry.gd")
const Launch=preload("res://scripts/harbor_launch.gd")

static func batch()->SurfaceTool:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool

static func box(to:SurfaceTool,size:Vector3,at:Vector3,support:AABB=AABB(),facade:Color=Color(-1,-1,-1,-1))->void:
	var mesh:=BoxMesh.new()
	mesh.size=size
	# Both fixed cameras and every Bezier control point are at z>=.56
	# and y>=1.55. Rear faces of distant boxes are never front-facing.
	# An underside above that eye-height bound may be omitted ONLY when its
	# whole footprint contacts/encloses an explicit supporting solid top.
	# Otherwise keep it. Actual rear/top/side UVs remain byte-identical.
	var bounds:=AABB(at-size*.5,size)
	var supported:=support.size!=Vector3.ZERO and absf(bounds.position.y-support.end.y)<=.006 and bounds.position.x>=support.position.x and bounds.end.x<=support.end.x and bounds.position.z>=support.position.z and bounds.end.z<=support.end.z
	var omit_bottom:=bounds.position.y<1.45 or supported
	if bounds.end.z< -10.0:
		var arrays:=mesh.surface_get_arrays(0)
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		# The distant skyline has one shared opaque material. Real side and
		# facade tones distinguish depth without any texture or extra draw.
		if facade.a>=0.0:
			var colors:=PackedColorArray()
			for normal:Vector3 in normals:
				colors.append(facade.lightened(.075) if normal.y>.9 else facade.darkened(.23 if normal.x>0.0 else .15) if absf(normal.x)>.9 else facade)
			arrays[Mesh.ARRAY_COLOR]=colors
		var kept:=PackedInt32Array()
		for i in range(0,indices.size(),3):
			var n:=normals[indices[i]]
			if n.z< -.9 or (omit_bottom and n.y< -.9):continue
			for j in 3:kept.append(indices[i+j])
		if kept.size()>0:
			arrays[Mesh.ARRAY_INDEX]=kept
			var visible:=ArrayMesh.new()
			visible.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			to.append_from(visible,0,Transform3D(Basis.IDENTITY,at))
			return
	to.append_from(mesh,0,Transform3D(Basis.IDENTITY,at))

static func post(to:SurfaceTool,at:Vector3,radius:float,height:float)->void:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius;mesh.bottom_radius=radius*.98;mesh.height=height
	mesh.radial_segments=8;mesh.rings=0
	to.append_from(mesh,0,Transform3D(Basis.IDENTITY,at))

static func add_mesh(to:SurfaceTool,mesh:ArrayMesh,at:Vector3=Vector3.ZERO)->void:
	to.append_from(mesh,0,Transform3D(Basis.IDENTITY,at))

static func finish(stage:Node3D,id:String,tool:SurfaceTool,mat:Material)->void:
	var part:=Geo.place(stage,id,tool.commit(),mat,Vector3.ZERO)
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# A tiny distant boat silhouette using a tapered actual hull rather than a
# cube. These background craft are part of the set, not available vehicles.
static func craft_hull(x:float,z:float,length:float,beam:float)->ArrayMesh:
	var rings:Array=[]
	for spec:Array in [[-.50,.66,.25],[-.32,1.0,.28],[.15,.96,.32],[.40,.54,.35],[.50,.06,.39]]:
		var cz:float=z+length*spec[0]
		var width:float=beam*.5*spec[1]
		var top:float=spec[2]
		rings.append([Vector3(x-width,top,cz),Vector3(x-width*.43,-.16,cz),Vector3(x+width*.43,-.16,cz),Vector3(x+width,top,cz)])
	return Geo.loft(rings)

static func roof_shape(x:float,y:float,z:float,width:float,depth:float,rise:float)->ArrayMesh:
	return Geo.loft([
		[Vector3(x-width*.5,y,z-depth*.5),Vector3(x+width*.5,y,z-depth*.5),Vector3(x,y+rise,z-depth*.5)],
		[Vector3(x-width*.5,y,z+depth*.5),Vector3(x+width*.5,y,z+depth*.5),Vector3(x,y+rise,z+depth*.5)]
	])

# At this distance a narrow facade recess/pilaster is a colored plane
# less than one centimeter proud of the real opaque building face.
static func facade_panel(to:SurfaceTool,at:Vector3,w:float,h:float,color:Color)->void:
	var a:=at+Vector3(-w*.5,-h*.5,0);var b:=at+Vector3(-w*.5,h*.5,0)
	var c:=at+Vector3(w*.5,h*.5,0);var d:=at+Vector3(w*.5,-h*.5,0)
	# The destination is indexed BoxMesh geometry. Append our own indexed
	# quad rather than leaving six unreferenced direct-added vertices.
	var quad:=SurfaceTool.new();quad.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v:Vector3 in [a,b,c,a,c,d]:
		quad.set_normal(Vector3.BACK);quad.set_color(color);quad.add_vertex(v)
	quad.index();to.append_from(quad.commit(),0,Transform3D.IDENTITY)

static func build(stage:Node3D,warm:Material)->void:
	var timber:=batch();var iron:=batch();var rubber:=batch();var paint:=batch();var glass:=batch();var far:=batch();var lights:=batch()
	# Actual quay top is .095m and front edge z1.30. Ground all utility
	# hardware in that slab and timber piles below the visible waterline.
	# Keep the entire authored intermediate camera corridor unobstructed.
	for x:float in [-8.40,-3.55,4.35]:
		post(timber,Vector3(x,.17,1.18),.125,.93)
		post(iron,Vector3(x,.652,1.18),.135,.055)
	for x:float in [-2.85,2.15,4.18]:
		# Low cast-metal docking hardware is scenery only. Wide base foot
		# intersects the original deck surface rather than hovering above it.
		box(iron,Vector3(.27,.055,.15),Vector3(x,.122,1.74))
		post(iron,Vector3(x,.23,1.74),.075,.17)
		box(iron,Vector3(.35,.060,.095),Vector3(x,.30,1.74))
	for x:float in [-10.6,-7.8,-5.0,-2.2,.55,3.35]:
		box(rubber,Vector3(.16,.43,.08),Vector3(x,-.065,1.23))
	# A compact waterfront utility pedestal near the bow. Its small panel
	# reads as dock furniture (not a control); no interaction is attached.
	box(iron,Vector3(.33,.085,.30),Vector3(4.34,.137,2.24))
	box(paint,Vector3(.25,.66,.22),Vector3(4.34,.51,2.24))
	box(paint,Vector3(.31,.06,.28),Vector3(4.34,.87,2.24))
	box(glass,Vector3(.13,.19,.012),Vector3(4.34,.58,2.355))
	# The near dock edge is supported with dark water-weathered beams.
	box(timber,Vector3(20,.12,.11),Vector3(-5,-.045,1.255))
	# A readable miniature marina front across the harbor: a narrow landing
	# with separated short piers, all grounded on the original water plane.
	# Its scale and silhouettes create depth in both fixed camera views.
	box(timber,Vector3(35.2,.16,.70),Vector3(-.2,.01,-16.3))
	for x:float in [-14.0,-4.4,5.2,15.0]:
		box(timber,Vector3(.62,.14,3.05),Vector3(x,.015,-14.5))
		for z:float in [-15.65,-13.1]:
			for side:float in [-1.0,1.0]:
				box(timber,Vector3(.10,.53,.10),Vector3(x+side*.24,.04,z))
	for x:float in [-17.0,-8.0,2.0,11.0,17.0]:box(timber,Vector3(.14,.50,.14),Vector3(x,.035,-16.02))
	# Three modest distant charter/sailing silhouettes with tapered hulls.
	# The masts and low cabin roofs break the apartment-block horizon.
	for spec:Array in [[-9.6,-13.6,2.45,.72,true],[.8,-13.4,2.65,.78,true],[10.75,-13.4,2.85,.94,false],[17.0,-13.8,2.45,.70,true]]:
		var x:float=spec[0];var z:float=spec[1];var length:float=spec[2];var beam:float=spec[3]
		add_mesh(paint,craft_hull(x,z,length,beam))
		if spec[4]:
			box(paint,Vector3(beam*.67,.15,length*.36),Vector3(x,.37,z-.15))
			box(glass,Vector3(beam*.52,.065,.012),Vector3(x,.405,z+length*.03))
			var mast_top:=Vector3(x,2.7+length*.17,z-.14)
			Launch.append_segment(iron,Vector3(x,.43,z-.14),mast_top,.042,false)
			Launch.append_segment(iron,Vector3(x,.43,z+length*.38),mast_top,.018,false)
			Launch.append_segment(iron,Vector3(x,.43,z-length*.38),mast_top,.018,false)
		else:
			box(paint,Vector3(beam*.72,.22,length*.40),Vector3(x,.43,z-.14))
			box(glass,Vector3(beam*.65,.18,length*.34),Vector3(x,.61,z-.14))
			box(paint,Vector3(beam*.78,.055,length*.44),Vector3(x,.73,z-.14))
	# Two low dockside shelters set a recognizably marine waterfront scale
	# in front of the original detailed skyline. Roofs have actual slopes.
	for x:float in [-15.9,15.8]:
		box(timber,Vector3(2.90,.18,1.93),Vector3(x,.01,-17.5))
		box(paint,Vector3(2.54,.95,1.60),Vector3(x,.575,-17.5))
		add_mesh(iron,roof_shape(x,1.05,-17.5,2.72,1.76,.48))
		box(glass,Vector3(1.25,.54,.022),Vector3(x,.58,-16.692))
		stage.front_panel(lights,x+.62,.75,-16.678,.30,.15)
	# Separate atmospheric skyline beyond both existing quality tiers, with
	# uneven height, width, tower setback and roof accents. The common dark
	# distant retaining band supports all masses out at the real horizon.
	# Distinct foreground/background depth tiers; the wide retaining land
	# under them physically contains every mass and is out of the marina.
	box(far,Vector3(54,.24,8.6),Vector3(0,.025,-35.8),AABB(),Color("52616b"))
	var towers:Array=[
		[-24.2,4.3,5.8,-33.6,2.7,"637581"],[-18.2,2.7,9.1,-36.9,3.1,"536a7c"],[-12.8,4.1,7.0,-34.8,2.3,"61717d"],
		[-7.5,2.5,10.3,-37.4,3.2,"657d90"],[-1.9,5.1,7.6,-33.3,2.4,"596e79"],[4.3,2.9,10.9,-37.1,2.8,"647d90"],
		[10.5,4.4,6.6,-34.6,2.6,"75818a"],[16.3,2.6,9.8,-38.0,3.2,"506a81"],[22.3,4.6,7.2,-33.7,2.2,"637985"]
	]
	for i in range(towers.size()):
		var x:float=towers[i][0];var w:float=towers[i][1];var h:float=towers[i][2]
		var depth:float=towers[i][4];var z:float=towers[i][3]
		var tint:=Color(towers[i][5])
		var tower_size:=Vector3(w,h,depth)
		var tower_at:=Vector3(x,.145+h*.5,z)
		box(far,tower_size,tower_at,AABB(),tint)
		var front:=z+depth*.5+.008
		for side:float in [-1.0,1.0]:
			facade_panel(far,Vector3(x+side*w*.36,.145+h*.52,front),w*(.077 if side<0 else .055),h*.82,tint.darkened(.18) if side<0 else tint.lightened(.09))
		if i in [1,4,7]:facade_panel(far,Vector3(x,.145+h*.84,front),w*.86,.16,tint.lightened(.11))
		var support:=AABB(tower_at-tower_size*.5,tower_size)
		if i%3!=0:
			var cap:=.50+.22*float(i%3)
			var cap_size:=Vector3(w*.64,cap,depth*.76)
			var cap_at:=Vector3(x+.12,support.end.y+cap*.5,z-.06)
			box(far,cap_size,cap_at,support,tint.lightened(.045))
			support=AABB(cap_at-cap_size*.5,cap_size)
		# The original fixed mast elevation floated above the roof of tower 3.
		# Seat the base into its actual roof or cap by 5mm, in both tiers.
		if i in [3,5,7]:box(far,Vector3(.12,.82,.12),Vector3(x,support.end.y-.005+.41,z-.06),support,tint.darkened(.19))
		# A few dim high-level apertures, not a full repeated window grid.
		for col in range(3):
			if (i+col)%3==2:continue
			stage.front_panel(lights,x-w*.30+float(col)*w*.30,h-.65+float(col%2)*.16,z+depth*.5+.014,.08,.12)
	var palette=preload("res://scripts/surface_palette.gd")
	build_quay_furniture(stage,timber,iron)
	finish(stage,"MarinaTimber",timber,palette.surface("oak",Color("776c5b")))
	finish(stage,"MarinaIron",iron,stage.tone(Color("31424a"),.82))
	finish(stage,"MarinaBumpers",rubber,stage.tone(Color("202d33"),.98))
	finish(stage,"MarinaPaint",paint,stage.tone(Color("b4b5a3"),.84))
	finish(stage,"MarinaGlass",glass,stage.tone(Color("2d4853"),.68))
	var far_finish:StandardMaterial3D=stage.tone(Color.WHITE,.92)
	far_finish.vertex_color_use_as_albedo=true;far_finish.vertex_color_is_srgb=true
	finish(stage,"MarinaFarMass",far,far_finish)
	finish(stage,"MarinaPracticalDetail",lights,warm)

# Compact, functional dock furniture placed outside the cinematic camera
# corridor. The quay top is .095m; all feet and the crate's bottom contact it.
# Existing timber/metal draws are reused; just the locker adds a single
# material batch. No physical bodies or new lights.
static func build_quay_furniture(stage:Node3D,timber:SurfaceTool,metal:SurfaceTool)->void:
	var paint:=batch()
	var x:=.6;var z:=3.75
	# Water-facing waiting bench, with leg pairs and back slats actually
	# supported by the tall rear uprights. The gaps express real construction.
	for side:float in [-1.0,1.0]:
		box(metal,Vector3(.075,.385,.075),Vector3(x+side*.55,.2875,z-.18))
		box(metal,Vector3(.075,.805,.075),Vector3(x+side*.55,.4975,z+.18))
	for edge:float in [-1.0,1.0]:box(metal,Vector3(1.26,.044,.075),Vector3(x,.458,z+edge*.18))
	for i in 4:box(timber,Vector3(1.42,.055,.11),Vector3(x,.5075,z-.185+float(i)*.12))
	for y:float in [.62,.74,.86]:box(timber,Vector3(1.42,.095,.055),Vector3(x,y,z+.24))
	# Small lidded supply chest, with dark straps and visible latch, grounded
	# off the existing boarding camera path rather than a random floating cube.
	var crate:=Vector3(-.95,0,4.43)
	box(timber,Vector3(.53,.27,.39),crate+Vector3(0,.23,0))
	box(timber,Vector3(.56,.055,.42),crate+Vector3(0,.3925,0))
	for side:float in [-1.0,1.0]:box(metal,Vector3(.055,.31,.405),crate+Vector3(side*.18,.25,0))
	box(metal,Vector3(.14,.035,.025),crate+Vector3(0,.26,.207))
	# Ordinary pier-side utility cabinet. The front identification is fixed
	# to its recessed plate; it is scenery, not a gameplay target or control.
	var locker:=Vector3(3.25,0,2.78)
	box(metal,Vector3(.68,.03,.46),locker+Vector3(0,.11,0))
	box(paint,Vector3(.62,.61,.40),locker+Vector3(0,.43,0))
	box(paint,Vector3(.70,.05,.47),locker+Vector3(0,.76,0))
	box(metal,Vector3(.53,.49,.018),locker+Vector3(0,.44,.199))
	box(paint,Vector3(.50,.46,.025),locker+Vector3(0,.44,.2085))
	box(metal,Vector3(.026,.14,.028),locker+Vector3(.20,.34,.231))
	finish(stage,"QuayUtilityPaint",paint,stage.tone(Color("627775"),.84))
	var label:=Label3D.new()
	label.name="MarinaServiceLabel"
	label.text="MARINA SERVICE\nPIER 04"
	label.font_size=30;label.pixel_size=.0014
	label.modulate=Color("e1d7b8");label.outline_size=0;label.shaded=false
	label.position=locker+Vector3(0,.56,.224)
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.get_node("QuayUtilityPaint").add_child(label)
