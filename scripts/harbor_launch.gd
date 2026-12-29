extends RefCounted
const Geo=preload("res://scripts/scenic_geometry.gd")
# Authored 5.5m launch: x from transom to bow, half-beam, deck sheer.
# Static scenic prop only; no piloting, equipment actions, or route systems.
const STATIONS=[
	Vector3(-2.65,.65,.62),Vector3(-2.10,.81,.63),Vector3(-.7,.92,.66),
	Vector3(.65,.90,.69),Vector3(1.6,.69,.77),Vector3(2.26,.40,.87),Vector3(2.84,.025,1.02)
]
# The launch sits beside, rather than several feet away from, the quayside.
const AT=Vector3(2.5,0,.08)

static func build(stage: Node3D, hull: Material, navy: Material, glazing: Material) -> void:
	var rings: Array=[]
	for station: Vector3 in STATIONS:
		var x:=station.x
		var w:=station.y
		var h:=station.z
		# Split the plating at its paint lines. All colors are actual adjacent
		# faces of ONE hull; no duplicate shell or coplanar overlay can flicker.
		var bottom: float=lerpf(-.33,.10,inverse_lerp(1.6,2.84,clampf(x,1.6,2.84)))
		var boot_low: float=maxf(.03,bottom+.025)
		var boot_high: float=maxf(boot_low+.045,.10+maxf(0.0,x-1.6)*.12)
		var boot_width: float=lerpf(.75,.99,clampf(inverse_lerp(boot_low,h-.15,boot_high),0.0,1.0))*w
		var lr:=Vector3(x,h-.10,-w*.993)
		rings.append([Vector3(x,h,-w),lr,Vector3(x,h-.15,-w*.99),
			Vector3(x,boot_high,-boot_width),Vector3(x,boot_low,-w*.75),Vector3(x,bottom,-w*.29),
			Vector3(x,bottom,w*.29),Vector3(x,boot_low,w*.75),Vector3(x,boot_high,boot_width),
			Vector3(x,h-.15,w*.99),Vector3(x,h-.10,w*.993),Vector3(x,h,w)])
	var plating:=MeshInstance3D.new()
	plating.name="BoatSilhouette"
	plating.position=AT
	plating.mesh=hull_plating(rings)
	plating.set_surface_override_material(0,hull)
	plating.set_surface_override_material(1,navy)
	plating.set_surface_override_material(2,stage.tone(Color("324950"),.74))
	stage.add_child(plating)
	# Real deck surfaces are fitted along the hull sheer. Carpeted cockpit
	# and desaturated deck inserts differentiate livable space from hull skin.
	var deck_mat: Material=stage.tone(Color("a89c87"),.84)
	Geo.place(stage,"AftDeckInsert",Geo.loft(deck_sections([-2.51,-2.1,-1.29],.81,.012,.038)),deck_mat,AT)
	Geo.place(stage,"ForeDeckInsert",Geo.loft(deck_sections([.99,1.45,2.10,2.52,2.74],.78,.012,.038)),deck_mat,AT)
	var deck_lines:=SurfaceTool.new()
	deck_lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [-.42,-.21,0.,.21,.42]:
		for ends: Array in [[-2.44,-1.30],[1.04,2.52]]:
			var cursor: float=ends[0]
			while cursor<ends[1]-.01:
				var next:=minf(ends[1],cursor+.24)
				var a:=station_at(cursor)
				var b:=station_at(next)
				if absf(z)<minf(a.y,b.y)*.76:
					append_segment(deck_lines,Vector3(cursor,a.z+.016,z),Vector3(next,b.z+.016,z),.006,false)
				cursor=next
	Geo.place(stage,"DeckSeamInlays",deck_lines.commit(),stage.tone(Color("5d6663"),.9),AT)
	# Fitted opaque cabin glass, not a transparent performance-heavy layer.
	# Window posts sit on the actual canted glazing edges instead of floating.
	Geo.place(stage,"BoatPaleCabin",Geo.loft([
		level(-1.30,.96,.68,.63),level(-1.22,.84,.65,.99)]),hull,AT)
	Geo.place(stage,"CabinWindow",Geo.loft([
		level(-1.22,.84,.65,.99),level(-1.12,.49,.54,1.48)]),glazing,AT)
	Geo.place(stage,"CabinOverhang",Geo.loft([
		level(-1.27,.58,.64,1.475),level(-1.24,.56,.62,1.54)]),hull,AT)
	var frames:=SurfaceTool.new()
	frames.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		var z0:=side*.652
		var z1:=side*.542
		append_segment(frames,Vector3(-1.22,1.005,z0),Vector3(-1.12,1.472,z1),.022,false)
		append_segment(frames,Vector3(-.22,1.005,z0),Vector3(-.35,1.472,z1),.016,false)
		append_segment(frames,Vector3(.82,1.005,z0),Vector3(.48,1.472,z1),.021,false)
		append_segment(frames,Vector3(-1.21,1.005,z0),Vector3(.83,1.005,z0),.015,false)
		append_segment(frames,Vector3(-1.11,1.472,z1),Vector3(.48,1.472,z1),.016,false)
	for x: float in [-1.22,.84]:
		var x_top: float=-1.12 if x<0 else .49
		append_segment(frames,Vector3(x,1.005,-.64),Vector3(x,1.005,.64),.018,false)
		append_segment(frames,Vector3(x_top,1.472,-.53),Vector3(x_top,1.472,.53),.018,false)
		append_segment(frames,Vector3(x,1.005,0),Vector3(x_top,1.472,0),.013,false)
	# The fitted panes and slender existing frame share a muted brushed finish,
	# rather than competing bright white trim against opaque dark glazing.
	Geo.place(stage,"CabinWindowFrames",frames.commit(),stage.tone(Color("839594"),.44),AT)
	var cockpit:=SurfaceTool.new()
	cockpit.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		var prev:=Vector3.ZERO
		for x: float in [-2.50,-2.10,-1.42]:
			var section:=station_at(x)
			var foot:=Vector3(x,section.z,side*(section.y-.065))
			var rim:=foot+Vector3.UP*.10
			if prev!=Vector3.ZERO:append_segment(cockpit,prev,rim,.065,false)
			prev=rim
		var at:=station_at(-2.50)
		append_segment(cockpit,Vector3(-2.50,at.z+.10,0),Vector3(-2.50,at.z+.10,side*(at.y-.065)),.065,false)
	Geo.place(stage,"AftCockpitRim",cockpit.commit(),hull,AT)
	# Slender rail and stanchion silhouette, fused to one draw. Each lower
	# end overlaps its deck/gunwale; angled runs follow the actual deck sheer.
	var rail:=SurfaceTool.new()
	rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		var earlier:=Vector3.ZERO
		for x: float in [-2.42,-1.92,-1.43]:
			var a:=station_at(x)
			var base:=Vector3(x,a.z+.09,side*(a.y-.065))
			var top:=base+Vector3.UP*.40
			append_segment(rail,base,top,.018,true)
			if earlier!=Vector3.ZERO:append_segment(rail,earlier,top,.020,true)
			earlier=top
		var across:=station_at(-2.42)
		append_segment(rail,Vector3(-2.42,across.z+.49,side*(across.y-.065)),Vector3(-2.42,across.z+.49,0),.020,true)
		var previous:=Vector3.ZERO
		for x: float in [1.10,1.64,2.20,2.66]:
			var a:=station_at(x)
			var base:=Vector3(x,a.z,side*(maxf(.05,a.y-.075)))
			var top:=base+Vector3.UP*.38
			append_segment(rail,base,top,.017,true)
			if previous!=Vector3.ZERO:append_segment(rail,previous,top,.019,true)
			previous=top
		var tip:=station_at(2.73)
		append_segment(rail,previous,Vector3(2.73,tip.z+.38,0),.019,true)
	Geo.place(stage,"BoatSafetyRails",rail.commit(),stage.tone(Color("bac4c3"),.48),AT)
	# Pot-shaped rear seating cushion and two folded deck cushions provide
	# ordinary passenger scale cues, but no interactive controls or mechanics.
	var bench: Array=[]
	bench.append([Vector3(.30,.13,1.18),Vector3(-2.27,.70,0)])
	bench.append([Vector3(.10,.29,1.16),Vector3(-2.42,.87,0)])
	Geo.place(stage,"CockpitBenchBase",Geo.boxes(bench),hull,AT)
	Geo.place(stage,"CockpitBenchCushions",Geo.boxes([
		[Vector3(.29,.075,.54),Vector3(-2.26,.802,-.29)],
		[Vector3(.29,.075,.54),Vector3(-2.26,.802,.29)],
		[Vector3(.07,.20,1.10),Vector3(-2.35,.94,0)]
	]),stage.tone(Color("465a63"),.84),AT)
	# Quiet dock-side protective bumpers ground the hull visually beside the
	# quay. They are decorative static shapes, not actions or physical objects.
	var bumpers:=SurfaceTool.new()
	bumpers.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-1.75,.63]:
		var a:=station_at(x)
		append_segment(bumpers,Vector3(x,.12,a.y+.07),Vector3(x,.43,a.y+.07),.19,true)
	Geo.place(stage,"DockSideBumpers",bumpers.commit(),stage.tone(Color("283942"),.93),AT)

