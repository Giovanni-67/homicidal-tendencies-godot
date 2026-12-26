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
func _ready() -> void:
	name="MileNine"
	var env:=WorldEnvironment.new();var atmosphere:=Environment.new()
	# A warm, low horizon under cooler open sky gives the far canopy a silhouette.
	# One low-resolution sky resource; no layered geometry or additional lights.
	var haze:=ProceduralSkyMaterial.new()
	haze.sky_top_color=Color("62889f");haze.sky_horizon_color=Color("afbeb0")
	haze.ground_horizon_color=haze.sky_horizon_color;haze.ground_bottom_color=Color("55675c")
	haze.sky_curve=.22;haze.sun_angle_max=0.0
	var sky:=Sky.new();sky.radiance_size=Sky.RADIANCE_SIZE_64;sky.sky_material=haze
	atmosphere.sky=sky;atmosphere.background_mode=Environment.BG_SKY
	# Cooler diffuse sky light keeps the sunlit ochre reeds distinct from shadowed water.
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;atmosphere.ambient_light_color=Color("9aa8a4");atmosphere.ambient_light_energy=.27
	atmosphere.ambient_light_sky_contribution=0.0
	atmosphere.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	# Humid air reads as muted green-grey, not white haze in the foreground.
	atmosphere.fog_enabled=true;atmosphere.fog_light_color=Color("879b93");atmosphere.fog_density=.011
	atmosphere.fog_sky_affect=.12
	env.environment=atmosphere;add_child(env)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-26,-38,0);sun.light_color=Color("f3e1bd");sun.light_energy=.68
	sun.shadow_enabled=true;sun.directional_shadow_max_distance=34;add_child(sun)
	# One walkable shallow bed. Bank boundaries are visible dense hedges, not hidden walls.
	var mud:=ShaderMaterial.new();var shader:=Shader.new()
	shader.code="""shader_type spatial;
uniform vec4 tint : source_color = vec4(0.23,0.22,0.14,1.0);
varying vec3 world;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0)),f.x),f.y);}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
	vec2 p=world.xz;
	float clay=noise(p*1.7);
	float grit=noise(p*28.0);
	float n=clay*.7+grit*.3;
	vec3 damp=tint.rgb*vec3(.83,.89,.81);
	vec3 dry=tint.rgb*vec3(1.19,1.09,.94);
	ALBEDO=mix(damp,dry,smoothstep(.24,.8,clay))*(.77+n*.38);
	ROUGHNESS=mix(.54,.84,smoothstep(.25,.8,clay));
}
"""
	mud.shader=shader
	box(Vector3(0,-.17,0),Vector3(28,.3,36),mud,true).name="ShallowMudBed"
	var water:=ShaderMaterial.new();var waves:=Shader.new()
	# Two opaque surfaces remain the entire water rendering budget. Small
	# crossing ripples reflect the sky and fade into silt at both bank edges.
	waves.code="""shader_type spatial;
uniform float ripple_strength : hint_range(0.0,0.08) = 0.035;
uniform float sky_reflection : hint_range(0.0,1.0) = 0.63;
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
	vec2 p=world.xz;
	float a=dot(p,vec2(4.4,2.1))-TIME*.65;
	float b=dot(p,vec2(-2.6,5.0))+TIME*.44;
	float ripple=sin(a)*.54+sin(b)*.32+sin(p.y*1.1+p.x*.6+TIME*.18)*.14;
	// Follow the same shoreline silhouette as bank_edge() on the visual mesh.
	float phase=p.x<0.0 ? .95 : 3.1;
	float coves=.52*sin(p.y*.52+phase)+.31*sin(p.y*.93-phase)+.17*sin(p.y*1.62+phase);
	float bank_distance=min(abs(p.x)-(2.72+coves*.59),(11.72+coves*.95)-abs(p.x));
	float bank=1.0-smoothstep(0.0,1.6,bank_distance);
	float sediment=.5+.5*sin(p.y*.68+p.x*.41+sin(p.y*.27)*1.1);
	vec3 shallow=mix(vec3(.085,.125,.069),vec3(.127,.151,.080),sediment);
	vec3 deep=vec3(.050,.104,.084);
	vec3 base=mix(deep,shallow,bank*.85);
	float grazing=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	float glint=pow(clamp(ripple,0.0,1.0),3.0)*grazing*.022;
	ALBEDO=mix(base,vec3(.16,.23,.22),grazing*sky_reflection)+vec3(.009)*ripple+vec3(1.0,.89,.71)*glint;
	NORMAL_MAP=vec3(.5+(cos(a)*.92-cos(b)*.60)*ripple_strength,.5+(cos(a)*.51+cos(b)*1.03)*ripple_strength,1.0);
	ROUGHNESS=mix(.27,.48,bank);
	METALLIC=.03;
}
"""
	water.shader=waves
	water.set_shader_parameter("ripple_strength",.035)
	water.set_shader_parameter("sky_reflection",.63)
	for x in [-8,8]:
		var surface:=box(Vector3(x,-.005,0),Vector3(12,.012,35.8),water)
		surface.set_meta("surface_kind","marsh_water")
	# Narrow raised mud trail and a low boardwalk at the service landing.
	for section in [[Vector3(-2,.015,3),Vector3(3,.04,15)],[Vector3(-.5,.015,-10),Vector3(6,.04,7)],[Vector3(5,.015,-6),Vector3(6,.04,11)]]:box(section[0],section[1],mud)
	add_bank_margins()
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
	# Modelled CC0 palms/shrub/grass meshes are instanced in batches; no alpha cards.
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
	vegetation("grass_leafsLarge",reeds)
	# Evidence remains physical, numbered and reachable from navigable ground.
	var cooler:=box(Vector3(-2,.23,-10),Vector3(.9,.42,.5),material(Color("b7c6bf")),true);cooler.name="R3Cooler"
	box(Vector3(-2,.446,-10),Vector3(.76,.015,.38),material(Color("30382e")))
	for x in [-2.43,-1.57]:box(Vector3(x,.465,-10),Vector3(.04,.035,.5),cream)
	for z in [-10.23,-9.77]:box(Vector3(-2,.465,z),Vector3(.9,.035,.04),cream)
	for x in [-2.48,-1.52]:box(Vector3(x,.31,-10),Vector3(.05,.09,.25),dark)
	sign_text("R3",Vector3(-2,.28,-9.742),12)
	box(Vector3(-2,.56,-10.3),Vector3(.9,.08,.5),cream).rotation.x=-.7
	box(Vector3(-2,.46,-10.01),Vector3(.42,.015,.25),paper)
	interact("cooler_tag","Examine R3 cooler and protected tag",Vector3(-2,.65,-10),Vector3(1,.45,.65))
	box(Vector3(-4,.44,4),Vector3(1,.88,.6),teal,true)
	box(Vector3(-4,.6,4.315),Vector3(.8,.22,.025),dark)
	sign_text("SEALED / SCENE 09",Vector3(-4,.61,4.335),11)
	box(Vector3(-3.65,.34,4.33),Vector3(.035,.17,.045),cream)
	box(Vector3(-4.4,.4,4.315),Vector3(.025,.55,.025),dark)
	box(Vector3(-4,.9,4),Vector3(.4,.03,.3),paper)
	interact("screening","Read sealed screening packet",Vector3(-4,1,4),Vector3(.6,.3,.5))
	for i in range(6):
		for x in [-4.25,-3.55]:box(Vector3(x,.055,7-i*.35),Vector3(.14,.01,.24),dark)
	interact("tracks","Examine tracks and maintenance notice",Vector3(-3.9,.5,6),Vector3(1,1,1))
	box(Vector3(7,.4,-11),Vector3(1.4,.8,.7),wood,true)
	box(Vector3(7,.83,-10.8),Vector3(.4,.03,.3),paper)
	interact("survey_log","Read survey retrieval log",Vector3(7,1,-10.8),Vector3(.6,.35,.45))
	box(Vector3(0,2.1,15.65),Vector3(3,.75,.06),dark,true)
	for x in [-1.25,1.25]:box(Vector3(x,1,15.65),Vector3(.08,2,.08),wood,true)
	sign_text("MILE NINE / MARSH ACCESS\nWEST PATH OPEN / EAST BANK CLOSED",Vector3(0,2.1,15.6),22,PI)
	box(Vector3(-2,1.3,-10.77),Vector3(1.4,.4,.05),dark,true)
	box(Vector3(-2,.65,-10.77),Vector3(.06,1.3,.06),wood,true)
	sign_text("SCENE 09 / R3\nPRESERVE TAG IN PLACE",Vector3(-2,1.3,-10.735),13)
	for x in [3.5,8.7]:
		box(Vector3(x,.65,-1.5),Vector3(.08,1.3,.08),wood,true)
		box(Vector3(x,1.05,-1.5),Vector3(.65,.4,.04),material(Color("c58e3e")),true)
		sign_text("BANK CLOSED",Vector3(x,1.08,-1.46),12)
	box(Vector3(0,.5,14.8),Vector3(.8,1,.15),teal,true)
	box(Vector3(0,1.7,14.76),Vector3(1.8,.38,.05),dark,true)
	box(Vector3(0,1.25,14.8),Vector3(.065,1.1,.065),wood,true)
	interact("wetland_return","Return to Miami Metro",Vector3(0,1.1,14.6),Vector3(1,.8,.5))
	sign_text("RETURN / MIAMI METRO",Vector3(0,1.7,14.69),16,PI)
	for file in ["crickets.mp3","wind.wav","river.wav","birds.wav"]:
		var audio:=AudioStreamPlayer.new();audio.bus="Environment";audio.stream=load("res://assets/wetland/"+file);audio.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		if file!="birds.wav":
			if audio.stream is AudioStreamMP3:audio.stream.loop=true
			elif audio.stream is AudioStreamWAV:audio.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD;audio.stream.loop_end=int(audio.stream.get_length()*audio.stream.mix_rate)
		add_child(audio);ambience.append(audio)
	footsteps=AudioStreamPlayer.new();footsteps.bus="SFX";footsteps.stream=load("res://assets/wetland/step.wav");footsteps.playback_type=AudioServer.PLAYBACK_TYPE_STREAM;add_child(footsteps)
	batch_static_boxes()

