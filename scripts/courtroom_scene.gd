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

# High art is a scene-local optional visual replacement. It never requests a
# pack itself or changes any camera, collision, character identity or saves.
const HIGH_CAST := [
	{"id":"judge_high","low":"Judge","visual":"HighJudgeVisual","max_triangles":25000,"max_surfaces":8},
	{"id":"gallery_observer_high","low":"GalleryObserver2","visual":"HighGalleryObserverVisual","max_triangles":17000,"max_surfaces":7},
	{"id":"counsel_attorney_high","low":"CounselAttorney","visual":"HighCounselAttorneyVisual","max_triangles":21000,"max_surfaces":6,"reuse_original_materials":true},
]
const HIGH_POSE_TOLERANCE := .005 # five mm; exact reviewed source is closer
# The same original station, relocated beside the bench and facing the
# courtroom. Rotate its furnished footprint, rather than moving only Dexter.
const WITNESS_OLD_ORIGIN:=Vector3(3.35,0,-1.62)
const WITNESS_ORIGIN:=Vector3(4.75,0,-3.58)
const WITNESS_YAW:=-PI*.5
var high_detail_active:=false
var high_cast_visuals: Array[Node3D]=[]
var low_cast_visibility: Dictionary={}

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
	# Move the complete bench forward and expose the judge's torso above
	# the desk, without changing the floor datum or using an oversized actor.
	surface("JudgeDais",Vector3(6.4,.40,3.1),Vector3(.75,.20,-3.98),dark_oak)
	surface("DaisStep",Vector3(2.0,.18,.45),Vector3(-1.35,.09,-2.24),oak)
	# The original dais remains grounded; a lower working surface and forward
	# bench placement expose the actual seated judge rather than a tiny face
	# lost behind the bench. Chair, figure and documents move together.
	surface("JudgeDesk",Vector3(4.0,.70,.90),Vector3(.75,.75,-3.02),oak)
	surface("JudgeDeskTop",Vector3(4.15,.12,1.08),Vector3(.75,1.16,-3.02),dark_oak)
	surface("JudgeFolio",Vector3(.48,.045,.39),Vector3(.47,1.2425,-3.27),paper,.04)
	surface("DeskNameplate",Vector3(.31,.07,.08),Vector3(1.35,1.255,-2.77),brass)
	for i in range(3):
		surface("JudgeDeskPanel%d"%i,Vector3(1.08,.46,.05),Vector3(-.65+float(i)*1.4,.75,-2.54),dark_oak)
	surface("JudgeChairBack",Vector3(.78,.76,.10),Vector3(.75,1.31,-4.0),upholstery)
	surface("JudgeChairSeat",Vector3(.75,.12,.56),Vector3(.75,.87,-3.74),dark_oak)
	court_extra("Judge",Vector3(.75,.40,-3.74),-.48)
	court_sign("JudgePlaque","COURT",Vector3(.75,1.045,-2.46))
	# Build the original fitted station in its authored local envelope;
	# the complete furniture/cast set is redirected beside the judge below.
	surface("WitnessRailFront",Vector3(1.85,.90,.11),Vector3(3.35,.45,-.92),oak)
	surface("WitnessRailSide",Vector3(.11,.90,1.5),Vector3(4.22,.45,-1.62),oak)
	surface("WitnessTopRail",Vector3(1.95,.095,.20),Vector3(3.35,.93,-.92),dark_oak)
	surface("WitnessSideCap",Vector3(.20,.095,1.55),Vector3(4.22,.93,-1.62),dark_oak)
	surface("WitnessPlatform",Vector3(1.85,.09,1.5),Vector3(3.35,.045,-1.62),dark_oak)
	court_sign("WitnessPlaque","WITNESS",Vector3(3.35,.73,-.845),0.0,true)
	# Fitted witness writing surface and the record before the court make
	# Dexter's position unmistakable in the actual testimony composition.
	surface("WitnessWritingLedge",Vector3(1.86,.075,.40),Vector3(3.35,1.015,-1.04),dark_oak)
	surface("WitnessFolio",Vector3(.34,.025,.24),Vector3(3.10,1.065,-1.04),paper,.035)
	var dexter: Node3D=CastActor.new()
	dexter.name="DexterWitness"
	add_child(dexter)
	dexter.position=Vector3(3.35,.09,-1.43)
	dexter.rotation.y=-.20
	dexter.setup_identity("dexter")
	surface("WitnessChairSeat",Vector3(.61,.12,.56),Vector3(3.35,.48,-2.06),upholstery)
	surface("WitnessChairBack",Vector3(.62,.62,.09),Vector3(3.35,.80,-2.335),dark_oak)
	# Counsel tables and their occupants are quiet static story context.
	# Match each static seated mesh to the chair, not inside the tabletop.
	# Keep counsel's seats with their tables but closer to the bench. This
	# frees the near-side camera aisle and avoids oversized foreground backs
	# competing with the judge, witness and jury.
	counsel_table("Counsel",Vector3(-1.65,0,-.25))
	counsel_table("Respondent",Vector3(1.02,0,-.20))
	court_extra("CounselAttorney",Vector3(-2.19,0,.47),PI-.20)
	court_sign("CourtroomPlaque","HEARING ROOM",Vector3(2.4,2.56,-6.10))
	court_extra("RespondentAttorney",Vector3(.48,0,.52),PI+.09)
	court_extra("Mercer",Vector3(1.56,0,.52),PI+.13)
	court_extra("CourtOfficer",Vector3(2.82,0,.55),PI+.28,true)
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
	# Six quiet original static jurors in two staggered, grounded rows.
	# The raised rear platform makes the six separate heads readable; all
	# figures remain silent scenery, not a jury simulation or new choice.
	surface("JuryBoxBase",Vector3(.53,.385,3.35),Vector3(4.99,.1925,-.80),dark_oak)
	surface("JuryBoxSeat",Vector3(.58,.13,3.35),Vector3(4.99,.45,-.80),upholstery)
	surface("JuryBoxBack",Vector3(.09,.64,3.37),Vector3(5.28,.77,-.80),oak)
	surface("JuryRearPlatform",Vector3(.81,.30,3.57),Vector3(5.80,.15,-.80),dark_oak)
	surface("JuryRearBase",Vector3(.52,.385,3.35),Vector3(5.85,.4925,-.80),dark_oak)
	surface("JuryRearSeat",Vector3(.56,.13,3.35),Vector3(5.85,.75,-.80),upholstery)
	surface("JuryRearBack",Vector3(.10,.64,3.37),Vector3(6.15,1.07,-.80),oak)
	surface("JuryBoxRail",Vector3(.11,.68,3.50),Vector3(4.37,.34,-.80),oak)
	surface("JuryBoxRailTop",Vector3(.12,.09,3.57),Vector3(4.37,.70,-.80),dark_oak)
	for z in [-2.56,.96]:
		surface("JuryBoxPost%d"%int(z*100),Vector3(1.83,.75,.095),Vector3(5.26,.375,z),dark_oak)
	# Preserve the same legible wall plaque outside the seated head line.
	court_sign("JuryBoxPlaque","JURY BOX",Vector3(6.28,1.50,-2.95),-PI*.5,true)
	court_extra("GalleryObserver2",Vector3(4.99,0,-1.55),-PI*.5)
	court_extra("GalleryObserver3",Vector3(4.99,0,-.58),-PI*.5)
	court_extra("JurorOlive",Vector3(4.99,0,.39),-PI*.5)
	court_extra("JurorCharcoal",Vector3(5.85,.30,-2.03),-PI*.5)
	court_extra("JurorOchre",Vector3(5.85,.30,-1.06),-PI*.5)
	court_extra("JurorIndigo",Vector3(5.85,.30,-.09),-PI*.5)
	# Three pools of warm judicial light and the cooler window fill.
	var key:=luminaire("CourtKey",Vector3(2.2,3.52,-1.05),Color("f3e8d7"),1.25,11)
	key.shadow_enabled=true
	luminaire("JudgeFill",Vector3(.65,3.25,-4.0),Color("e9d9bf"),.95,8)
	luminaire("GalleryFill",Vector3(-3.0,3.0,4.0),Color("dfd9cf"),.62,12)
	luminaire("WindowFill",Vector3(5.7,3.1,-.2),Color("c2dce6"),.83,10)
	# A closer side-aisle composition uses less empty ceiling and gives
	# the standing witness and judge more readable scale. Keep the witness
	# station and jury in the same authored geometry beside the reader.
	var overview:=view("CourtroomCamera",Vector3(-4.2,2.30,.45),Vector3(.72,1.07,-2.9),Color("6a6259"),Color("d6cbbb"))
	court_camera_fov(overview,54.0)
	overview.set_cull_mask_value(2,false)
	# A different, more lateral angle places the judge, seated witness
	# and respondent within the actual ruling composition. The officer
	# remains outcome-only; no actor or furniture has been moved.
	var outcome:=view("WitnessCamera",Vector3(-3.65,2.33,-.90),Vector3(.65,1.03,-3.0),Color("6a6259"),Color("d6cbbb"))
	court_camera_fov(outcome,59.0)
	# A quiet, closer view of the court and filed record, not a return to
	# the unrelated Metro camera. This is presentation of the same saved
	# outcome and never a replay of testimony or new actor action.
	var closing:=view("CourtClosingCamera",Vector3(-2.7,2.04,-1.6),Vector3(.10,1.10,-3.30),Color("6a6259"),Color("d6cbbb"))
	court_camera_fov(closing,43.0)
	closing.set_cull_mask_value(2,false)

	preload("res://scripts/final_set_grounding.gd").court(self,oak,dark_oak,tone(Color("50554d"),.56))
	build_courtroom_furniture()
	position_witness_station()
	# The judge naturally addresses the counsel table. Keep the chair
	# assembly aligned with the same actual pose and supported floor datum.
	var pivot:=Vector3(.75,.87,-3.74)
	var chair_axis:=Basis(Vector3.UP,-.48)
	for id:String in ["JudgeChairSeat","JudgeChairBack","JudgeChairFrame"]:
		var part:=get_node(id) as MeshInstance3D
		part.position=pivot+chair_axis*(part.position-pivot)
		part.basis=chair_axis*part.basis

