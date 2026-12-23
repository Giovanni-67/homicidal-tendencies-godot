extends SceneTree
const Cast = preload("res://scripts/cast.gd")
func _initialize() -> void:
 call_deferred("verify")
func require(condition: bool, message: String) -> bool:
 if not condition:
  push_error(message)
  quit(1)
 return condition
func verify() -> void:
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
  for mesh in actor.root_model.find_children("*","MeshInstance3D",true,false):
   var box: AABB = actor.skin_bounds(mesh)
   full = box if first else full.merge(box)
   first = false
   for surface in mesh.mesh.get_surface_count():
    var mat: StandardMaterial3D = mesh.mesh.surface_get_material(surface)
    if mat.resource_name in ["skin","eyes","shirt","trousers","hair","dress","formal-suit"]:
     if not require(mat.albedo_texture != null, record.id+" missing imported texture: "+mat.resource_name): return
  if not require(absf(full.position.y)<.06 and absf(full.size.y-record.height)<.07 and full.size.x<1.1 and full.size.z<.7,record.id+" must be human-sized, grounded and in a relaxed idle pose: "+str(full)): return
  var skeleton: Skeleton3D = actor.root_model.find_children("*","Skeleton3D",true,false)[0]
  var head := -1
  for i in skeleton.get_bone_count():
   if String(skeleton.get_bone_name(i)).ends_with("Head"): head = i
  if not require(head>=0,"Shared rig requires a head bone"): return
  var before := skeleton.get_bone_pose_rotation(head)
  actor.animation.advance(1.0)
  if not require(not before.is_equal_approx(skeleton.get_bone_pose_rotation(head)),record.id+" idle must animate rather than freeze a walk frame"): return
  actor.set_motion(true)
  actor.animation.advance(.3)
  if not require("walk" in actor.animation.current_animation.to_lower(),record.id+" needs reusable locomotion"): return
  actor.free()
 identities.sort()
 if not require(identities==["batista","debra","dexter","doakes","harry","lundy","masuka","matthews","quinn","rita"],"The intended ten reference cast profiles, including memory-only Harry"): return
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
     var listener:=Node3D.new()
     root.add_child(listener)
     listener.global_position=actor.to_global(Vector3(.5,1,2))
     actor.set_speaking(true,listener)
     for frame in range(10):
      actor._process(.05)
      var left: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftHand).origin)
      var right: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.RightHand).origin)
      if not require(actor.review_paper.global_position.distance_to((left+right)*.5)<.08 and actor.review_paper.global_position.y>.78,"A seated speaker keeps the paper in hand as the torso turns"): return
     actor.set_speaking(false)
     listener.free()
     continue
    if not first and not require(not space.intersects(bounds),actor.get_meta("cast_id")+" body intersects furniture "+prop.name): return
  if not require(seats==(1 if actor.get_meta("cast_id")=="matthews" else 0),"Exactly one matched seat for the command desk"): return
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
