extends SceneTree
const Cast = preload("res://scripts/cast.gd")
func _initialize() -> void:
 call_deferred("verify")
func require(condition: bool, message: String) -> bool:
 if not condition:
  push_error(message)
  quit(1)
 return condition
func require_gallery_layout(gallery: Node3D) -> bool:
 # The documented 1280x800 Mac window has the same aspect ratio as the
 # game's 1440x900 canvas. Test actual native Control geometry in design
 # coordinates; browser QA separately checks the compact render.
 var design:=Rect2(0,0,1440,900)
 var widgets: Array=[gallery.heading,gallery.supporting_heading]
 widgets.append_array(gallery.group_buttons)
 widgets.append(gallery.group_buttons[0].get_parent().get_child(2))
 widgets.append_array(gallery.character_buttons)
 if gallery.portrait_button.visible:widgets.append(gallery.portrait_button)
 for i in widgets.size():
  var control: Control=widgets[i]
  var rect:=control.get_global_rect()
  var minimum:=control.get_combined_minimum_size()
  if not require(design.encloses(rect) and rect.size.x+.1>=minimum.x and rect.size.y+.1>=minimum.y,"Enlarged gallery control fits its native text and canvas: "+str(control.text)):return false
  for j in range(i+1,widgets.size()):
   if not require(not rect.intersects(widgets[j].get_global_rect()),"Enlarged gallery controls never overlap: "+str(control.text)):return false
 return true
func actor_joint(actor:Node3D,bone:String)->Vector3:
 return actor.to_local(actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids[bone]).origin))
func elbows(actor:Node3D)->Vector2:
 var values:=Vector2.ZERO
 for i in range(2):
  var side:String=["Left","Right"][i]
  var shoulder:=actor_joint(actor,side+"Arm")
  var joint:=actor_joint(actor,side+"ForeArm")
  var wrist:=actor_joint(actor,side+"Hand")
  values[i]=rad_to_deg((shoulder-joint).angle_to(wrist-joint))
 return values
func verify_relaxed_pair()->bool:
 for id:String in ["masuka","rita"]:
  var actor:=Cast.new();root.add_child(actor);actor.setup_identity(id);actor.set_process(false)
  actor.pose_clock=0.0;actor.sample_pose(.35)
  var feet:=[actor_joint(actor,"LeftFoot"),actor_joint(actor,"RightFoot")]
  for activity:String in ["Idle","Talk"]:
   actor.set_activity(activity)
   for frame in 7:
    actor.pose_clock+=.35;actor.sample_pose(.35)
    if frame<2:continue
    var angles:=elbows(actor)
    if not require(angles.x>=108 and angles.y>=108 and angles.x<=177 and angles.y<=177 and (angles.x-angles.y>15 if id=="masuka" else angles.y-angles.x>15),id+" "+activity+" needs demonstrably asymmetric elbow flexion: "+str(angles)):return false
    for i in range(2):
     var side:String=["Left","Right"][i]
     var hand:=actor_joint(actor,side+"Hand")
     if not require(absf(hand.x)>=.12 and absf(hand.x)<.36 and hand.y>.77 and hand.y<1.19 and hand.z>=-.06 and hand.z<.32,id+" comfort pose keeps wrist in a safe human envelope: "+str(hand)):return false
     if not require(actor_joint(actor,side+"Foot").distance_to(feet[i])<.004,id+" pose keeps the original feet planted"):return false
  print("V17 actual relaxed pose ",id,": ",elbows(actor))
  actor.free()
 return true