# A fixed horizontal field at smaller aspect ratios retains the judge and
# jury horizontally. At the authored 16:10 canvas projection is unchanged.
func court_camera_fov(camera:Camera3D,vertical:float)->void:
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.fov=rad_to_deg(2.0*atan(tan(deg_to_rad(vertical)*.5)*1.6))

func witness_point(authored:Vector3)->Vector3:
	return WITNESS_ORIGIN+Basis(Vector3.UP,WITNESS_YAW)*(authored-WITNESS_OLD_ORIGIN)

func position_witness_station()->void:
	for id:String in ["WitnessRailFront","WitnessRailSide","WitnessTopRail","WitnessSideCap",
		"WitnessPlatform","WitnessPlaqueBacking","WitnessPlaque","WitnessWritingLedge",
		"WitnessFolio","WitnessChairSeat","WitnessChairBack","WitnessChairFrame"]:
		var piece:=get_node(id) as Node3D
		piece.position=witness_point(piece.position)
		piece.basis=Basis(Vector3.UP,WITNESS_YAW)*piece.basis
	# A low sign on the front rail would now be hidden behind the actual
	# judge bench. Place that same original plaque upright, supported by
	# the writing ledge at its near corner, clear of the witness folio.
	var backing:=get_node("WitnessPlaqueBacking") as MeshInstance3D
	var caption:=get_node("WitnessPlaque") as Label3D
	var ledge:=get_node("WitnessWritingLedge") as MeshInstance3D
	var ledge_bounds:AABB=ledge.transform*ledge.get_aabb()
	backing.position=Vector3(4.03,ledge_bounds.end.y+.12,-3.15)
	caption.position=backing.position+backing.basis*Vector3(0,0,.025)
	set_courtroom_pose("courtroom")

