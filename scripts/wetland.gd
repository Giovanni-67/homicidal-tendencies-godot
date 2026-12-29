extends "res://scripts/room_kit.gd"
var guard: CharacterBody3D
var initialized := false
var navigation=preload("res://scripts/navigation_grid.gd").new()
var ambience: Array[AudioStreamPlayer]=[]
var footsteps: AudioStreamPlayer
var step_time := 0.0
var bird_time := 5.0
var target: CharacterBody3D
var audio_started := false
var east_access_marker: Node3D
var east_access_request: StaticBody3D
var access_display_supervised := false
const HighPack=preload("res://scripts/high_detail_pack.gd")
# Shared base art is compact and visual-only. No High resource is read on Low.
const LOW_FOLIAGE_DIRECTORY := "res://assets/wetland/foliage-v10/"
const LOW_FOLIAGE := {
	"tree_oak_soft":"cypress_low", "tree_palmDetailedTall":"palm_low",
	"plant_bushDetailed":"fern_low", "grass_large":"marsh_grass",
	"grass_leafsLarge":"marsh_reeds", "tree_oak_dark":"distant_cypress_cards"
}
const DISTANT_LAYER_COUNTS := [24,32]
var detail_placements: Dictionary={}
# The inherited RoomKit flag records this scene-local foliage swap.
const GROUND_COLS := 40
const GROUND_ROWS := 48
const GROUND_STEP_X := 28.0/GROUND_COLS
const GROUND_STEP_Z := 36.0/GROUND_ROWS
func _ready() -> void:
	name="MileNine"
	var env:=WorldEnvironment.new();var atmosphere:=Environment.new()
	# Humid South Florida daylight: subdued blue-grey sky, soft static
	# clouds and green-grey distant haze. No extra geometry or light pass.
	var haze:=ProceduralSkyMaterial.new()
	haze.sky_top_color=Color("62889e");haze.sky_horizon_color=Color("b5c4bd")
	haze.ground_horizon_color=haze.sky_horizon_color;haze.ground_bottom_color=Color("485a48")
	haze.sky_curve=.22;haze.sun_angle_max=0.0
	haze.sky_cover=preload("res://assets/wetland/terrain-v10/marsh_clouds.png")
	haze.sky_cover_modulate=Color(.80,.86,.88,1.0)
	var sky:=Sky.new();sky.radiance_size=Sky.RADIANCE_SIZE_64;sky.sky_material=haze
	atmosphere.sky=sky;atmosphere.background_mode=Environment.BG_SKY
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;atmosphere.ambient_light_color=Color("a3b1a8");atmosphere.ambient_light_energy=.31
	atmosphere.ambient_light_sky_contribution=0.0
	atmosphere.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	atmosphere.fog_enabled=true;atmosphere.fog_light_color=Color("91a69e");atmosphere.fog_density=.017
	atmosphere.fog_sky_affect=.12
	env.environment=atmosphere;add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-31,-38,0);sun.light_color=Color("f4e4c6");sun.light_energy=.68
	sun.shadow_enabled=true
	# The marsh retains the same 34m directional key shadow in both tiers.
	# High upgrades authored vegetation, not extra shadow cascades; two
	# splits avoid the additional first-visible variants and passes.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=34;add_child(sun)
	# Same continuous mesh and matching collider; material variation now
	# follows the exact authored depth and weathered organic/silt fields.
	var fields:=preload("res://assets/wetland/terrain-v10/marsh_fields.png")
	var mud:=ShaderMaterial.new()
	mud.shader=preload("res://assets/wetland/terrain-v10/marsh_mud.gdshader")
	mud.set_shader_parameter("marsh_fields",fields)
	add_marsh_ground(mud)
	var water:=ShaderMaterial.new()
	water.shader=preload("res://assets/wetland/terrain-v10/marsh_water.gdshader")
	water.set_shader_parameter("marsh_fields",fields)
	water.set_shader_parameter("terrain_depth",preload("res://assets/wetland/terrain-v10/marsh_depth.png"))
	water.set_shader_parameter("ripple_strength",.023)
	water.set_shader_parameter("sky_reflection",.63)
	for x in [-8,8]:
		var surface:=box(Vector3(x,-.005,0),Vector3(12,.012,35.8),water)
		surface.set_meta("surface_kind","marsh_water")
	# Keep the supported wooden boardwalk at the service landing. The
	# connected earthen trail and banks are already the actual ground.
	# Sun-bleached planks and darker damp rails distinguish this dock from
	# apartment oak. Two materials still batch, and share the same tiny texture.
	var deck_wood:=Surfaces.surface("oak",Color("bac2b6"))
	var rail_wood:=Surfaces.surface("oak",Color("909c91"))
	for i in range(34):
		# Unevenly weathered boards, no extra mesh or collider.
		var finish:=rail_wood if i%7 in [0,3] else deck_wood
		box(Vector3(0,.07,14-i*.22),Vector3(2.4,.16,.2),finish)
	var deck:=StaticBody3D.new();deck.name="ContinuousDeckCollision";deck.collision_layer=17;deck.position=Vector3(0,0,10.37);add_child(deck)
	var deck_collision:=CollisionShape3D.new();var deck_shape:=BoxShape3D.new();deck_shape.size=Vector3(2.4,.3,7.46);deck_collision.shape=deck_shape;deck.add_child(deck_collision)
	box(Vector3(0,.01,6.2),Vector3(2.4,.12,1.4),deck_wood,true).rotation.x=-.12
	for x in [-1.15,1.15]:
		for z in [7,10,13]:
			box(Vector3(x,.38,z),Vector3(.12,.75,.12),rail_wood,true)
		box(Vector3(x,.7,10),Vector3(.08,.08,6),rail_wood,true)
	boardwalk_wayfinding(rail_wood)
	boardwalk_return_faces()
	# CC0 source-derived textured foliage and original tapered marsh grass. The only crossed cards are outside the playable enclosure.
	var rng:=RandomNumberGenerator.new();rng.seed=9016
	var trees: Array[Transform3D]=[];var bushes: Array[Transform3D]=[];var grasses: Array[Transform3D]=[]
	for i in range(32):
		var x:=rng.randf_range(-12,12);var z:=rng.randf_range(-16,16)
		if absf(x)<7: x=signf(x)*rng.randf_range(8,12)
		var height:=rng.randf_range(4.5,6.5)
		trees.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*height),Vector3(x,0,z)))
		var trunk:=StaticBody3D.new();trunk.collision_layer=17;trunk.position=Vector3(x,height*.41,z);add_child(trunk)
		var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=height*.033;cylinder.height=height*.82;shape.shape=cylinder;trunk.add_child(shape)
	for i in range(250):
		var x:=rng.randf_range(-13.5,13.5);var z:=rng.randf_range(-17.5,17.5)
		if absf(x)<7.5 and z<14 and z> -14:continue
		# Broad clumps vary in height and lean, rather than repeating one silhouette.
		var scale_y:=rng.randf_range(.5,1.1)
		grasses.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).rotated(Vector3.RIGHT,rng.randf_range(-.12,.12)).scaled(Vector3(rng.randf_range(.25,.5),scale_y,.35)),Vector3(x,0,z)))
	for side in [-1,1]:
		for i in range(18):
			var pos:=Vector3(side*13,0,-17+i*2)
			bushes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2,2.6,2)),pos));cover(pos,Vector3(1.9,2.2,2))
	for z in [-17,17]:
		for x in range(-12,13,2):
			var pos:=Vector3(x,0,z);bushes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2,2.6,2)),pos));cover(pos,Vector3(2,2.2,1.9))
	# Irregular shrub islands frame both approaches to the closed survey bank.
	for pos in [Vector3(2.5,0,-3),Vector3(5.3,0,-6.5),Vector3(8.5,0,-8.8),Vector3(-6,0,-6),Vector3(-6.8,0,2)]:
		bushes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.3,1.5,2.2)),pos));cover(pos,Vector3(2.0,1.2,1.9))
	var palms: Array[Transform3D]=[];var hammocks: Array[Transform3D]=[]
	# The low inner fringe follows the peat tongues, rather than growing on the
	# rectangular water mesh edge. Existing grass art and draw calls only.
	for side in [-1,1]:
		for patch in range(7):
			var patch_z: float=-14.7+patch*4.75+sin(patch*2.31+side)*.75
			for offset in [-.31,.18,.45]:
				var z: float=patch_z+offset
				var x: float=side*(bank_edge(z,side,true)-.21)
				# Keep occupied service pads, the deck and clue signage visually clear.
				if (x<0 and z> -4.7 and z<10.6) or (z< -5.8 and z> -13.8):continue
				var turn:=Basis(Vector3.UP,z*2.16)
				grasses.append(Transform3D(turn*Basis.from_scale(Vector3(.32,.20+.09*cos(z),.28)),Vector3(x,.012,z)))
	for i in range(trees.size()):
		if i%3==0:palms.append(trees[i])
		else:hammocks.append(trees[i])
	vegetation("tree_palmDetailedTall",palms)
	vegetation("tree_oak_soft",hammocks)
	add_distant_hammock()
	# Outer hedge stays at the exact existing collision placements, but
	# irregular fern turns and heights avoid a row of identical silhouettes.
	# The five interior shrub islands keep their original transforms.
	for i in range(bushes.size()-5):
		var plant:Transform3D=bushes[i]
		plant.basis=Basis(Vector3.UP,i*2.399963)*plant.basis*Basis.from_scale(Vector3(1.0,.93+.07*sin(i*1.79),1.0))
		bushes[i]=plant
	vegetation("plant_bushDetailed",bushes)
	vegetation("grass_large",grasses)
	var reeds: Array[Transform3D]=[]
	for i in range(160):
		var side: float=-1 if i%2==0 else 1
		var pos:=Vector3(side*rng.randf_range(8.5,12.5),-.02,rng.randf_range(-16,16))
		reeds.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(.18,rng.randf_range(.85,1.7),.18)),pos))
	# Low broken groups along the outer waterline, apart from the walkable
	# trail and evidence stations. Added to the existing opaque reed batch.
	for side in [-1,1]:
		for island in range(5):
			for blade in range(3):
				var z:= -13.5+float(island)*6.4+float(blade)*.41
				var x:=float(side)*(11.3+.32*sin(float(island)*1.7+float(blade)))
				var pos:=Vector3(x,-.015,z)
				var height:=.22+.12*(.5+.5*sin(float(island)+float(blade)*1.8))
				reeds.append(Transform3D(Basis(Vector3.UP,float(blade)*1.9+float(island)).scaled(Vector3(.23,height,.23)),pos))
	# Fuller thin blades, not large flat wedges. These existing reed clumps
	# are on the outer bank, well away from interactions and playable paths.
	for i in range(reeds.size()):
		var reed:Transform3D=reeds[i]
		reed.basis=reed.basis*Basis.from_scale(Vector3(1.5,1,1.5))
		reeds[i]=reed
	vegetation("grass_leafsLarge",reeds)
	# Evidence remains physical, numbered and reachable from navigable ground.
	var cooler:=box(Vector3(-2,.23,-10),Vector3(.9,.42,.5),material(Color("b7c6bf")),true);cooler.name="R3Cooler"
	box(Vector3(-2,.446,-10),Vector3(.76,.015,.38),material(Color("30382e")))
	for x in [-2.43,-1.57]:box(Vector3(x,.465,-10),Vector3(.04,.035,.5),cream)
	for z in [-10.23,-9.77]:box(Vector3(-2,.465,z),Vector3(.9,.035,.04),cream)
	for x in [-2.48,-1.52]:box(Vector3(x,.31,-10),Vector3(.05,.09,.25),dark)
	# Dark, shade-independent print on the existing pale body and tag.
	# The open lid's actual rear edge meets the hinge axis, rather than
	# hovering behind the rim. The body collider and tag target stay exact.
	printed_label("R3CoolerBodyLabel","R3",Vector3(-2,.28,-9.742),.095,Color("34453e"))
	var hinge_axis:=Vector3(-2,.483,-10.245)
	var lid_angle:float=-1.36
	var lid_center:=hinge_axis-Basis(Vector3.RIGHT,lid_angle)*Vector3(0,0,-.25)
	var lid:=box(lid_center,Vector3(.9,.08,.5),cream)
	lid.name="R3CoolerLid";lid.rotation.x=lid_angle
	var lid_inset:=box(lid.to_global(Vector3(0,-.045,0)),Vector3(.80,.012,.40),material(Color("a3aea1")))
	lid_inset.name="R3CoolerLidInset";lid_inset.rotation.x=lid_angle
	for span in [[-2.31,"R3CoolerHingeLeft"],[-1.69,"R3CoolerHingeRight"]]:
		var hinge:=box(Vector3(span[0],.483,-10.245),Vector3(.13,.055,.075),dark)
		hinge.name=span[1]
	var tag:=box(Vector3(-2,.46,-10.01),Vector3(.42,.015,.25),paper)
	tag.name="R3ProtectedTag"
	printed_label("R3ProtectedTagPrint","R3 / PROTECTED TAG",Vector3(-2,.469,-10.01),.034,Color("34453e")).rotation.x=-PI*.5
	interact("cooler_tag","Examine R3 cooler and protected tag",Vector3(-2,.65,-10),Vector3(1,.45,.65))
	field_furniture()
	interact("screening","Read sealed screening packet",Vector3(-4,1,4),Vector3(.6,.3,.5))
	for i in range(6):
		for x in [-4.25,-3.55]:
			var z: float=7-i*.35
			# Track marks sit on the actual triangulated ground rather than
			# their old fixed elevation floating above the shallow bed.
			var mark:=box(Vector3(x,marsh_surface_height(x,z)+.0055,z),Vector3(.14,.01,.24),dark)
			mark.set_meta("ground_track",true)
	interact("tracks","Examine tracks and maintenance notice",Vector3(-3.9,.5,6),Vector3(1,1,1))
	interact("survey_log","Read survey retrieval log",Vector3(7,1,-10.8),Vector3(.6,.35,.45))
	for x in [-1.25,1.25]:box(Vector3(x,1,15.65),Vector3(.08,2,.08),wood,true)
	box(Vector3(-2,1.3,-10.77),Vector3(1.4,.4,.05),dark,true)
	box(Vector3(-2,.65,-10.77),Vector3(.06,1.3,.06),wood,true)
	sign_text("SCENE 09 / R3\nPRESERVE TAG IN PLACE",Vector3(-2,1.3,-10.735),13)
	for x in [3.5,8.7]:
		box(Vector3(x,.65,-1.5),Vector3(.08,1.3,.08),wood,true)
		box(Vector3(x,1.05,-1.5),Vector3(.65,.4,.04),material(Color("c58e3e")),true)
		sign_text("BANK CLOSED",Vector3(x,1.08,-1.46),12)
	box(Vector3(0,.5,14.8),Vector3(.8,1,.15),teal,true)
	box(Vector3(0,1.25,14.8),Vector3(.065,1.1,.065),wood,true)
	interact("wetland_return","Return to Miami Metro",Vector3(0,1.1,14.6),Vector3(1,.8,.5))
	for file in ["crickets.mp3","wind.wav","river.wav","birds.wav"]:
		var audio:=AudioStreamPlayer.new();audio.bus="Environment";audio.stream=load("res://assets/wetland/"+file);audio.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		if file!="birds.wav":
			if audio.stream is AudioStreamMP3:audio.stream.loop=true
			elif audio.stream is AudioStreamWAV:audio.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD;audio.stream.loop_end=int(audio.stream.get_length()*audio.stream.mix_rate)
		add_child(audio);ambience.append(audio)
	footsteps=AudioStreamPlayer.new();footsteps.bus="SFX";footsteps.stream=load("res://assets/wetland/step.wav");footsteps.playback_type=AudioServer.PLAYBACK_TYPE_STREAM;add_child(footsteps)
	batch_static_boxes()
	field_readable_plates()

