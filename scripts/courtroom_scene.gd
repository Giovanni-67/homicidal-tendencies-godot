extends "res://scripts/scenic_stage.gd"
## Original, fixed-camera official-route courtroom tableau.
## Geometry/quiet cast posing only. Host owns all choices and route state.

const CastActor=preload("res://scripts/cast.gd")
const Palette=preload("res://scripts/surface_palette.gd")

var oak: Material
var dark_oak: Material
var cream: Material
var brass: Material
var upholstery: Material
var paper: Material

func _ready() -> void:
	oak=Palette.surface("oak",Color("9a7653"))
	dark_oak=Palette.surface("oak",Color("69482e"))
	cream=Palette.surface("enamel",Color("ded6c3"))
	brass=tone(Color("b7a36c"),.4)
	upholstery=Palette.surface("linen",Color("4b625a"))
	paper=tone(Color("e4ddd1"))
	var floor_mat: Material=Palette.surface("terrazzo",Color("a29784"))
	var ceiling: Material=Palette.surface("ceiling",Color("c6c0ac"))
	var light_mat:=tone(Color("e3e0ba"))
	light_mat.emission_enabled=true
	light_mat.emission=Color("e3e0ba")
	light_mat.emission_energy_multiplier=.7
	var window_mat:=tone(Color("a0bac2"))
	window_mat.emission_enabled=true
	window_mat.emission=Color("c0d2d6")
	window_mat.emission_energy_multiplier=.26
	surface("CourtFloor",Vector3(13,.12,13),Vector3(0,-.06,0),floor_mat)
	surface("CourtCeiling",Vector3(13,.12,13),Vector3(0,4.2,0),ceiling)
	surface("CourtRear",Vector3(13,4.2,.20),Vector3(0,2.1,-6.4),cream)
	# The outcome reverse angle sees the gallery wall; complete the enclosure.
	surface("CourtFront",Vector3(13,4.2,.20),Vector3(0,2.1,6.4),cream)
	surface("FrontPaneling",Vector3(12.6,1.15,.13),Vector3(0,.575,6.25),oak)
	surface("FrontChairRail",Vector3(12.7,.12,.18),Vector3(0,1.15,6.16),dark_oak)
	surface("FrontCrown",Vector3(12.6,.15,.18),Vector3(0,4.05,6.16),dark_oak)
	for i in range(4):
		surface("FrontTrim%d"%i,Vector3(.15,2.9,.13),Vector3(-4.8+float(i)*3.2,2.6,6.23),dark_oak)
	surface("FrontDoor",Vector3(1.20,2.4,.17),Vector3(0,1.2,6.12),dark_oak)
	surface("FrontDoorInset",Vector3(.85,1.8,.055),Vector3(0,1.25,6.01),oak)
	for side in [-1,1]:
		surface("CourtSide%d"%side,Vector3(.20,4.2,13),Vector3(side*6.4,2.1,0),cream)
		surface("SideWainscot%d"%side,Vector3(.12,1.15,12.6),Vector3(side*6.23,.575,0),oak)
		surface("SideChairRail%d"%side,Vector3(.20,.11,12.7),Vector3(side*6.19,1.15,0),dark_oak)
		surface("SideCrown%d"%side,Vector3(.20,.15,12.8),Vector3(side*6.20,4.05,0),dark_oak)
		for i in range(4):
			var z: float=-4.7+float(i)*2.7
			surface("SidePilaster%d_%d"%[side,i],Vector3(.18,3.4,.22),Vector3(side*6.21,1.7,z),dark_oak)
			if side==1 and i<3:
				surface("Window%d"%i,Vector3(.08,1.8,1.65),Vector3(6.23,2.67,z+.96),window_mat)
				surface("WindowSill%d"%i,Vector3(.26,.09,1.90),Vector3(6.16,1.75,z+.96),dark_oak)
				surface("WindowMullion%d"%i,Vector3(.12,1.8,.055),Vector3(6.17,2.67,z+.96),dark_oak)
	surface("RearPaneling",Vector3(12.6,1.50,.13),Vector3(0,.75,-6.25),oak)
	surface("RearChairRail",Vector3(12.7,.12,.18),Vector3(0,1.5,-6.16),dark_oak)
	surface("RearCrown",Vector3(12.6,.15,.18),Vector3(0,4.05,-6.16),dark_oak)
	for i in range(7):
		surface("RearTrim%d"%i,Vector3(.16,2.5,.13),Vector3(-5.75+float(i)*1.92,2.7,-6.23),dark_oak)
	for side in [-1,1]:
		var x: float=side*4.7
		surface("CourtDoor%d"%side,Vector3(1.2,2.4,.17),Vector3(x,1.2,-6.12),dark_oak)
		surface("DoorInset%d"%side,Vector3(.85,1.8,.055),Vector3(x,1.25,-6.01),oak)
		surface("DoorHandle%d"%side,Vector3(.09,.13,.07),Vector3(x+.42,1.06,-5.94),brass)
	# A fictional geometric court emblem, avoiding borrowed court seals.
	var medallion:=CylinderMesh.new()
	medallion.top_radius=.60;medallion.bottom_radius=.60;medallion.height=.09
	var emblem:=shape("OriginalCourtEmblem",medallion,Vector3(.75,3.1,-6.12),brass)
	emblem.rotation.x=PI*.5
	var disk:=CylinderMesh.new();disk.top_radius=.50;disk.bottom_radius=.50;disk.height=.08
	var inner:=shape("EmblemField",disk,Vector3(.75,3.1,-6.057),dark_oak)
	inner.rotation.x=PI*.5
	surface("EmblemAxis",Vector3(.065,.40,.05),Vector3(.75,3.1,-6.0),brass)
	surface("EmblemBeam",Vector3(.66,.045,.05),Vector3(.75,3.26,-6.0),brass)
	surface("EmblemBase",Vector3(.29,.055,.05),Vector3(.75,2.91,-6.0),brass)
	for side in [-1,1]:
		surface("EmblemScaleStem%d"%side,Vector3(.028,.18,.04),Vector3(.75+side*.31,3.16,-6.0),brass)
		surface("EmblemScalePan%d"%side,Vector3(.17,.045,.045),Vector3(.75+side*.31,3.06,-6.0),brass)
	for z in [-3.8,.2,4.1]:
		var fixture:=surface("CeilingFixture%d"%int(z*10),Vector3(3.25,.10,.46),Vector3(.6,4.04,z),light_mat)
		fixture.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Tiered dais and wood-fronted judicial furniture.
	surface("JudgeDais",Vector3(6.4,.40,3.1),Vector3(.75,.20,-4.68),dark_oak)
	surface("DaisStep",Vector3(2.0,.18,.45),Vector3(-1.35,.09,-2.94),oak)
	surface("JudgeDesk",Vector3(4.0,.96,.90),Vector3(.75,.88,-4.20),oak)
	surface("JudgeDeskTop",Vector3(4.15,.12,1.08),Vector3(.75,1.40,-4.20),dark_oak)
	surface("JudgeFolio",Vector3(.48,.045,.39),Vector3(.47,1.482,-4.45),paper,.04)
	surface("DeskNameplate",Vector3(.31,.07,.08),Vector3(1.35,1.49,-3.95),brass)
	for i in range(3):
		surface("JudgeDeskPanel%d"%i,Vector3(1.08,.58,.05),Vector3(-.65+float(i)*1.4,.88,-3.72),dark_oak)
	surface("JudgeChairBack",Vector3(.78,1.0,.10),Vector3(.75,1.43,-5.18),upholstery)
	surface("JudgeChairSeat",Vector3(.75,.12,.56),Vector3(.75,.87,-4.92),dark_oak)
	person("Judge",Vector3(.75,.98,-4.92),Color("272b31"),Color("a98e79"),true,1.0)
	court_sign("JudgePlaque","COURT",Vector3(.75,1.29,-3.64))
	# Witness station positioned on the right of the scenic-reader overlay.
	surface("WitnessRailFront",Vector3(1.85,.90,.11),Vector3(3.35,.45,-.92),oak)
	surface("WitnessRailSide",Vector3(.11,.90,1.5),Vector3(4.22,.45,-1.62),oak)
	surface("WitnessTopRail",Vector3(1.95,.095,.20),Vector3(3.35,.93,-.92),dark_oak)
	surface("WitnessSideCap",Vector3(.20,.095,1.55),Vector3(4.22,.93,-1.62),dark_oak)
	surface("WitnessPlatform",Vector3(1.85,.09,1.5),Vector3(3.35,.045,-1.62),dark_oak)
	court_sign("WitnessPlaque","WITNESS",Vector3(3.35,.75,-.845))
	var dexter: Node3D=CastActor.new()
	dexter.name="DexterWitness"
	add_child(dexter)
	dexter.position=Vector3(3.35,.09,-1.62)
	dexter.rotation.y=-.20
	dexter.setup_identity("dexter")
	# Counsel tables and their occupants are quiet static story context.
	counsel_table("Counsel",Vector3(-1.65,0,.25))
	counsel_table("Respondent",Vector3(1.02,0,1.55))
	person("CounselAttorney",Vector3(-1.95,.37,.76),Color("34414a"),Color("ac8c75"),true)
	court_sign("CourtroomPlaque","HEARING ROOM",Vector3(2.4,2.56,-6.10))
	person("RespondentAttorney",Vector3(.62,.37,2.00),Color("424b51"),Color("b79a82"),true)
	person("Mercer",Vector3(1.55,.37,2.00),Color("677a76"),Color("9d8878"),true)
	outcome_officer()
	surface("GalleryBarrier",Vector3(10.5,.10,.16),Vector3(0,1.02,3.05),dark_oak)
	for i in range(7):
		if i==3:continue
		surface("GalleryRailPost%d"%i,Vector3(.095,1.05,.095),Vector3(-5.0+float(i)*1.67,.52,3.05),oak)
	for row in range(2):
		for side in [-1,1]:
			var p:=Vector3(side*3.1,0,4.12+float(row)*1.15)
			surface("GallerySeat%d_%d"%[row,side],Vector3(4.0,.13,.58),p+Vector3(0,.45,0),upholstery)
			surface("GalleryBack%d_%d"%[row,side],Vector3(4.05,.57,.13),p+Vector3(0,.73,.31),oak)
			surface("GalleryBase%d_%d"%[row,side],Vector3(4.05,.34,.45),p+Vector3(0,.18,.03),dark_oak)
	gallery_actor("BatistaGallery","batista",Vector3(-2.30,0,4.12))
	gallery_actor("DebraGallery","debra",Vector3(2.30,0,4.12))
	for i in range(2,4):
		var side: int=-1 if i%2==0 else 1
		var x: float=side*(2.30+float(i/2)*1.15)
		person("GalleryObserver%d"%i,Vector3(x,.43,4.12),Color("53605d") if i%2==0 else Color("464d59"),Color("b19883"),true)
	# Three pools of warm judicial light and the cooler window fill.
	var key:=luminaire("CourtKey",Vector3(2.2,3.52,-1.05),Color("f3e8d7"),1.25,11)
	key.shadow_enabled=true
	luminaire("JudgeFill",Vector3(.65,3.25,-4.0),Color("e9d9bf"),.95,8)
	luminaire("GalleryFill",Vector3(-3.0,3.0,4.0),Color("dfd9cf"),.62,12)
	luminaire("WindowFill",Vector3(5.7,3.1,-.2),Color("c2dce6"),.83,10)
	var overview:=view("CourtroomCamera",Vector3(-4.1,2.60,6.1),Vector3(-.1,1.55,-2.9),Color("6a6259"),Color("d6cbbb"))
	overview.set_cull_mask_value(2,false)
	# The second camera names the official narrative beat; its subject is Mercer.
	view("WitnessCamera",Vector3(.40,2.05,-.25),Vector3(3.35,1.12,2.30),Color("6a6259"),Color("d6cbbb"))