# The center path meets shallow water; the bank beyond it carries taller brush.
# Four narrow, discontinuously colored strips share one opaque draw, with no
# transparency sorting, generated texture, collision or per-frame updates.
func bank_edge(z: float, side: int, inner: bool) -> float:
	var phase:=.95 if side<0 else 3.1
	var coves:=.52*sin(z*.52+phase)+.31*sin(z*.93-phase)+.17*sin(z*1.62+phase)
	return 2.72+coves*.59 if inner else 11.72+coves*.95

func add_bank_margins() -> void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:=0
	for inner in [true,false]:
		for side in [-1,1]:
			var strip_start:=count
			for step in range(73):
				var z: float=-17.8+step*(35.6/72.0)
				var lip:=bank_edge(z,side,inner)
				var root_x: float=1.76 if inner else 13.78
				var outward: float=1.0 if inner else -1.0
				var rise: float=.026 if inner else .11+.035*cos(z*.82+side)
				var wet_patch:=.5+.5*sin(z*1.32+side*.9+.7*sin(z*.61))
				var pigments: Array[Color]=[Color("686247").lerp(Color("5c6543"),wet_patch),Color("625639").lerp(Color("756247"),wet_patch),Color("494834"),Color("393f32")]
				var profile: Array[Vector2]=[Vector2(root_x,rise*.70),Vector2(lip-outward*.34,rise),Vector2(lip,.009),Vector2(lip+outward*.14,-.023)]
				for ring in range(4):
					surface.set_color(pigments[ring].srgb_to_linear())
					surface.add_vertex(Vector3(side*profile[ring].x,profile[ring].y,z))
					count+=1
				if step==0:continue
				for lane in range(3):
					var a:=strip_start+(step-1)*4+lane
					var b:=a+1;var c:=a+4;var d:=c+1
					# Clockwise when viewed from above on both mirrored banks.
					for vertex in ([a,b,c,b,d,c] if side*outward>0 else [a,c,b,b,c,d]):
						surface.add_index(vertex)
	surface.generate_normals()
	var banks:=MeshInstance3D.new();banks.name="MarshBankMargins";banks.mesh=surface.commit()
	var finish:=material(Color.WHITE);finish.vertex_color_use_as_albedo=true
	banks.material_override=finish;banks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(banks)