# The center path meets shallow water; the bank beyond carries taller brush.
func bank_edge(z: float, side: int, inner: bool) -> float:
	var phase:=.95 if side<0 else 3.1
	var coves:=.52*sin(z*.52+phase)+.31*sin(z*.93-phase)+.17*sin(z*1.62+phase)
	return 2.72+coves*.59 if inner else 11.72+coves*.95

# Feather both ends and sides so adjoining dry portions merge without
# overlapping coplanar quads, vertical seams, or separate raised boxes.
func dry_footprint(x: float, z: float, center: float, width: float, from_z: float, to_z: float) -> float:
	var lateral: float=1.0-smoothstep(width-.36,width+.43,absf(x-center))
	var longitudinal: float=smoothstep(from_z-.45,from_z+.45,z)*(1.0-smoothstep(to_z-.45,to_z+.45,z))
	return minf(lateral,longitudinal)

func marsh_ground_height(x: float, z: float) -> float:
	var side: int=-1 if x<0.0 else 1
	var inner_edge:=bank_edge(z,side,true)
	var center: float=1.0-smoothstep(inner_edge-.50,inner_edge+.36,absf(x))
	# Retain the three authored paths, but round them into one shoreline.
	# The screening cabinet and its actual western approach belong on the
	# same land as the trail; the old visual strip ended east of the cabinet.
	var cabinet_pad: float=1.0-smoothstep(2.4,3.75,absf(z-4.8))
	var west:=dry_footprint(x,z,-2.0-.65*cabinet_pad+.11*sin(z*.73),1.50+.76*cabinet_pad+.11*sin(z*.92),-4.5,10.5)
	var north:=dry_footprint(x,z,-.5+.12*sin(z*.87),3.0+.10*cos(z*.66),-13.5,-6.5)
	var east:=dry_footprint(x,z,5.0+.16*sin(z*.68),3.0+.13*cos(z*.71),-11.5,-.5)
	# A shallow approach under the existing survey table and its document
	# access, without expanding the bank's authored movement boundaries.
	var survey_pad:=dry_footprint(x,z,7.0,1.18,-12.9,-10.0)
	east=maxf(east,survey_pad)
	var dry:=maxf(center,maxf(west,maxf(north,east)))
	# A few centimetres of crown are enough to clear the existing water
	# without changing navigation-grid capsule clearance in the playable area.
	var ground: float=lerpf(-.028,.018+.003*sin(x*.78+z*.47)*cos(z*.69),dry)
	var bank_lip:=bank_edge(z,side,false)
	# The taller exterior peat shoulder is beyond the navigation bounds.
	var outer: float=smoothstep(maxf(11.25,bank_lip-.45),bank_lip+.70,absf(x))
	return lerpf(ground,.10+.024*cos(z*.82+side),outer)

