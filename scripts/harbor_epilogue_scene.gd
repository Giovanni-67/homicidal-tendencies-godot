extends "res://scripts/scenic_stage.gd"
## Abstract nighttime harbor tableau for an original story transition.
## Static scenic staging only: no vehicle handling, routes, or disposal.

func _ready() -> void:
	var water:=tone(Color("1a4352"),.48)
	var palette=preload("res://scripts/surface_palette.gd")
	var dock: Material=palette.surface("terrazzo",Color("59676e"))
	var trim:=tone(Color("71868b"))
	var hull:=tone(Color("c0ccc0"),.56)
	var navy:=tone(Color("26434b"))
	var distant:=tone(Color("26343f"))
	var haze:=tone(Color("43586c"))
	var warm:=tone(Color("d6b68e"))
	warm.emission_enabled=true
	warm.emission=Color("ddbd92")
	warm.emission_energy_multiplier=.5
	surface("Water",Vector3(55,.05,55),Vector3(0,-.1,-9),water)
	for i in range(16):
		var offset: float=sin(float(i)*2.4)*7.0
		surface("WaterGlint%d"%i,Vector3(1.4+float(i%4)*.5,.012,.065),Vector3(offset,-.061,-2.0-float(i)*1.15),trim)
	surface("Quayside",Vector3(20,.55,5.4),Vector3(-5,-.18,4.0),dock)
	surface("DockEdge",Vector3(20,.14,.16),Vector3(-5,.1,1.28),trim)
	for i in range(8):
		surface("QuaysideSeam%d"%i,Vector3(.025,.014,5.2),Vector3(-12+float(i)*2.4,.103,4),navy)
	# Deliberately stylized boat silhouette. It is a static background object.
	var body:=SphereMesh.new()
	body.radius=.5;body.height=1
	shape("BoatSilhouette",body,Vector3(2.5,.42,-1.8),hull,Vector3(5.7,1.05,1.83))
	surface("BoatDarkAccent",Vector3(3.7,.19,1.45),Vector3(2.45,.88,-1.8),navy)
	surface("BoatPaleCabin",Vector3(1.72,.77,1.27),Vector3(1.9,1.22,-1.8),hull)
	surface("CabinWindow",Vector3(1.42,.36,.045),Vector3(1.9,1.43,-1.14),navy)
	# Neutral closed scenic luggage, not an interaction or body depiction.
	var bag:=SphereMesh.new();bag.radius=.5;bag.height=1
	shape("ClosedStoryProp",bag,Vector3(4.0,.26,1.8),navy,Vector3(.60,.32,.39))
	for i in range(10):
		var distant_height: float=3.2+float((i*7)%8)*.72
		surface("FarSkyline%d"%i,Vector3(4.0,distant_height,1.1),Vector3(-24+float(i)*5.3,distant_height*.5,-29),haze)
	for i in range(12):
		var h: float=1.6+float((i*17)%7)*.62
		var x: float=-20+float(i)*3.6
		surface("DistantBlock%d"%i,Vector3(3.1,h,2.2),Vector3(x,h*.5,-21),distant)
		for j in range(2):
			surface("DistantLight%d_%d"%[i,j],Vector3(.22,.20,.025),Vector3(x-.55+float(j)*1.1,h*.7,-19.87),warm)
	for i in range(3):
		var x: float=-6.8+float(i)*4.3
		surface("QuayLampPost%d"%i,Vector3(.12,2.8,.12),Vector3(x,1.4,1.35),navy)
		surface("QuayLamp%d"%i,Vector3(.38,.17,.34),Vector3(x,2.83,1.35),warm)
		luminaire("QuayGlow%d"%i,Vector3(x,2.65,1.35),Color("dfbb87"),1.1,5.5)
	luminaire("MoonGlow",Vector3(4,4,-4),Color("8baec7"),1.6,15)
	view("HarborCamera",Vector3(-4.8,2.35,7.7),Vector3(1.45,.82,-3.5),Color("27394d"),Color("9db4cf"))