func counsel_table(id: String, at: Vector3) -> void:
	surface(id+"Top",Vector3(2.35,.12,.94),at+Vector3(0,.77,0),oak)
	for x in [-.94,.94]:
		surface(id+"Leg"+str(x),Vector3(.15,.74,.76),at+Vector3(x,.37,0),dark_oak)
	surface(id+"Modesty",Vector3(2.02,.45,.08),at+Vector3(0,.42,-.38),dark_oak)
	for i in range(2):
		surface(id+"Paper%d"%i,Vector3(.29,.015,.38),at+Vector3(-.54+float(i)*.66,.846,.10),paper,.10 if i==0 else -.07)
	surface(id+"Folder",Vector3(.40,.038,.30),at+Vector3(.72,.86,-.13),tone(Color("8c7953")), -.07)
	for i in range(2):
		var x: float=-.54+float(i)*1.08
		surface(id+"ChairSeat%d"%i,Vector3(.61,.12,.58),at+Vector3(x,.43,.72),upholstery)
		surface(id+"ChairBack%d"%i,Vector3(.62,.67,.09),at+Vector3(x,.78,1.0),dark_oak)

func person(id: String, at: Vector3, cloth: Color, skin: Color, seated: bool, facing: float = -1.0) -> void:
	# Original stylized figures for non-cast courtroom roles; neutral pose.
	var garment:=tone(cloth)
	var skin_mat:=tone(skin)
	var dark:=tone(Color("343434"))
	var ball:=SphereMesh.new();ball.radius=.5;ball.height=1.0
	var body:=shape(id+"Torso",ball,at+Vector3(0,.44,0),garment,Vector3(.46,.64,.30))
	body.rotation.z=.025
	shape(id+"Head",ball,at+Vector3(0,.94,0),skin_mat,Vector3(.26,.34,.28))
	var hair_size: Vector3=Vector3(.265,.125,.26) if id.hash()%2==0 else Vector3(.28,.18,.265)
	shape(id+"Hair",ball,at+Vector3(0,1.045,-facing*.025),dark,hair_size)
	shape(id+"HairBack",ball,at+Vector3(0,.99,-facing*.085),dark,Vector3(.245,.24,.12))
	shape(id+"Nose",ball,at+Vector3(0,.935,facing*.13),skin_mat,Vector3(.052,.07,.074))
	for side in [-1,1]:
		shape(id+"Eye%d"%side,ball,at+Vector3(side*.061,.98,facing*.133),dark,Vector3(.034,.018,.016))
	shape(id+"Neck",ball,at+Vector3(0,.72,0),skin_mat,Vector3(.14,.19,.15))
	for side in [-1,1]:
		shape(id+"Shoulder%d"%side,ball,at+Vector3(side*.23,.55,0),garment,Vector3(.17,.31,.22))
		shape(id+"Arm%d"%side,ball,at+Vector3(side*.26,.35,facing*.13),garment,Vector3(.13,.32,.17))
		if seated:
			shape(id+"Knee%d"%side,ball,at+Vector3(side*.11,.02,facing*.15),dark,Vector3(.20,.21,.38))