# Interpolate the same diagonal and samples used by the static mesh.
# Small authored markers can therefore use the actual rendered and physical
# contact height rather than the smooth pre-tessellation height function.
func marsh_surface_height(x: float, z: float) -> float:
	var fx:=clampf((x+14.0)/GROUND_STEP_X,0.0,GROUND_COLS)
	var fz:=clampf((z+18.0)/GROUND_STEP_Z,0.0,GROUND_ROWS)
	var col:=mini(floori(fx),GROUND_COLS-1)
	var row:=mini(floori(fz),GROUND_ROWS-1)
	var px: float=-14.0+col*GROUND_STEP_X
	var pz: float=-18.0+row*GROUND_STEP_Z
	var tx: float=fx-col
	var tz: float=fz-row
	var a:=marsh_ground_height(px,pz)
	var b:=marsh_ground_height(px+GROUND_STEP_X,pz)
	var c:=marsh_ground_height(px,pz+GROUND_STEP_Z)
	if tx+tz<=1.0:return a+(b-a)*tx+(c-a)*tz
	var d:=marsh_ground_height(px+GROUND_STEP_X,pz+GROUND_STEP_Z)
	return d+(c-d)*(1.0-tx)+(b-d)*(1.0-tz)

func add_marsh_ground(mud: Material) -> void:
	# One indexed, static terrain surface and one matching triangle collider.
	# 40 x 48 cells cover the original 28 x 36 m bed; 3840 triangles.
	# No additional terrain draw calls, dynamic meshes or high-resolution assets.
	var cols:=GROUND_COLS
	var rows:=GROUND_ROWS
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows+1):
		var z: float=-18.0+GROUND_STEP_Z*row
		for col in range(cols+1):
			var x: float=-14.0+GROUND_STEP_X*col
			surface.add_vertex(Vector3(x,marsh_ground_height(x,z),z))
	for row in range(rows):
		for col in range(cols):
			var a:=row*(cols+1)+col
			var b:=a+1
			var c:=a+cols+1
			var d:=c+1
			for index in [a,b,c,b,d,c]:surface.add_index(index)
	surface.generate_normals()
	var bed:=MeshInstance3D.new();bed.name="ShallowMudBed";bed.mesh=surface.commit()
	bed.material_override=mud
	add_child(bed)
	var body:=StaticBody3D.new();body.name="Solid";body.collision_layer=17
	var collision:=CollisionShape3D.new();collision.shape=bed.mesh.create_trimesh_shape()
	bed.add_child(body);body.add_child(collision)