func verify() -> void:
 # CPU-only mask test: only blue pixels in the known tie UV island change.
 var atlas:=Image.create(1024,1024,false,Image.FORMAT_RGBA8)
 atlas.fill(Color("3b3b3b"))
 atlas.set_pixel(392,119,Color("49425b"))
 atlas.set_pixel(400,120,Color("e5e5e5"))
 atlas.set_pixel(300,120,Color("49425b"))
 var changed:=Cast.recolor_matthews_tie_image(atlas)
 if not require(changed!=null and changed.get_size()==Vector2i(1024,1024),"Tie color uses the entire original atlas dimensions"):return
 var burgundy:=changed.get_pixel(392,119)
 if not require(burgundy.r>burgundy.b and burgundy.r>burgundy.g and changed.get_pixel(400,120).is_equal_approx(atlas.get_pixel(400,120)) and changed.get_pixel(300,120).is_equal_approx(atlas.get_pixel(300,120)) and atlas.get_pixel(392,119).b>atlas.get_pixel(392,119).r,"Only tie hue changes; stripes, outside pixels and source remain intact"):return
 if not require(Cast.recolor_matthews_tie_image(Image.create(16,16,false,Image.FORMAT_RGBA8))==null,"Unexpected atlas dimensions are not recolored"):return
 var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
 var identities: Array[String] = []
 for record in roster:
  identities.append(record.id)
  var actor := Cast.new()
  root.add_child(actor)
  actor.position = Vector3(15,0,20)
  actor.setup_identity(record.id)
  actor.animation.advance(0)
  var full := AABB()
  var first := true
  var hidden_ties:=0
  for mesh in actor.root_model.find_children("*","MeshInstance3D",true,false):
   var box: AABB = actor.skin_bounds(mesh)
   full = box if first else full.merge(box)
   first = false
   for surface in mesh.mesh.get_surface_count():
    var mat: StandardMaterial3D = mesh.mesh.surface_get_material(surface)
    if mat.resource_name in ["skin","eyes","shirt","trousers","hair","dress","formal-suit"]:
     if not require(mat.albedo_texture != null, record.id+" missing imported texture: "+mat.resource_name): return
    var local_finish: StandardMaterial3D=mesh.get_active_material(surface)
    if mat.resource_name=="hat" and record.id=="batista":
     var hat_colors=mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
     if not require(hat_colors is PackedColorArray and not hat_colors.is_empty(),"Batista's fitted fedora imports the authored band colors"):return
     var dark_vertices:=0
     var light_vertices:=0
     for tint in hat_colors:
      if tint.r<.8 and tint.g<.8 and tint.b<.8:dark_vertices+=1
      elif tint.r>.95 and tint.g>.95 and tint.b>.95:light_vertices+=1
     if not require(dark_vertices>0 and light_vertices>0 and local_finish!=mat and local_finish.vertex_color_use_as_albedo and not local_finish.vertex_color_is_srgb,"Batista's local hat material must render both dark band and beige crown in linear vertex colors"):return
    if mat.resource_name=="tie" and record.id in ["matthews","lundy"]:
     if not require(not mesh.visible,record.id+" duplicate rigid tie is hidden, leaving the woven suit tie"):return
     hidden_ties+=1
    if mat.resource_name=="formal-suit" and record.id=="matthews":
     if not require(mat.albedo_texture.resource_path==Cast.FORMAL_SUIT_ATLAS and local_finish.albedo_texture!=null and local_finish.albedo_texture.get_size()==mat.albedo_texture.get_size() and local_finish.albedo_color.is_equal_approx(mat.albedo_color),"Matthews suit keeps original atlas dimensions and source material"):return
    elif not require(local_finish.albedo_texture==mat.albedo_texture and local_finish.albedo_color.is_equal_approx(mat.albedo_color),record.id+" finish preserves approved map and color: "+mat.resource_name):return
    match mat.resource_name:
     "skin":
      if not require(local_finish!=mat and is_equal_approx(local_finish.roughness,.80 if record.id in ["masuka","rita"] else .69) and (local_finish.metallic_specular<=.18 if record.id in ["masuka","rita"] else true) and is_equal_approx(mat.roughness,.82),record.id+" skin finish must be a local identity-specific matte material, not a shared asset edit"):return
     "eyes":
      if not require(is_equal_approx(local_finish.roughness,.30),record.id+" restrained eye highlight"):return
     "hair":
      if not require(local_finish.roughness<.65,record.id+" hair is distinct from fabric"):return
     "detective-shield","glasses-frame":
      if not require(local_finish.roughness<.45 and local_finish.metallic>.5,record.id+" hardware has a different finish than cloth"):return
     "shirt":
      if record.id in ["dexter","doakes","harry"] and not require(is_equal_approx(local_finish.roughness,.92),record.id+" matte work shirt finish"):return
  if record.id in ["matthews","lundy"] and not require(hidden_ties==1,record.id+" expected one duplicate tie mesh removed from rendering"):return
  if not require(absf(full.position.y)<.06 and absf(full.size.y-record.height)<.07 and full.size.x<1.1 and full.size.z<.7,record.id+" must be human-sized, grounded and in a relaxed idle pose: "+str(full)): return
  var skeleton: Skeleton3D = actor.root_model.find_children("*","Skeleton3D",true,false)[0]
  var head := -1
  for i in skeleton.get_bone_count():
   if String(skeleton.get_bone_name(i)).ends_with("Head"): head = i
  if not require(head>=0,"Shared rig requires a head bone"): return
  var before := skeleton.get_bone_pose_rotation(head)
  actor.animation.advance(1.0)
  if not require(not before.is_equal_approx(skeleton.get_bone_pose_rotation(head)),record.id+" idle must animate rather than freeze a walk frame"): return
  actor.sample_pose(.1)
  var idle_stance: float=actor.posture_blend
  if not require(idle_stance>0.0 and idle_stance<1.0 and absf(actor.posture_pitch)>.001,record.id+" eases into an individual standing posture"):return
  actor.set_motion(true)
  actor.sample_pose(.3)
  if not require("walk" in actor.animation.current_animation.to_lower() and actor.posture_blend<idle_stance,record.id+" yields its stance to locomotion"): return
  actor.free()
 if not verify_relaxed_pair():return
 identities.sort()
 if not require(identities==["batista","debra","dexter","doakes","harry","lundy","masuka","matthews","quinn","rita"],"The intended ten reference cast profiles, including memory-only Harry"): return
 var gallery=load("res://scripts/cast_lineup.gd").new()
 root.add_child(gallery)
 await process_frame
 if not require(gallery.heading.get_theme_font_size("font_size")==30 and gallery.character_buttons[0].get_theme_font_size("font_size")==20 and gallery.character_buttons[0].size.is_equal_approx(Vector2(250,44)),"Default gallery typography and button dimensions unchanged"):return
 if not require(gallery.group_buttons[0].button_pressed and not gallery.group_buttons[1].button_pressed,"Initial gallery shows the primary cast selection"):return
 gallery.select(7)
 if not require(gallery.group_buttons[1].button_pressed and gallery.character_buttons[7].button_pressed and gallery.actors[7].visible and not gallery.actors[0].visible,"Portrait highlight matches the selected actor and group"):return
 gallery.cycle_portrait_angle()
 if not require(gallery.portrait_angle==1 and "Three-quarter" in gallery.portrait_button.text,"Selected portrait can rotate without losing its identity"):return
 gallery.select(-1)
 if not require(not gallery.character_buttons[7].button_pressed and not gallery.portrait_button.visible,"Returning to the group clears individual selection"):return
 gallery.free()
 var enlarged=load("res://scripts/cast_lineup.gd").new()
 enlarged.text_scale=1.5
 root.add_child(enlarged)
 await process_frame
 await process_frame
 if not require(enlarged.heading.get_theme_font_size("font_size")==45 and enlarged.supporting_heading.get_theme_font_size("font_size")==27 and enlarged.character_buttons[0].get_theme_font_size("font_size")==30,"Gallery honors the saved 150 percent text scale"):return
 if not require(root.gui_get_focus_owner()==enlarged.group_buttons[0],"Enlarged gallery opens with the same keyboard-first control"):return
 if not require_gallery_layout(enlarged):return
 enlarged.select(5)
 enlarged.cycle_portrait_angle()
 await process_frame
 await process_frame
 if not require(enlarged.portrait_button.get_theme_font_size("font_size")==30 and enlarged.character_buttons[5].button_pressed and "Three-quarter" in enlarged.portrait_button.text,"Enlarged portrait keeps controls, selection and rotation"):return
 if not require_gallery_layout(enlarged):return
 enlarged.free()
 var office = load("res://scripts/office.gd").new()
 root.add_child(office)
 var placed: Array[String] = []
 for actor in get_nodes_in_group("miami_metro_cast"):
  placed.append(actor.get_meta("cast_id"))
  var space := AABB(actor.global_position+Vector3(-.26,.1,-.22),Vector3(.52,1.5,.44))
  var seats := 0
  for prop in office.get_children():
   if prop.get_meta("prop_source","") != "" and prop is Node3D:
    var bounds := AABB()
    var first := true
    for mesh in prop.find_children("*","MeshInstance3D",true,false):
     var box: AABB = mesh.global_transform*mesh.get_aabb()
     bounds = box if first else bounds.merge(box)
     first = false
    if prop.get_meta("occupant","")==actor.get_meta("cast_id"):
     seats+=1
     if not require(actor.seated and actor.activity=="Review" and prop.get_meta("prop_source").ends_with("office-chair.glb"),"Occupied chair requires a seated worker"): return
     if not require(space.intersects(bounds) and prop.global_basis.z.dot(actor.global_basis.z)>.99,"Chair and reader face the same direction"): return
     for frame in range(25):
      actor._process(.11)
      var hips: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.Hips).origin)
      var foot: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftFoot).origin)
      var hand: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin)
      if not require(hips.distance_to(prop.global_position+Vector3.UP*.61)<.1 and absf(foot.y-.08)<.09,"Seat, hips and feet must remain aligned throughout review"): return
      if not require(actor.review_paper.visible and actor.review_paper.global_position.distance_to(hand)<.27 and actor.review_paper.global_position.y>.78,"Review sheet stays in reach and clears desk"): return
     # The command-desk reader checks the real screen and then the held
     # document; the physical page, planted feet and chair stay authoritative.
     actor.pose_clock=1.0
     actor.sample_pose(.8)
     var paper_head: Quaternion=actor.skeleton.get_bone_global_pose(actor.bone_ids.Head).basis.get_rotation_quaternion()
     var paper_hand: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin)
     var paper_position: Vector3=actor.review_paper.global_position
     var foot_position: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftFoot).origin)
     actor.pose_clock=6.6
     actor.sample_pose(.8)
     var display_head: Quaternion=actor.skeleton.get_bone_global_pose(actor.bone_ids.Head).basis.get_rotation_quaternion()
     var shift: float=paper_head.angle_to(display_head)
     var lift: Quaternion=display_head*paper_head.inverse()
     var lift_direction: float=Vector3(lift.x,lift.y,lift.z).normalized().dot(Vector3.RIGHT)*signf(lift.w)
     print("COMMAND MONITOR LIFT DIRECTION ",lift_direction)
     if not require(lift_direction<-.90 and actor.station_review_blend>.95 and is_instance_valid(actor.station_review_display) and actor.station_review_display.get_parent().is_in_group("office_monitor") and actor.station_review_display.global_position.distance_to(Vector3(0,1.05,-10.57))<.10,"Monitor glance must face upward and target the real command display"): return
     if not require(shift>.14 and shift<.60,"Command review must visibly raise the actual head toward the monitor, not repeat the paper pose: %s"%shift): return
     if not require(actor.review_paper.visible and paper_position.distance_to(actor.review_paper.global_position)<.03 and paper_hand.distance_to(actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin))<.03 and foot_position.distance_to(actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftFoot).origin))<.005,"Monitor check must preserve the sheet, grip and planted foot"): return
     print("COMMAND REVIEW HEAD SHIFT ",shift," rad")
     var listener:=Node3D.new()
     root.add_child(listener)
     listener.global_position=actor.to_global(Vector3(.5,1,2))
     actor.set_speaking(true,listener)
     for frame in range(10):
      actor._process(.05)
      var left: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin)
      var right: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.RightHand).origin)
      if not require(actor.review_paper.global_position.distance_to((left+right)*.5)<.08 and actor.review_paper.global_position.y>.78,"A seated speaker keeps the paper in hand as the torso turns"): return
     if not require(actor.station_review_blend<.10 and actor.seated and actor.review_paper.visible,"Speech must release the monitor glance without standing or clearing the page"): return
     actor.set_speaking(false)
     actor.pose_clock=1.0; actor.sample_pose(1.2)
     if not require(actor.station_review_blend<.01 and actor.review_paper.visible,"Silence resumes paper review without losing the page"): return
     listener.free()
     continue
    if not first and not require(not space.intersects(bounds),actor.get_meta("cast_id")+" body intersects furniture "+prop.name): return
  if not require(seats==(1 if actor.get_meta("cast_id")=="matthews" else 0),"Exactly one matched seat for the command desk"): return
  if actor.get_meta("cast_id")!="matthews" and not require(not is_instance_valid(actor.station_review_display),"Only the command reader owns a monitor review target"): return
 placed.sort()
 if not require(placed==["batista","debra","doakes","lundy","masuka","matthews","quinn"],"Seven intended precinct NPCs, with Rita kept at home"): return
 office.free()
 var apartment=load("res://scripts/apartment.gd").new()
 root.add_child(apartment)
 var home_cast=get_nodes_in_group("miami_metro_cast")
 if not require(home_cast.size()==1 and home_cast[0].get_meta("cast_id")=="rita","Rita belongs in the apartment rather than the precinct"): return
 var records: Dictionary = {}
 for record in roster: records[record.id]=record
 if not require(records.lundy.story_role=="investigation_authority" and records.matthews.story_role=="department_command","Lundy owns the planned investigative authority role, distinct from Matthews command"): return
 apartment.free()
 var game=load("res://scripts/metro.gd").new()
 root.add_child(game)
 for stage in range(6):
  game.state.stage=stage
  for id in ["debra","doakes","matthews","quinn","lundy","rita"]:
   game.interact(id)
   if not require(game.state.stage==stage and is_instance_valid(game.modal),id+" conversation must remain available without bypassing the case"): return
  # Give the mixer a frame between batches of six interrupted conversations.
  await process_frame
 game.audio.cancel_voice()
 game.queue_free()
 await process_frame
 await process_frame
 await create_timer(.35).timeout
 print("CAST LINEUP, TEXTURES, POSED GROUNDING, ANIMATION AND FURNITURE CLEARANCE: PASS")
 quit(0)
