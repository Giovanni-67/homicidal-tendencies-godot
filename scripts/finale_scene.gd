extends "res://scripts/scenic_stage.gd"
## A non-interactive theatrical vignette, explicitly instantiated by the
## chapter controller only. No actions, route logic, or procedural detail.

func _ready() -> void:
	var palette=preload("res://scripts/surface_palette.gd")
	var walls: Material=palette.surface("enamel",Color("354548"))
	var floor_mat: Material=palette.surface("terrazzo",Color("526367"))
	var frame:=tone(Color("192326"))
	var steel:=tone(Color("768384"), .55)
	var teal:=tone(Color("527779"))
	var curtain:=tone(Color(.60,.76,.76,.27), .32)
	curtain.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	curtain.cull_mode=BaseMaterial3D.CULL_DISABLED
	var lamp_mat:=tone(Color("c5dcd5"), .55)
	lamp_mat.emission_enabled=true
	lamp_mat.emission=Color("b7cfcb")
	lamp_mat.emission_energy_multiplier=.35
	surface("Floor",Vector3(10,.12,10),Vector3(0,-.06,0),floor_mat)
	surface("Rear",Vector3(10,3.8,.18),Vector3(0,1.8,-4.6),walls)
	surface("Ceiling",Vector3(10,.12,10),Vector3(0,3.7,0),frame)
	for side in [-1,1]:
		surface("SideWall%d"%side,Vector3(.18,3.8,9.3),Vector3(side*4.9,1.8,0),walls)
		surface("RearPillar%d"%side,Vector3(.22,3.8,.24),Vector3(side*3.05,1.8,-4.4),frame)
		for row in range(3):
			surface("WallSeam%d_%d"%[side,row],Vector3(.025,3.6,.06),Vector3(side*4.79,1.8,-3.6+float(row)*2.5),frame)
	# Architectural panels are cinematic scrims, not part of a gameplay system.
	for side in [-1,1]:
		for i in range(5):
			var x: float=side*(2.55+i*.32)
			var z: float=-2.4+i*.052
			var panel:=surface("ScenicScrim%d_%d"%[side,i],Vector3(.38,2.8,.016),Vector3(x,1.4,z),curtain,side*.14*(1 if i%2==0 else -1))
			panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface("RearPanel",Vector3(3.8,2.5,.16),Vector3(0,1.65,-4.43),teal)
	for i in range(3):
		surface("RearWindowBar%d"%i,Vector3(.055,2.45,.045),Vector3((i-1)*1.18,1.65,-4.31),frame)
	# Ceiling rods carry the practical light; scrims hang from wall-mounted tracks.
	var kit=preload("res://scripts/scenic_geometry.gd")
	var mounts: Array=[[Vector3(3.18,.105,.30),Vector3(0,3.31,-.7)]]
	for side: int in [-1,1]:
		mounts.append([Vector3(.04,.32,.045),Vector3(side*1.18,3.50,-.7)])
		mounts.append([Vector3(2.50,.075,.32),Vector3(side*3.55,2.82,-2.3)])
		mounts.append([Vector3(.045,.89,.045),Vector3(side*3.2,3.23,-2.3)])
		mounts.append([Vector3(.045,.89,.045),Vector3(side*4.35,3.23,-2.3)])
	mounts.append([Vector3(1.53,.09,.08),Vector3(.75,2.73,-2.75)])
	for x: float in [.09,1.41]:
		mounts.append([Vector3(.045,.94,.045),Vector3(x,3.2,-2.75)])
	kit.place(self,"CeilingHardware",kit.boxes(mounts),frame,Vector3.ZERO)
	surface("OverheadLamp",Vector3(3.1,.055,.20),Vector3(0,3.26,-.7),lamp_mat)
	# Neutral table set piece; no tools or objects that imply a method.
	surface("Table",Vector3(2.8,.15,1.08),Vector3(0,.92,-.1),steel)
	surface("TablePedestal",Vector3(1.8,.85,.58),Vector3(0,.425,-.1),frame)
	surface("TableEdge",Vector3(2.8,.035,1.09),Vector3(0,.965,-.1),teal)
	# Window surround and grained wall base give an architectural scale reference.
	var surround: Array=[]
	for side: int in [-1,1]:
		surround.append([Vector3(.085,2.68,.18),Vector3(side*1.91,1.65,-4.39)])
		surround.append([Vector3(3.90,.085,.18),Vector3(0,1.65+side*1.29,-4.39)])
		surround.append([Vector3(.095,.13,9.3),Vector3(side*4.78,.065,0)])
	surround.append([Vector3(9.6,.13,.10),Vector3(0,.065,-4.46)])
	kit.place(self,"WallFinish",kit.boxes(surround),frame,Vector3.ZERO)
	# A quiet, non-interactive conversation across a neutral table. Reuse
	# the same original seated character already rendered in the courtroom;
	# his static mesh uses the existing materials and needs no new assets.
	var chair_x:=.95
	var chair_z:=-1.17
	var chair_members:Array=[]
	for x in [-.245,.245]:
		for z in [-.23,.23]:
			chair_members.append([Vector3(.055,.42,.055),Vector3(chair_x+x,.21,chair_z+z)])
	kit.place(self,"DialogueChairFrame",kit.boxes(chair_members),frame,Vector3.ZERO)
	surface("DialogueChairSeat",Vector3(.58,.09,.55),Vector3(chair_x,.465,chair_z),teal)
	surface("DialogueChairBack",Vector3(.55,.79,.09),Vector3(chair_x,.815,chair_z-.27),teal)
	var mercer:Node3D=preload("res://assets/court-extras/Mercer.glb").instantiate()
	mercer.name="MercerDialogue"
	add_child(mercer)
	# The baked pose's lowest shoe vertex is at y=.4117. Feet rest on the
	# floor; the actor's seat is not part of the tabletop or a gameplay prop.
	mercer.position=Vector3(chair_x,-.4117,chair_z)
	mercer.rotation.y=-.18
	var veil:=surface("FrostedStagePanel",Vector3(1.4,2.6,.02),Vector3(.75,1.4,-2.75),curtain)
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pool:=luminaire("OverheadPool",Vector3(.6,2.9,.7),Color("e1dfcd"),2.3,7.5)
	pool.shadow_enabled=true
	luminaire("ColdRearGlow",Vector3(-2.7,2.4,-3.6),Color("8cbdc5"),1.3,5.5)
	luminaire("SoftEdge",Vector3(2.7,1.9,1.6),Color("9eb8bd"),.95,6)
	# Eye-level dialogue framing, with the seated face on the unobstructed
	# right-hand side of the original scenic reader. No confrontation action.
	view("FinaleCamera",Vector3(-.7,1.55,3.75),Vector3(-.12,1.24,-.88),Color("142025"),Color("91afba"))