func boardwalk_wayfinding(rail_finish: Material) -> void:
	# The marsh entrance text is behind the arrival checkpoint. Put its same
	# access information ahead of the player, on the existing end-of-rail posts.
	# The two panels extend away from the walkway, never into the clear route.
	for spec in [[-1.0,"WestPathMarker","← WEST PATH","OPEN"],[1.0,"EastBankMarker","EAST BANK →","CLOSED\nASK QUINN"]]:
		var side: float=spec[0]
		var upright:=box(Vector3(side*1.15,1.0,7),Vector3(.105,.50,.105),rail_finish)
		upright.name=spec[1]+"Mount"
		upright.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sign:=mounted_sign(spec[1],spec[2],spec[3],Vector3(side*1.70,1.05,7.0725),Vector2(1.12,.68))
		sign.add_to_group("field_wayfinding")
		var backing:=sign.get_child(0) as MeshInstance3D
		backing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Extend the visual board downward only: the original upper edge,
		# width, rooted posts, support brace and interaction target are exact.
		# Group the closure into two short lines so its letters can be larger
		# without crowding the existing 1.12 m-wide clear route.
		backing.position.y=-.14
		var heading:=sign.get_child(1) as Label3D
		var status:=sign.get_child(2) as Label3D
		var header:=sign.get_node("SignHeader") as MeshInstance3D
		header.mesh.size.y=.23;header.position.y=.065
		heading.position.y=.065;heading.font_size=56;heading.pixel_size=.0026
		status.position.y=-.265;status.font_size=48;status.pixel_size=.0044 if side<0.0 else .0027
		# An actual second post sits on the triangulated marsh ground, and
		# the back brace joins both uprights and the full-width panel. The
		# former single inner-edge contact made the panel seem suspended.
		# No new collision, cover, light or marker relocation.
		var outer_x:float=side*2.13
		var ground_y:=marsh_surface_height(outer_x,7)
		var outer:=box(Vector3(outer_x,(ground_y+1.25)*.5,7),Vector3(.105,1.25-ground_y,.105),rail_finish)
		outer.name=spec[1]+"OuterPost"
		outer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var brace:=box(Vector3(side*1.67,.90,7),Vector3(.97,.10,.105),rail_finish)
		brace.name=spec[1]+"BackBrace"
		brace.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if side>0.0:
			# The original closed-bank notice is ochre. Keep its physical
			# caution cue while retaining explicit text for color independence.
			backing.material_override.albedo_color=Color("e3b960")
			sign.set_meta("content","CLOSED / ASK QUINN")
			east_access_marker=sign
			sign.get_child(2).name="AccessStatus"
			# The marked public-side service landing is the legitimate place
			# to request the existing supervised inspection. No need to walk
			# toward a moving guard inside the closure just to ask permission.
			# This is an interaction-only sibling of the visual sign: no new
			# solid, cover, route, or patrol-boundary change.
			east_access_request=StaticBody3D.new()
			east_access_request.name="EastBankAccessRequest"
			east_access_request.position=sign.position
			east_access_request.collision_layer=2
			east_access_request.collision_mask=0
			east_access_request.set_meta("interaction","wetland_escort")
			east_access_request.set_meta("label","Request supervised bank access")
			var request_shape:=CollisionShape3D.new()
			var request_box:=BoxShape3D.new();request_box.size=Vector3(1.12,.40,.13)
			request_shape.shape=request_box;east_access_request.add_child(request_shape)
			add_child(east_access_request)

