extends SceneTree
var failures := 0
const Story=preload("res://scripts/story_state.gd")
const Flow=preload("res://scripts/story_flow.gd")

class SaveProbe extends RefCounted:
	var outcome := "record"
	var reactions := ["batista","rita"]
	var repaired := false
	var ended := false
	var rash := false
	var write_ok := false
	var writes := 0
	var finishes := 0
	func finish() -> bool:
		finishes+=1
		ended = true
		return true
	func save_to() -> bool:
		writes+=1
		return write_ok
	func react(_id: String) -> bool: return false

class PanelProbe extends Node:
	var body := ""
	var toast := ""
	func action(label: String, fn: Callable) -> Dictionary: return {"label":label,"fn":fn}
	func show_panel(_title: String, text: String, _choices: Array, _wide: bool=false) -> void: body=text
	func conversation_panel(_id: String,_title: String,text: String,_choices: Array) -> void: body=text
	func close_panel() -> void:pass
	func show_main_menu() -> void:pass
	func notify(text: String) -> void:toast=text

func verify_save_warning() -> void:
	var host := PanelProbe.new()
	var probe := SaveProbe.new()
	var flow := Flow.new(host,probe)
	flow.reflection()
	check(probe.ended and host.body.contains(flow.save_warning) and not flow.save_warning.is_empty(),"Blocked save is visible in the completion panel")
	check(not host.body.contains("are saved on this browser/device"),"Blocked save never claims completion is saved")
	flow.aftermath("batista")
	check(host.body.contains(flow.save_warning),"Blocked save remains visible in conversation")
	check(flow.with_save_warning("Document") == "Document\n\n"+flow.save_warning,"Story document uses same warning")
	var attempted_writes := probe.writes
	probe.write_ok=true
	flow.reflection()
	check(probe.writes==attempted_writes and probe.finishes==1 and not flow.save_warning.is_empty(),"Reopening a completed reflection is read-only even after a failed save")
	flow.show_completed_ending(true)
	check(probe.writes==attempted_writes and "SAVE NOT CONFIRMED" in host.body and not ("are saved on this browser/device" in host.body),"Read-only title review reports that completion was not saved")
	check(flow.save(),"Explicit retry can persist the already completed story")
	var successful_writes := probe.writes
	flow.reflection()
	check(probe.writes==successful_writes and flow.save_warning.is_empty() and host.body.contains("are saved on this browser/device"),"Successful explicit retry clears warning; subsequent review does not rewrite")
	check(flow.with_save_warning("Document")=="Document","Successful save leaves existing panel text unchanged")
	host.free()