func set_courtroom_pose(kind:String)->void:
	var actor:Node3D=get_node("DexterWitness")
	# Face the actual bench/counsel (not the jurors or side wall). The
	# chair/rail are rotated as one fitted station to support both poses.
	actor.rotation.y=WITNESS_YAW+.10
	# The existing two official beats reuse the same stage and cast. Standing
	# testimony and seated outcome are presentation only; never save here.
	if kind in ["courtroom_outcome","courtroom_closing"]:
		actor.position=witness_point(Vector3(3.35,.09,-2.06))
		if not actor.seated:
			actor.seat_for_review()
			actor.set_activity("Idle")
	else:
		actor.position=witness_point(Vector3(3.35,.09,-1.43))
		if actor.seated:
			actor.seated=false
			actor.set_activity("Idle")
			actor.root_model.position=actor.rest_position
			actor.sample_pose(.2)

func counsel_table(id: String, at: Vector3) -> void:
	surface(id+"Top",Vector3(2.35,.12,.94),at+Vector3(0,.77,0),oak)
	for x in [-.94,.94]:
		surface(id+"Leg"+str(x),Vector3(.15,.74,.76),at+Vector3(x,.37,0),dark_oak)
	surface(id+"Modesty",Vector3(2.02,.45,.08),at+Vector3(0,.42,-.38),dark_oak)
	for i in range(2):
		surface(id+"Paper%d"%i,Vector3(.29,.015,.38),at+Vector3(-.54+float(i)*.66,.8375,.10),paper,.10 if i==0 else -.07)
	surface(id+"Folder",Vector3(.40,.038,.30),at+Vector3(.72,.849,-.13),tone(Color("8c7953")), -.07)
	for i in range(2):
		var x: float=-.54+float(i)*1.08
		surface(id+"ChairSeat%d"%i,Vector3(.61,.12,.58),at+Vector3(x,.43,.72),upholstery)
		surface(id+"ChairBack%d"%i,Vector3(.62,.67,.09),at+Vector3(x,.78,1.0),dark_oak)

