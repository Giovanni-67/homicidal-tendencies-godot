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

# Compare the actual authored document headers, not a separate fictional
# timeline. A later review must be dated after the earlier record it cites.
func document_timestamp(header: String) -> int:
	var fields:=header.split(" / ")
	if fields.size()<2 or fields[0].length()!=10 or fields[0][4]!="-" or fields[0][7]!="-" or fields[1].length()!=5:return -1
	return Time.get_unix_time_from_datetime_string(fields[0]+"T"+fields[1]+":00")

func verify_document_chronology() -> void:
	var prior=load("res://scripts/case_state.gd").new().definition.documents
	var field=load("res://scripts/wetland_state.gd").new().definition.documents
	var story=Story.new().definition.documents
	var dispatch:=document_timestamp(prior.sample.date)
	var transfer:=document_timestamp(prior.transfer.date)
	var field_origin:=document_timestamp(field.field_lead.date)
	var callback:=document_timestamp(story.callback.date)
	var review:=document_timestamp(story.trace_review.date)
	check(dispatch>0 and transfer>dispatch and field_origin>transfer and callback>field_origin and review>callback,"Later addendum and duplicate review follow the actual custody and field records in chronological order")
	check(story.callback.date.begins_with("2026-11-16 / 18:10") and story.trace_review.date.begins_with("2026-11-16 / 18:26"),"The two later reviews preserve their original ordering and authored clock times on the correct date")
	check("2026-11-15 / 17:42" in story.callback.pages[0] and "17:42" in story.callback.fact,"Original callback event remains distinct from the next-day addendum")
	check(story.voicemail.date.begins_with("2026-11-15 / 17:58") and document_timestamp(story.voicemail.date)<dispatch,"Original answering-machine timestamp stays earlier than the later dispatch")
	check("2026-11-16" in story.voicemail.pages[0] and "transcribed" in story.voicemail.pages[0].to_lower(),"The original message explicitly credits the subsequent transcription date")
	check(story.quinn_account.date.begins_with("2026-11-16 / EVENING") and "15 November" in story.quinn_account.pages[0],"Current attributed account distinguishes the earlier telephone contact from the present review")
	check("2026-11-15 / 17:58" in story.voicemail.fact and "cannot establish" in story.trace_review.fact,"Notebook facts preserve the source timestamp and limits of the record")

func roundtrip(s: RefCounted) -> void:
	check(s.save_to("user://story-test.json"),"Story native checkpoint written")
	var restored=Story.new()
	check(restored.load_from("user://story-test.json") and restored.record()==s.record(),"Exact story checkpoint survives reload")
func _initialize() -> void:call_deferred("verify")
func physical_key(code:int,reverse:bool=false)->void:
	var key:=InputEventKey.new();key.physical_keycode=code;key.keycode=code;key.pressed=true;key.shift_pressed=reverse
	Input.parse_input_event(key);Input.flush_buffered_events();await process_frame
	var release:=key.duplicate() as InputEventKey;release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events();await process_frame
func read_without_commit(game:Node,title:String)->bool:
	for i in range(5):await process_frame
	var saved:=FileAccess.get_file_as_bytes("user://story.json")
	check(root.gui_get_focus_owner()==game.modal_reader_scroll(game.modal),"V18 neutral reading focus / "+title)
	await physical_key(KEY_ENTER)
	var unchanged:bool=game.active_dialog==title and FileAccess.get_file_as_bytes("user://story.json")==saved and game.story.outcome.is_empty()
	check(unchanged,"V18 physical Enter preserves exact story and unresolved decision / "+title)
	return unchanged
func verify() -> void:
	verify_document_chronology()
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
	game.story_flow.stage_meeting()
	var documents:=game.office.get_node_or_null("InterviewDocuments") as Node3D
	check(documents!=null and not documents.visible,"Unarranged interview displays no story envelope")
	game.story.collect("callback")
	for id in ["trace_review","voicemail","quinn_account"]:game.story.collect(id)
	game.story.compare();game.story.review(true);game.story.prepare("witnessed")
	game.story_flow.stage_meeting()
	var actors=0;var colliders=0
	var quinn:Node3D
	var lundy:Node3D
	for node in game.office.get_children():
		if node.get_meta("cast_id","")=="quinn":
			actors+=1;check(node.position.is_equal_approx(Vector3(10.3,0,7.5)),"Existing Quinn model staged")
			quinn=node
		if node.get_meta("cast_id","")=="lundy":lundy=node
		if node.get_meta("interaction","")=="quinn":
			colliders+=1;check(node.position.is_equal_approx(Vector3(10.3,.95,7.5)),"Quinn collider follows visual")
	check(actors==1 and colliders==1,"No duplicated cast or interaction bodies")
	for actor:Node3D in [quinn,lundy]:
		var toward_table:=Vector3(9,0,8.7)-actor.position
		check(actor.basis.z.normalized().dot(toward_table.normalized())>.95,"Staged "+str(actor.get_meta("cast_id"))+" actually faces the interview table")
	check(lundy.position.is_equal_approx(Vector3(7.1,0,7.35)) and lundy.attention_target==quinn,"Existing witness stands in his authored spot and attends to the speaker")
	check(documents!=null and documents.visible,"Prepared interview visibly places the envelope on the table")
	if documents!=null:
		var envelope:=documents.get_node_or_null("Envelope") as MeshInstance3D
		check(envelope!=null and absf((envelope.global_transform*envelope.mesh.get_aabb()).position.y-.84)<.003,"Envelope is grounded on the actual interview tabletop")
		check(documents.find_children("*","CollisionObject3D",true,false).is_empty(),"Interview papers are visual only: original actors and furniture own interaction/collision")
		var copies:=documents.get_node_or_null("ReviewCopies") as MeshInstance3D
		check(copies!=null and not copies.visible,"Copies aren't shown before the player places them")
		var unchanged:Dictionary=game.story.record()
		game.story_flow.stage_meeting()
		check(game.story.record()==unchanged and game.office.get_node("InterviewDocuments")==documents,"Restaging is idempotent and never changes saved story data")
	game.story_flow.encounter();check(game.visible_choices.has("Place the duplicate and callback beside the envelope"),"Existing panel presents encounter")
	game.story_flow.encounter_next()
	if documents!=null:
		check(documents.get_node("ReviewCopies").visible,"Taking the existing beat-one action actually places the copies on the tabletop")
	game.story_flow.encounter_next()
	check(game.visible_choices.has("Put the signed statement on the record") and not game.visible_choices.has("Keep the copy as private leverage") and "Lundy is present" in game.visible_body,"Witnessed interaction explains the existing unavailable private option without unlocking it")
	game.story_flow.decide("record")
	check(game.dialogue_reader_actor==quinn and game.visible_choices.has("Leave the interview"),"Interview result keeps the actual speaker visible and the original close choice")
	if documents!=null:check(documents.visible,"The envelope remains visible in the result scene")
	game.story_flow.aftermath("doakes")
	check(game.visible_choices.has("Discuss Doakes's concerns"),"Aftermath preserves the existing professional scrutiny conversation")
	game.state.collect("file")
	game.discuss_doakes()
	check(game.visible_choices.has("Explain the recorded case work"),"Recorded work remains available as a response after story completion")
	game.story.approach="";game.story_flow.stage_meeting()
	for node in game.office.get_children():
		if node.get_meta("cast_id","")=="quinn":check(node.position.is_equal_approx(Vector3(4.5,0,-1.5)),"Reset restores bullpen cast position")
	if documents!=null:check(not documents.visible,"Reset hides the story-only tabletop evidence")
	check(lundy.position.is_equal_approx(Vector3(4.5,0,-9.5)) and lundy.attention_target==null,"Reset restores the existing Lundy position and clears witness attention")
	# An independently prepared private approach still stages only Quinn and
	# retains its existing leverage choice; visual dressing never selects it.
	var earlier_story:RefCounted=game.story
	game.story=Story.new();game.story_flow=Flow.new(game,game.story)
	for id in ["callback","trace_review","voicemail","quinn_account"]:game.story.collect(id)
	game.story.compare();game.story.review(true);game.story.prepare("private")
	game.story_flow.stage_meeting()
	check(lundy.position.is_equal_approx(Vector3(4.5,0,-9.5)) and lundy.attention_target==null,"Private meeting does not stage or duplicate the witness")
	game.story_flow.encounter_next();game.story_flow.encounter_next()
	check(game.visible_choices.has("Keep the copy as private leverage"),"Private meeting retains its existing choice")
	if not await read_without_commit(game,"INTERVIEW / YOUR DECISION"):quit(1);return
	await physical_key(KEY_TAB)
	await physical_key(KEY_TAB)
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Keep the copy as private leverage","Second Tab specifically selects private leverage")
	await physical_key(KEY_ENTER)
	if not await read_without_commit(game,"HARRY / THE COST"):quit(1);return
	var saved_leverage:=FileAccess.get_file_as_bytes("user://story.json")
	await physical_key(KEY_TAB)
	await physical_key(KEY_TAB)
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Return to the interview decision","Explicit second Tab selects safe return")
	await physical_key(KEY_ENTER)
	check(game.active_dialog=="INTERVIEW / YOUR DECISION" and FileAccess.get_file_as_bytes("user://story.json")==saved_leverage and game.story.outcome.is_empty(),"Returning from leverage confirmation retains exact durable bytes")

	game.story=earlier_story;game.story_flow=Flow.new(game,game.story);game.story_flow.stage_meeting()
	game.close_panel(false)
	var apartment=load("res://scripts/apartment.gd").new();root.add_child(apartment);apartment.position=Vector3(50,0,0)
	game.player.position=Vector3(43,0,3.1);game.player.yaw=-PI/2;game.player.pitch=-.43
	for i in range(5):await physics_frame
	check(game.player.focus_hit().get("id")=="home_notes","Apartment notes reachable from beside solid chair")
	# A real forward walk from the authored apartment arrival, with ordinary
	# eye-level sight, must still find the visibly labelled notes when the
	# desk stops movement. No broad reach or state change is granted.
	game.player.position=Vector3(44.5,.1,5.4);game.player.yaw=0;game.player.pitch=-.15
	game.player.active=true
	await physics_frame
	Input.action_press("forward")
	for i in range(56):await physics_frame
	Input.action_release("forward")
	await physics_frame
	check(game.player.position.z>3.5 and game.player.position.z<3.95,"Physical forward walk stops at the existing desk envelope")
	var visible_target:Dictionary=game.player.focus_hit()
	print("APPROACH NOTES: position ",game.player.position," pitch ",game.player.pitch," target ",visible_target)
	check(visible_target.get("id","")=="home_notes","Eye-level desk approach must offer the physical personal-notes interaction")
	var old_location:String=game.location
	var old_playing:bool=game.playing
	var saved_story:RefCounted=game.story
	game.story=Story.new();game.story_flow=Flow.new(game,game.story)
	for id in ["callback","trace_review","voicemail","quinn_account"]:game.story.collect(id)
	game.story.compare();game.story.review(true)
	game.location="apartment";game.playing=true
	var before:Dictionary=game.story.record()
	await press_key(KEY_E)
	check(game.active_dialog=="APARTMENT / THE LINE" and game.visible_choices.has("Prepare a witnessed interview with Lundy"),"Ordinary physical Interact opens the genuine earned preparation panel")
	check(game.story.record()==before,"Opening the target must never record preparation or progress automatically")
	game.close_panel(false);game.audio.cancel_voice()
	game.story=saved_story;game.story_flow=Flow.new(game,game.story);game.location=old_location;game.playing=old_playing
	game.player.active=true
	var barrier:=StaticBody3D.new();barrier.collision_layer=1
	var obstruction:=CollisionShape3D.new();var solid:=BoxShape3D.new();solid.size=Vector3(1.4,2.1,.10);obstruction.shape=solid
	barrier.add_child(obstruction);root.add_child(barrier);barrier.position=Vector3(44.5,1.1,3.50)
	for i in range(3):await physics_frame
	check(game.player.focus_hit().get("id","")!="home_notes","A genuinely obstructed home task is never offered through a wall")
	barrier.queue_free();await physics_frame;await physics_frame
	game.player.yaw=PI
	for i in range(3):await physics_frame
	check(game.player.focus_hit().get("id","")!="home_notes","Looking away must not offer desk notes through the player")
	game.player.position=Vector3(44.5,.1,6.75);game.player.yaw=0;game.player.pitch=-.15
	for i in range(3):await physics_frame
	check(game.player.focus_hit().get("id","")!="home_notes","Apartment assistance does not extend physical interaction reach")
	game.player.active=false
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
	# Exercise the real UI callback and durable dependency reconciliation, not
	# invented screenshots or a synthetic story-state-only pass.
	for branch in ["share","review"]:
		game.reset_case_records()
		game.reset_save_failures.clear();game.checkpoint_read_failures.clear()
		check(game.write_case_snapshot(),"Fresh chapter-one fixture is durable")
		check(not game.state.hook_ready(),"Fresh case cannot reveal the personal hook")
		for id in ["file","sample","lab","transfer","debra"]:game.state.collect(id)
		check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer"),"Actual supporting comparisons earn report")
		game.talk("batista")
		press_action(game,"Submit the supported finding")
		for i in range(4):await process_frame
		check(game.active_dialog=="THE MISSING SAMPLE / THE NOTE THAT CAME FIRST" and "19:40" in game.visible_body and not ("20:50" in game.visible_body) and "For Dexter Morgan" in game.visible_body,"Filed report reveals only personal clue and player must select independent supporting source")
		var guide:=game.modal.find_child("DecisionReaderGuidance",true,false) as Label
		check(is_instance_valid(guide) and guide.get_theme_color("font_color")==Color("263330"),"Paper chronology guidance is readable dark ink, not pale dark-theme text")
		var before_raw=FileAccess.get_file_as_bytes("user://case.json")
		check(root.gui_get_focus_owner()==game.modal_reader_scroll(game.modal),"Chronology opens neutral, not on an inference")
		await physical_key(KEY_ENTER)
		check(not game.state.hook_inferred and FileAccess.get_file_as_bytes("user://case.json")==before_raw,"Neutral Enter cannot record chronology inference")
		press_action(game,"Compare the note with the intact-seal analysis")
		check(game.active_dialog=="P-06 / A DIFFERENT QUESTION" and FileAccess.get_file_as_bytes("user://case.json")==before_raw,"Choosing an irrelevant source is explanatory and read-only")
		press_action(game,"Return to evidence")
		press_action(game,"Compare the archived note with the routing bulletin")
		check(game.active_dialog=="P-06 / COMPARE THE TIMES" and "20:50" in game.visible_body and "21:18" in game.visible_body,"Player selects independently earned source to discover chronology")
		press_action(game,"The note proves the refrigeration fault was deliberate")
		check(game.active_dialog=="P-06 / CHECK THE DATES" and FileAccess.get_file_as_bytes("user://case.json")==before_raw,"Unsupported motive inference does not alter durable case")
		press_action(game,"Compare the chronology again")
		press_action(game,"The note anticipates the correction, before the routing notice")
		check(game.state.hook_inferred and game.state.hook_choice.is_empty() and game.active_dialog=="P-06 / WHO WAS WAITING FOR ME?","Actual evidence inference earns distinct explicit decision")
		var choice_raw=FileAccess.get_file_as_bytes("user://case.json")
		check(game.load_checkpoint_records() and game.state.hook_inferred and game.state.hook_choice.is_empty(),"Reload midway retains inference and unmade choice")
		game.show_main_menu();game.start_case()
		check(FileAccess.get_file_as_bytes("user://case.json")==choice_raw and game.active_dialog=="P-06 / WHO WAS WAITING FOR ME?","Reopening pending choice is read-only")
		var pre_choice_records=completion_snapshot(game).files
		press_action(game,"Show Batista the chronology now" if branch=="share" else "Ask Masuka for independent date verification")
		var colleague="batista" if branch=="share" else "masuka"
		check(game.state.hook_choice==branch and game.social.chronology_response==branch and game.relationships.rapport[colleague]==1 and game.social.scrutiny==(.75 if branch=="review" else 0.0),"Choice has distinct durable professional consequences")
		var durable=completion_snapshot(game).files
		check(game.load_checkpoint_records(),"Reload actual selected chapter hook")
		game.reconcile_chapter_hook();game.reconcile_chapter_hook()
		check(game.state.hook_choice==branch and game.social.chronology_response==branch and game.relationships.rapport[colleague]==1 and completion_snapshot(game).files==durable,"Repeat reconcile and reload preserve exact raw records")
		# Simulate an interruption after the case commit but before dependent
		# social and relationship records. Reconciliation must apply each once.
		for name in ["social.json","relationships.json"]:
			var old_sidecar=FileAccess.open("user://"+name,FileAccess.WRITE)
			check(old_sidecar!=null,"Restore prior sidecar for interrupted-save test")
			if old_sidecar!=null:old_sidecar.store_buffer(pre_choice_records[name][1]);old_sidecar.close()
		check(game.load_checkpoint_records(),"Case committed first remains readable with pre-choice sidecars")
		game.reconcile_chapter_hook();game.reconcile_chapter_hook()
		check(completion_snapshot(game).files==durable,"Interrupted dependent writes reconcile to exact durable branch bytes once")
		game.talk("doakes")
		check(("archive review" if branch=="review" else "Batista showed me the note") in game.visible_body,"Later Doakes dialogue reflects actual selected route")
		if game.location!="metro":
			await game.change_location("metro")
		game.wetland.collect("field_lead");game.persist_wetland()
		game.travel_brief()
		var source_label="Read Batista's authorized archive index" if branch=="share" else "Read Masuka's independent provenance review"
		var other_label="Read Masuka's independent provenance review" if branch=="share" else "Read Batista's authorized archive index"
		check(source_label in game.visible_choices and not (other_label in game.visible_choices),"Travel briefing offers only the earned Chapter 1 colleague's source")
		var wrong_id="p06_index" if branch=="review" else "p06_provenance"
		var before_field=FileAccess.get_file_as_bytes("user://wetland.json")
		game.open_document(wrong_id)
		check(game.active_dialog=="MILE NINE / FOLLOW-UP" and FileAccess.get_file_as_bytes("user://wetland.json")==before_field,"Unselected branch document cannot be opened or collected")
		press_action(game,source_label);press_action(game,"Record document and close")
		check(game.wetland.personal_branch()==branch and wrong_id not in game.wetland.evidence,"Actual document reader records selected evidence")
		for id in ["cooler_tag","survey_log"]:
			game.open_document(id);press_action(game,"Next page");press_action(game,"Record document and close")
		game.show_wetland_notebook();press_action(game,"Compare cooler tag and survey log");press_action(game,"Finding: unrelated survey container")
		check(game.wetland.finding and not game.wetland.can_submit(game.state),"Container finding is supported but personal link is not yet earned")
		var pre_link=FileAccess.get_file_as_bytes("user://wetland.json")
		game.talk("batista");press_action(game,"Submit Mile Nine follow-up finding")
		check(game.active_dialog=="P-06 / FOLLOW-UP STILL OPEN" and FileAccess.get_file_as_bytes("user://wetland.json")==pre_link,"Actual report is blocked before personal inference, without state mutation")
		press_action(game,"Review field notebook");press_action(game,"Connect P-06 with the field register")
		if branch=="review":
			check(game.active_dialog=="P-06 / CONNECTION NOT READY" and "SEALED FIELD SCREENING NOTE" in game.visible_body and FileAccess.get_file_as_bytes("user://wetland.json")==pre_link,"Masuka route exposes real extra evidence dependency")
			game.open_document("screening");press_action(game,"Record document and close")
			game.show_wetland_notebook();press_action(game,"Connect P-06 with the field register")
		for i in range(4):await process_frame
		check(game.active_dialog=="P-06 / THE FIELD CONNECTION" and "N-214" in game.visible_body and "blank second recipient line" in game.visible_body,"The actual field link shows independent records and a new witness mystery")
		var before_link=FileAccess.get_file_as_bytes("user://wetland.json")
		await physical_key(KEY_ENTER)
		check(FileAccess.get_file_as_bytes("user://wetland.json")==before_link and not game.wetland.p06_inferred,"Neutral Enter cannot select an inference")
		press_action(game,"The missing recipient must have authored P-06")
		check(game.active_dialog=="P-06 / KEEP THE FINDINGS SEPARATE" and FileAccess.get_file_as_bytes("user://wetland.json")==before_link,"Wrong interpretation does not mutate saves")
		press_action(game,"Compare the actual field records again")
		press_action(game,"P-06 directs attention to an older register and missing recipient line")
		check(game.wetland.p06_inferred and game.wetland.can_submit(game.state) and game.active_dialog=="N-214 / THE BLANK LINE","Supported field inference unlocks report")
		var earned_link=FileAccess.get_file_as_bytes("user://wetland.json")
		check(game.load_checkpoint_records() and game.wetland.p06_inferred and not game.wetland.completed and FileAccess.get_file_as_bytes("user://wetland.json")==earned_link,"Earned link survives reload before filing")
		game.talk("batista");press_action(game,"Submit Mile Nine follow-up finding")
		check(game.wetland.completed and game.active_dialog=="MILE NINE / FOLLOW-UP FILED" and ("index you asked me for" if branch=="share" else "screening intake reference agree") in game.visible_body,"Actual field ending visibly carries selected source and independent inference")
		check(("keep the screening" in game.visible_body)==(branch=="review"),"Field report must not claim an uncollected screening note or omit an earned one")
		check(not ("custody report is also closed" in game.visible_body),"Completed custody must not be presented as still open")
		var filed_link=FileAccess.get_file_as_bytes("user://wetland.json")
		check(game.load_checkpoint_records() and game.wetland.completed and game.wetland.p06_inferred and FileAccess.get_file_as_bytes("user://wetland.json")==filed_link,"Filed branch and link reload without mutation")
		check(game.story_flow.conversation("batista") and "N-214 FOLLOW-UP" in game.visible_body and ("Doakes has questions" if branch=="review" else "separate P-06") in game.visible_body,"Chapter-three callback now reacts to earned prior inference")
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
		var heading: Label=game.modal_reader_scroll(game.modal).get_child(0).get_child(0)
		var title_footer:=game.modal.find_child("TitleReaderActions",true,false) as VBoxContainer
		check(heading.get_theme_font_size("font_size")==57 and root.get_visible_rect().encloses(game.modal.get_global_rect()),"Completed title retains 150 percent reader scaling and viewport-bounded height")
		check(is_instance_valid(title_footer) and root.get_visible_rect().encloses(title_footer.get_global_rect()),"Completed title keeps investigation help onscreen")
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
