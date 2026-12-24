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
	for i in range(180):
		if game.routines.ready_for_work:break
		await physics_frame
	check(game.routines.ready_for_work and game.routines.colleagues.size()==4,"Four existing actors bound to shared navigation")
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