func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func roundtrip(s: RefCounted) -> void:
	check(s.save_to("user://story-test.json"),"Story native checkpoint written")
	var restored=Story.new()
	check(restored.load_from("user://story-test.json") and restored.record()==s.record(),"Exact story checkpoint survives reload")
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	verify_save_warning()
	var original=load("res://scripts/case_state.gd").new()
	var field=load("res://scripts/wetland_state.gd").new()
	var s=Story.new()
	check(not s.available(original,field),"No premature continuation")
	original.stage=5;check(not s.available(original,field),"Both original findings required")
	field.completed=true;check(s.available(original,field),"Completed legacy saves unlock continuation without changes")
	var preserved=[original.stage,original.trust,original.evidence.duplicate(),original.comparisons.duplicate()]
	check(not s.load_from("user://nonexistent-story-checkpoint.json") and s.evidence.is_empty(),"Absent legacy story save stays fresh")
	for order in [["voicemail","quinn_account","trace_review"],["trace_review","voicemail","quinn_account"]]:
		for outcome in ["record","leverage"]:
			s=Story.new()
			check(not s.collect("trace_review") and not s.collect("unknown"),"Callback and valid IDs required")
			check(not s.compare() and not s.review(true) and not s.prepare("private") and not s.decide(outcome),"Evidence and preparation gate the encounter")
			check(s.collect("callback"),"Callback discovery")
			for id in order:
				check(s.collect(id),"Independent discovery order: "+id)
				check(not s.collect(id),"Duplicate discovery harmless")
				roundtrip(s)
			check(s.compare(),"Compare all attributed sources")
			check(not s.review(false) and s.misjudged and not s.rash and not s.reviewed,"Unsupported Code assessment has a recorded consequence")
			roundtrip(s)
			check(s.review(true),"Incorrect assessment recoverable")
			check(s.prepare("witnessed" if outcome=="record" else "private"),"Preparation selects interview participants")
			roundtrip(s)
			check(not s.decide(outcome) and s.advance() and not s.decide(outcome) and s.advance(),"Both encounter beats required")
			check(s.decide(outcome) and not s.decide(outcome),"Consequential choice is idempotent")
			check(not s.finish(),"An interview alone is not an ending")
			check(s.react("batista") and s.react("debra") and s.react("doakes"),"Professional aftermath available")
			check(not s.react("batista") and not s.finish(),"Repeat reactions harmless; personal aftermath required")
			check(s.react("rita") and s.finish(),"Return home completes story")
			if outcome=="leverage":s.repaired=true
			roundtrip(s)
			var before=s.record().duplicate(true)
			for key in ["beat","evidence","outcome","reviewed","reactions","version"]:
				var corrupt=before.duplicate(true)
				corrupt[key]={"beat":99,"evidence":["unknown"],"outcome":"kill","reviewed":false,"reactions":["rita","rita"],"version":2}[key]
				check(not s.restore(corrupt) and s.record()==before,"Corrupt record rejected atomically: "+key)
	check([original.stage,original.trust,original.evidence,original.comparisons]==preserved,"Story never mutates prior findings/trust")
	var game=load("res://scripts/metro.gd").new();root.add_child(game)
	await physics_frame
	game.story=Story.new();game.story_flow=load("res://scripts/story_flow.gd").new(game,game.story)
	game.state.stage=5;game.wetland.completed=true
	game.story.collect("callback")
	for id in ["trace_review","voicemail","quinn_account"]:game.story.collect(id)
	game.story.compare();game.story.review(true);game.story.prepare("witnessed")
	game.story_flow.stage_meeting()
	var actors=0;var colliders=0
	for node in game.office.get_children():
		if node.get_meta("cast_id","")=="quinn":
			actors+=1;check(node.position.is_equal_approx(Vector3(10.3,0,7.5)),"Existing Quinn model staged")
		if node.get_meta("interaction","")=="quinn":
			colliders+=1;check(node.position.is_equal_approx(Vector3(10.3,.95,7.5)),"Quinn collider follows visual")
	check(actors==1 and colliders==1,"No duplicated cast or interaction bodies")
	game.story_flow.encounter();check(game.visible_choices.has("Place the duplicate and callback beside the envelope"),"Existing panel presents encounter")
	game.story.advance();game.story.advance();game.story.decide("record")
	game.story_flow.aftermath("doakes")
	check(game.visible_choices.has("Discuss Doakes's concerns"),"Aftermath preserves the existing professional scrutiny conversation")
	game.state.collect("file")
	game.discuss_doakes()
	check(game.visible_choices.has("Explain the recorded case work"),"Recorded work remains available as a response after story completion")
	game.story.approach="";game.story_flow.stage_meeting()
	for node in game.office.get_children():
		if node.get_meta("cast_id","")=="quinn":check(node.position.is_equal_approx(Vector3(4.5,0,-1.5)),"Reset restores bullpen cast position")
	game.close_panel(false)
	var apartment=load("res://scripts/apartment.gd").new();root.add_child(apartment);apartment.position=Vector3(50,0,0)
	game.player.position=Vector3(43,0,3.1);game.player.yaw=-PI/2;game.player.pitch=-.43
	for i in range(5):await physics_frame
	check(game.player.focus_hit().get("id")=="home_notes","Apartment notes reachable from beside solid chair")
	await verify_completion_title(game)
	# Retire every reader and its captured callbacks before freeing the host.
	game.close_panel(false)
	game.audio.cancel_voice()
	apartment.queue_free()
	for i in range(3):await process_frame
	print("STORY PASS / failures ",failures)
	game.queue_free()
	await process_frame
	await create_timer(.1).timeout
	quit(0 if failures==0 else 1)


func press_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.physical_keycode=code;key.keycode=code;key.pressed=true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	await process_frame
	var release := key.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await process_frame