func court_sign(id: String, caption: String, at: Vector3) -> void:
	var panel:=surface(id+"Backing",Vector3(maxf(.52,float(caption.length())*.052),.18,.04),at,dark_oak)
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label:=Label3D.new()
	label.name=id
	label.text=caption
	label.font_size=42
	label.pixel_size=.0017
	label.outline_size=0
	label.modulate=Color("d4c795")
	label.position=at+Vector3(0,0,.025)
	label.shaded=false
	add_child(label)
func gallery_actor(id: String, identity: String, at: Vector3) -> void:
	# Familiar existing attendees are silent observers, not new story beats.
	var actor: Node3D=CastActor.new()
	actor.name=id
	add_child(actor)
	actor.position=at
	actor.rotation.y=PI
	actor.setup_identity(identity)
	actor.seat_for_review()
	actor.set_activity("Idle")
func outcome_officer() -> void:
	# Neutral uniformed court extra visible only in the custody-decision view.
	# No equipment, physical contact, animation, or arrest mechanics.
	var at:=Vector3(2.82,.72,2.00)
	person("CourtOfficer",at,Color("314955"),Color("ac907c"),false)
	var garment:=tone(Color("314955"))
	var shoe:=tone(Color("282d30"))
	var skin:=tone(Color("ac907c"))
	var ball:=SphereMesh.new();ball.radius=.5;ball.height=1.0
	for side in [-1,1]:
		shape("CourtOfficerLeg%d"%side,ball,at+Vector3(side*.12,-.28,0),garment,Vector3(.22,.80,.23))
		shape("CourtOfficerShoe%d"%side,ball,Vector3(at.x+side*.12,.10,at.z-.05),shoe,Vector3(.23,.20,.36))
		shape("CourtOfficerHand%d"%side,ball,at+Vector3(side*.26,.19,-.13),skin,Vector3(.11,.16,.12))
	surface("CourtOfficerCollar",Vector3(.18,.045,.035),at+Vector3(0,.66,-.14),shoe)
	surface("CourtOfficerAccent",Vector3(.095,.04,.025),at+Vector3(.09,.53,-.15),brass)
	for child in get_children():
		if child is MeshInstance3D and str(child.name).begins_with("CourtOfficer"):
			child.layers=2
			child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF