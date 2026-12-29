extends "res://scripts/room_kit.gd"

# Retain the exact original visual holders for atomic High-only replacement.
# The four existing fitted props remain owned by room-kit; the fifth model is
# one authored absolute-position atlas mesh, not a separately fitted prop.
var apartment_dressing_targets: Array[Node3D]=[]
const APARTMENT_FITTED_HIGH_IDS=["bookcaseOpen","books","lampRoundTable","lampRoundFloor"]
const APARTMENT_DRESSING_ID="apartment_lounge_dressing"
const APARTMENT_DRESSING_MIN=Vector3(-21.0,-3.18,-33.0)
const APARTMENT_DRESSING_MAX=Vector3(21.0,5.88,6.902)

# Rita is the only fixed standing apartment cast member. Her authored
# collider and standing location remain authoritative; this tween changes
# only the visual root yaw during an actual nearby in-person conversation.
var rita_facing_actor:Node3D
var rita_rest_yaw:=0.0
var rita_dialogue_yaw:=0.0
var rita_dialogue_active:=false
var rita_facing_tween:Tween

func rita_facing_clear(actor:Node3D,listener:Node3D)->bool:
	# A visual turn never enables an otherwise blocked/remote interaction.
	# Use the original body and other scene solids to verify the conservative
	# radial visual sweep (~.44m) without changing any collision shape.
	var own_body:StaticBody3D
	for node in get_children():
		if node is StaticBody3D and node.get_meta("interaction","")=="rita":own_body=node;break
	if not is_instance_valid(own_body):return false
	var world:=get_world_3d().direct_space_state
	var shape:=CylinderShape3D.new();shape.radius=.44;shape.height=1.55
	var area:=PhysicsShapeQueryParameters3D.new();area.shape=shape
	area.transform.origin=actor.global_position+Vector3(0,.88,0)
	area.exclude=[own_body.get_rid()];area.collision_mask=1
	if not world.intersect_shape(area).is_empty():return false
	var ray:=PhysicsRayQueryParameters3D.create(listener.view_origin(),actor.global_position+Vector3(0,1.22,0),1,[own_body.get_rid()])
	return world.intersect_ray(ray).is_empty()

func turn_rita_dialogue_visual(target:float,delay:float=0.0)->void:
	if is_instance_valid(rita_facing_tween):rita_facing_tween.kill()
	rita_facing_tween=null
	if not is_instance_valid(rita_facing_actor):return
	var start:=rita_facing_actor.rotation.y
	var offset:=wrapf(target-start,-PI,PI)
	if absf(offset)<.008:return
	rita_facing_tween=create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if delay>0.0:rita_facing_tween.tween_interval(delay)
	rita_facing_tween.tween_property(rita_facing_actor,"rotation:y",start+offset,clampf(absf(offset)/4.6,.16,.75))

func begin_rita_dialogue_facing(actor:Node3D,listener:Node3D)->void:
	if not is_instance_valid(actor) or actor.get_parent()!=self or actor.get_meta("cast_id","")!="rita" or not is_instance_valid(listener) or not listener.has_method("view_origin"):return
	if actor.moving or actor.seated:return
	var delta:=to_local(listener.global_position)-actor.position
	var horizontal:=Vector2(delta.x,delta.z);var separation:=horizontal.length()
	if separation<.73 or separation>3.0:return
	var target:=atan2(delta.x,delta.z)
	if rita_dialogue_active and rita_facing_actor==actor and absf(wrapf(target-rita_dialogue_yaw,-PI,PI))<.025:return
	if not rita_facing_clear(actor,listener):return
	if rita_facing_actor!=actor:
		rita_facing_actor=actor;rita_rest_yaw=actor.rotation.y
	rita_dialogue_active=true;rita_dialogue_yaw=target
	turn_rita_dialogue_visual(target)

func end_rita_dialogue_facing(actor:Node3D)->void:
	if not rita_dialogue_active or rita_facing_actor!=actor:return
	rita_dialogue_active=false
	# A short natural pause after the conversation; re-opening cancels the
	# old return tween and turns from the actual present orientation.
	turn_rita_dialogue_visual(rita_rest_yaw,.30)

func apartment_framed_art(pos:Vector3,texture:String,identity:String,size:Vector2,yaw:float)->void:
	apartment_dressing_targets.append(notice_board(pos,texture,identity,size,yaw))

func set_high_detail(enabled: bool, pack: Node) -> bool:
	if enabled==high_detail_active:return true
	if not enabled:return set_room_high_detail(false,pack,APARTMENT_FITTED_HIGH_IDS)
	if not is_instance_valid(pack) or not pack.has_method("make_scene") or apartment_dressing_targets.size()!=10:return false
	var hide: Array[Node3D]=[]
	for holder in apartment_dressing_targets:
		if not is_instance_valid(holder):return false
		var before:=hide.size()
		for visual:MeshInstance3D in holder.find_children("*","MeshInstance3D",true,false):
			if visual.visible:hide.append(visual)
		if before==hide.size():return false
	# Stage and validate the whole new visual before any original is hidden.
	var dressing:=prepare_apartment_dressing(pack)
	if not is_instance_valid(dressing):return false
	if not set_room_high_detail(true,pack,APARTMENT_FITTED_HIGH_IDS):
		dressing.free()
		return false
	# Both candidates are complete. No awaits or external calls between
	# committing the two visual families. The generic Low reversion owns every
	# hidden visual and every High batch, including the new atlas.
	for visual in hide:
		visual.visible=false
		room_high_hidden.append(visual)
	add_child(dressing)
	room_high_batches.append(dressing)
	return true

func prepare_apartment_dressing(pack:Node)->MultiMeshInstance3D:
	var source:Node3D=pack.make_scene(APARTMENT_DRESSING_ID)
	if not is_instance_valid(source):return null
	var meshes:=source.find_children("*","MeshInstance3D",true,false)
	if source is MeshInstance3D:meshes.push_front(source)
	if meshes.size()!=1 or not source.find_children("*","CollisionObject3D",true,false).is_empty():
		source.free()
		return null
	var visual:=meshes[0] as MeshInstance3D
	var mesh:=visual.mesh as ArrayMesh
	if mesh==null or mesh.get_surface_count()!=1 or mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES or visual.skin!=null or mesh.get_blend_shape_count()!=0:
		source.free()
		return null
	var mat:=visual.get_active_material(0) as StandardMaterial3D
	if mat==null or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or mat.albedo_texture==null or mat.normal_enabled or mat.emission_enabled or mat.albedo_texture.get_width()>2048 or mat.albedo_texture.get_height()>2048:
		source.free()
		return null
	var arrays:Array=mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	var count:=indices.size() if not indices.is_empty() else vertices.size()
	if count<3 or count%3!=0 or count/3>5500:
		source.free()
		return null
	# GLTF scene is authored in apartment-local metres. Preserve placement
	# instead of scaling a malformed oversized visual into the environment.
	var relative:=Transform3D.IDENTITY
	if visual!=source:
		var node:Node3D=visual
		while node!=source:
			relative=node.transform*relative
			node=node.get_parent() as Node3D
			if node==null:
				source.free()
				return null
	var bounds:AABB=relative*mesh.get_aabb()
	if not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.position.distance_to(APARTMENT_DRESSING_MIN)>.01 or bounds.end.distance_to(APARTMENT_DRESSING_MAX)>.01:
		source.free()
		return null
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.mesh=mesh
	multi.instance_count=1
	multi.set_instance_transform(0,relative)
	var batch:=MultiMeshInstance3D.new()
	batch.name="HighApartmentLoungeDressing"
	batch.multimesh=multi
	batch.material_override=mat
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.set_meta("room_high_id",APARTMENT_DRESSING_ID)
	source.free()
	return batch

# WebGL Compatibility compiles material variants on first actual visibility.
# Prepare one instance of each *existing* High surface in the player's camera
# frustum, behind the host's opaque preparation screen, without new resources
# or a second render context. Caller owns this short-lived visual-only node.
func make_high_material_preview() -> Node3D:
	if not high_detail_active or room_high_batches.is_empty() or room_high_batches.size()>12:return null
	var holder:=Node3D.new()
	holder.name="ApartmentHighMaterialPreview"
	for i in room_high_batches.size():
		var source:MultiMeshInstance3D=room_high_batches[i]
		if not is_instance_valid(source) or source.multimesh==null or source.multimesh.mesh==null or source.material_override==null:
			holder.free();return null
		var mesh:Mesh=source.multimesh.mesh
		var bounds:=mesh.get_aabb()
		var extent:=maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
		if extent<.0001:holder.free();return null
		var instance:=MultiMesh.new()
		instance.transform_format=MultiMesh.TRANSFORM_3D
		instance.mesh=mesh;instance.instance_count=1
		var scale_factor:=.20/extent
		var center:=Vector3((i%4-1.5)*.32,(floorf(float(i)/4.0)-1.0)*.30,-1.65)
		instance.set_instance_transform(0,Transform3D.IDENTITY)
		var sample_mesh:=MultiMeshInstance3D.new()
		sample_mesh.multimesh=instance
		sample_mesh.transform=Transform3D(Basis.from_scale(Vector3.ONE*scale_factor),center-bounds.get_center()*scale_factor)
		sample_mesh.material_override=source.material_override
		sample_mesh.cast_shadow=source.cast_shadow;sample_mesh.layers=source.layers
		holder.add_child(sample_mesh)
	return holder