func court_extra(id: String, at: Vector3, yaw: float, outcome_only: bool = false) -> void:
	# Offline-posed portraits are small static meshes, not seven additional animated cast rigs.
	var portrait: PackedScene=load("res://assets/court-extras/"+id+".glb")
	var figure:=portrait.instantiate() as Node3D
	figure.name=id
	add_child(figure)
	figure.position=at
	figure.rotation.y=yaw
	# All positions specify a floor datum. The seated meshes have posed
	# local feet above their origin, so align their actual mesh bounds.
	var meshes:=figure.find_children("*","MeshInstance3D",true,false)
	if figure is MeshInstance3D:meshes.append(figure)
	var bottom:=INF
	for mesh:MeshInstance3D in meshes:
		var box:=mesh.get_aabb()
		for i in 8:bottom=minf(bottom,figure.to_local(mesh.to_global(box.get_endpoint(i))).y)
	if is_finite(bottom):figure.position.y=at.y-bottom
	# New quiet distant jurors never add dynamic shadow casters; keep
	# the established lighting and only the new bounded visible meshes.
	if id.begins_with("Juror"):
		for mesh in meshes:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if outcome_only:
		for mesh in meshes:
			mesh.layers=2
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Deliberately accept only one baked posed mesh, not new rigs, animation,
# collision, lighting, cameras or behavior. The caller owns verified bytes.
func static_court_mesh(figure:Node3D) -> MeshInstance3D:
	if not is_instance_valid(figure):return null
	var nodes:Array[Node]=[figure]
	for child in figure.find_children("*","",true,false):nodes.append(child)
	for node in nodes:
		if node.get_script()!=null or node is CollisionObject3D or node is Skeleton3D or node is AnimationPlayer or node is Camera3D or node is Light3D:return null
	var meshes:=figure.find_children("*","MeshInstance3D",true,false)
	if figure is MeshInstance3D:meshes.push_front(figure)
	if meshes.size()!=1:return null
	var mesh:MeshInstance3D=meshes[0]
	return mesh if mesh.mesh is ArrayMesh else null