func set_access_guidance(supervised: bool) -> void:
	# This is the player's existing saved authorization, not a change to
	# the public closure or its enforcement. Update the same sign/target.
	if not is_instance_valid(east_access_marker) or access_display_supervised==supervised:return
	access_display_supervised=supervised
	var status_text:="SUPERVISED\nACCESS" if supervised else "CLOSED\nASK QUINN"
	east_access_marker.get_node("AccessStatus").text=status_text
	east_access_marker.set_meta("content","SUPERVISED ACCESS" if supervised else "CLOSED / ASK QUINN")
	east_access_request.set_meta("label","Review supervised bank access" if supervised else "Request supervised bank access")

func cover(pos: Vector3, size: Vector3) -> void:
	# Simple conservative interior volume, aligned with the opaque modelled shrub.
	var body:=StaticBody3D.new();body.collision_layer=17;body.position=pos+Vector3(0,size.y/2,0);add_child(body)
	var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;collision.shape=shape;body.add_child(collision)
func distant_hammock_placements() -> Array[Transform3D]:
	# Layered uneven cypress silhouettes from the same CC0 artist source,
	# rather than a ring of repeated rounded oak primitives. The 56 trees
	# are outside the authored enclosure and use six triangles each.
	var distant: Array[Transform3D]=[]
	for layer in range(DISTANT_LAYER_COUNTS.size()):
		var count:int=DISTANT_LAYER_COUNTS[layer]
		for i in range(count):
			var theta: float=TAU*(i+layer*.43+.23*sin(i*2.17+layer))/float(count)
			var radius: float=1.0+.035*sin(i*2.63+layer)
			var x: float=cos(theta)*(29.0+layer*8.0)*radius
			var z: float=sin(theta)*(34.0+layer*8.0)*radius
			var height: float=4.8+4.2*(.5+.5*sin(i*2.02+layer*1.8))+layer*.68
			var width: float=height*(1.15+.28*cos(i*3.01+layer*2.4))
			var basis:=Basis(Vector3.UP,i*1.53+layer*.7)*Basis.from_scale(Vector3(width,height,width))
			distant.append(Transform3D(basis,Vector3(x,-.07,z)))
	return distant

func add_distant_hammock() -> void:
	vegetation("tree_oak_dark",distant_hammock_placements(),true)
	# A flat, non-physical skirt sits underneath the original bed so no terrain
	# is raised underfoot. It is only visible where the canopy opens in the distance.
	var skirt:=box(Vector3(0,-.14,0),Vector3(83,.13,94),material(Color("606b4b")))
	skirt.name="MarshDistantGround";skirt.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func vegetation(id: String, placements: Array[Transform3D], backdrop: bool=false) -> void:
	if not backdrop and id in HighPack.IDS:detail_placements[id]=placements.duplicate()
	for batch in vegetation_batches(id,placements,backdrop):add_child(batch)

# Two-phase visual replacement: prepare all new batches first, then swap
# only the named foreground decoration. Terrain, cover, collision, guard,
# interaction nodes and player location are never reconstructed.
func set_high_detail(enabled: bool, pack: Node) -> bool:
	if enabled==high_detail_active:return true
	if enabled and (not is_instance_valid(pack) or pack.status!="ready"):return false
	var replacements: Array[MultiMeshInstance3D]=[]
	for id in HighPack.IDS:
		if not detail_placements.has(id):
			for pending in replacements:pending.free()
			return false
		var source: Node3D=pack.make_scene(id) if enabled else null
		if enabled and not is_instance_valid(source):
			for pending in replacements:pending.free()
			return false
		var batches:=vegetation_batches(id,detail_placements[id],false,source)
		if batches.is_empty():
			for pending in replacements:pending.free()
			return false
		replacements.append_array(batches)
	for child in get_children():
		if child is MultiMeshInstance3D and child.get_meta("vegetation_kind","") in HighPack.IDS and not child.get_meta("backdrop_layer",false):
			remove_child(child)
			child.queue_free()
	for batch in replacements:add_child(batch)
	high_detail_active=enabled
	return true

