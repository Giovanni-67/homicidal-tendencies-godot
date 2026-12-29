extends SceneTree
const State=preload("res://scripts/calibration_state.gd")
const RECORDS:=["case","wetland","story","social","relationships","forensics","finale"]
var failures:=0
func _initialize()->void:call_deferred("verify")
func check(ok:bool,reason:String)->void:
	if not ok:push_error(reason);failures+=1
func choose(game:Node,label:String)->bool:
	for button in game.modal.find_children("*","Button",true,false):
		if button.text==label:button.pressed.emit();return true
	check(false,"Missing actual review action: "+label);return false
func snapshot(game:Node)->Array:
	var files:Dictionary={}
	for name in RECORDS:
		var path:String="user://"+name+".json"
		files[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	return [files,[game.state.stage,game.state.evidence,game.state.comparisons,game.state.trust,game.wetland.record(),game.story.record(),game.social.record(),game.relationships.record(),game.forensics.record(),game.finale.record()].duplicate(true)]
func focus_computer(game:Node)->bool:
	var body:Node3D
	for collider in game.office.find_children("*","CollisionObject3D",true,false):
		if collider.get_meta("interaction","")=="lab_computer":body=collider;break
	if not is_instance_valid(body):return false
	game.player.set_physics_process(false);game.player.third_person=false;game.player.active=true
	if is_instance_valid(game.observer):game.observer.enabled=false
	if is_instance_valid(game.routines):game.routines.enabled=false
	for angle in range(8):
		var direction:=Vector3(cos(angle*PI/4.0),0,sin(angle*PI/4.0))
		game.player.position=Vector3(body.global_position.x,.1,body.global_position.z)+direction*1.35
		game.player.pivot.global_position=game.player.position+Vector3(0,1.62,0);game.player.camera.position=Vector3.ZERO
		game.player.camera.look_at(body.global_position)
		await physics_frame
		if game.player.focus_hit().get("id","")=="lab_computer":
			var event:=InputEventKey.new();event.physical_keycode=game.settings.bindings.interact;event.keycode=event.physical_keycode;event.pressed=true
			game._unhandled_input(event);return true
	return false
func open_review(game:Node)->bool:
	if not await focus_computer(game):check(false,"Physical focus cannot reach lab computer");return false
	await process_frame
	if not game.forensic_screen.widgets.has("calibration_review"):
		check(false,"Physical post-report computer offers the independent optional archive review");return false
	game.forensic_screen.widgets.calibration_review.pressed.emit()
	return true
func verify()->void:
	var s=State.new()
	for id in State.SOURCES:
		var shown:Array=Array(State.SOURCES[id].body.split("\n")).filter(func(row:String):return row.begins_with("Run A-17 |"))
		check(shown.size()==1 and shown[0].contains("| Bench "+State.SOURCES[id].bench+" |") and State.SOURCES[id].fact.contains(State.SOURCES[id].bench),"Displayed A-17 row, accepted bench and recorded fact agree: "+id)
	check(not s.compare("index") and not s.file_finding("record_discrepancy"),"Empty review cannot compare or file")
	check(not s.collect("log","K7") and s.evidence.is_empty(),"Wrong row cannot become recorded evidence")
	for source in ["repeat","index","log"]:check(s.collect(source,"K7" if source=="index" else "K4"),"Independent records require the matching bench identifier in any order")
	check(not s.collect("log","K4") and not s.compare("log") and s.compare("index"),"Duplicate evidence and wrong conflict rejected before supported comparison")
	check(not s.file_finding("fault") and not s.file_finding("intent") and s.file_finding("record_discrepancy"),"Only limited conclusion supported")
	var record:Dictionary=s.record();var invalid:Dictionary=record.duplicate(true);invalid.evidence=["log"]
	check(not s.restore(invalid) and s.record()==record,"Corrupt partial report cannot erase valid progress")
	invalid=record.duplicate(true);invalid.evidence=["log","log","index"]
	check(not s.restore(invalid) and not s.file_finding("record_discrepancy"),"Duplicate source and repeat filing rejected")
	check(s.save_to("user://calibration-state-test.json"),"Independent optional record persists")
	var loaded=State.new();check(loaded.load_from("user://calibration-state-test.json") and loaded.record()==record,"Exact optional record reloads")
	var game=load("res://scenes/metro.tscn").instantiate();root.add_child(game);await process_frame
	game.set_process(false);game.set_physics_process(false);game.reset_case_records();game.checkpoint_read_failures.clear();game.show_main_menu();game.start_case()
	game.open_forensics("records",true);await process_frame
	check(not game.forensic_screen.widgets.has("calibration_review"),"Pre-report computer cannot expose side review")
	game.close_forensics()
	# A valid earned-state fixture, not a claim that this test played chapters 1-4.
	for id in ["file","sample","lab","transfer","debra"]:game.state.collect(id)
	check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer") and game.state.advance("report"),"Valid filed custody checkpoint")
	# Dedicated private review is context only. A missing field prerequisite
	# cannot grant progress, and unrelated optional stories do not take over.
	check(not game.review_entry_matches("calibration-review"),"Calibration shortcut rejects an incomplete Mile Nine checkpoint")
	var prior_field=game.wetland
	game.wetland=preload("res://scripts/wetland_state.gd").new()
	for id in ["field_lead","cooler_tag","survey_log"]:check(game.wetland.collect(id),"Valid direct review field source "+id)
	check(game.wetland.compare() and game.wetland.conclude(),"Valid completed Mile Nine review prerequisite")
	game.wetland.completed=true
	game.wetland.location="metro"
	game.review_entry_pending="calibration-review"
	var before_review:=snapshot(game)
	var before_calibration:Dictionary=game.calibration.record()
	var before_pose:Vector3=game.player.global_position
	game.show_main_menu()
	check(game.review_entry_matches("calibration-review") and game.visible_body.begins_with("PRIVATE REVIEW CHECKPOINT / Calibration Review"),"Dedicated Calibration title matches the selected checkpoint")
	game.start_case()
	check(game.review_entry_pending.is_empty() and game.review_entry_active=="calibration-review","Continue consumes the explicit review marker without replacing it with another optional story")
	var review_status:String=game.mission_status()
	check(review_status.begins_with("PRIVATE REVIEW / CALIBRATION REVIEW") and "laboratory computer" in review_status and "Case records" in review_status and not ("Someone Knows" in review_status) and not ("Batista" in review_status),"Dedicated review HUD directs to the actual optional computer")
	check(game.route_interaction_label({"id":"lab_computer"})=="Use laboratory computer (Calibration Review)","Computer prompt identifies the active review instead of the unrelated R3 task")
	check(game.player.global_position.is_equal_approx(before_pose) and snapshot(game)==before_review and game.calibration.record()==before_calibration,"Selecting the private review never repositions at Debra or writes/grants a record")
	game.calibration_read_warning="test unreadable archive"
	check("Retry" in game.mission_status() and "laboratory computer" in game.mission_status(),"Unreadable optional record keeps its own recovery direction")
	game.calibration_read_warning=""
	# Closing the optional entry context restores the ordinary campaign
	# objective; the physical computer still owns availability below.
	game.review_entry_active=""
	check(not ("PRIVATE REVIEW / CALIBRATION REVIEW" in game.mission_status()),"Ordinary campaign HUD is unchanged without the private marker")
	game.wetland=prior_field
	var legacy_prefix:="user://calibration-legacy-test/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(legacy_prefix))
	check(game.write_case_snapshot(legacy_prefix),"Persist a legacy checkpoint without optional data")
	check(not FileAccess.file_exists(legacy_prefix+"calibration.json") and game.load_checkpoint_records(legacy_prefix) and game.calibration.evidence.is_empty() and game.calibration_read_warning.is_empty(),"Old save missing the optional record remains compatible")
	check(game.write_case_snapshot(),"Persist old investigation records before optional review")
	game.start_case();var prior:=snapshot(game)
	game.open_forensics("records");await process_frame
	check(not game.forensic_screen.widgets.has("calibration_review"),"Notebook-opened workstation cannot substitute for physical computer")
	game.close_forensics()
	game.settings.text_scale=1.5
	if not await open_review(game):quit(1);return
	check(game.active_dialog=="CALIBRATION REVIEW / ARCHIVE QUERY" and not game.player.active and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Existing reader owns input during optional review")
	choose(game,"Compare recorded sources");check(not game.calibration.compared,"Premature comparison does not advance")
	choose(game,"Read Service log / original");choose(game,"Record K2");check(game.calibration.evidence.is_empty(),"Wrong physical choice does not record")
	choose(game,"Record K4");check(game.calibration.evidence==["log"],"Actual row button records the matching source")
	choose(game,"Return to laboratory");check(game.player.active and not game.calibration_context,"Exit restores movement and clears context")
	check(game.load_checkpoint_records() and game.calibration.evidence==["log"] and snapshot(game)==prior,"Interrupted side review reloads without touching old investigation")
	game.start_case();if not await open_review(game):quit(1);return
	choose(game,"Review Service log / original");check(not game.visible_choices.has("Record K4"),"Recorded source is read-only")
	choose(game,"Back to archive query")
	var old_optional:=FileAccess.get_file_as_bytes("user://calibration.json")
	var blocked:=ProjectSettings.globalize_path("user://calibration.json.pending")
	check(DirAccess.make_dir_absolute(blocked)==OK,"Block only the optional record write")
	choose(game,"Read Independent reference register");choose(game,"Record K4")
	check(game.calibration.evidence.size()==2 and game.calibration_dirty and not game.calibration_save_warning.is_empty() and FileAccess.get_file_as_bytes("user://calibration.json")==old_optional,"Optional write failure preserves durable bytes and exposes retry")
	check(snapshot(game)==prior,"Failed optional write changes no original checkpoint")
	DirAccess.remove_absolute(blocked)
	choose(game,"Retry optional checkpoint");check(not game.calibration_dirty and game.calibration_save_warning.is_empty(),"Explicit side-review retry saves current in-memory record")
	choose(game,"Read Archive index / copied record");choose(game,"Record K7")
	choose(game,"Compare recorded sources");choose(game,"Original service log");check(not game.calibration.compared,"Wrong discrepancy remains recoverable")
	choose(game,"Compare recorded sources");choose(game,"Copied archive index");choose(game,"Conclude the bench was faulty");check(not game.calibration.filed,"Unsupported claim does not file or alter trust")
	choose(game,"Flag the copied record discrepancy");check(game.calibration.filed and "FILED" in game.visible_body and snapshot(game)==prior,"Fictional review completes independently")
	choose(game,"Return to laboratory");game.show_notebook();check("OPTIONAL CALIBRATION REVIEW" in game.visible_body and "OPTIONAL REVIEW FILED" in game.visible_body,"Read-only notebook contains actual earned result")
	game.close_panel(false)
	check(game.load_checkpoint_records() and game.calibration.filed and snapshot(game)==prior,"Completed optional record and original saved bytes survive reload")
	# Optional corruption is isolated and never overwritten by an ordinary save.
	var path:="user://calibration.json";var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string("{unreadable");f.close()
	check(game.load_checkpoint_records() and not game.calibration_read_warning.is_empty() and game.checkpoint_read_failures.is_empty(),"Malformed optional save does not block campaign")
	check(not game.persist_calibration() and FileAccess.get_file_as_string(path)=="{unreadable","Optional corrupted file preserved")
	game.confirmed_fresh_records();check(game.write_case_snapshot() and game.calibration.evidence.is_empty(),"Explicit fresh case clears optional record")
	loaded=State.new();check(loaded.load_from(path) and loaded.evidence.is_empty() and not loaded.filed,"Fresh reset persisted optional blank state")
	game.close_panel(false)
	game.audio.cancel_voice()
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	print("OPTIONAL CALIBRATION REVIEW: %d failures"%failures);quit(1 if failures else 0)