static func level(stern: float,bow: float,beam: float,height: float)->Array:
	return [Vector3(stern,height,-beam),Vector3(bow,height,-beam),Vector3(bow,height,beam),Vector3(stern,height,beam)]

static func station_at(x: float)->Vector3:
	for i in range(STATIONS.size()-1):
		var a: Vector3=STATIONS[i]
		var b: Vector3=STATIONS[i+1]
		if x<=b.x:return a.lerp(b,clampf(inverse_lerp(a.x,b.x,x),0.0,1.0))
	return STATIONS[-1]

static func deck_sections(xs: Array,width_factor: float,raise: float,thickness: float)->Array:
	var arr: Array=[]
	for x: float in xs:
		var a:=station_at(x)
		var w:=a.y*width_factor
		var y:=a.z+raise
		arr.append([Vector3(x,y,-w),Vector3(x,y-thickness,-w),Vector3(x,y-thickness,w),Vector3(x,y,w)])
	return arr

static func append_segment(to: SurfaceTool,a: Vector3,b: Vector3,diameter: float,tube: bool)->void:
	var d:=b-a
	if d.length()<.0001:return
	var mesh: PrimitiveMesh
	if tube:
		var c:=CylinderMesh.new()
		c.top_radius=diameter*.5;c.bottom_radius=diameter*.5;c.height=d.length();c.radial_segments=8;c.rings=0
		mesh=c
	else:
		var box:=BoxMesh.new()
		box.size=Vector3(diameter,d.length(),diameter)
		mesh=box
	# Orient the segment's Y axis along its endpoints. No per-frame work.
	var q:=Quaternion(Vector3.UP,d.normalized())
	to.append_from(mesh,0,Transform3D(Basis(q),(a+b)*.5))