func vegetation_batches(id: String, placements: Array[Transform3D], backdrop: bool=false, optional_source: Node3D=null) -> Array[MultiMeshInstance3D]:
	var high:=is_instance_valid(optional_source)
	var low_name:String=LOW_FOLIAGE.get(id,"")
	var low_scene:PackedScene=null
	if not high and not low_name.is_empty() and ResourceLoader.exists(LOW_FOLIAGE_DIRECTORY+low_name+".glb"):
		low_scene=load(LOW_FOLIAGE_DIRECTORY+low_name+".glb") as PackedScene
	var current_low:bool=is_instance_valid(low_scene)
	# If a base import is unexpectedly missing, retain the original known
	# Low decoration instead of crashing or asking for an optional download.
	var source: Node3D=optional_source if high else (low_scene if current_low else load("res://assets/wetland/"+id+".glb")).instantiate()
	if not is_instance_valid(source):return []
	# Source meshes are temporary construction input, not another rendered
	# scene or set of object/collision nodes.
	source.visible=false
	add_child(source)
	var bounds:=AABB();var first:=true
	var source_meshes:=source.find_children("*","MeshInstance3D",true,false)
	# GLTFDocument can generate a MeshInstance as the root itself.
	if source is MeshInstance3D:source_meshes.push_front(source)
	var triangles:=0
	var surfaces:=0
	for mesh: MeshInstance3D in source_meshes:
		if mesh.mesh==null:continue
		var relative: Transform3D=source.global_transform.affine_inverse()*mesh.global_transform
		var a: AABB=relative*mesh.get_aabb();bounds=a if first else bounds.merge(a);first=false
		for surface in range(mesh.mesh.get_surface_count()):
			var arrays:=mesh.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			triangles+=int((indices.size() if not indices.is_empty() else points.size())/3.0)
			surfaces+=1
	# High remains a bounded optional look, not a limitless geometry budget.
	if first or bounds.size.y<.001 or (high and (surfaces>6 or triangles>(1200 if id=="plant_bushDetailed" else 6000))):
		remove_child(source);source.free();return []
	var result: Array[MultiMeshInstance3D]=[]
	for mesh: MeshInstance3D in source_meshes:
		if mesh.mesh==null:continue
		for surface in range(mesh.mesh.get_surface_count()):
			# glTF can store bark and leaves as surfaces on one mesh. Preserve both.
			var selected:=ArrayMesh.new()
			selected.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.mesh.surface_get_arrays(surface))
			var batch:=MultiMeshInstance3D.new();var multi:=MultiMesh.new()
			multi.transform_format=MultiMesh.TRANSFORM_3D;multi.use_colors=true
			multi.mesh=selected;multi.instance_count=placements.size();batch.multimesh=multi
			var relative: Transform3D=source.global_transform.affine_inverse()*mesh.global_transform
			var normalize:=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE/bounds.size.y),-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)/bounds.size.y)
			var source_material: Material=mesh.mesh.surface_get_material(surface)
			var bark: bool=source_material!=null and source_material.resource_name.begins_with("woodBark")
			if bark and not high and not current_low:relative.basis=relative.basis*Basis.from_scale(Vector3(.55,1,.55))
			for i in range(placements.size()):
				multi.set_instance_transform(i,placements[i]*normalize*relative)
				var tint:=Color(.88+sin(i*2.7)*.09,.91+cos(i*1.9)*.07,.82+sin(i*1.3)*.08)
				# Cooler, paler farther silhouettes complement the scene fog.
				if backdrop:tint=tint.lerp(Color(.91,.96,.94),.45 if i<DISTANT_LAYER_COUNTS[0] else .8)
				if high:tint=tint.lerp(Color.WHITE,.6)
				multi.set_instance_color(i,tint)
			batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if backdrop or id.begins_with("grass") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var shade:=Color("65533c") if bark else Color("3e552f") if id.begins_with("tree") else Color("57633b")
			# The fog already reduces distant contrast. Avoid lightening these
			# opaque, non-shadowed crowns a second time into ivory silhouettes.
			if backdrop:shade=Color("595948") if bark else Color("43583e")
			elif id=="grass_large":shade=Color("536b41")
			elif id=="grass_leafsLarge":shade=Color("75713d")
			# The compact base meshes retain their actual source-derived color
			# maps and vertex colors, without normals or extra texture passes.
			# Distant three-view cutouts have baked diffuse shading, no dynamic
			# shadow pass; fog still blends them into the existing atmosphere.
			if (high or current_low) and source_material is BaseMaterial3D:
				batch.material_override=source_material.duplicate()
				if current_low:
					var grade:=Color.WHITE
					if backdrop:
						batch.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
						grade=Color(.83,.87,.81)
					elif id=="tree_oak_soft":grade=Color(.88,.91,.83)
					elif id=="tree_palmDetailedTall":grade=Color(.91,.94,.84)
					elif id=="plant_bushDetailed":grade=Color(.86,.90,.80)
					batch.material_override.albedo_color*=grade
			else:
				batch.material_override=material(shade)
			batch.material_override.vertex_color_use_as_albedo=true
			batch.visibility_range_end=75 if backdrop else 55
			batch.set_meta("vegetation_kind",id)
			batch.set_meta("backdrop_layer",backdrop)
			batch.set_meta("high_detail",high)
			batch.set_meta("foliage_asset",low_name if current_low else id)
			batch.set_meta("foliage_surface",str(source_material.resource_name) if source_material!=null else "")
			result.append(batch)
	remove_child(source);source.free()
	return result