func boardwalk_wayfinding(rail_finish: Material) -> void:
	# The marsh entrance text is behind the arrival checkpoint. Put its same
	# access information ahead of the player, on the existing end-of-rail posts.
	# The two panels extend away from the walkway, never into the clear route.
	for spec in [[-1.0,"WestPathMarker","← WEST PATH","OPEN"],[1.0,"EastBankMarker","EAST BANK →","CLOSED"]]:
		var side: float=spec[0]
		var upright:=box(Vector3(side*1.15,1.0,7),Vector3(.105,.50,.105),rail_finish)
		upright.name=spec[1]+"Mount"
		upright.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sign:=mounted_sign(spec[1],spec[2],spec[3],Vector3(side*1.70,1.05,7.0725),Vector2(1.12,.40))
		sign.add_to_group("field_wayfinding")
		var backing:=sign.get_child(0) as MeshInstance3D
		backing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if side>0.0:
			# The original closed-bank notice is ochre. Keep its physical
			# caution cue while retaining explicit text for color independence.
			backing.material_override.albedo_color=Color("c58e3e")

func cover(pos: Vector3, size: Vector3) -> void:
	# Simple conservative interior volume, aligned with the opaque modelled shrub.
	var body:=StaticBody3D.new();body.collision_layer=17;body.position=pos+Vector3(0,size.y/2,0);add_child(body)
	var collision:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;collision.shape=shape;body.add_child(collision)