func _ready() -> void:
	apartment_daylight()
	var floor_mat := Surfaces.surface("oak",Color("c5c1b2"))
	var floor_slab:=box(Vector3(0,-.1,0),Vector3(18,.2,14),floor_mat,true)
	floor_slab.name="ApartmentFloor"
	var wall := wall_finish()
	wall.albedo_color=Color("ded5c2")
	for x in [-9,9]:box(Vector3(x,1.5,0),Vector3(.15,3,14),wall,true)
	box(Vector3(0,1.5,7),Vector3(18,3,.15),wall,true)
	# North windows are actual wall openings so the shutters cast sunlight.
	box(Vector3(0,.45,-7),Vector3(18,.9,.15),wall,true)
	box(Vector3(0,2.9,-7),Vector3(18,.2,.15),wall,true)
	for x in [-8.8,-4.5,0,4.5,8.8]:box(Vector3(x,1.8,-7),Vector3(.18,2.1,.16),cream,true)
	var glazing:=material(Color(.72,.8,.77,.08))
	glazing.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.cull_mode=BaseMaterial3D.CULL_DISABLED
	glazing.roughness=.60
	glazing.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	var painted_shutter:=material(Color("d8d7c8"))
	painted_shutter.roughness=.87
	painted_shutter.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	for window in [[-6.65,4.12],[-2.25,4.32],[2.25,4.32],[6.65,4.12]]:
		var x: float=window[0];var opening: float=window[1]
		box(Vector3(x,.94,-6.95),Vector3(opening+.2,.1,.24),paper)
		for i in range(15):
			var blade:=box(Vector3(x,1.05+i*.115,-6.92),Vector3(opening-.04,.025,.13),painted_shutter)
			blade.rotation.x=-.49
		# Paired shutter leaves sit in front of the glass. The stiles meet the
		# sill and header and mask the continuous blades where the leaves meet.
		for offset in [-opening*.5,0.0,opening*.5]:
			box(Vector3(x+offset,1.85,-6.92),Vector3(.075,1.78,.15),painted_shutter)
		for offset in [-opening*.25,opening*.25]:
			box(Vector3(x+offset,1.85,-6.855),Vector3(.023,1.64,.025),cream)
		var pane:=box(Vector3(x,1.85,-7.01),Vector3(opening+.05,1.9,.025),glazing,true)
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.get_node("Solid").collision_layer=1
		box(Vector3(x,2.76,-6.96),Vector3(opening+.2,.12,.12),paper)
	for x in [-8.94,8.94]:box(Vector3(x,1.5,-6.97),Vector3(.2,3,.16),paper,true)
	var ceiling_paint:=material(Color("e0ded4"))
	ceiling_paint.roughness=.97
	ceiling_paint.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	box(Vector3(0,3.075,0),Vector3(18,.15,14),ceiling_paint)
	home_ceiling_fan(Vector3(-3,2.8,-1.8))
	# Signature white open divider; the unseen apartment layout is inferred.
	var shelf := box(Vector3(1.52,.2,.6),Vector3(4.84,.07,.52),paper)
	shelf.name = "WhiteShelfDivider"
	var shelf_collision := box(Vector3(1.52,1.2,.6),Vector3(4.84,2.4,.5),paper,true)
	shelf_collision.name="DividerEnvelope"
	shelf_collision.visible = false
	for y in [.65,1.1,1.55,2.0]:box(Vector3(1.52,y,.6),Vector3(4.84,.065,.52),paper)
	# Square supports meet the floor and shelf ends flush. The former leaning
	# posts made the horizontal boards look clipped from the lounge angle.
	# Keep the exact existing invisible DividerEnvelope and route.
	for spec in [["DividerUprightLeft",-.845],["DividerUprightCenter",1.52],["DividerUprightRight",3.885]]:
		var upright:=box(Vector3(spec[1],1.2,.6),Vector3(.11,2.4,.52),paper)
		upright.name=spec[0]
	var divider_cap:=box(Vector3(1.52,2.385,.6),Vector3(4.84,.03,.52),paper)
	divider_cap.name="DividerTopRail"
	dress_divider()
	# Warm lounge and furniture landmarks from the supplied photograph.
	var media:=interior("modern_wooden_cabinet",Vector3(-8.35,0,-3),2.2,PI/2)
	media.name="LivingMediaCabinet";media.scale.y=.7/media.get_meta("prop_size").y;prop_collision(media)
	apartment_dressing_targets.append(furnishing("televisionModern",Vector3(-8.35,.7,-3),1.1,PI/2))
	for i in range(2):
		apartment_framed_art(Vector3(-8.88,2.1,-4.6+i*1.4),"coastal_print_"+str(i+1),"Framed coastal print",Vector2(.8,.95),PI/2)
	# A stitched darker edge gives the rug shape without a second collision floor.
	var rug_edge:=box(Vector3(-4.0,.002,-3.0),Vector3(5.5,.004,4.4),Surfaces.surface("linen",Color("a79b80")))
	rug_edge.name="LivingRugEdge"
	var rug_field:=box(Vector3(-4.0,.005,-3.0),Vector3(5.25,.002,4.15),Surfaces.surface("linen",Color("d8c8a7")))
	rug_field.name="LivingRugField"
	finish_living_rug(rug_field)
	var sofa:=interior("sofa_02",Vector3(-5.2,0,-4.7),2.4)
	sofa.name="LivingSofa";prop_collision(sofa)
	soften_upholstery(sofa,"sofa_02")
	var seat:=interior("modern_arm_chair_01",Vector3(-2.8,0,-4.3),.9,-.8)
	seat.name="loungeChair"
	prop_collision(seat)
	soften_upholstery(seat,"pillow")
	var table:=interior("modern_coffee_table_01",Vector3(-4.8,0,-2.9),0,PI/2,.43)
	table.name="tableCoffee"
	prop_collision(table)
	furnishing("books",Vector3(-4.8,.43,-2.9),.34)
	var side:=interior("side_table_01",Vector3(-7,0,-4.4),.6)
	prop_collision(side)
	var side_top:=top_of(side)
	furnishing("lampRoundTable",Vector3(-7.08,side_top,-4.45),.30)
	interior("potted_plant_04",Vector3(-6.83,side_top,-4.30),.15)
	var console:=interior("modern_wooden_cabinet",Vector3(-5.2,0,-6.3),2.1)
	console.name="WindowConsole";prop_collision(console)
	var window_plant:=interior("potted_plant_04",Vector3(-5.8,top_of(console),-6.3),.36)
	window_plant.name="HomeWindowPlant"
	furnishing("books",Vector3(-4.7,top_of(console),-6.3),.4)
	finish_floor_lamp(furnishing("lampRoundFloor",Vector3(-1.6,0,-5.9),.29))
	apartment_practical(Vector3(-1.6,1.47,-5.9),.09)
	apartment_practical(Vector3(-7.08,side_top+.3,-4.45),.075)
	# A reading corner gives the bedroom partition's lounge face a domestic purpose.
	var reading:=interior("modern_arm_chair_01",Vector3(1.8,0,-4.8),.9,-PI/2)
	prop_collision(reading)
	soften_upholstery(reading,"pillow")
	var reading_table:=interior("side_table_01",Vector3(1.8,0,-3.6),.55)
	prop_collision(reading_table)
	furnishing("books",Vector3(1.70,top_of(reading_table),-3.54),.22)
	furnishing("lampRoundTable",Vector3(1.93,top_of(reading_table),-3.69),.23)
	apartment_practical(Vector3(1.93,top_of(reading_table)+.24,-3.69),.075)
	apartment_framed_art(Vector3(3.92,1.9,-4.7),"sailing_study.svg","Lounge sailing print",Vector2(1.65,1.2),-PI/2)
	apartment_framed_art(Vector3(3.92,1.9,-2.4),"botanical_study.svg","Lounge botanical print",Vector2(.95,1.2),-PI/2)
	# A readable home workstation. The old floor-colored top, unshadowed
	# desktop props and disconnected side slabs looked like a floating monitor.
	# Keep the case-note and phone interaction anchors in their authored places.
	var desk_top:=box(Vector3(-5.5,.78,3),Vector3(2.2,.07,.85),Surfaces.surface("oak",Color("f1e2c7")))
	desk_top.name="HomeDeskTop"
	# One stable, full-height footprint matches the visible desk. In both
	# camera modes, a player cannot walk through a support or under the top.
	var desk_solid:=box(Vector3(-5.5,.4075,3),Vector3(2.2,.815,.85),paper,true)
	desk_solid.name="HomeDeskEnvelope";desk_solid.visible=false
	var frame:=material(Color("5b5143"))
	var front:=Surfaces.surface("oak",Color("b8a88b"))
	var trim:=material(Color("9f927c"))
	for x in [-6.39,-4.61]:
		for z in [2.67,3.33]:box(Vector3(x,.3725,z),Vector3(.075,.745,.075),frame)
		box(Vector3(x,.18,3),Vector3(.055,.045,.60),frame)
	# A shallow apron gives the top a visible edge and joins the legs without
	# a monolithic slab. The rear rail anchors the monitor-facing side.
	box(Vector3(-5.5,.69,3.38),Vector3(1.82,.11,.07),front)
	box(Vector3(-5.5,.69,2.62),Vector3(1.82,.11,.07),front)
	for x in [-6.39,-4.61]:box(Vector3(x,.69,3),Vector3(.075,.11,.66),frame)
	box(Vector3(-5.5,.777,3.428),Vector3(2.19,.043,.012),trim)
	# Sit the monitor chair along the keyboard axis, not in the player's
	# entry lane. The center of the table is now approachable without clipping.
	chair(Vector3(-6.18,0,3.98))
	personal_notebook()
	interact("home_notes","Review personal case notes",Vector3(-5.5,.92,3.1),Vector3(.5,.18,.4))
	var note_target:=get_child(get_child_count()-1) as StaticBody3D
	home_notes_target_card(note_target)
	var worktop_y:float=desk_top.position.y+desk_top.mesh.size.y*.5
	var phone:=desktop_prop("office-phone",Vector3(-4.8,worktop_y,3.0),.27)
	phone.name="HomeTelephone"
	finish_home_phone(phone)
	interact("home_phone","Check the telephone",Vector3(-4.8,.98,3.0),Vector3(.35,.25,.3))
	var phone_target:=get_child(get_child_count()-1) as StaticBody3D
	phone_target.add_to_group("apartment_task_target");phone_target.set_meta("task_marker_offset",Vector3.ZERO)
	var monitor:=desktop_prop("monitor",Vector3(-6.18,worktop_y,2.80),.54)
	monitor.name="HomeMonitor"
	# Preserve the reviewed monitor's complete model. Give its existing
	# housing a softer dielectric finish instead of crushing the stand to black.
	var housing:=material(Color("3c4342"));housing.roughness=.62
	for visual in monitor.find_children("*","MeshInstance3D",true,false):
		if visual.name=="WorkstationDisplay":continue
		for n in visual.mesh.get_surface_count():visual.set_surface_override_material(n,housing)
	var pad:=box(Vector3(-6.06,worktop_y+.002,3.13),Vector3(.65,.004,.37),Surfaces.surface("linen",Color("4e5d59")))
	pad.name="HomeDeskPad"
	var keyboard:=desktop_prop("keyboard-detailed",Vector3(-6.16,worktop_y+.004,3.105),.36)
	keyboard.name="HomeKeyboard"
	var mouse:=desktop_prop("mouse",Vector3(-5.86,worktop_y+.004,3.105),.075)
	mouse.name="HomeMouse"
	var desk_lamp:=interior("desk_lamp_arm_01",Vector3(-4.69,worktop_y,2.74),0,PI/2,.48)
	desk_lamp.name="HomeTaskLamp"
	# The bright orange, slender articulated arm looked like a stray line over
	# the distant living furniture. Keep its genuine fitted mesh and normals,
	# but use a restrained graphite housing and warm matte shade.
	for visual in desk_lamp.find_children("*","MeshInstance3D",true,false):
		for i in visual.mesh.get_surface_count():
			var original: Material=visual.get_active_material(i)
			if not original is StandardMaterial3D:continue
			var finish:StandardMaterial3D=original.duplicate()
			finish.albedo_texture=null;finish.metallic=.15;finish.roughness=.83
			if original.emission_enabled:
				finish.albedo_color=Color("e6d8bd");finish.emission_energy_multiplier=.16
			else:
				finish.albedo_color=Color("4d5653");finish.emission_enabled=false
			visual.set_surface_override_material(i,finish)
	# Replace the weak existing desk fill with a downward spot. One shadow
	# map makes actual feet and desktop contact legible; floor, desk and
	# shade are not lit as though they were one flat surface.
	var desk_glow:=SpotLight3D.new()
	desk_glow.name="HomeDeskDaylight"
	desk_glow.position=Vector3(-5.65,2.73,4.11)
	desk_glow.light_color=Color("fff0d8")
	desk_glow.light_energy=.54
	desk_glow.spot_range=3.5
	desk_glow.spot_angle=42.0
	desk_glow.spot_attenuation=.65
	desk_glow.shadow_enabled=true
	add_child(desk_glow)
	desk_glow.look_at(Vector3(-5.55,.75,2.96),Vector3.UP)
	var entry_storage:=interior("modern_wooden_cabinet",Vector3(-8.5,0,3.8),1.7,PI/2)
	prop_collision(entry_storage)
	furnishing("books",Vector3(-8.5,top_of(entry_storage),3.5),.35,PI/2)
	interior("potted_plant_04",Vector3(-8.5,top_of(entry_storage),4.2),.24)
	# A small dining group gives the shelf's south side a purpose; the aisle at z=2 stays clear.
	var dining:=furnishing("tableRound",Vector3(1.5,0,4.75),1.4)
	dining.name="DiningTable";dining.scale.y=.75/dining.get_meta("prop_size").y;prop_collision(dining)
	for spec in [[Vector3(1.5,0,3.55),0.0],[Vector3(1.5,0,5.95),PI],[Vector3(.3,0,4.75),PI/2],[Vector3(2.7,0,4.75),-PI/2]]:
		var seat_dining:=interior("dining_chair_02",spec[0],.45,spec[1])
		seat_dining.add_to_group("dining_chair");prop_collision(seat_dining)
	furnishing("books",Vector3(1.2,.75,4.75),.25)
	interior("potted_plant_04",Vector3(1.7,.75,4.75),.21)
	var work_storage:=furnishing("bookcaseOpen",Vector3(-3.4,0,6.5),1.0)
	work_storage.scale.y=2.05/work_storage.get_meta("prop_size").y;prop_collision(work_storage)
	# Separate compact kitchen and bedroom areas, with open walking connections.
	for item in [["kitchenSink",1.3,1.2],["kitchenCabinetDrawer",2.5,1.2],["kitchenStove",3.5,.8],["kitchenCabinetDrawer",4.5,1.2]]:
		var unit:=furnishing(item[0],Vector3(8.57,0,item[1]),item[2],-PI/2)
		var unit_size: Vector3=unit.get_meta("prop_size")
		# The sink's source bounds include its tap; align the .45m source worktop,
		# rather than flattening the tap to the same height as the other cabinets.
		var total_height: float=.94*(.49/.45) if item[0]=="kitchenSink" else .94
		unit.scale.y=total_height/unit_size.y
		unit.scale.z=.68/unit_size.z
		unit.set_meta("working_height",.94);unit.add_to_group("kitchen_base_unit")
		prop_collision(unit)
	furnishing("kitchenCoffeeMachine",Vector3(8.5,.94,2.5),.28,-PI/2)
	var refrigerator:=furnishing("kitchenFridge",Vector3(8.56,0,.25),.9,-PI/2)
	var fridge_size: Vector3=refrigerator.get_meta("prop_size")
	refrigerator.scale.y=1.95/fridge_size.y;refrigerator.scale.z=.7/fridge_size.z;prop_collision(refrigerator)
	for z in [1.3,2.5,4.5]:
		var upper:=furnishing("kitchenCabinetUpper",Vector3(8.74,1.7,z),1.2,-PI/2)
		var upper_size: Vector3=upper.get_meta("prop_size")
		upper.scale.y=.65/upper_size.y;upper.scale.z=.34/upper_size.z;prop_collision(upper)
	kitchen_splashback()
	# Keep the work surfaces recognizably domestic without obstructing the sink or stove.
	kitchen_counter_details()
	interior("potted_plant_04",Vector3(8.65,.94,4.17),.19)
	wall_clock(Vector3(8.88,2.6,5.8),-PI/2)
	var partition_finish:=wall_finish()
	partition_finish.albedo_color=Color("c6d2bf")
	var partition:=box(Vector3(4,1.5,-3.08),Vector3(.12,3,7.96),partition_finish,true)
	partition.name="HomeLoungeAccentPartition"
	# A compact double bed with a textile cover, headboard and usable bedside tables.
	box(Vector3(6.4,.23,-4.9),Vector3(2.0,.46,2.5),wood,true)
	box(Vector3(6.4,.5,-4.9),Vector3(1.95,.22,2.45),Surfaces.surface("linen",Color("ccc8b4")))
	var duvet:=Surfaces.surface("linen",Color("66776d"))
	box(Vector3(6.4,.65,-4.45),Vector3(1.98,.08,1.55),duvet)
	# Let the textile wrap over the mattress edge instead of ending as a
	# rigid tabletop. All three hanging sections lie above the solid frame.
	for x in [5.41,7.39]:
		box(Vector3(x,.616,-4.45),Vector3(.035,.138,1.55),duvet)
	box(Vector3(6.4,.616,-3.676),Vector3(1.98,.138,.035),duvet)
	# A folded upper edge and narrow foot seam read as linen rather than a hard slab.
	var folded_blanket:=box(Vector3(6.4,.699,-5.12),Vector3(1.98,.018,.2),Surfaces.surface("linen",Color("86978a")))
	folded_blanket.name="BedLinenFold"
	box(Vector3(6.4,.693,-3.78),Vector3(1.93,.008,.035),Surfaces.surface("linen",Color("53675c")))
	box(Vector3(6.4,.65,-6.2),Vector3(2.1,1.3,.12),wood,true)
	var pillow_mesh:=rounded_pillow_mesh()
	for x in [5.9,6.9]:
		var cushion:=MeshInstance3D.new()
		cushion.name="BedPillow"
		cushion.mesh=pillow_mesh
		cushion.material_override=Surfaces.surface("linen",Color("eee3ca"))
		cushion.position=Vector3(x,.70,-5.8)
		cushion.rotation.y=deg_to_rad(-4.0 if x<6.4 else 2.0)
		add_child(cushion)
	for x in [4.85,7.95]:
		var bedside:=interior("side_table_01",Vector3(x,0,-5.7),.55)
		prop_collision(bedside)
		furnishing("lampRoundTable",Vector3(x,top_of(bedside),-5.7),.3)
		apartment_practical(Vector3(x,top_of(bedside)+.25,-5.7),.075)
	var dresser:=interior("modern_wooden_cabinet",Vector3(8.5,0,-2.3),1.9,-PI/2)
	prop_collision(dresser)
	interior("potted_plant_04",Vector3(8.5,top_of(dresser),-2.8),.25)
	apartment_framed_art(Vector3(4.08,1.9,-3.8),"coastal_print_1","Bedroom coastal study",Vector2(1.2,1.35),PI/2)
	apartment_framed_art(Vector3(-8.88,1.83,1.25),"coastal_print_2","Entry coastal study",Vector2(1.2,1.4),PI/2)
	apartment_framed_art(Vector3(-.6,1.9,6.88),"sailing_study.svg","Sailing study",Vector2(1.5,1.1),PI)
	apartment_framed_art(Vector3(4.6,1.95,6.88),"botanical_study.svg","Botanical study",Vector2(1.0,1.3),PI)
	box(Vector3(-7,1.35,6.9),Vector3(1.25,2.7,.09),wood)
	for x in [-7.67,-6.33]:box(Vector3(x,1.38,6.82),Vector3(.09,2.76,.15),paper)
	box(Vector3(-7,2.8,6.82),Vector3(1.43,.1,.15),paper)
	dress_entry_door()
	interact("return_metro","Return to Miami Metro",Vector3(-7,1.4,6.8),Vector3(1.3,2.6,.1))

	actor("rita",Vector3(-2.25,0,-.9),-.48)
	# Keep all new detail on existing surfaces, out of preparation/travel routes.
	for x in [-.3,.45,2.7,3.4]:furnishing("books",Vector3(x,1.59,.6),.35)
	for x in [-8.88,8.88]:box(Vector3(x,.06,0),Vector3(.06,.12,13.8),paper)
	# Ground the remaining walls with the same painted skirting; no solid geometry.
	for z in [-6.88,6.88]:box(Vector3(0,.06,z),Vector3(17.7,.12,.045),paper)
	for x in [3.91,4.09]:box(Vector3(x,.06,-3.08),Vector3(.025,.12,7.94),paper)
	# A thin painted cornice ties the open-plan ceiling to the same simple
	# white woodwork as the shutters, partition and doorway.
	for x in [-8.88,8.88]:box(Vector3(x,2.965,0),Vector3(.11,.07,13.77),paper)
	for z in [-6.88,6.88]:box(Vector3(0,2.965,z),Vector3(17.77,.07,.11),paper)
	dress_home_zones(sofa,work_storage,dresser,pillow_mesh)
	_finish_kitchen_materials()
	finish_interior_books()
	batch_static_boxes()
	batch_static_props()

