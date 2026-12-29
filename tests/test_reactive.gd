extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func _initialize() -> void:call_deferred("verify")
func wait_memory(game: Node, appearing: bool) -> void:
	var deadline=Time.get_ticks_msec()+2000
	while Time.get_ticks_msec()<deadline:
		if appearing and is_instance_valid(game.harry) and game.harry.opacity>=.99:return
		if not appearing and not is_instance_valid(game.harry):return
		await process_frame
func verify_context_dialogue(game: Node) -> void:
	var previous_case=game.state
	var previous_story=game.story
	var previous_forensics=game.forensics
	var previous_social=game.social
	game.state=load("res://scripts/case_state.gd").new()
	game.story=load("res://scripts/story_state.gd").new()
	game.forensics=load("res://scripts/forensic_state.gd").new()
	game.social=load("res://scripts/social_state.gd").new()
	var ids=game.relationships.IDS
	for id in ids:
		check(game.reactions.summary(id).is_empty(),"Fresh case does not reveal unearned contextual findings: "+id)
	game.state.collect("lab")
	var initial_case=game.state.evidence.duplicate()
	var initial_relationship=game.relationships.record().duplicate(true)
	var distinct: Array[String]=[]
	var distinctive={"batista":"sign my name","debra":"one damn bag","doakes":"write down what you can prove","masuka":"lab result"}
	for id in ids:
		var dialogue: String=game.reactions.summary(id)
		check(distinctive[id] in dialogue and "written follow-up" in dialogue,"Character-specific analysis context: "+id)
		check("Cold Storage" not in dialogue and "Quinn" not in dialogue and "R3" not in dialogue,"Analysis dialogue does not leak future findings: "+id)
		distinct.append(dialogue.get_slice(": ",1))
		game.reactions.discuss(id)
		check(game.visible_body.begins_with(load("res://scripts/voice_lines.gd").text(id+"_rapport")+"\n\n"),"Preserves exact recorded paragraph: "+id)
		var recordings: Array=game.audio.panel_recordings(game.visible_body)
		check(recordings.size()==1 and recordings[0].speaker==id,"Only original matching voice recording plays: "+id)
		check("no evidence is added" in game.visible_body and "Acknowledge the concern honestly" in game.visible_choices and "Brush the concern aside" in game.visible_choices and "End conversation" in game.visible_choices and "Replay recorded dialogue" in game.visible_choices,"Relationship-only menu and original choices: "+id)
		game.close_panel(false)
	check(distinct.size()==4 and distinct[0]!=distinct[1] and distinct[0]!=distinct[2] and distinct[0]!=distinct[3] and distinct[1]!=distinct[2] and distinct[1]!=distinct[3] and distinct[2]!=distinct[3],"Actual followups are unique, not merely different speaker prefixes")
	check(game.state.evidence==initial_case and game.relationships.record()==initial_relationship and game.story.evidence.is_empty() and game.forensics.findings.is_empty(),"Opening contextual dialogue never earns evidence or relationship progress")
	for id in ["file","sample","transfer","debra"]:game.state.collect(id)
	game.state.compare("identifiers");game.state.compare("custody")
	check(game.state.advance("deduce_transfer") and game.state.advance("report"),"Context fixture records valid earned report")
	for id in ids:check("Cold Storage 2" in game.reactions.summary(id) and "missing evidence package (seal Q442)" in game.reactions.summary(id),"Earned custody result and plain-language seal identification retained for "+id)
	game.story.outcome="record"
	for id in ids:check("witnessed interview" in game.reactions.summary(id),"Recorded story outcome context: "+id)
	game.story.outcome="leverage"
	for id in ids:check("signed copy" in game.reactions.summary(id),"Private story outcome context: "+id)
	game.story.repaired=true
	for id in ids:check("late" in game.reactions.summary(id),"Repaired signed-copy history is retained: "+id)
	game.forensics.rejected=true
	for id in ids:check("R3" in game.reactions.summary(id),"Returned laboratory addendum context: "+id)
	game.forensics.corrected=true
	for id in ids:check("corrected" in game.reactions.summary(id),"Corrected laboratory addendum context: "+id)
	game.state=previous_case;game.story=previous_story;game.forensics=previous_forensics;game.social=previous_social

