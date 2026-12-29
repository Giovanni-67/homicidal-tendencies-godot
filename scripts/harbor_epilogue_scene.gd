extends "res://scripts/scenic_stage.gd"
## Abstract nighttime harbor tableau for an original story transition.
## Static scenic staging only: no vehicle handling, routes, or disposal.

var low_waterfront: Array[MeshInstance3D]=[]
var high_waterfront: Node3D
var high_detail_active:=false
const BOARD_SHOT_SECONDS:=2.15
const BOAT_ART: Array[String]=["BoatSilhouette","AftDeckInsert","ForeDeckInsert","DeckSeamInlays","BoatPaleCabin","CabinWindow","CabinOverhang","CabinWindowFrames","AftCockpitRim","BoatSafetyRails","CockpitBenchBase","CockpitBenchCushions","DockSideBumpers"]
var board_motion_active:=false
var board_motion: Tween
var board_rest:=Transform3D.IDENTITY
var boat_art_rest: Dictionary={}

func _ready() -> void:
	harbor_sky()
	var water:=ShaderMaterial.new()
	water.shader=preload("res://assets/materials/polish/harbor_water.gdshader")
	var palette=preload("res://scripts/surface_palette.gd")
	var dock:=ShaderMaterial.new()
	dock.shader=preload("res://assets/materials/polish/harbor_dock.gdshader")
	dock.set_shader_parameter("grain_tex",preload("res://assets/materials/polish/harbor_dock_grain.png"))
	var trim:=palette.surface("oak",Color("867866"))
	var hull:=tone(Color("c5cabe"),.58)
	var navy:=tone(Color("26434b"))
	var distant:=tone(Color("344650"))
	var haze:=tone(Color("52667a"))
	var warm:=tone(Color("d6b68e"))
	warm.emission_enabled=true
	warm.emission=Color("ddbd92")
	warm.emission_energy_multiplier=.5
	surface("Water",Vector3(55,.05,55),Vector3(0,-.1,-9),water)
	surface("Quayside",Vector3(20,.55,5.4),Vector3(-5,-.18,4.0),dock)
	surface("DockEdge",Vector3(20,.14,.16),Vector3(-5,.1,1.28),trim)
	var glazing:=ShaderMaterial.new()
	glazing.shader=preload("res://assets/materials/polish/harbor_cabin_glass.gdshader")
	preload("res://scripts/harbor_launch.gd").build(self,hull,navy,glazing)
	# A common distant waterfront retaining ledge grounds the facade row in
	# both tiers, rather than letting buildings appear to float on open water.
	var foundation:=surface("HarborFoundation",Vector3(44,.28,1.20),Vector3(-.2,-.025,-19.65),tone(Color("52626a"),.96))
	foundation.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	build_low_waterfront(distant,haze,warm)
	preload("res://scripts/harbor_marina_dressing.gd").build(self,warm)
	var geo=preload("res://scripts/scenic_geometry.gd")
	var caps: Array=[]
	for i in range(3):
		var x: float=-6.8+float(i)*4.3
		surface("QuayLampPost%d"%i,Vector3(.12,2.8,.12),Vector3(x,1.4,1.35),navy)
		surface("QuayLamp%d"%i,Vector3(.38,.17,.34),Vector3(x,2.83,1.35),warm)
		caps.append([Vector3(.48,.060,.45),Vector3(x,2.935,1.35)])
		caps.append([Vector3(.42,.055,.39),Vector3(x,2.73,1.35)])
		caps.append([Vector3(.23,.08,.23),Vector3(x,.145,1.35)])
		luminaire("QuayGlow%d"%i,Vector3(x,2.65,1.35),Color("dfbb87"),1.75,6.0)
	geo.place(self,"QuayLampHardware",geo.boxes(caps),navy,Vector3.ZERO)
	luminaire("MoonGlow",Vector3(4,4,-4),Color("8baec7"),1.6,15)
	var arrival:=view("HarborCamera",Vector3(-4.8,2.35,7.7),Vector3(1.45,.82,-3.5),Color("27394d"),Color("9db4cf"))
	# View from the open aft cockpit across the rail; recognizable boat framing without clipping.
	var reflection:=view("BoatCamera",Vector3(.21,1.55,.56),Vector3(4.8,.3,-9.5),Color("27394d"),Color("9db4cf"))
	for camera: Camera3D in [arrival,reflection]:
		camera.environment.ambient_light_energy=.62
	board_rest=reflection.transform
	for id: String in BOAT_ART:
		var visual:=get_node(id) as MeshInstance3D
		boat_art_rest[id]=visual.transform
	anchor_window_reflections()