func apartment_daylight() -> void:
	# Shutters and walls should read as painted matte surfaces in cool, softly
	# warm Miami daylight. Broad diffuse sky bounce carries the room rather
	# than a bright omni next to each shutter or ceiling.
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("c7d7de")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e9e5dc")
	env.ambient_light_energy=.48
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-34,175,0)
	sun.light_color=Color("fff1dc")
	sun.light_energy=.52
	sun.shadow_enabled=true
	# A compact interior already reads well with two shadow splits. Keep the
	# original Low sun, spotlights and all High models without the four-split
	# shadow variant that stalled the first real camera turn on the web build.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance=32.0
	add_child(sun)
	# A below-fan point projected a second fan onto the ceiling. Give its
	# shadow budget to daylight from the shutters: one downward cone, not
	# six cubemap faces, grounds the sofa and table without hitting the fan.
	var window_light:=SpotLight3D.new()
	window_light.name="LoungeWindowDaylight"
	window_light.position=Vector3(-4.25,2.62,-6.73)
	window_light.light_color=Color("f3ecda")
	window_light.light_energy=.72
	window_light.spot_range=8.0;window_light.spot_angle=42.0
	window_light.spot_attenuation=.5;window_light.spot_angle_attenuation=.7
	window_light.shadow_enabled=true
	add_child(window_light)
	window_light.look_at(Vector3(-4.05,-.10,-3.95),Vector3.UP)
	room_fill(Vector3(6.2,1.45,-4.9),Color("e5eff4"),.15,5.8,false)
	room_fill(Vector3(-4.7,1.55,2.9),Color("f6eee0"),.09,5.2,false)
	room_fill(Vector3(6.8,2.25,3.1),Color("f5e9d7"),.22,6.0,false)

