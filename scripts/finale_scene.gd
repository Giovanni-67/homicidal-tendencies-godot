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
	surface("OverheadLamp",Vector3(3.1,.055,.20),Vector3(0,3.26,-.7),lamp_mat)
	# Neutral table set piece; no tools or objects that imply a method.
	surface("Table",Vector3(2.8,.15,1.08),Vector3(0,.92,-.1),steel)
	surface("TablePedestal",Vector3(1.8,.84,.58),Vector3(0,.42,-.1),frame)
	surface("TableEdge",Vector3(2.8,.035,1.09),Vector3(0,.965,-.1),teal)
	# A single abstract covered figure supplies non-graphic story context.
	# No bindings, equipment, interactive action, or injuries are depicted.
	var shadow_shape:=tone(Color("30464a"))
	var oval:=SphereMesh.new()
	oval.radius=.5;oval.height=1.0
	shape("CoveredFigure",oval,Vector3(.21,1.12,-.10),shadow_shape,Vector3(1.48,.30,.57))
	shape("FigureHead",oval,Vector3(-.70,1.13,-.10),tone(Color("9b9890")),Vector3(.30,.30,.28))
	var veil:=surface("FrostedStagePanel",Vector3(1.4,2.6,.02),Vector3(.75,1.4,-2.75),curtain)
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pool:=luminaire("OverheadPool",Vector3(0,2.9,-.3),Color("e1dfcd"),2.3,7.5)
	pool.shadow_enabled=true
	luminaire("ColdRearGlow",Vector3(-2.7,2.4,-3.6),Color("8cbdc5"),1.3,5.5)
	luminaire("SoftEdge",Vector3(3.4,1.7,1.6),Color("789fa3"),.7,6)
	view("FinaleCamera",Vector3(-.65,1.85,5.6),Vector3(0,1.43,-.55),Color("142025"),Color("91afba"))