# Smooth only along the length of hull plating, retaining the real chine
# between cross-section faces. Same authored vertices/caps/triangle budget.
static func hull_plating(rings: Array)->ArrayMesh:
	var surfaces: Array=[]
	for group in 3:
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces.append(tool)
	var center:=Vector3.ZERO
	for ring: Array in rings:
		for vertex: Vector3 in ring:center+=vertex
	center/=rings.size()*rings[0].size()
	var width: int=rings[0].size()
	# The index-to-material layout mirrors the port/starboard sections.
	var groups: Array[int]=[0,1,0,2,2,2,2,2,0,1,0,0]
	for i in width:
		var surface: SurfaceTool=surfaces[groups[i]]
		var j: int=(i+1)%width
		var normals: Array=[]
		for n in range(rings.size()-1):
			var a: Vector3=rings[n][i]
			var b: Vector3=rings[n+1][i]
			var c: Vector3=rings[n+1][j]
			var d: Vector3=rings[n][j]
			var normal: Vector3=((b-a).cross(c-a)+(c-a).cross(d-a)).normalized()
			if normal.dot((a+b+c+d)*.25-center)<0:normal=-normal
			normals.append(normal)
		for n in range(rings.size()-1):
			var n0: Vector3=normals[n]
			var n1: Vector3=normals[n]
			if n>0:n0=(n0+Vector3(normals[n-1])).normalized()
			if n<normals.size()-1:n1=(n1+Vector3(normals[n+1])).normalized()
			plating_triangle(surface,[rings[n][i],rings[n+1][i],rings[n+1][j]],[n0,n1,n1],center)
			plating_triangle(surface,[rings[n][i],rings[n+1][j],rings[n][j]],[n0,n1,n0],center)
	# Transom/bow cap bands share the same cross-sectional endpoints, so paint
	# lines wrap cleanly instead of a coincident cap competing with the hull.
	for end: int in [0,rings.size()-1]:
		var r: Array=rings[end]
		for i in range(5):
			var a: Vector3=r[i]
			var b: Vector3=r[i+1]
			var c: Vector3=r[width-2-i]
			var d: Vector3=r[width-1-i]
			Geo.face(surfaces[groups[i]],a,b,c,center)
			Geo.face(surfaces[groups[i]],a,c,d,center)
	var mesh:=ArrayMesh.new()
	for surface: SurfaceTool in surfaces:
		surface.index()
		surface.commit(mesh)
	return mesh

static func plating_triangle(surface: SurfaceTool,p: Array,n: Array,center: Vector3)->void:
	var cross: Vector3=(p[1]-p[0]).cross(p[2]-p[0])
	if cross.is_zero_approx():return
	var ids: Array=[0,2,1] if cross.dot((p[0]+p[1]+p[2])/3.0-center)>0.0 else [0,1,2]
	for id: int in ids:
		surface.set_normal(n[id])
		surface.add_vertex(p[id])