# Layer the personal spaces in the existing plan. Large pieces reserve a
# fitted collision footprint; textiles and small everyday items are visual
# only and sit on actual surfaces. The desk/review, telephone, exit and
# existing walking connections remain untouched.
func dress_home_zones(sofa: Node3D, shelving: Node3D, dresser: Node3D, pillow_mesh: Mesh) -> void:
	var slate:=Surfaces.surface("linen",Color("5d706d"))
	var ash:=Surfaces.surface("linen",Color("9daca0"))
	var sand:=Surfaces.surface("linen",Color("cbb697"))
	var umber:=Surfaces.surface("linen",Color("8f7656"))
	fitted_rug("WorkRug",Vector2(-5.5,3.34),Vector2(3.4,3.28),slate,ash,.085)
	fitted_rug("DiningRug",Vector2(1.50,4.75),Vector2(3.05,3.10),umber,sand,.105)
	fitted_rug("BedroomRunner",Vector2(6.4,-2.92),Vector2(3.3,.95),slate,ash,.065)
	fitted_rug("EntryMat",Vector2(-7.0,6.12),Vector2(1.20,.60),umber,sand,.06)
	fitted_rug("KitchenMat",Vector2(7.74,2.82),Vector2(.66,3.25),slate,ash,.055)
	dress_home_storage(shelving)
	dress_home_lounge(sofa,pillow_mesh)
	dress_lounge_cup()
	dress_home_dining()
	dress_home_bedroom(dresser)
	dress_home_kitchen()
	dress_pendant("HomeWork",Vector2(-4.9,3.8))
	dress_pendant("HomeDining",Vector2(1.50,4.75))

func fitted_rug(id: String, center: Vector2, extent: Vector2, edging: Material, field: Material, hem: float) -> void:
	# All rugs share the living-room floor datum: 0 to .004m binding and
	# .004 to .006m textile, not raised platforms or extra physics floors.
	decor_box(id+"Edge",Vector3(center.x,.002,center.y),Vector3(extent.x,.004,extent.y),edging)
	var inside:=extent-Vector2.ONE*hem*2.0
	decor_box(id+"Field",Vector3(center.x,.005,center.y),Vector3(inside.x,.002,inside.y),field)
	# Woven inset bands give the otherwise large empty floor a human scale.
	for side in [-1,1]:
		decor_box("",Vector3(center.x,.0062,center.y+float(side)*(inside.y*.5-.055)),Vector3(inside.x-.07,.0004,.025),edging)

func decor_box(id: String, pos: Vector3, extent: Vector3, finish: Material) -> MeshInstance3D:
	var item:=box(pos,extent,finish)
	if not id.is_empty():item.name=id
	# Small surface dressing stays out of the directional/spot shadow maps;
	# contact is geometric, not faked by adding another light.
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return item

# The living rug uses one registered top sheet (two triangles), not dozens
# of overlay strips or a second collision floor. The existing bound edging
# and 2mm textile layer still provide its physical datum.
func finish_living_rug(base:MeshInstance3D) -> void:
	var woven:=material(Color.WHITE)
	woven.albedo_texture=load("res://assets/materials/apartment/home_living_rug.jpg")
	woven.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	woven.texture_repeat=false
	woven.roughness=.96
	woven.metallic_specular=.12
	var surface:=PlaneMesh.new()
	surface.size=Vector2(base.mesh.size.x,base.mesh.size.z)
	var top:=MeshInstance3D.new()
	top.name="LivingRugWovenTop";top.mesh=surface;top.material_override=woven
	top.position=base.position+Vector3.UP*(base.mesh.size.y*.5+.00012)
	top.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The existing field is the datum, but do not draw two nearly coplanar faces.
	base.visible=false
	add_child(top)

# Scale the existing plant rather than loading another leaf/texture asset.
# The mug lives on an inset coaster in the empty far right of the same
# 43cm tabletop, clear of the books, magazine, remote and all walk routes.
# Its single lathed shell has a real annular rim and an actual interior.
func dress_lounge_cup() -> void:
	var at:=Vector3(-4.36,.43,-3.11)
	var cork:=Surfaces.surface("linen",Color("b5a086"))
	var coaster:=fixture_cylinder(at+Vector3.UP*.004,.079,.008,cork)
	coaster.name="HomeCoffeeCoaster";coaster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glaze:=material(Color("d5bd9b"))
	glaze.roughness=.64;glaze.metallic_specular=.23
	var profile:Array[Vector2]=[Vector2(.034,0.0),Vector2(.040,.008),Vector2(.045,.078),Vector2(.045,.086),Vector2(.038,.086),Vector2(.038,.077),Vector2(.034,.013),Vector2(.0001,.013)]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(profile.size()-1):
		for sector in 20:
			var a:=float(sector)*TAU/20.0
			var b:=float(sector+1)*TAU/20.0
			var p0:=Vector3(cos(a)*profile[ring].x,profile[ring].y,sin(a)*profile[ring].x)
			var p1:=Vector3(cos(b)*profile[ring].x,profile[ring].y,sin(b)*profile[ring].x)
			var p2:=Vector3(cos(a)*profile[ring+1].x,profile[ring+1].y,sin(a)*profile[ring+1].x)
			var p3:=Vector3(cos(b)*profile[ring+1].x,profile[ring+1].y,sin(b)*profile[ring+1].x)
			for vertex in [p0,p1,p2,p1,p3,p2]:st.add_vertex(vertex)
	st.index();st.generate_normals()
	var mug:=MeshInstance3D.new()
	mug.name="HomeLoungeMug";mug.mesh=st.commit();mug.material_override=glaze
	mug.position=at+Vector3.UP*.008
	mug.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mug)
	var ring:=TorusMesh.new()
	ring.inner_radius=.020;ring.outer_radius=.027;ring.rings=12;ring.ring_segments=8
	var handle:=MeshInstance3D.new()
	handle.name="HomeLoungeMugHandle";handle.mesh=ring;handle.material_override=glaze
	handle.rotation.x=PI*.5
	handle.position=mug.position+Vector3(.045,.046,0)
	handle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(handle)


func dress_home_storage(shelving: Node3D) -> void:
	# The normalized open bookcase model's actual horizontal shelf tops are
	# .3028, .8619, 1.421 and 1.9801 metres (verified against its triangles).
	var lower:=furnishing("books",Vector3(shelving.position.x-.18,.3028,shelving.position.z),.35)
	lower.name="HomeShelfBooksLower"
	var upper:=furnishing("books",Vector3(shelving.position.x+.12,1.421,shelving.position.z),.40)
	upper.name="HomeShelfBooksUpper"
	var basket:=Surfaces.surface("linen",Color("a8997b"))
	var basket_lid:=Surfaces.surface("linen",Color("c7b79a"))
	var label:=material(Color("e4d9c2"))
	for x in [-3.58,-3.21]:
		decor_box("",Vector3(x,.8619+.115,6.50),Vector3(.31,.23,.35),basket)
		decor_box("",Vector3(x,.8619+.23+.016,6.50),Vector3(.326,.032,.365),basket_lid)
		decor_box("",Vector3(x,1.012,6.322),Vector3(.105,.052,.006),label)
	# A shoe bench on the unused south wall, not in the door/desk approach.
	# The low solid matches its visible top; individual legs remain visible.
	var bench_frame:=Surfaces.surface("oak",Color("a18a68"))
	var bench_fabric:=Surfaces.surface("linen",Color("778b81"))
	var hull:=box(Vector3(-4.90,.26,6.48),Vector3(1.25,.52,.42),paper,true)
	hull.name="HomeEntryBenchEnvelope";hull.visible=false
	for x in [-5.435,-4.365]:
		for z in [6.325,6.635]:
			box(Vector3(x,.20,z),Vector3(.065,.40,.065),bench_frame)
	box(Vector3(-4.9,.42,6.48),Vector3(1.25,.04,.42),bench_frame)
	var cushion:=box(Vector3(-4.9,.48,6.48),Vector3(1.20,.08,.385),bench_fabric)
	cushion.name="HomeEntryBenchSeat"
	# Folded canvas bag, strap and small personal mail on the bench.
	var bag:=Surfaces.surface("linen",Color("6f7464"))
	var strap:=material(Color("6b5542"))
	decor_box("",Vector3(-4.58,.578,6.49),Vector3(.35,.116,.25),bag)
	decor_box("",Vector3(-4.58,.641,6.49),Vector3(.355,.010,.25),bag)
	for x in [-4.68,-4.48]:
		decor_box("",Vector3(x,.649,6.49),Vector3(.033,.006,.25),strap)
	decor_box("",Vector3(-5.19,.526,6.50),Vector3(.24,.012,.15),paper)
	apartment_framed_art(Vector3(-4.9,1.7,6.88),"botanical_study.svg","Entry botanical print",Vector2(.76,.96),PI)
	var peg:=material(Color("7e857c"));peg.roughness=.64
	# Wall inner face is z=6.925; the rail attaches there and the hooks
	# overlap its visible face. The hanging cloth is attached to a hook.
	decor_box("",Vector3(-5.00,1.12,6.899),Vector3(.95,.09,.052),bench_frame)
	for x in [-5.38,-5.13,-4.88,-4.63]:
		decor_box("",Vector3(x,1.12,6.85),Vector3(.045,.08,.054),peg)
	decor_box("",Vector3(-5.13,.931,6.819),Vector3(.12,.33,.03),bench_fabric)