func initialize(player: CharacterBody3D, _record: RefCounted) -> void:
	target=player
	await get_tree().physics_frame;await get_tree().physics_frame
	if not is_inside_tree():return
	navigation.build(get_world_3d().direct_space_state,Rect2(-10.8,-15,21.6,30))
	guard=preload("res://scripts/guard.gd").new();guard.role_label="QUINN / CLOSED BANK";add_child(guard)
	guard.position=Vector3(7,.05,-4);guard.target=player;guard.navigation=navigation
	guard.restricted_bounds=Rect2(2,-14,9,12)
	var contact:=StaticBody3D.new();contact.collision_layer=2;contact.collision_mask=0;contact.set_meta("interaction","wetland_escort");contact.set_meta("label","Speak to Quinn about bank access");guard.add_child(contact)
	var contact_shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new();capsule.radius=.4;capsule.height=1.8;contact_shape.shape=capsule;contact_shape.position.y=.9;contact.add_child(contact_shape)
	guard.route=PackedVector3Array([Vector3(7,0,-4),Vector3(10,0,-5),Vector3(10,0,-12),Vector3(4,0,-12),Vector3(4,0,-8)])
	initialized=true
func update_audio(delta: float, active: bool, volume: float) -> void:
	if active and volume>0 and not audio_started:
		for i in range(3):ambience[i].play()
		audio_started=true
	for i in range(ambience.size()):
		var audio=ambience[i];audio.volume_db=linear_to_db(maxf(.0001,volume)) + [-21,-15,-20,-20][i]
		var paused: bool=not active or volume<=0
		if audio.stream_paused!=paused:audio.stream_paused=paused
	if footsteps.stream_paused!=not active:footsteps.stream_paused=not active
	if not active:return
	bird_time-=delta
	if bird_time<=0:
		bird_time=27
		if volume>0:ambience[3].play()
	if target!=null and Vector2(target.velocity.x,target.velocity.z).length()>.3:
		step_time+=delta
		if step_time>(.68 if target.crouched else .46):
			step_time=0;footsteps.volume_db=linear_to_db(maxf(.0001,volume))-18;footsteps.pitch_scale=1.0 if target.position.z<7 else .85
			if volume>0:footsteps.play()

# The old single-box movement/vision volumes are intentionally preserved.
# Lightweight visual furniture now has recognizable structure and records.
func dressing_box(id: String, pos: Vector3, size: Vector3, finish: Material, shadow: bool=true) -> MeshInstance3D:
	var part:=box(pos,size,finish)
	part.name=id;part.add_to_group("field_dressing")
	if not shadow:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

func grounded_support(id: String, x: float, z: float, top: float, width: float, finish: Material) -> void:
	var floor_y:=marsh_surface_height(x,z)
	dressing_box(id,Vector3(x,(floor_y+top)*.5,z),Vector3(width,top-floor_y,width),finish)

func field_furniture() -> void:
	var frame:=material(Color("71786d"))
	var surface:=Surfaces.surface("oak",Color("b5b3a0"))
	var cabinet:=material(Color("b7bca9"))
	var cap:=material(Color("d0d1c1"))
	var tray:=material(Color("8b8e7e"))
	var survey_proxy:=box(Vector3(7,.4,-11),Vector3(1.4,.8,.7),wood,true)
	survey_proxy.name="SurveyDeskCollision";survey_proxy.visible=false
	dressing_box("SurveyDeskTop",Vector3(7,.76,-11),Vector3(1.4,.08,.7),surface)
	var idx:=0
	for x in [6.40,7.60]:
		for z in [-11.25,-10.75]:
			grounded_support("SurveyDeskLeg"+str(idx),x,z,.72,.075,frame)
			idx+=1
	# Aprons and a supported lower equipment shelf give the field table real
	# depth without introducing new collision or encroaching on the route.
	for z in [-11.3175,-10.6825]:
		dressing_box("SurveyDeskApron",Vector3(7,.675,z),Vector3(1.28,.09,.045),frame)
	for x in [6.40,7.60]:
		dressing_box("SurveyDeskBrace",Vector3(x,.205,-11),Vector3(.075,.065,.54),frame)
	dressing_box("SurveyDeskShelf",Vector3(7,.25,-11),Vector3(1.22,.03,.50),surface)
	dressing_box("SurveyClipboardBase",Vector3(7,.8075,-10.8),Vector3(.42,.015,.31),dark,false)
	dressing_box("SurveyClipboardPaper",Vector3(7,.83,-10.8),Vector3(.38,.03,.27),paper,false)
	dressing_box("SurveyClipboardClip",Vector3(7,.853,-10.93),Vector3(.14,.016,.035),frame,false)
	# The screening packet stays at exactly the old cabinet/top interaction.
	# A raised weather-resistant enclosure, separate lid and proper feet
	# replace the plain cuboid while preserving its full conservative collider.
	var screening_proxy:=box(Vector3(-4,.44,4),Vector3(1,.88,.6),teal,true)
	screening_proxy.name="ScreeningCollision";screening_proxy.visible=false
	dressing_box("ScreeningCase",Vector3(-4,.475,4),Vector3(.96,.73,.56),cabinet)
	dressing_box("ScreeningCaseTop",Vector3(-4,.86,4),Vector3(1,.04,.6),cap)
	dressing_box("ScreeningPlinth",Vector3(-4,.12,4),Vector3(.94,.055,.54),frame)
	idx=0
	for x in [-4.39,-3.61]:
		for z in [3.79,4.21]:
			grounded_support("ScreeningFoot"+str(idx),x,z,.093,.12,frame)
			idx+=1
	# Recessed door panel and handle make this an actual cabinet rather than
	# a monolithic crate. All fixtures remain inside its conservative volume.
	dressing_box("ScreeningDoor",Vector3(-4,.44,4.285),Vector3(.84,.57,.022),tray)
	for x in [-4.395,-3.605]:
		dressing_box("ScreeningDoorEdge",Vector3(x,.44,4.30),Vector3(.018,.54,.009),frame,false)
	dressing_box("ScreeningHandle",Vector3(-3.70,.40,4.315),Vector3(.12,.035,.026),dark,false)
	dressing_box("ScreeningPacket",Vector3(-4,.895,4),Vector3(.40,.03,.30),paper,false)
	dressing_box("ScreeningPacketSeal",Vector3(-4,.911,3.9),Vector3(.25,.003,.025),frame,false)
	# Actual document covers stay within the original hit-volume and are
	# readable under the same ambient conditions as the physical signs.
	printed_label("SurveyLogPrint","SURVEY LOG",Vector3(7,.847,-10.79),.045,Color("273a3b")).rotation.x=-PI*.5
	printed_label("ScreeningPacketPrint","SCENE 09\nSCREENING",Vector3(-4,.912,4.025),.038,Color("273a3b")).rotation.x=-PI*.5