func distant_hammock_placements() -> Array[Transform3D]:
	# Keep the foreground and the sightlines in the authored enclosure intact.
	# Beyond the original banks, the low-poly oak silhouette suggests an
	# uninterrupted treeline instead of an abrupt sky at the world edge.
	# This 196-triangle CC0 model is already in the build.
	var distant: Array[Transform3D]=[]
	for layer in range(2):
		var palette_phase: float=layer*.27
		for i in range(18):
			var theta: float=TAU*(i+palette_phase)/18.0
			var radius: float=1.0+.09*sin(i*2.63+layer)
			var x: float=cos(theta)*(29.0+layer*8.0)*radius
			var z: float=sin(theta)*(34.0+layer*8.0)*radius
			var height: float=5.6+2.4*(.5+.5*sin(i*2.02+layer*1.8))+layer*.85
			var width: float=height*(.95+.16*cos(i*3.01))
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
	var source: Node3D=load("res://assets/wetland/"+id+".glb").instantiate();add_child(source)
	var bounds:=AABB();var first:=true
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		var relative: Transform3D=source.global_transform.affine_inverse()*mesh.global_transform
		var a: AABB=relative*mesh.get_aabb();bounds=a if first else bounds.merge(a);first=false
	for mesh in source.find_children("*","MeshInstance3D",true,false):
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
			var bark: bool=source_material.resource_name.begins_with("woodBark")
			if bark:relative.basis=relative.basis*Basis.from_scale(Vector3(.55,1,.55))
			for i in range(placements.size()):
				multi.set_instance_transform(i,placements[i]*normalize*relative)
				var tint:=Color(.88+sin(i*2.7)*.09,.91+cos(i*1.9)*.07,.82+sin(i*1.3)*.08)
				# Cooler, paler farther silhouettes complement the scene fog.
				if backdrop:tint=tint.lerp(Color(.91,.96,.94),.45 if i<18 else .8)
				multi.set_instance_color(i,tint)
			batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if backdrop or id.begins_with("grass") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var shade:=Color("65533c") if bark else Color("3e552f") if id.begins_with("tree") else Color("57633b")
			# The fog already reduces distant contrast. Avoid lightening these
			# opaque, non-shadowed crowns a second time into ivory silhouettes.
			if backdrop:shade=Color("595948") if bark else Color("43583e")
			elif id=="grass_large":shade=Color("536b41")
			elif id=="grass_leafsLarge":shade=Color("75713d")
			batch.material_override=material(shade)
			batch.material_override.vertex_color_use_as_albedo=true
			batch.visibility_range_end=75 if backdrop else 55
			batch.set_meta("vegetation_kind",id)
			batch.set_meta("backdrop_layer",backdrop)
			add_child(batch)
	source.queue_free()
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
