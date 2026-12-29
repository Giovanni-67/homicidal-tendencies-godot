extends RefCounted
const Geo=preload("res://scripts/scenic_geometry.gd")

# All dimensions in metres. A chair's feet and seat use the same datum.
static func seat_frame(width: float, depth: float, height: float, timber: float) -> ArrayMesh:
	var parts: Array=[]
	var inset: float=timber*.65
	for x: int in [-1,1]:
		for z: int in [-1,1]:
			parts.append([Vector3(timber,height,timber),Vector3(x*(width*.5-inset),height*.5,z*(depth*.5-inset))])
		parts.append([Vector3(timber,.09,depth-inset),Vector3(x*(width*.5-inset),height-.045,0)])
		parts.append([Vector3(width-inset,.09,timber),Vector3(0,height-.045,x*(depth*.5-inset))])
	return Geo.boxes(parts)

static func court(stage: Node3D, timber: Material, dark: Material, metal: Material) -> void:
	var standard:=seat_frame(.61,.58,.37,.055)
	for prefix: String in ["Counsel","Respondent"]:
		for i in 2:
			var seat: MeshInstance3D=stage.get_node(prefix+"ChairSeat%d"%i)
			Geo.place(stage,prefix+"ChairFrame%d"%i,standard,timber,Vector3(seat.position.x,0,seat.position.z))
	var judge_seat: MeshInstance3D=stage.get_node("JudgeChairSeat")
	Geo.place(stage,"JudgeChairFrame",seat_frame(.75,.56,.41,.07),dark,Vector3(judge_seat.position.x,.40,judge_seat.position.z))
	var witness_seat:MeshInstance3D=stage.get_node("WitnessChairSeat")
	Geo.place(stage,"WitnessChairFrame",seat_frame(.61,.56,.33,.055),dark,Vector3(witness_seat.position.x,.09,witness_seat.position.z))
	# Fit veneered bench bases flush below the cushions and above the floor.
	for row in 2:
		for side: int in [-1,1]:
			var base: MeshInstance3D=stage.get_node("GalleryBase%d_%d"%[row,side])
			(base.mesh as BoxMesh).size.y=.385
			base.position.y=.1925
	# The luminous diffuser is inset in its housing; it is not a floating slab.
	var housings: Array=[]
	for z: float in [-3.8,.2,4.1]:
		housings.append([Vector3(3.34,.084,.53),Vector3(.6,4.102,z)])
	Geo.place(stage,"CourtLightHousings",Geo.boxes(housings),metal,Vector3.ZERO)


	# Window jambs and transoms read as fitted daylight openings, not pale boards.
	var casings: Array=[]
	for i in 3:
		var z: float=-3.74+float(i)*2.7
		for side: int in [-1,1]:
			casings.append([Vector3(.14,1.88,.065),Vector3(6.18,2.67,z+side*.84)])
		casings.append([Vector3(.14,.07,1.75),Vector3(6.18,3.58,z)])
		casings.append([Vector3(.10,.035,1.69),Vector3(6.16,3.12,z)])
	Geo.place(stage,"WindowCasings",Geo.boxes(casings),dark,Vector3.ZERO)
	wall_clock(stage,metal)

static func wall_clock(stage: Node3D, metal: Material) -> void:
	var at:=Vector3(3.45,2.58,6.27)
	var rim:=CylinderMesh.new()
	rim.top_radius=.28;rim.bottom_radius=.28;rim.height=.088;rim.radial_segments=32;rim.rings=0
	var case:=Geo.place(stage,"GalleryClockCase",rim,metal,at)
	case.rotation.x=PI*.5
	var face:=CylinderMesh.new()
	face.top_radius=.249;face.bottom_radius=.249;face.height=.016;face.radial_segments=32;face.rings=0
	var dial:=Geo.place(stage,"GalleryClockFace",face,stage.tone(Color("e4dfcb")),at+Vector3(0,0,-.045))
	dial.rotation.x=PI*.5
	var hands:=SurfaceTool.new()
	hands.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var angle:=float(i)*TAU/12.0
		var tick:=BoxMesh.new()
		tick.size=Vector3(.010 if i%3 else .014,.025 if i%3 else .042,.008)
		var axis:=Basis(Vector3.BACK,angle)
		hands.append_from(tick,0,Transform3D(axis,axis*Vector3(0,.206,-.057)))
	for spec: Vector2 in [Vector2(.11,.76),Vector2(.166,-1.50)]:
		var hand:=BoxMesh.new()
		hand.size=Vector3(.015,spec.x,.012)
		var axis:=Basis(Vector3.BACK,spec.y)
		hands.append_from(hand,0,Transform3D(axis,axis*Vector3(0,spec.x*.5,-.062)))
	Geo.place(stage,"GalleryClockMarks",hands.commit(),metal,at)