func dress_home_lounge(sofa: Node3D, pillow_mesh: Mesh) -> void:
	var seat:=sofa.find_child("sofa_02_Seat",true,false) as MeshInstance3D
	var seat_bounds:=seat.global_transform*seat.get_aabb()
	var colors:Array[Color]=[Color("d2bca0"),Color("8b9d90")]
	for index in 2:
		var cushion:=MeshInstance3D.new()
		cushion.name="HomeSofaCushion"+str(index+1)
		cushion.mesh=pillow_mesh
		cushion.material_override=Surfaces.surface("linen",colors[index])
		cushion.rotation=Vector3(.82,deg_to_rad(-5.0 if index==0 else 7.0),0)
		cushion.scale=Vector3(.57,.91,.70)
		cushion.position=Vector3(-5.78 if index==0 else -4.68,seat_bounds.end.y,-4.59)
		add_child(cushion)
		# Compute the rotated mesh's real lower extent, rather than guess.
		cushion.position.y+=seat_bounds.end.y-(cushion.global_transform*cushion.get_aabb()).position.y
	# The existing 43cm coffee table still carries its books; add a separate
	# horizontal magazine, coarse paper edge and dark TV remote.
	var cover:=material(Color("607a77"))
	decor_box("HomeCoffeeMagazine",Vector3(-5.16,.438,-2.90),Vector3(.255,.016,.185),paper)
	decor_box("",Vector3(-5.16,.448,-2.90),Vector3(.259,.004,.189),cover)
	var title:=material(Color("ddd4bb"))
	decor_box("",Vector3(-5.16,.4505,-2.957),Vector3(.18,.001,.021),title)
	var remote:=material(Color("343c3d"))
	decor_box("",Vector3(-4.36,.443,-2.88),Vector3(.058,.026,.19),remote)
	var keys:=material(Color("999c94"))
	for z in [-2.932,-2.907,-2.882,-2.857]:
		decor_box("",Vector3(-4.36,.457,z),Vector3(.035,.002,.012),keys)

func dress_home_dining() -> void:
	var placemat:=Surfaces.surface("linen",Color("677e75"))
	var ceramic:=material(Color("e8dfc9"));ceramic.roughness=.61
	var center:=material(Color("c8bca2"))
	var napkin:=Surfaces.surface("linen",Color("c8b093"))
	for index in 2:
		var z:=4.27 if index==0 else 5.23
		decor_box("HomeDiningMat"+str(index+1),Vector3(1.5,.752,z),Vector3(.46,.004,.31),placemat)
		var plate:=cylinder(Vector3(1.45,.763,z),.112,.018,ceramic)
		plate.name="HomeDiningPlate"+str(index+1)
		plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var well:=cylinder(Vector3(1.45,.7725,z),.087,.001,center)
		well.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor_box("",Vector3(1.67,.763,z),Vector3(.08,.018,.19),napkin)
	# A dining sideboard occupies blank wall space without placing furniture
	# in the central cross-room aisle or the adjacent chair's footprint.
	# This cabinet has 210 source triangles rather than the high-detail
	# 24,976-triangle photo-scan used at the other established landmarks.
	# Through multiple shadow passes, the latter made far kitchen views
	# render 62% more primitives. Keep the new dressing deliberately cheap.
	var sideboard:=furnishing("cabinetTelevisionDoors",Vector3(-.60,0,6.57),1.52,PI)
	sideboard.name="HomeDiningSideboard"
	var size:Vector3=sideboard.get_meta("prop_size")
	sideboard.scale.y=.76/size.y
	var sideboard_wood:=Surfaces.surface("oak",Color("b5a181"))
	for visual in sideboard.find_children("*","MeshInstance3D",true,false):
		for i in visual.mesh.get_surface_count():
			var source:Material=visual.mesh.surface_get_material(i)
			if "wood" in source.resource_name.to_lower():visual.set_surface_override_material(i,sideboard_wood)
	prop_collision(sideboard)
	var tray_mat:=Surfaces.surface("oak",Color("a78960"))
	decor_box("",Vector3(-.83,.772,6.53),Vector3(.44,.024,.20),tray_mat)
	decor_box("",Vector3(-.83,.787,6.53),Vector3(.33,.006,.145),paper)
	var bowl:=cylinder(Vector3(.00,.805,6.53),.078,.09,ceramic)
	bowl.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func dress_home_bedroom(dresser: Node3D) -> void:
	var throw_finish:=Surfaces.surface("linen",Color("b8a989"))
	decor_box("",Vector3(6.4,.7025,-4.01),Vector3(1.98,.025,.40),throw_finish)
	for x in [5.41,7.39]:
		decor_box("",Vector3(x,.64,-4.01),Vector3(.025,.10,.40),throw_finish)
	var folded:=Surfaces.surface("linen",Color("b7c1b4"))
	var top:=top_of(dresser)
	decor_box("",Vector3(8.5,top+.032,-1.9),Vector3(.28,.064,.30),folded)
	decor_box("",Vector3(8.5,top+.088,-1.9),Vector3(.25,.048,.27),throw_finish)

func dress_home_kitchen() -> void:
	var enamel:=material(Color("dad2bf"));enamel.roughness=.66
	var lid:=material(Color("8e7959"))
	for spec in [[4.78,.115,.055],[4.96,.145,.055]]:
		var jar:=cylinder(Vector3(8.75,.94+spec[1]*.5,spec[0]),spec[2],spec[1],enamel)
		jar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap:=cylinder(Vector3(8.75,.94+spec[1]+.010,spec[0]),spec[2]+.004,.020,lid)
		cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Keep the original shared fan helper for other rooms. This apartment
# version has an actual ceiling canopy, visible downrod, motor/rotor hub
# and four thin tapered blades, with the same three-second idle rotation.
func fixture_cylinder(pos: Vector3, radius: float, height: float, finish: Material) -> MeshInstance3D:
	# These simple straight/tapered silhouettes have no need for intermediate
	# vertical loops. A 12-sided cylinder uses 48 rather than 144 triangles.
	var fixture:=cylinder(pos,radius,height,finish)
	fixture.mesh.rings=0
	return fixture

