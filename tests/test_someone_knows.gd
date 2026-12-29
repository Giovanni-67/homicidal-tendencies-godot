extends SceneTree
const Arc = preload("res://scripts/someone_knows.gd")
var errors := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok: errors += 1; push_error(label)

func choose(game: Node, label: String) -> void:
	for button in game.modal.find_children("*", "Button", true, false):
		if button.text == label: button.pressed.emit(); return
	check(false, "Missing choice: " + label)

func run() -> void:
	# This suite is only run by the isolated native harness.
	if OS.get_environment("DEXTER_VERIFY_USER_DATA_ROOT").is_empty(): push_error("Test requires isolated user data"); quit(1); return
	var path := "user://someone-knows-test/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	for stance in Arc.STANCES:
		for plan in Arc.PLANS:
			var s = Arc.new()
			check(not s.meet_again() and not s.mark_note(plan) and not s.first_answer("other"), "No stage skipping or unknown choices")
			check(s.first_answer(stance) and not s.first_answer(stance), "First response locks once")
			check(s.mark_note(plan) and not s.mark_note(plan), "Draft only once per change")
			check(s.mark_note("chair" if plan=="call" else "call") and s.mark_note(plan), "Change penciled plan before speaking")
			check(s.save_to(path), "Checkpoint before follow-up")
			var resumed = Arc.new()
			check(resumed.load_from(path) and resumed.record() == s.record(), "Resume precise branch and draft")
			check(resumed.meet_again() and not resumed.meet_again() and not resumed.mark_note("call"), "Completed relationship cannot be rewritten")
			check(resumed.outcome().contains("rejection" if stance == "open" else "respects"), "Ordinary later exchanges preserve the first answer as well as the arrangement")
			check(resumed.save_to(path) and s.load_from(path) and s.finished and s.plan == plan and s.stance == stance, "Finished memory survives reload")
			check(not s.restore({"version":1,"stance":"","plan":"call","finished":true}) and s.finished, "Invalid historical combination rejected without mutation")
	var corrupted := FileAccess.open(path+Arc.FILE,FileAccess.WRITE)
	corrupted.store_string('{"version":2}'); corrupted.close()
	var bad = Arc.new()
	check(not bad.load_from(path) and bad.unreadable and not bad.first_answer("open") and not bad.save_to(path), "Unreadable sidecar isn't overwritten")
	check(FileAccess.get_file_as_string(path+Arc.FILE)=='{"version":2}', "Original bytes preserved")
	var missing = Arc.new()
	check(missing.load_from("user://") and missing.stance.is_empty(), "Legacy save with no optional sidecar loads")
	var game=load("res://scenes/metro.tscn").instantiate()
	root.add_child(game); await process_frame
	game.set_process(false);game.set_physics_process(false);game.reset_case_records();game.checkpoint_read_failures.clear();game.show_main_menu();game.start_case()
	game.talk("debra"); check(not game.visible_choices.has("Someone Knows / speak privately"), "No early quest")
	for id in ["file","sample","lab","transfer","debra"]: game.state.collect(id)
	check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer") and game.state.advance("report"), "Existing legal case fixture")
	check(game.write_case_snapshot(), "Existing case saved, no arc written on ordinary save")
	var before := {}
	for key in ["case","social","wetland","story","relationships","forensics","finale","calibration"]:
		var f: String="user://"+key+".json"
		before[f]=FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else PackedByteArray()
	var case_copy: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/case.json"))
	var field_copy: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/wetland.json"))
	check("Sample B-17 (security seal Q442)" in case_copy.documents.file.pages[0] and "B-71 / seal Q442" in case_copy.documents.sample.pages[0],"Initial clue explains identity while preserving the contradictory record")
	check("security seal (Q442) is not attached" in field_copy.documents.cooler_tag.pages[0],"Field clue still explicitly rules out a matching seal")
	var seen_labels := {}
	for collider in game.office.find_children("*","CollisionObject3D",true,false):
		var id: String=collider.get_meta("interaction","")
		if id in ["lab","field_lead","transfer","access","duty"]:
			var document: Dictionary=field_copy.documents[id] if id=="field_lead" else case_copy.documents[id]
			check(collider.get_meta("label","")=="Read "+str(document.title).to_lower(),"World prompt matches real notebook title: "+id)
			seen_labels[id]=true
	check(seen_labels.size()==5,"All five named evidence prompts remain physically present")
	game.settings.text_scale=1.5
	game.talk("debra")
	check("missing evidence package (seal Q442)" in game.visible_body and not ("lowers her voice" in game.visible_body), "The original popup explains the seal and contains spoken text")
	check(game.modal.position.x >= 800.0, "Debra remains visible beside the dialogue reader")
	for i in range(3):await physics_frame
	var actor: Node3D = game.routines.actor_for("debra")
	check(is_instance_valid(actor) and actor.attention_target==game.player and actor.quiet_attention_started>=0.0, "Actual in-world Debra faces the player and receives a restrained head cue")
	if is_instance_valid(actor) and actor.bone_ids.has("Head"):
		var bone: int=actor.bone_ids.Head
		actor.set_speaking(false);actor.quiet_attention_started=-10.0;actor.sample_pose(0.0)
		var neutral: Quaternion=actor.skeleton.get_bone_pose_rotation(bone)
		actor.quiet_attention_started=actor.pose_clock-.3;actor.sample_pose(0.0)
		check(neutral.angle_to(actor.skeleton.get_bone_pose_rotation(bone))>.08,"Existing skeleton actually performs the visible head acknowledgement")
		actor.quiet_attention_started=-10.0
	choose(game,"Someone Knows / speak privately")
	check(game.visible_body.begins_with("DEBRA:") and game.modal.position.x>=800.0,"First personal exchange shows dialogue beside the character, not narrated actions")
	choose(game,"Say you need those hours to yourself")
	check(game.active_dialog=="SOMEONE KNOWS / NOT THE COFFEE", "Acknowledging the legitimate boundary gets a distinct reply")
	game.show_notebook(); choose(game,"Read Debra's folded receipt"); choose(game,"Offer a call after the shift")
	game.talk("debra"); choose(game,"Someone Knows / speak privately"); choose(game,"Keep the arrangement")
	check(game.active_dialog=="SOMEONE KNOWS / ONE RING" and game.knows.finished, "Specific follow-up and closure")
	game.talk("debra"); check(game.visible_body.contains("Call when you get off shift."), "Routine conversation remembers Debra's changed expectation")
	for f in before:
		check((FileAccess.get_file_as_bytes(f) if FileAccess.file_exists(f) else PackedByteArray()) == before[f], "Prior record byte-identical: "+f)
	game.reset_case_records();check(game.load_checkpoint_records() and game.knows.finished,"Finished NEW sidecar survives host reload")
	game.confirmed_fresh_records(); check(game.write_case_snapshot() and game.load_checkpoint_records() and game.knows.stance.is_empty(), "Confirmed new campaign clears the independent relationship")
	game.close_panel(false)
	game.audio.cancel_voice()
	game.queue_free()
	for i in 4: await process_frame
	await create_timer(0.15).timeout
	if errors==0: print("SOMEONE KNOWS: four relationship paths, host gates, note, ordinary conversation, reset, corruption and prior checkpoint integrity PASS")
	quit(1 if errors else 0)