# A torso-only path node can legally touch furniture with an animated arm.
# Sample shoulder/elbow/wrist chains with a small skin envelope, not the
# rendered mesh's coarse overall bounds (which would report false contacts).
func arm_contacts(body: Node3D, space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D) -> Array[String]:
	var actor: Node3D=body.actor
	var hits: Array[String]=[]
	for side in ["Left","Right"]:
		for segment in [[side+"Arm",side+"ForeArm"],[side+"ForeArm",side+"Hand"]]:
			var a: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids[segment[0]]).origin)
			var b: Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids[segment[1]]).origin)
			if segment[1].ends_with("Hand"):b+=(b-a).normalized()*.10
			for t in [0.0,.25,.5,.75,1.0]:
				query.transform=Transform3D(Basis.IDENTITY,a.lerp(b,t))
				for hit in space.intersect_shape(query,3):
					var name: String=str(hit.collider.get_parent().name)
					if name not in hits:hits.append(name)
	return hits

func verify_npc_clearance(game: Node) -> void:
	var space=game.office.get_world_3d().direct_space_state
	# Rebuild the old torso-only graph as a read-only regression reference.
	# Its .31m clearance remains the default for unrelated guard navigation.
	var legacy=load("res://scripts/navigation_grid.gd").new()
	legacy.build(space,Rect2(-12,-10,24,20))
	var arms:=PhysicsShapeQueryParameters3D.new();var sphere:=SphereShape3D.new()
	sphere.radius=.065;arms.shape=sphere;arms.collision_mask=1
	var covered:=PhysicsShapeQueryParameters3D.new();var capsule:=CapsuleShape3D.new()
	capsule.radius=.46;capsule.height=1.75;covered.shape=capsule;covered.collision_mask=1;covered.margin=.025
	for spec in [["batista",Vector3(4.2,0,.3),Vector3(2.4,0,1.6),.38],["masuka",Vector3(-9.4,0,1.4),Vector3(-9.2,0,2.4),0.0]]:
		var body:Node3D=game.routines.colleagues[spec[0]]
		var actor:Node3D=body.actor
		var point:Vector3=spec[2]
		var old_route:PackedVector3Array=legacy.path(spec[1],point)
		check(old_route.size()>1 and old_route[-1].distance_to(point)<.01,"Legacy reachable furniture-edge waypoint: "+spec[0])
		if old_route.size()<2:continue
		var fresh_route:PackedVector3Array=game.routines.navigation.path(spec[1],point)
		check(not fresh_route.is_empty() and fresh_route[-1].distance_to(point)>=.30 and fresh_route[-1].distance_to(point)<.75,"Clearward waypoint replaces the clipped pose without blocking the destination: "+spec[0])
		if fresh_route.is_empty():continue
		var direction:Vector3=old_route[-1]-old_route[-2]
		var prior_transform:Transform3D=body.global_transform
		var prior_activity:String=actor.activity
		var prior_clock:float=actor.pose_clock
		body.global_position=point;body.rotation.y=atan2(direction.x,direction.z)+spec[3];body.force_update_transform()
		actor.set_activity("Walk")
		var old_contact:=false
		for i in range(40):
			actor.pose_clock+=.10;actor.sample_pose(.10)
			old_contact=old_contact or not arm_contacts(body,space,arms).is_empty()
		check(old_contact,"Reproduced actual arm mesh-envelope intersection at legacy waypoint: "+spec[0])
		body.global_position=fresh_route[-1];body.force_update_transform()
		var new_contact:=false
		for i in range(40):
			actor.pose_clock+=.10;actor.sample_pose(.10)
			new_contact=new_contact or not arm_contacts(body,space,arms).is_empty()
		check(not new_contact,"Same animated arm sequence has clearance at the new waypoint: "+spec[0])
		body.global_transform=prior_transform;body.force_update_transform()
		actor.pose_clock=prior_clock;actor.set_activity(prior_activity);actor.sample_pose(.25)
	for id in game.routines.colleagues:
		var body=game.routines.colleagues[id]
		for from_station in body.stations:
			for to_station in body.stations:
				var route:PackedVector3Array=game.routines.navigation.path(from_station[0],to_station[0])
				check(not route.is_empty() and route[-1].distance_to(to_station[0])<.75,"All authored Metro station routes remain reachable: "+id)
				for i in range(route.size()):
					covered.transform=Transform3D(Basis.IDENTITY,route[i]+Vector3.UP*.93)
					covered.motion=Vector3.ZERO
					check(space.intersect_shape(covered,1).is_empty(),"Actual route clears the wider envelope: "+id)
					if i+1<route.size():
						covered.motion=route[i+1]-route[i]
						check(space.cast_motion(covered)[0]>.999,"Actual route edge clears furniture between waypoints: "+id)
	var crossing:PackedVector3Array=game.routines.navigation.path(Vector3(-8.5,0,5.5),Vector3(4.5,0,1.7))
	var through_opening:=false
	for point in crossing:
		if absf(point.x+3.5)<.4 and point.z>-3.0 and point.z<1.0:through_opening=true
	check(not crossing.is_empty() and crossing[-1].distance_to(Vector3(4.5,0,1.7))<.75 and through_opening,"Real open lab/bullpen aisle provides ordinary route to nearby Debra, no transparent-wall shortcut")