func home_ceiling_fan(pos: Vector3) -> void:
	var fixture:=material(Color("5d645f"));fixture.roughness=.67;fixture.metallic=.13
	var housing:=material(Color("454d4b"));housing.roughness=.69
	var wood_finish:=material(Color("695849"));wood_finish.roughness=.91
	var canopy:=fixture_cylinder(Vector3(pos.x,2.973,pos.z),.135,.054,fixture)
	canopy.name="HomeCeilingFanCanopy"
	var stem:=fixture_cylinder(Vector3(pos.x,2.77,pos.z),.036,.352,fixture)
	stem.name="HomeCeilingFanStem"
	var motor:=fixture_cylinder(Vector3(pos.x,2.575,pos.z),.145,.13,housing)
	motor.name="HomeCeilingFanMotor"
	var rotor:=Node3D.new();rotor.name="HomeCeilingFanRotor";rotor.position=Vector3(pos.x,2.51,pos.z)
	add_child(rotor)
	var hub:=MeshInstance3D.new()
	hub.name="HomeCeilingFanHub";hub.material_override=housing
	var hub_mesh:=CylinderMesh.new();hub_mesh.height=.09;hub_mesh.top_radius=.17;hub_mesh.bottom_radius=.14;hub_mesh.radial_segments=12;hub_mesh.rings=0
	hub.mesh=hub_mesh;hub.position.y=-.025;rotor.add_child(hub)
	# One shared low-poly mesh; taper its inner root, preserve its UVs.
	var source:=BoxMesh.new();source.size=Vector3(.19,.025,.77)
	var arrays:Array=source.surface_get_arrays(0)
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var v:=vertices[i];v.x*=lerpf(.84,1.0,(v.z+.385)/.77);vertices[i]=v
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var blade_mesh:=ArrayMesh.new();blade_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for i in range(4):
		var blade:=MeshInstance3D.new();blade.name="HomeCeilingFanBlade"+str(i+1);blade.mesh=blade_mesh;blade.material_override=wood_finish
		blade.position=Vector3(sin(i*PI*.5)*.53,0,cos(i*PI*.5)*.53);blade.rotation.y=i*PI*.5
		rotor.add_child(blade)
	var tween:=create_tween().set_loops()
	tween.tween_property(rotor,"rotation:y",TAU,3.0).from(0.0)

func finish_home_phone(phone: Node3D) -> void:
	# The source LCD is uniform saturated lime, not a screen animation.
	# Use a local matte, subdued gray-green LCD; preserve all other phone
	# details and the shared original GLB (including the Metro phones).
	for visual in phone.find_children("*","MeshInstance3D",true,false):
		for i in visual.mesh.get_surface_count():
			var source:Material=visual.mesh.surface_get_material(i)
			if source is StandardMaterial3D and source.resource_name=="Screen":
				var lcd:StandardMaterial3D=source.duplicate()
				lcd.albedo_color=Color("3e5347");lcd.roughness=.72;lcd.metallic=0.0
				lcd.emission_enabled=false
				visual.set_surface_override_material(i,lcd)

func dress_pendant(id: String, at: Vector2) -> void:
	# Visible dark mounting plates and continuous neck/stem geometry connect
	# both shades to the actual ceiling. No additional light or shadow pass.
	var fixture:=material(Color("5b625c"));fixture.roughness=.68;fixture.metallic=.12
	var fabric:=Surfaces.surface("linen",Color("d8cbb3"))
	var diffuser:=material(Color("f0ddba"),true)
	diffuser.emission_energy_multiplier=.18
	var canopy:=fixture_cylinder(Vector3(at.x,2.9725,at.y),.14,.055,fixture)
	canopy.name=id+"CeilingCanopy"
	canopy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stem:=fixture_cylinder(Vector3(at.x,2.750,at.y),.024,.394,fixture)
	stem.name=id+"CeilingStem"
	stem.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var collar:=fixture_cylinder(Vector3(at.x,2.535,at.y),.054,.075,fixture)
	collar.name=id+"CeilingCollar"
	collar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shade:=fixture_cylinder(Vector3(at.x,2.425,at.y),.255,.22,fabric)
	shade.name=id+"CeilingShade"
	shade.mesh.top_radius=.136
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lens:=fixture_cylinder(Vector3(at.x,2.311,at.y),.245,.008,diffuser)
	lens.name=id+"CeilingDiffuser"
	lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func finish_floor_lamp(prop: Node3D) -> void:
	# The original narrow prop scales to 1.64m at .29m width, rather than
	# intersecting the ceiling. Its existing shade spans 1.30-1.64m.
	# Distinguish the luminous fabric from the metal stand without alpha
	# sorting or another light. The approved linen map is reused, not edited.
	var shade: StandardMaterial3D=Surfaces.surface("linen",Color("e7d7bc")).duplicate()
	shade.emission_enabled=true
	shade.emission=Color("ffe3b8")
	shade.emission_energy_multiplier=.12
	for visual in prop.find_children("*","MeshInstance3D",true,false):
		for index in range(visual.mesh.get_surface_count()):
			var source:Material=visual.mesh.surface_get_material(index)
			if source.resource_name.to_lower()=="lamp":visual.set_surface_override_material(index,shade)

func apartment_practical(pos: Vector3, energy: float) -> void:
	# Warm lamps are visible furnishings, not stage spotlights. Keep the
	# influence local to the lamp's furniture with no extra shadow passes.
	room_fill(pos,Color("ffe5c2"),energy,1.75,false)

func soften_upholstery(prop: Node3D, material_name: String) -> void:
	# Keep the original source UVs, physical seams, AO and normal details,
	# and recolor cushion fabric. The sofa shares its UV atlas between
	# the seat and back/arms; its wood pixels remain masked from repaint.
	# Armchair wood legs remain a separate, unchanged original surface.
	var seat_tex:=load("res://assets/materials/apartment/home_sofa_taupe.jpg" if material_name=="sofa_02" else "res://assets/materials/apartment/home_chair_sage.jpg")
	for visual in prop.find_children("*","MeshInstance3D",true,false):
		for i in visual.mesh.get_surface_count():
			var original: Material=visual.get_active_material(i)
			if not original is StandardMaterial3D or material_name not in original.resource_name.to_lower():continue
			var upholstery:StandardMaterial3D=original.duplicate()
			upholstery.albedo_texture=seat_tex
			upholstery.albedo_color=Color.WHITE
			upholstery.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			upholstery.metallic=0.0;upholstery.metallic_texture=null
			upholstery.roughness=.93;upholstery.roughness_texture=null
			upholstery.metallic_specular=.18
			upholstery.normal_scale=.65
			visual.set_surface_override_material(i,upholstery)

# An upright document holder sits on the original writing desk behind the
# open notebook. Its face is an additional shape on the existing interaction,
# not a second document, automatic collection or physical movement collider.
func home_notes_target_card(target:StaticBody3D)->void:
	var backing:=material(Color("334a49"));backing.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var foot:=box(Vector3(-5.5,.827,2.70),Vector3(.54,.024,.10),dark)
	foot.name="HomeNotesCardBase"
	var card:=box(Vector3(-5.5,.949,2.70),Vector3(.51,.22,.027),backing)
	card.name="HomeNotesTaskCard"
	var title:=Label3D.new();title.name="HomeNotesCardLabel";title.text="PERSONAL\nNOTES"
	title.font_size=30;title.pixel_size=.0018;title.modulate=Color("f3eee0");title.outline_size=0;title.shaded=false
	title.position=Vector3(0,0,.022);card.add_child(title)
	var visible_shape:=CollisionShape3D.new();visible_shape.name="VisibleNotesCard"
	var bounds:=BoxShape3D.new();bounds.size=Vector3(.51,.22,.05);visible_shape.shape=bounds
	visible_shape.position=card.position-target.position;target.add_child(visible_shape)
	target.add_to_group("apartment_task_target")
	target.set_meta("task_marker_offset",visible_shape.position)

func personal_notebook() -> void:
	# The existing personal-notes interaction stays in exactly the same spot.
	# A flat bound notebook communicates the interaction through its silhouette
	# and ruled, blank pages without baking any case information into the art.
	var cover:=box(Vector3(-5.5,.827,3.1),Vector3(.45,.024,.30),material(Color("43544c")))
	cover.name="HomeNotesCover"
	box(Vector3(-5.5,.846,3.1),Vector3(.428,.018,.278),paper)
	var page:=Image.create(192,128,false,Image.FORMAT_RGB8)
	page.fill(Color("e2dec9"))
	for y in range(15,116,10):
		page.fill_rect(Rect2i(9,y,174,1),Color("b3b8af"))
	page.fill_rect(Rect2i(95,4,2,120),Color("aca99a"))
	page.fill_rect(Rect2i(92,4,2,120),Color("d1cbb7"))
	page.generate_mipmaps()
	var ruled:=material(Color.WHITE)
	ruled.albedo_texture=ImageTexture.create_from_image(page)
	var spread:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(.428,.278)
	spread.name="HomeNotesRuledPages"
	spread.mesh=quad
	spread.material_override=ruled
	spread.position=Vector3(-5.5,.856,3.1)
	spread.rotation.x=-PI/2
	spread.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spread)