# One short, entirely noninteractive cinematic shot links the two authored
# views. These are camera composition controls, never player/vehicle routes.
# Starting and ending transforms are the original fixed views. The visible
# middle shot passes above the existing set toward the quiet harbor view.
func board_camera_pose(progress: float) -> Transform3D:
	var t:=clampf(progress,0.0,1.0)
	var arrival:=get_node("HarborCamera") as Camera3D
	if t<=0.0:return arrival.transform
	if t>=1.0:return board_rest
	var camera_origin:=arrival.position.bezier_interpolate(Vector3(-2.55,2.15,4.65),Vector3(-.08,1.90,2.10),board_rest.origin,t)
	var start_aim:=arrival.position-arrival.basis.z*12.7
	var end_aim:=board_rest.origin-board_rest.basis.z*10.8
	var aim:=start_aim.bezier_interpolate(Vector3(2.6,.94,-.12),Vector3(3.5,.80,-1.6),end_aim,t)
	return Transform3D(Basis.looking_at(aim-camera_origin,Vector3.UP),camera_origin)

func begin_boarding_shot() -> void:
	cancel_boarding_shot()
	board_motion_active=true
	update_boarding_shot(0.0)
	board_motion=create_tween()
	board_motion.tween_method(update_boarding_shot,0.0,1.0,BOARD_SHOT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	board_motion.tween_callback(finish_boarding_shot)

func update_boarding_shot(progress: float) -> void:
	if not board_motion_active:return
	(get_node("BoatCamera") as Camera3D).transform=board_camera_pose(progress)
	# A subtle shared visual settling motion; the boat remains alongside the
	# quay. Every visual keeps the original local pivot, and returns exactly
	# to its authored position. No physics, movement controls or other tasks.
	var bob:=sin(progress*TAU)*.045*(1.0-progress)
	var roll:=sin(progress*TAU)*.012*(1.0-progress)
	for id: String in BOAT_ART:
		var part:=get_node(id) as MeshInstance3D
		var pose: Transform3D=boat_art_rest[id]
		pose.origin.y+=bob
		pose.basis=Basis(Vector3.RIGHT,roll)*pose.basis
		part.transform=pose

func restore_boarding_art() -> void:
	(get_node("BoatCamera") as Camera3D).transform=board_rest
	for id: String in BOAT_ART:(get_node(id) as MeshInstance3D).transform=boat_art_rest[id]

func finish_boarding_shot() -> void:
	board_motion_active=false
	board_motion=null
	restore_boarding_art()

func cancel_boarding_shot() -> void:
	if not board_motion_active:return
	if board_motion!=null:board_motion.kill()
	finish_boarding_shot()

# At the actual fixed camera distance, planar facade panels are adequate.
# Replace individual window-box triangles with two-face planes, add visible
# unlit window bays and subtle structural bands in two shared draws. The
# occupied window grid and building landmarks stay in the original places.
func build_low_waterfront(distant: Material,haze: Material,warm: Material) -> void:
	for i in range(10):
		var h: float=3.2+float((i*7)%8)*.72
		low_waterfront.append(surface("FarSkyline%d"%i,Vector3(3.6+.32*(i%3),h,1.1),Vector3(-24+float(i)*5.3,h*.5,-29),haze))
	var palette: Array[Material]=[distant,tone(Color("3e4e57")),tone(Color("465454"))]
	var rooflines: Array=[]
	var dark_bays:=SurfaceTool.new();dark_bays.begin(Mesh.PRIMITIVE_TRIANGLES)
	var windows:=SurfaceTool.new();windows.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands:=SurfaceTool.new();bands.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(12):
		var h: float=1.6+float((i*17)%7)*.62
		var x: float=-20+float(i)*3.6
		low_waterfront.append(surface("DistantBlock%d"%i,Vector3(3.1,h,2.2),Vector3(x,h*.5,-21),palette[i%3]))
		# Roof caps and occasional setbacks break up the silhouette, without
		# changing the actual building's grounded position or window anchors.
		rooflines.append([Vector3(3.17,.09,2.25),Vector3(x,h+.045,-21)])
		if i%3!=1:
			rooflines.append([Vector3(1.35,.43+.15*(i%3),1.12),Vector3(x-.32,h+.09+(.43+.15*(i%3))*.5,-21)])
		if i%4==2:rooflines.append([Vector3(.42,.34,.62),Vector3(x+.84,h+.26,-21)])
		front_panel(dark_bays,x,.24,-19.894,2.70,.30)
		for col in 4:front_panel(bands,x-1.02+col*.68,.24,-19.89,.045,.30)
		for side: int in [-1,1]:front_panel(bands,x+side*1.43,h*.5+.1,-19.89,.075,maxf(.3,h-.55))
		for row in range(1,ceili(h/.62)):
			var y: float=row*.59
			if y+.16>=h-.05:continue
			for col in 5:
				var wx: float=x-1.06+col*.54
				front_panel(dark_bays,wx,y,-19.894,.335,.265)
				if (col*17+row*31+i*7+col*row)%11<4:
					front_panel(windows,wx,y,-19.883,.18+.06*(col%2),.17)
			if y+.26<h-.10:front_panel(bands,x,y+.26,-19.89,2.88,.035)
	var geo=preload("res://scripts/scenic_geometry.gd")
	low_waterfront.append(geo.place(self,"HarborRooflines",geo.boxes(rooflines),distant,Vector3.ZERO))
	low_waterfront.append(geo.place(self,"HarborWindowBays",dark_bays.commit(),tone(Color("172735")),Vector3.ZERO))
	low_waterfront.append(geo.place(self,"HarborWindows",windows.commit(),warm,Vector3.ZERO))
	low_waterfront.append(geo.place(self,"HarborFacadeBands",bands.commit(),tone(Color("627179")),Vector3.ZERO))
	for part: MeshInstance3D in low_waterfront:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func front_panel(batch: SurfaceTool,x: float,y: float,z: float,w: float,h: float) -> void:
	var a:=Vector3(x-w*.5,y-h*.5,z)
	var b:=Vector3(x-w*.5,y+h*.5,z)
	var c:=Vector3(x+w*.5,y+h*.5,z)
	var d:=Vector3(x+w*.5,y-h*.5,z)
	for v: Vector3 in [a,b,c,a,c,d]:
		batch.set_normal(Vector3.BACK)
		batch.add_vertex(v)

# This host hook does not request or preload the optional resource. Only the
# shared explicit High architecture supplies a verified, scoped visual pack.
func set_high_detail(enabled: bool, pack: Node) -> bool:
	if not enabled:
		if is_instance_valid(high_waterfront):
			remove_child(high_waterfront)
			high_waterfront.queue_free()
		high_waterfront=null
		for part: MeshInstance3D in low_waterfront:part.show()
		high_detail_active=false
		return true
	if high_detail_active:return true
	if not is_instance_valid(pack) or not pack.has_method("make_scene"):return false
	var prepared: Node3D=pack.make_scene("harbor_waterfront_facades")
	if not is_instance_valid(prepared):return false
	# Validate the complete independent visual before hiding anything.
	var stats={"triangles":0,"surfaces":0,"bounds":AABB(),"first":true}
	if not inspect_waterfront(prepared,Transform3D.IDENTITY,stats) or not valid_waterfront(stats):
		prepared.free()
		return false
	prepared.name="HighHarborWaterfront"
	high_waterfront=prepared
	add_child(high_waterfront)
	for part: MeshInstance3D in low_waterfront:part.hide()
	high_detail_active=true
	return true

func inspect_waterfront(node: Node,parent_transform: Transform3D,stats: Dictionary) -> bool:
	if not node is Node3D or node.get_script()!=null:return false
	var world_from_root: Transform3D=parent_transform*node.transform
	if node is MeshInstance3D:
		if node.mesh==null:return false
		stats.triangles+=node.mesh.get_faces().size()/3
		stats.surfaces+=node.mesh.get_surface_count()
		var bounds: AABB=world_from_root*node.mesh.get_aabb()
		stats.bounds=bounds if stats.first else stats.bounds.merge(bounds)
		stats.first=false
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif node.get_class()!="Node3D":return false
	for child in node.get_children():
		if not inspect_waterfront(child,world_from_root,stats):return false
	return true

func valid_waterfront(stats: Dictionary) -> bool:
	if stats.first or stats.triangles<2500 or stats.triangles>14000 or stats.surfaces>12:return false
	var bounds: AABB=stats.bounds
	return bounds.position.x>=-27.5 and bounds.position.x<-23.0 and bounds.end.x>23.0 and bounds.end.x<=27.5 and bounds.position.y>=-.02 and bounds.end.y<=10.5 and bounds.position.z>=-31.5 and bounds.position.z<-29.0 and bounds.end.z>-20.0 and bounds.end.z<=-19.70

# The authored glint anchors describe this stage's local window positions.
# Metro moves the entire tableau after _ready; keep the same coordinate
# frame as the shader's world-space water and actual camera position.
func anchor_window_reflections() -> void:
	var water:=get_node("Water") as MeshInstance3D
	(water.material_override as ShaderMaterial).set_shader_parameter("harbor_origin",global_position)

# A single unlit vertex gradient gives both fixed views a soft blue-hour
# horizon. No sky cubemap, reflection probe, texture, or per-frame update.
func harbor_sky() -> void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels: Array=[[-8.0,Color("657583")],[3.0,Color("788b99")],[15.0,Color("3f566e")],[48.0,Color("1d3249")]]
	# Wrap the gradient completely around both oblique views. A backdrop
	# rectangle showed its end at the edge of the wide-angle harbor shots.
	for slice in 16:
		for i in range(levels.size()-1):
			for index: int in [0,1,2,0,2,3]:
				var top: int=1 if index in [2,3] else 0
				var edge: int=0 if index in [0,3] else 1
				var turn:=TAU*float((slice+edge)%16)/16.0
				surface.set_color(levels[i+top][1])
				surface.add_vertex(Vector3(cos(turn)*44,levels[i+top][0],-5.0+sin(turn)*44))
	var sky_mat:=tone(Color.WHITE)
	sky_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.vertex_color_use_as_albedo=true
	sky_mat.vertex_color_is_srgb=true
	sky_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var grad:=preload("res://scripts/scenic_geometry.gd").place(self,"HarborTwilight",surface.commit(),sky_mat,Vector3.ZERO)
	grad.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