func press_action(game: Node, label: String) -> void:
	for button in game.modal.find_children("*","Button",true,false):
		if button.text==label:
			button.pressed.emit()
			return
	check(false,"Expected completion action: "+label)

func completion_snapshot(game: Node) -> Dictionary:
	var records := {}
	for name in ["case.json","wetland.json","story.json","social.json","relationships.json","forensics.json","finale.json","controls.cfg"]:
		var path: String="user://"+name
		records[name]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
	return {"files":records,"state":JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.state.suspicion,game.wetland.record(),game.story.record(),game.finale.record(),game.social.record(),game.relationships.record(),game.forensics.record()]),"settings":game.settings._config().encode_to_text()}

func verify_completion_title(game: Node) -> void:
	# This is an isolated, valid state fixture; earned browser routes remain a
	# separate acceptance gate. Keep timers from writing during pure UI reads.
	game.set_process(false)
	var prior_files: Dictionary=completion_snapshot(game).files
	game.settings.text_scale=1.5
	for outcome in ["record","leverage"]:
		game.reset_case_records()
		game.reset_save_failures.clear()
		game.checkpoint_read_failures.clear()
		game.show_main_menu()
		check("THE MISSING SAMPLE / MIAMI METRO" in game.visible_body and game.visible_choices[0]=="Begin case" and not ("THE SECOND SIGNATURE" in game.visible_body),"Fresh title does not disclose the later investigation")
		for id in ["file","sample","lab","transfer","debra"]:game.state.collect(id)
		check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer") and game.state.advance("report"),"Valid filed case completion fixture")
		game.show_main_menu()
		check("MILE NINE / FIELD FOLLOW-UP" in game.visible_body and game.visible_choices[0]=="Continue case" and not ("THE SECOND SIGNATURE" in game.visible_body),"Filed first case title points to its unfinished follow-up")
		for id in ["field_lead","cooler_tag","survey_log"]:game.wetland.collect(id)
		check(game.wetland.compare() and game.wetland.conclude(),"Valid filed field follow-up fixture")
		game.wetland.completed=true
		game.show_main_menu()
		check("THE SECOND SIGNATURE / FOLLOW-UP" in game.visible_body and game.visible_choices[0]=="Continue case" and not ("Review Second Signature ending" in game.visible_choices),"Both prerequisites unlock the still-unfinished final stage")
		for id in ["callback","trace_review","voicemail","quinn_account"]:game.story.collect(id)
		check(game.story.compare() and game.story.review(true) and game.story.prepare("witnessed" if outcome=="record" else "private"),"Valid story preparation fixture")
		check(game.story.advance() and game.story.advance() and game.story.decide(outcome),"Valid chosen ending fixture")
		check(game.story.react("batista") and game.story.react("rita"),"Both required aftermaths recorded")
		game.show_main_menu()
		# Let existing narrative scrutiny reconcile before capturing the durable
		# fixture, just as it would after an actual private decision.
		await physics_frame
		await physics_frame
		check(game.visible_choices[0]=="Continue case" and not ("Review Second Signature ending" in game.visible_choices),"Choosing an outcome and speaking to characters alone does not mean the ending is complete")
		check(game.write_case_snapshot(),"Persist valid pre-epilogue fixture")
		game.playing=true
		game.story_flow.reflection()
		var ending: String="ON THE RECORD" if outcome=="record" else "A PRIVATE DEBT"
		check(game.story.ended and game.active_dialog=="EPILOGUE / "+ending and "CHAPTER THREE COMPLETE" in game.visible_body,"Earned epilogue explicitly names completion and the chosen ending")
		check(game.visible_choices.slice(0,4)==["Close the notebook for tonight","Review story evidence","Return to title","Continue The Last Ledger"],"Epilogue keeps previous actions and adds a distinct exit")
		var before:=completion_snapshot(game)
		press_action(game,"Return to title")
		check(game.active_dialog=="HOMICIDAL TENDENCIES" and not game.playing and not game.player.active,"Returning to title exits gameplay without resetting the case")
		check("CHAPTER THREE COMPLETE" in game.visible_body and ending in game.visible_body and "The Missing Sample: filed" in game.visible_body and "Mile Nine: filed" in game.visible_body and ("The Second Signature: "+ending) in game.visible_body and "The Last Ledger: available" in game.visible_body,"Completed title explicitly names chosen ending and all three authored stages")
		check(game.visible_choices.slice(0,3)==["Begin The Last Ledger","Revisit prior investigation","Review Second Signature ending"],"Completed title distinguishes read-only ending review from gameplay")
		for i in range(3):await process_frame
		var heading: Label=game.modal.get_child(0).get_child(0).get_child(0)
		check(heading.get_theme_font_size("font_size")==57 and game.modal.size.y<=700,"Completed title retains 150 percent reader scaling and bounded height")
		var focus:=root.gui_get_focus_owner()
		check(focus is Button and focus.text=="Begin The Last Ledger","Title first focus is the separate finale entry")
		await press_key(KEY_TAB)
		await press_key(KEY_TAB)
		focus=root.gui_get_focus_owner()
		check(focus is Button and focus.text=="Review Second Signature ending","Ending review is accessible by keyboard")
		await press_key(KEY_ENTER)
		check(game.active_dialog=="EPILOGUE / "+ending and not game.playing and not game.player.active and game.visible_choices[0]=="Back to title" and not ("Review story evidence" in game.visible_choices),"Title review is a read-only non-gameplay epilogue")
		check(completion_snapshot(game)==before,"Title review preserves all six saved records, live state and controls")
		await press_key(KEY_ESCAPE)
		check(game.active_dialog=="HOMICIDAL TENDENCIES" and not game.playing and completion_snapshot(game)==before,"Escape returns to completed title without state mutation")
		press_action(game,"Review Second Signature ending")
		press_action(game,"Back to title")
		check(game.active_dialog=="HOMICIDAL TENDENCIES" and completion_snapshot(game)==before,"Explicit back action is also read-only")
		press_action(game,"Revisit prior investigation")
		check(game.playing and game.player.active and game.story.ended and completion_snapshot(game)==before,"Revisiting resumes free exploration, never a new case")
		game.show_main_menu()
		press_action(game,"Start a fresh investigation")
		check(game.active_dialog=="REOPEN THE CASE?" and game.visible_choices[0]=="Keep current case","Starting fresh still demands its original confirmation")
		press_action(game,"Keep current case")
		check(completion_snapshot(game)==before,"Cancelling a fresh run preserves the completed case")
		game.checkpoint_read_failures.append("story (unreadable)")
		game.show_main_menu()
		check("INVESTIGATION CHECKPOINT UNAVAILABLE" in game.visible_body and not ("CHAPTER THREE COMPLETE" in game.visible_body) and not ("Review Second Signature ending" in game.visible_choices) and game.visible_choices[0]=="Retry loading investigation","Unreadable records do not disclose a false completed state")
		game.checkpoint_read_failures.clear()
		game.reset_save_failures.append("story")
		game.show_main_menu()
		check("SAVE NOT CONFIRMED" in game.visible_body and "Retry saving current investigation" in game.visible_choices,"Completed session with failed storage shows explicit retry and warning")
		press_action(game,"Review Second Signature ending")
		check("SAVE NOT CONFIRMED" in game.visible_body and not ("are saved on this browser/device" in game.visible_body) and completion_snapshot(game)==before,"Title review never falsely declares failed storage saved or retries it")
		press_action(game,"Back to title")
		game.reset_save_failures.clear()
		check(game.load_checkpoint_records(),"Reload actual persisted completion fixture")
		game.show_main_menu()
		check(game.story.ended and game.story.outcome==outcome and ending in game.visible_body and completion_snapshot(game)==before,"Reload retains the exact completed save and selected title ending")
	# The canonical verifier shares its isolated temporary data root across
	# native suites. Restore the previous fixture bytes so later tests retain
	# their original inputs rather than the newly completed investigation.
	game.set_physics_process(false)
	if is_instance_valid(game.observer):game.observer.enabled=false
	for name in prior_files:
		var path: String="user://"+name
		if prior_files[name][0]:
			var file := FileAccess.open(path,FileAccess.WRITE)
			check(file!=null,"Restore prior test checkpoint: "+name)
			if file!=null:
				file.store_buffer(prior_files[name][1]);file.close()
		elif FileAccess.file_exists(path):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"Remove test-created checkpoint: "+name)
	check(completion_snapshot(game).files==prior_files,"Completion fixture restores prior native-suite bytes")