func rounded_pillow_mesh() -> ArrayMesh:
	# Bevel a subdivided local box at its edges while retaining face UVs.
	# One reusable mesh gives both pillows a soft highlight at a low poly cost.
	var form:=BoxMesh.new()
	form.size=Vector3(.8,.18,.48)
	form.subdivide_width=16
	form.subdivide_height=4
	form.subdivide_depth=10
	var arrays:=form.surface_get_arrays(0)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var inner:=form.size*.5-Vector3.ONE*.07
	for i in vertices.size():
		var corner:=vertices[i].clamp(-inner,inner)
		var n: Vector3=(vertices[i]-corner).normalized()
		vertices[i]=corner+n*.07
		normals[i]=n
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	# The original box tangents no longer match the bevel normals.
	arrays[Mesh.ARRAY_TANGENT]=null
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func dress_entry_door() -> void:
	var stain:=Surfaces.surface("oak",Color("b69671"))
	var panel:=Surfaces.surface("oak",Color("c8ab83"))
	for spec in [[1.96,1.22],[.70,.88]]:
		# The flush decorative veneer and raised rail perimeter remain on the
		# door's visible face; nothing projects into the movement corridor.
		box(Vector3(-7,spec[0],6.847),Vector3(.93,spec[1],.019),panel)
		for x in [-7.49,-6.51]:
			box(Vector3(x,spec[0],6.835),Vector3(.042,spec[1]+.09,.025),stain)
		for y in [spec[0]-spec[1]*.5-.025,spec[0]+spec[1]*.5+.025]:
			box(Vector3(-7,y,6.835),Vector3(1.02,.04,.025),stain)
	var hardware:=material(Color("8b8d7d"))
	hardware.metallic=.5
	hardware.roughness=.42
	box(Vector3(-6.55,1.2,6.805),Vector3(.10,.17,.028),hardware)
	box(Vector3(-6.61,1.2,6.768),Vector3(.16,.035,.05),hardware)

# The prop importer gives furniture a bottom-centred pivot and records its
# normalized bounds; use the actual model top instead of assuming width = height.
func top_of(prop: Node3D) -> float:
	var size: Vector3=prop.get_meta("prop_size")
	return prop.position.y+size.y*prop.scale.y

func dress_divider() -> void:
	# Books sit on the .65 shelf, gathered into two unequal groups. The empty
	# bays keep sightlines through the white divider instead of filling it in.
	var covers: Array[Material]=[material(Color("4a6057")),material(Color("8d6b51")),material(Color("526572"))]
	var spines: Array[float]=[.085,.11,.075,.105,.09,.075]
	for start in [-.29,2.55]:
		var left: float=start
		var count:=6 if left<0.0 else 4
		for i in count:
			var height: float=[.30,.34,.28,.32][i%4]
			var w:=spines[i]
			box(Vector3(left+w*.5,.6825+height*.5,.60),Vector3(w,height,.28),covers[i%3])
			left+=w+.006
	# One grouped pair of glazed vessels rather than identical objects placed
	# across every bay. Both seats coincide with the upper shelf surface.
	var ceramic:=material(Color("799590"))
	ceramic.roughness=.35
	for form in [[-.12,.11,.23],[.105,.075,.32]]:
		cylinder(Vector3(form[0],2.0325+form[2]*.5,.6),form[1],form[2],ceramic)

# These CC0 models label steel, white enamel, smoked glass and dark machine
# housings separately. Generic furniture enamel used to flatten all four:
# the coffeemaker disappeared into the counter and the oven looked boarded up.
# Opaque smoked glass is intentional: no alpha sorting or extra render pass.
func _finish_kitchen_materials() -> void:
	var brushed:=material(Color("8a9594"));brushed.metallic=.36;brushed.roughness=.54
	var steel_light:=material(Color("c1c7be"));steel_light.metallic=.28;steel_light.roughness=.50
	var housing:=material(Color("364442"));housing.roughness=.65
	var enamel_white:=material(Color("e3dece"));enamel_white.roughness=.53
	var smoked:=material(Color("324244"));smoked.roughness=.40
	var trim:Dictionary={"metal":brushed,"metallight":steel_light,"metalmedium":housing,"carpetwhite":enamel_white,"glass":smoked}
	for unit in get_children():
		if not str(unit.get_meta("prop_source","")).contains("/furniture/kitchen"):continue
		for visual in unit.find_children("*","MeshInstance3D",true,false):
			for n in visual.mesh.get_surface_count():
				var source:Material=visual.mesh.surface_get_material(n)
				var finish:Material=trim.get(source.resource_name.to_lower())
				if finish!=null:visual.set_surface_override_material(n,finish)

func kitchen_counter_details() -> void:
	# An ordinary breakfast setup gives the existing coffee machine and prep
	# counter a purpose. All objects sit on the existing .94m worktops.
	var board:=box(Vector3(8.53,.952,4.65),Vector3(.30,.024,.32),Surfaces.surface("oak",Color("b28e61")))
	board.name="KitchenPrepBoard"
	var ceramic:=material(Color("e2ded0"))
	ceramic.roughness=.38
	var mug:=cylinder(Vector3(8.37,.985,2.9),.05,.09,ceramic)
	mug.name="KitchenCoffeeMug"
	var coffee:=material(Color("50352a"))
	coffee.roughness=.78
	var coffee_surface:=cylinder(Vector3(8.37,1.031,2.9),.041,.002,coffee)
	coffee_surface.name="KitchenCoffeeSurface"
	var handle:=MeshInstance3D.new()
	var ring:=TorusMesh.new()
	ring.inner_radius=.023
	ring.outer_radius=.037
	ring.rings=12
	ring.ring_segments=8
	handle.name="KitchenMugHandle"
	handle.mesh=ring
	handle.material_override=ceramic
	handle.rotation.z=PI/2
	handle.position=Vector3(8.37,.986,2.955)
	add_child(handle)
	# Low-profile task-light fittings give depth to the three upper cupboards.
	# The lenses are emissive surfaces only; no additional shadow/light passes.
	var housing:=material(Color("bcbba7"))
	var lens:=material(Color("eee4c4"),true)
	lens.emission_energy_multiplier=.35
	for z in [1.3,2.5,4.5]:
		var strip:=box(Vector3(8.62,1.685,z),Vector3(.075,.025,.86),housing)
		strip.add_to_group("kitchen_task_housing")
		strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var diffuser:=box(Vector3(8.62,1.666,z),Vector3(.057,.012,.80),lens)
		diffuser.add_to_group("kitchen_task_lens")
		diffuser.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func kitchen_splashback() -> void:
	# A single tiled plane spans the back of the counter up to the cupboards.
	# Bake the staggered grout pattern once, not one mesh or light per tile.
	var tile:=Image.create(96,96,false,Image.FORMAT_RGB8)
	tile.fill(Color("c5c8b8"))
	tile.fill_rect(Rect2i(1,1,94,46),Color("a8b9b1"))
	tile.fill_rect(Rect2i(0,49,47,46),Color("a2b5ac"))
	tile.fill_rect(Rect2i(49,49,47,46),Color("a2b5ac"))
	tile.generate_mipmaps()
	var glaze:=material(Color.WHITE)
	glaze.albedo_texture=ImageTexture.create_from_image(tile)
	glaze.texture_repeat=true
	glaze.uv1_scale=Vector3(11.0,1.9,1.0)
	glaze.roughness=.41
	var face:=MeshInstance3D.new()
	face.name="KitchenTiledSplashback"
	var quad:=QuadMesh.new()
	quad.size=Vector2(4.4,.76)
	face.mesh=quad
	face.material_override=glaze
	face.rotation.y=-PI/2
	face.position=Vector3(8.916,1.32,2.9)
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