func printed_label(id: String, message: String, pos: Vector3, em: float, ink: Color, yaw: float=0.0) -> Label3D:
	var label:=Label3D.new()
	label.name=id;label.text=message;label.position=pos;label.rotation.y=yaw
	label.font_size=48;label.pixel_size=em/48.0
	label.modulate=ink;label.outline_size=0;label.shaded=false;label.double_sided=false
	add_child(label)
	return label

func field_plate(id: String, message: String, pos: Vector3, size: Vector3, color: Color, ink: Color, em: float, yaw: float=0.0, solid: bool=false, lift: float=0.0) -> MeshInstance3D:
	var finish:=material(color)
	finish.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var board:=box(pos,size,finish,solid)
	board.name=id;board.rotation.y=yaw;board.add_to_group("field_dressing")
	if not solid:board.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label:=Label3D.new()
	label.name="FaceText";label.text=message;label.font_size=48;label.pixel_size=em/48.0
	label.modulate=ink;label.outline_size=0;label.shaded=false;label.double_sided=false
	label.position=Vector3(0,lift,size.z*.5+.004)
	board.add_child(label)
	return board

func boardwalk_return_faces() -> void:
	# The existing rear brace crosses the old two-line label. Keep the
	# supports and board exactly where they are; put each word line in a
	# separate unobstructed band, inside the actual post-to-post sightline.
	# This is visual lettering only, not a new collider or sign body.
	for id in ["WestPathMarker","EastBankMarker"]:
		var marker:=get_node(id) as Node3D
		var board:=marker.get_child(0) as MeshInstance3D
		for spec in [["ReturnFace","RETURN",.0033,.060],["ReturnDestination","MIAMI METRO",.00225,-.370]]:
			var label:=Label3D.new()
			label.name=spec[0];label.text=spec[1]
			label.font_size=48;label.pixel_size=spec[2]
			label.modulate=Color("172e37");label.outline_size=0;label.shaded=false;label.double_sided=false
			label.position=Vector3(0,spec[3],-board.mesh.size.z*.5-.004);label.rotation.y=PI
			marker.add_child(label)

func field_readable_plates() -> void:
	# Plates are built after box batching: labels must remain independently
	# visible, never inherit the intentional hiding of a batched source box.
	var enamel:=Color("d7d7c5")
	var ink:=Color("203b40")
	var dark_plate:=Color("2f494b")
	var light_ink:=Color("f0eddd")
	field_plate("SurveyDeskSign","SURVEY LOG",Vector3(7,.67,-10.653),Vector3(.80,.19,.014),dark_plate,light_ink,.119)
	field_plate("SurveyDeskSignBack","SURVEY LOG",Vector3(7,.67,-11.347),Vector3(.80,.19,.014),dark_plate,light_ink,.119,PI)
	field_plate("ScreeningFaceFront","SCREENING / 09",Vector3(-4,.62,4.3035),Vector3(.83,.22,.015),enamel,ink,.102)
	field_plate("ScreeningFaceBack","SCREENING / 09",Vector3(-4,.62,3.71),Vector3(.83,.22,.015),enamel,ink,.102,PI)
	field_plate("ScreeningFaceSide","SCENE 09",Vector3(-3.51,.62,4),Vector3(.49,.19,.015),enamel,ink,.098,PI*.5)
	field_plate("ScreeningFaceOtherSide","SCENE 09",Vector3(-4.49,.62,4),Vector3(.49,.19,.015),enamel,ink,.098,-PI*.5)
	# Keep the original solid wayfinding geometry and access wording. Light
	# ink on matte charcoal reads even in deep tree shade; the separate
	# destination plaque is pale and more prominent than the entrance board.
	field_plate("MileNineEntranceBoard","MILE NINE / MARSH ACCESS\nWEST OPEN / EAST RESTRICTED",Vector3(0,2.1,15.65),Vector3(3,.75,.06),dark_plate,light_ink,.166,PI,true,.125)
	field_plate("MetroReturnBoard","RETURN TO METRO",Vector3(0,1.7,14.76),Vector3(1.8,.38,.05),enamel,ink,.170,PI,true)