func verify() -> void:
	create_timer(45,true,false,true).timeout.connect(func():push_error("Reactive test timed out");quit(1))
	var Saved=load("res://scripts/relationship_state.gd")
	var saved=Saved.new()
	check(not saved.load_from("user://missing-m5-test.json") and saved.rapport.batista==0,"Legacy absence preserves neutral rapport")
	check(saved.offer("batista:correction") and not saved.offer("batista:correction"),"Initiated event offered once")
	check(saved.respond("batista:correction",true) and not saved.respond("batista:correction",true),"No repeat rapport farming")
	check(saved.pending.is_empty() and saved.rapport.batista==1,"Response remembers a candid answer")
	check(saved.save_to("user://relationships-test.json"),"Relationship save writes")
	var manual=Saved.new()
	check(manual.respond("batista:signature_private",true) and not manual.offer("batista:signature_private"),"Manually answered topic cannot be offered again")
	var legacy=manual.record().duplicate(true);legacy.offered=["batista:signature_private"];legacy.pending="batista:signature_private"
	var recovered=Saved.new()
	check(recovered.restore(legacy) and recovered.rapport.batista==1 and recovered.responses==manual.responses and recovered.pending.is_empty(),"Known v0.10.0 stale offer preserves rapport and response history")
	check(recovered.save_to("user://relationships-recovered-test.json"),"Recovered record can be resaved")
	var verified=Saved.new()
	check(verified.load_from("user://relationships-recovered-test.json") and verified.record()==recovered.record(),"Corrected checkpoint survives another reload")
	var restored=Saved.new()
	check(restored.load_from("user://relationships-test.json") and restored.record()==saved.record(),"Relationship reload exact")
	var original=restored.record().duplicate(true);var corrupt=original.duplicate(true);corrupt.rapport.doakes=999
	check(not restored.restore(corrupt) and restored.record()==original,"Malformed rapport rejected atomically")
	corrupt=original.duplicate(true);corrupt.pending="doakes:unknown"
	check(not restored.restore(corrupt),"Unknown pending event rejected")
	check(not saved.save_to("user://missing-m5-directory/record.json"),"Save failure reported")
	var game=load("res://scripts/metro.gd").new();root.add_child(game)
	game.relationships=Saved.new();game.reactions=load("res://scripts/reactive_conversations.gd").new(game,game.relationships)
	game.reactions.save_path="user://relationships-ui-test.json"
	game.state=load("res://scripts/case_state.gd").new();game.story=load("res://scripts/story_state.gd").new()
	game.story_flow=load("res://scripts/story_flow.gd").new(game,game.story)
	game.set_physics_process(false)
	verify_context_dialogue(game)
	for i in range(180):
		if game.routines.ready_for_work:break
		await physics_frame
	check(game.routines.ready_for_work and game.routines.colleagues.size()==4,"Four existing actors bound to shared navigation")
	verify_npc_clearance(game)
	for id in game.routines.colleagues:
		var body=game.routines.colleagues[id]
		for station in body.stations:
			var route=game.routines.navigation.path(body.global_position,station[0])
			check(not route.is_empty() and route[-1].distance_to(station[0])<.75,"Station physically reachable: "+id+" "+str(station[0]))
	# Verify blocked movement keeps the prior station intent and that
	# coworkers waiting alone don't perform a phantom conversation.
	var probe=game.routines.colleagues.batista
	var doakes=game.routines.colleagues.doakes
	var masuka=game.routines.colleagues.masuka
	var prior_station: int=probe.station
	var prior_mode: String=probe.mode
	var prior_elapsed: float=probe.elapsed
	var previous_doakes: String=doakes.mode
	var previous_masuka: String=masuka.mode
	doakes.mode="Walking";masuka.mode="Walking"
	check(not probe.request_station(1) and probe.station==prior_station and probe.mode==prior_mode,"Blocked route does not advance station intent")
	doakes.mode=previous_doakes;masuka.mode=previous_masuka
	probe.mode="Coworker exchange"
	check(game.routines.exchange_partner(probe)==null and probe.stationary_activity()=="Idle","A lone coworker waits rather than talking to empty space")
	probe.mode="Working"
	var saw_break := false
	var saw_work := false
	for i in range(120):
		probe.elapsed=3.0+i*.1
		saw_break=saw_break or probe.stationary_activity()=="Idle"
		saw_work=saw_work or probe.stationary_activity()=="Work"
	check(saw_break and saw_work,"Desk activity includes brief natural breaks")
	probe.mode=prior_mode;probe.elapsed=prior_elapsed
	probe._physics_process(.01)
	check(probe.actor.activity=="Review","Stationary non-speakers retain work posture during a modal")
	# Approach a reader without opening dialogue, then initiate a real exchange.
	# Keep the actor in its existing station and check the paper survives both
	# attention transitions rather than vanishing when the player comes near.
	var player_before: Vector3=game.player.position
	var probe_rotation: Vector3=probe.rotation
	var probe_clock: float=probe.clock
	var probe_hold: float=probe.held_until
	var probe_decision: float=probe.decision_elapsed
	probe.actor.sample_pose(.1)
	check(probe.actor.review_paper.visible,"Initial reviewing pose has its held form")
	game.player.position=probe.global_position+Vector3(1.8,0,0)
	game.routines.enabled=true
	probe._physics_process(.24);probe._physics_process(.24)
	probe.actor.sample_pose(.1)
	check(probe.actor.activity=="Review" and probe.actor.review_paper.visible,"Nearby player does not make a reader drop the form")
	game.routines.enabled=false;game.routines.face_speaker("batista")
	probe._physics_process(.1)
	probe.actor.sample_pose(.1)
	check(probe.actor.activity=="Review" and probe.actor.review_paper.visible,"Reader keeps the form while addressing Dexter")
	game.routines.face_speaker("")
	probe._physics_process(.1)
	check(probe.attention_activity(false)=="Review","A reader returns to their document posture")
	probe.mode="Working"
	check(probe.attention_activity(false)=="Idle" and probe.attention_activity(true)=="Talk","Passing attention is distinct from an actual conversation")
	probe.mode=prior_mode;probe.rotation=probe_rotation;probe.elapsed=prior_elapsed
	probe.clock=probe_clock;probe.held_until=probe_hold;probe.decision_elapsed=probe_decision
	game.player.position=player_before
	print("ROUTINES READY")
	game.close_panel(false);game.routines.enabled=true
	Engine.time_scale=6
	var space=game.office.get_world_3d().direct_space_state
	var shape=CapsuleShape3D.new();shape.radius=.235;shape.height=1.5
	for frame in range(400):
		await physics_frame
		if frame%60!=0:continue
		for body in game.routines.colleagues.values():
			var query=PhysicsShapeQueryParameters3D.new();query.shape=shape;query.collision_mask=1
			query.transform=Transform3D(Basis.IDENTITY,body.global_position+Vector3.UP*.9)
			check(space.intersect_shape(query,1).is_empty(),"Moving colleague never penetrates furniture: "+body.identity)
	check(game.routines.exchanges>=1,"Coworkers actually meet and exchange a line")
	for body in game.routines.colleagues.values():check(body.travelled>1.0,"Every priority colleague walks: "+body.identity)
	var batista=game.routines.colleagues.batista
	game.player.position=batista.global_position+Vector3(.75,0,0)
	var before=batista.global_position
	for frame in range(50):await physics_frame
	check(batista.global_position.distance_to(before)>.4,"Colleague yields when Dexter needs the route")
	game.routines.enabled=false;game.routines.face_speaker("batista")
	game.player.position=batista.global_position+Vector3(2,0,0)
	for frame in range(20):await physics_frame
	var direction=(game.player.global_position-batista.global_position).normalized()
	check(batista.global_basis.z.dot(direction)>.95,"Conversation turns toward Dexter")
	game.state.collect("lab");game.state.accused=true;game.state.corrected=true;game.state.trust=1
	game.story.outcome="leverage";game.story.repaired=true
	var text=game.reactions.summary("batista")
	check("corrected" in text and "late" in text and "recovering" in text,"Dialogue derives correction, outcome and trust from original saves")
	game.player.position=batista.global_position+Vector3(2,0,0)
	game.reactions.offer_nearby()
	check(not game.relationships.pending.is_empty(),"Relevant nearby NPC can initiate without forcing a panel")
	game.reactions.answer(game.relationships.pending,true)
	check(game.relationships.responses.size()==1,"Initiated conversation response remembered")
	game.player.position=Vector3(-8.5,0,5.5);game.player.yaw=0;game.player.rotation.y=0;game.player.pitch=-.12
	game.settings.hints_enabled=true;game.show_hint()
	check(is_instance_valid(game.harry),"Requested hint creates Harry beside Dexter")
	if is_instance_valid(game.harry):
		check(game.harry.find_children("*","CollisionObject3D",true,false).is_empty(),"Harry has no blocking or interaction body")
		check(game.harry.actor.get_meta("cast_id")=="harry","Harry has his own authored identity")
	await wait_memory(game,true)
	if is_instance_valid(game.harry):check(game.harry.opacity>=.99,"Subtle appearance finishes")
	game.close_panel(false)
	await wait_memory(game,false)
	check(not is_instance_valid(game.harry),"Dismissal removes the memory actor")
	game.show_hint();game.show_pause()
	await wait_memory(game,false)
	check(not is_instance_valid(game.harry),"Pause/escape context dismisses Harry too")
	Engine.time_scale=1
	print("REACTIVE CAST PASS / failures ",failures," / paths ",game.routines.navigation.path_requests)
	game.queue_free()
	await process_frame
	await create_timer(.1).timeout
	quit(0 if failures==0 else 1)