func court_mesh_bounds(figure:Node3D, mesh:MeshInstance3D) -> AABB:
	return (figure.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb()

func high_cast_compatible(low:Node3D, high:Node3D, spec:Dictionary) -> bool:
	var reference:=static_court_mesh(low)
	var candidate:=static_court_mesh(high)
	if not is_instance_valid(reference) or not is_instance_valid(candidate):return false
	var candidate_mesh:=candidate.mesh as ArrayMesh
	var reference_mesh:=reference.mesh as ArrayMesh
	var count:=candidate_mesh.get_surface_count()
	var reuse_original_materials:bool=spec.get("reuse_original_materials",false)
	if count!=reference_mesh.get_surface_count() or count>int(spec.max_surfaces):return false
	var triangles:=0
	var baseline_triangles:=0
	for i in count:
		var mat:=candidate_mesh.surface_get_material(i) as StandardMaterial3D
		var base_mat:=reference_mesh.surface_get_material(i) as StandardMaterial3D
		if not is_instance_valid(mat) or not is_instance_valid(base_mat) or mat.resource_name!=base_mat.resource_name:return false
		if reuse_original_materials:
			# Scoped counsel geometry has no downloaded textures; the exact
			# already resident original materials are attached only after the
			# ordered material and pose-envelope checks succeed.
			if mat.albedo_texture!=null or base_mat.albedo_texture==null:return false
		elif base_mat.albedo_texture and not mat.albedo_texture:return false
		if mat.albedo_texture and (mat.albedo_texture.get_width()>1024 or mat.albedo_texture.get_height()>1024):return false
		triangles+=int(candidate_mesh.surface_get_array_index_len(i)/3.0)
		baseline_triangles+=int(reference_mesh.surface_get_array_index_len(i)/3.0)
	if triangles<=baseline_triangles or triangles>int(spec.max_triangles):return false
	var base_bounds:=court_mesh_bounds(low,reference)
	var next_bounds:=court_mesh_bounds(high,candidate)
	if (base_bounds.position-next_bounds.position).abs().length()>HIGH_POSE_TOLERANCE or (base_bounds.end-next_bounds.end).abs().length()>HIGH_POSE_TOLERANCE:return false
	# Same existing floor datum, unchanged yaw/scale. Correct only a sub-mm/mm
	# difference in baked local foot bounds after validating the whole envelope.
	high.position.y+=base_bounds.position.y-next_bounds.position.y
	candidate.layers=reference.layers
	candidate.cast_shadow=reference.cast_shadow
	if reuse_original_materials:
		for i in count:candidate.set_surface_override_material(i,reference_mesh.surface_get_material(i))
	return true

func discard_high_cast(pending:Array[Node3D]) -> void:
	for figure in pending:
		if not is_instance_valid(figure):continue
		if figure.get_parent()==self:remove_child(figure)
		figure.free()

func set_high_detail(enabled:bool, pack:Node) -> bool:
	if not enabled:
		set_courtroom_furniture_detail(false)
		discard_high_cast(high_cast_visuals)
		high_cast_visuals.clear()
		for name in low_cast_visibility:
			var low:=get_node_or_null(NodePath(name)) as Node3D
			if is_instance_valid(low):low.visible=low_cast_visibility[name]
		low_cast_visibility.clear()
		high_detail_active=false
		return true
	if high_detail_active:return true
	if not is_instance_valid(pack) or pack.get("scope")!="courtroom" or pack.get("status")!="ready" or not pack.has_method("make_scene"):return false
	var pending:Array[Node3D]=[]
	var visibility:Dictionary={}
	for spec in HIGH_CAST:
		var low:=get_node_or_null(NodePath(spec.low)) as Node3D
		if not is_instance_valid(low):discard_high_cast(pending);return false
		var variant:Node3D=pack.make_scene(spec.id)
		if not is_instance_valid(variant) or variant.get_parent()!=null:
			discard_high_cast(pending)
			return false
		variant.name=spec.visual
		variant.visible=false
		add_child(variant)
		variant.transform=low.transform
		pending.append(variant)
		if not high_cast_compatible(low,variant,spec):discard_high_cast(pending);return false
		CourtHighArt.dress(static_court_mesh(variant),spec.low)
		visibility[spec.low]=low.visible
	# The furniture accents share the scene-local High activation. No Low
	# model is hidden until both replacements and accent preparation succeed.
	if not set_courtroom_furniture_detail(true):
		set_courtroom_furniture_detail(false)
		discard_high_cast(pending)
		return false
	for i in HIGH_CAST.size():
		var low:=get_node(NodePath(HIGH_CAST[i].low)) as Node3D
		pending[i].visible=low.visible
		low.visible=false
	high_cast_visuals=pending
	low_cast_visibility=visibility
	high_detail_active=true
	return true

func court_sign(id: String, caption: String, at: Vector3, yaw:float=0.0, prominent: bool=false) -> void:
	var width:=maxf(.92,float(caption.length())*.095) if prominent else maxf(.52,float(caption.length())*.052)
	var panel:=surface(id+"Backing",Vector3(width,.24 if prominent else .18,.04),at,dark_oak,yaw)
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label:=Label3D.new()
	label.name=id
	label.text=caption
	label.font_size=64 if prominent else 42
	label.pixel_size=.0025 if prominent else .0017
	label.outline_size=0
	label.modulate=Color("d4c795")
	label.position=at+Basis(Vector3.UP,yaw)*Vector3(0,0,.025)
	label.rotation.y=yaw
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

# Original joinery using the existing approved materials. Dimensions retain
# the authored chair and bench envelopes; furniture never moves a cast actor.
const FurnitureGeo=preload("res://scripts/scenic_geometry.gd")
const CourtHighArt=preload("res://scripts/court_high_art.gd")

func furniture_bevel_box(size: Vector3, edge: float) -> ArrayMesh:
	var half:=size*.5
	var bevel:=minf(edge,minf(half.x,minf(half.y,half.z))*.45)
	var rings: Array=[]
	for i in 4:
		var cap:=i==0 or i==3
		var x:=half.x-(bevel*.75 if cap else 0.0)
		var y:=half.y-(bevel*.75 if cap else 0.0)
		var z: float=[-half.z,-half.z+bevel,half.z-bevel,half.z][i]
		var cut:=bevel*(.30 if cap else .75)
		rings.append([Vector3(-x+cut,-y,z),Vector3(x-cut,-y,z),Vector3(x,-y+cut,z),Vector3(x,y-cut,z),Vector3(x-cut,y,z),Vector3(-x+cut,y,z),Vector3(-x,y-cut,z),Vector3(-x,-y+cut,z)])
	return FurnitureGeo.loft(rings)

func furniture_batch(parts: Array) -> ArrayMesh:
	var batch:=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		batch.append_from(furniture_bevel_box(part[0],part[2]),0,Transform3D(Basis.IDENTITY,part[1]))
	return batch.commit()

func furniture_frame(width: float, height: float, thickness: float, stile: float, lower: float, upper: float, bevel: float) -> ArrayMesh:
	var parts: Array=[]
	for side: float in [-1.0,1.0]:
		parts.append([Vector3(stile,height,thickness),Vector3(side*(width-stile)*.5,0,0),bevel])
	parts.append([Vector3(width-2.0*stile,lower,thickness),Vector3(0,-(height-lower)*.5,0),bevel])
	parts.append([Vector3(width-2.0*stile,upper,thickness),Vector3(0,(height-upper)*.5,0),bevel])
	return furniture_batch(parts)

func build_courtroom_furniture() -> void:
	# Shared bevels and distinct recessed rear veneer/front upholstery give
	# the foreground chairs a fitted silhouette under either graphics tier.
	var timber:=Palette.surface("oak",Color("c4a180"))
	var veneer:=Palette.surface("oak",Color("ad8967"))
	var cushion:=Palette.surface("linen",Color("596e62"))
	var seat_mesh:=furniture_bevel_box(Vector3(.61,.12,.58),.025)
	var back_mesh:=furniture_frame(.62,.67,.09,.067,.093,.1,.012)
	var inserts: Array=[]
	var padding: Array=[]
	for prefix in ["Counsel","Respondent"]:
		for i in 2:
			var seat:=get_node(prefix+"ChairSeat%d"%i) as MeshInstance3D
			var back:=get_node(prefix+"ChairBack%d"%i) as MeshInstance3D
			seat.mesh=seat_mesh
			seat.material_override=cushion
			back.mesh=back_mesh
			back.material_override=timber
			# Both inserts fit inside the frame opening; padding faces the table
			# and the recessed timber panel reads from the reverse court angle.
			inserts.append([Vector3(.488,.479,.041),back.position+Vector3(0,-.0035,.018),.008])
			padding.append([Vector3(.488,.479,.046),back.position+Vector3(0,-.0035,-.020),.010])
	FurnitureGeo.place(self,"ChairBackPanels",furniture_batch(inserts),veneer,Vector3.ZERO)
	FurnitureGeo.place(self,"ChairBackPadding",furniture_batch(padding),cushion,Vector3.ZERO)
	# The built-in bench retains its full sightline bounds. The relief is
	# composed of real frame members surrounding shallow recessed panels.
	var top:=get_node("JudgeDeskTop") as MeshInstance3D
	top.mesh=furniture_bevel_box(Vector3(4.15,.12,1.08),.016)
	top.material_override=timber
	var panel_mesh:=furniture_frame(1.08,.46,.05,.064,.065,.065,.008)
	var panels: Array=[]
	for i in 3:
		var frame:=get_node("JudgeDeskPanel%d"%i) as MeshInstance3D
		frame.mesh=panel_mesh
		frame.material_override=timber
		panels.append([Vector3(.954,.332,.025),frame.position+Vector3(0,0,.003),.006])
	FurnitureGeo.place(self,"JudgeDeskPanelInserts",furniture_batch(panels),veneer,Vector3.ZERO)

func set_courtroom_furniture_detail(enabled: bool) -> bool:
	# Host enables this only when all scene-local optional visual assets
	# have prepared successfully. Low never creates these extra batches.
	var old:=get_node_or_null("CourtFurnitureHigh")
	if not enabled:
		if is_instance_valid(old):
			remove_child(old)
			old.queue_free()
		return true
	if is_instance_valid(old):return true
	var trim:=CourtHighArt.build(self)
	if not is_instance_valid(trim):return false
	add_child(trim)
	return true
