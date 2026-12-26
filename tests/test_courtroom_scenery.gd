extends SceneTree
var failures:=0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	var script: Script=load("res://scripts/courtroom_scene.gd")
	check(script!=null and script.can_instantiate(),"Courtroom scene script compiles")
	if failures>0:quit(1);return
	var stage: Node3D=script.new()
	root.add_child(stage)
	await process_frame
	var wide:=stage.get_node_or_null("CourtroomCamera") as Camera3D
	var witness:=stage.get_node_or_null("WitnessCamera") as Camera3D
	var dexter:=stage.get_node_or_null("DexterWitness") as Node3D
	check(wide!=null and witness!=null and wide.position.distance_to(witness.position)>1.0,"Both distinct courtroom camera views exist")
	check(dexter!=null and dexter.get_meta("cast_id","")=="dexter","Witness uses the existing approved Dexter identity")
	for observer in [["BatistaGallery","batista"],["DebraGallery","debra"]]:
		var actor:=stage.get_node_or_null(observer[0])
		check(actor!=null and actor.get_meta("cast_id","")==observer[1],"Existing quiet gallery attendee is preserved: "+observer[1])
	for name in ["JudgeDesk","WitnessRailFront","MercerTorso","CourtDoor1","GalleryObserver3Torso"]:
		check(stage.get_node_or_null(name)!=null,"Court landmark exists: "+name)
	if wide!=null and dexter!=null:
		var head:=dexter.global_position+Vector3.UP*1.52
		var projected:=wide.unproject_position(head)
		var bounds:=root.get_visible_rect()
		check(not wide.is_position_behind(head) and bounds.has_point(projected) and projected.x>bounds.size.x*.41,"Testimony witness is within unobstructed reader staging area")
		print("CourtroomCamera witness head normalized x=", "%.3f"%(projected.x/bounds.size.x))
	if wide!=null and witness!=null:
		check(not wide.get_cull_mask_value(2) and witness.get_cull_mask_value(2),"Officer is only visible in the outcome camera")
		for subject in ["MercerHead","CourtOfficerHead"]:
			var node:=stage.get_node_or_null(subject) as MeshInstance3D
			check(node!=null,"Outcome supporting role exists: "+subject)
			if node==null:continue
			var position:=witness.unproject_position(node.global_position)
			var bounds:=root.get_visible_rect()
			check(not witness.is_position_behind(node.global_position) and bounds.has_point(position) and position.x>bounds.size.x*.41,"Outcome subject is within unobstructed reader staging area: "+subject)
			print("Outcome ",subject," normalized x=", "%.3f"%(position.x/bounds.size.x))
	if wide!=null:
		for subject in ["JudgeHead","MercerHead"]:
			var node:=stage.get_node_or_null(subject) as Node3D
			check(node!=null,"Wide camera supporting role exists: "+subject)
			if node==null:continue
			var position:=wide.unproject_position(node.global_position)
			var bounds:=root.get_visible_rect()
			check(not wide.is_position_behind(node.global_position) and bounds.has_point(position) and position.x>bounds.size.x*.41,"Wide supporting role is to the right of 100/150% scenic reader: "+subject)
			print(subject," normalized x=", "%.3f"%(position.x/bounds.size.x))
	check(stage.get_child_count()<=255,"Court scenery has a bounded direct-node budget")
	print("Court direct nodes: ",stage.get_child_count())
	check(stage.get_node_or_null("Player")==null and stage.get_node_or_null("CustodyInteraction")==null,"Scene contains no gameplay or custody mechanics")
	stage.free()
	print("COURTROOM SCENERY: %d failures"%failures)
	quit(1 if failures else 0)
