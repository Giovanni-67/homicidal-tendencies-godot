extends SceneTree

# Isolated native presentation acceptance; actual earned private selector
# fixtures are separately exercised in the browser. No unrelated record writes.
var failures:=0
func _initialize() -> void:call_deferred("verify")
func check(ok:bool,detail:String)->void:
	if not ok:push_error(detail);failures+=1
func records(game:Node)->String:
	return JSON.stringify([game.state.stage,game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record(),game.social.record(),game.relationships.record(),game.forensics.record()])
func disk_records()->Dictionary:
	var out:Dictionary={}
	for name in ["case","wetland","story","finale","social","relationships","forensics"]:
		var path:String="user://"+name+".json"
		out[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	return out
func title(game:Node,expected:String,choice:String)->void:
	var before:=records(game)
	var disk_before:=disk_records()
	game.show_main_menu()
	check(game.active_dialog=="HOMICIDAL TENDENCIES" and game.visible_body.begins_with(expected+"\n"),"Saved checkpoint names its location/phase: "+expected)
	check(game.visible_choices[0]==choice and game.modal_scrim.color.a==1.0,"Location heading preserves neutral title and real primary action")
	check(records(game)==before and disk_records()==disk_before,"Title label is read-only and never advances or rewrites a checkpoint")
func seed_case(game:Node)->void:
	for id in ["file","sample","lab","transfer","debra"]:game.state.collect(id)
	check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer") and game.state.advance("report"),"Valid filed first investigation fixture")
	check(game.wetland.collect("field_lead"),"Valid prerequisite for travel")
func seed_finale(game:Node,route:String)->void:
	game.finale=preload("res://scripts/finale_state.gd").new()
	game.finale_flow.state=game.finale
	check(game.finale.start(game.story.ended) and game.finale.collect("referral") and game.finale.collect("ledger") and game.finale.record_reviewed_account() and game.finale.compare() and game.finale.choose_route(route),"Valid earned-style finale fixture for "+route)
func physical_key(code:Key,shift:bool=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.keycode=code;event.shift_pressed=shift;event.pressed=true
	Input.parse_input_event(event);Input.flush_buffered_events();await process_frame
	var release:=event.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events();await process_frame

func focus_is(label:String)->bool:
	var owner:=root.gui_get_focus_owner()
	return owner is Button and owner.text==label

func verify_document_keyboard(game:Node)->void:
	# Real keyboard input, not emitting a button's callback directly.
	game.open_document("file")
	await process_frame;await process_frame
	check(focus_is("Next page"),"Document begins focused on the forward reader action")
	await physical_key(KEY_ENTER)
	check(game.page==1 and focus_is("Record document and close"),"Final physical document page focuses Record rather than Previous")
	check(not game.state.has("file"),"Opening or paging never collects an unread document")
	await physical_key(KEY_TAB,true)
	check(focus_is("Previous page"),"Reverse Tab still reaches the explicit prior-page action")
	await physical_key(KEY_ENTER)
	check(game.page==0 and not game.state.has("file"),"Explicit Previous returns to page one without granting evidence")
	# Restore exact known last page after a failed prior assertion, to keep
	# the actual second-Enter regression independent of the Tab assertion.
	if game.page!=0:game.open_document("file")
	await process_frame
	await physical_key(KEY_ENTER)
	if game.page!=1:game.document_page(1)
	await physical_key(KEY_ENTER)
	check(game.state.has("file") and not is_instance_valid(game.modal),"Enter on final physical page records exactly once and closes")
	# Fail-first runs may not have recorded; establish the read-only fixture
	# only after asserting the real failure above, so the next test is independent.
	if not game.state.has("file"):
		game.open_document("file");game.document_page(1);game.finish_document()
	var earned:=records(game)
	var bytes:=disk_records()
	game.review_recorded_document("case","file")
	await process_frame;await process_frame
	await physical_key(KEY_ENTER)
	check(game.page==1 and focus_is("Back to recorded documents"),"Final recorded-copy page focuses its read-only return rather than Previous")
	await physical_key(KEY_ENTER)
	check(game.active_dialog=="RECORDED CASE DOCUMENTS" and records(game)==earned and disk_records()==bytes,"Enter returns from read-only review without recording again")
	game.close_panel()

func verify()->void:
	var game:Node=load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false);game.set_physics_process(false)
	game.reset_case_records()
	game.reset_save_failures.clear();game.checkpoint_read_failures.clear()
	title(game,"THE MISSING SAMPLE / MIAMI METRO","Begin case")
	# A canonical run shares its isolated native data directory across suites.
	# Check genuinely fresh settings at a dedicated path before using their
	# preference on this actual runtime fixture; prior suites may save help.
	var fresh_settings=preload("res://scripts/game_settings.gd").new("user://test-v9-compact-default.cfg")
	check(not fresh_settings.hud_movement_help,"Fresh settings default to compact objective HUD")
	game.settings.hud_movement_help=fresh_settings.hud_movement_help
	game.settings.bindings=game.settings.DEFAULTS.duplicate();game.settings.apply()
	var compact:String=game.mission_status()
	check("Begin with the case file." in compact and not ("WASD: move" in compact) and not ("Esc Pause" in compact) and not ("Interact" in compact),"Compact default preserves objective without repeating control boilerplate")
	game.settings.hud_movement_help=true
	check("WASD: move" in game.mission_status() and "Arrow keys: look around" in game.mission_status() and "[J] Notebook" in game.mission_status() and "[E] Interact" in game.mission_status(),"Explicit full HUD restores movement/look and actual action keys")
	game.settings.hud_movement_help=false
	game.playing=true;game.close_panel()
	game.prompt.text="[E] Read case file";game.prompt.show()
	game.first_case_tip_shown=false;game.show_first_case_tip()
	check(game.prompt.visible and not game.toast.visible and not game.toast.text.is_empty(),"Routine first-case tip yields to an actual interaction prompt instead of stacking two layers")
	game.update_toast_visibility(6.1);game.prompt.hide();game.update_toast_visibility(0.0)
	check(game.toast.text.is_empty() and not game.toast.visible,"Suppressed routine tip expires rather than replaying after the live prompt clears")
	game.prompt.show();game.notify("Newer critical storage warning")
	check(game.prompt.visible and game.toast.visible and game.toast.text=="Newer critical storage warning","Important notices and the real keyed prompt are never silently lost")
	game.notify("");game.prompt.hide()
	check("clicking does not walk" in game.investigation_guide_text().to_lower(),"Entry help distinguishes focus/mouse look from keyboard movement")
	await verify_document_keyboard(game)
	# Canonical suites share a temporary settings root. Persist our explicit
	# default-key fixture so the intentional new host below really uses E.
	check(game.settings.bindings.interact==KEY_E and game.settings.save(),"Isolated physical-key fixture persists its explicit default controls")
	check(game.write_case_snapshot(),"Persist the genuine collected file before reload")
	var saved:=records(game)
	var saved_files:=disk_records()
	game.audio.cancel_voice();game.queue_free();await process_frame;await process_frame
	# Actual new host reads the same isolated durable state. Safe entry point
	# stays where it was authored; its camera no longer aims at the old file.
	game=load("res://scenes/metro.tscn").instantiate();root.add_child(game)
	await process_frame
	game.set_process(false);game.set_physics_process(false)
	check(records(game)==saved and disk_records()==saved_files,"Ordinary reload preserves exact earned checkpoint records")
	check(game.settings.bindings.interact==KEY_E and game.settings.key_label("interact")=="E" and InputMap.action_get_events("interact").size()==1 and InputMap.action_get_events("interact")[0].physical_keycode==KEY_E,"Reload restored the physical E binding under this explicit default-key fixture")
	check("safe entry point" in game.visible_body.to_lower(),"Continue title accurately explains safe arrival, not exact saved pose")
	check(is_equal_approx(game.player.pitch,-.12) and is_equal_approx(game.player.position.x,-8.5) and is_equal_approx(game.player.position.z,5.5),"Loaded Metro view uses neutral look without changing safe position")
	game.start_case()
	for i in range(3):await physics_frame
	check(game.player.focus_hit().get("id","")!="file","Ordinary resumed view does not immediately aim at the already-recorded custody file")
	check("recorded" in game.route_interaction_label({"id":"file","label":"Read chain-of-custody file"}).to_lower(),"Revisiting an earned custody file is clearly labeled as recorded")
	game.close_panel()
	seed_case(game)
	var first_before: Array=game.state.evidence.duplicate()
	await game.change_location("swamp")
	check(game.location=="swamp" and game.office.initialized and game.wetland.location=="swamp" and not game.transitioning,"Actual Mile Nine arrival finished and retains ordinary field spawn")
	check(not game.toast.visible and game.toast.text.is_empty(),"Mile Nine travel notice clears as soon as the scene arrives")
	title(game,"MILE NINE / FIELD FOLLOW-UP","Continue case")
	game.playing=true;game.close_panel()
	await game.change_location("apartment")
	check(game.location=="apartment" and game.state.evidence==first_before and not game.transitioning,"Actual Apartment arrival preserves the prior earned first case")
	check(not game.toast.visible and game.toast.text.is_empty(),"Apartment travel notice clears as soon as the scene arrives")
	await game.change_location("metro")
	game.change_location("swamp")
	check(game.transitioning,"Field initialization yielded to test a newer notice")
	game.notify("Newer critical storage warning")
	for i in 300:
		if not game.transitioning:break
		await process_frame
	check(not game.transitioning and game.toast.text=="Newer critical storage warning","Finishing travel never clears a newer unrelated notice")
	await game.change_location("metro")
	for id in ["cooler_tag","survey_log"]:check(game.wetland.collect(id),"Valid field source "+id)
	check(game.wetland.compare() and game.wetland.conclude(),"Valid completed field fixture")
	game.wetland.completed=true
	# The title's neutral backdrop may still own Metro before Start mounts the
	# saved apartment. The name is derived from the valid saved location.
	game.wetland.location="apartment"
	for id in ["callback","trace_review","voicemail","quinn_account"]:check(game.story.collect(id),"Valid earlier source "+id)
	check(game.story.compare() and game.story.review(true),"Valid preparation checkpoint expects physical personal notes")
	title(game,"DEXTER'S APARTMENT / THE SECOND SIGNATURE","Continue case")
	game.start_case()
	for i in range(300):
		if not game.transitioning:break
		await process_frame
	for i in range(4):await physics_frame
	check(game.location=="apartment" and is_equal_approx(game.player.global_position.x,-5.5) and is_equal_approx(game.player.global_position.z,5.4),"Normal Apartment checkpoint keeps its authored safe arrival")
	check(game.player.focus_hit().get("id","")=="home_notes","Where notes are the active task, initial safe view aims at the real reachable upright notes holder")
	var before_notes:=records(game)
	var before_notes_disk:=disk_records()
	await physical_key(KEY_E)
	check(game.active_dialog=="APARTMENT / THE LINE" and game.visible_choices.has("Prepare a witnessed interview with Lundy"),"Actual initial E opens personal notes without walking through furniture")
	check(records(game)==before_notes and disk_records()==before_notes_disk,"Opening notes from the safe view does not choose or grant a record")
	game.close_panel()
	check(game.story.prepare("witnessed") and game.story.advance() and game.story.advance() and game.story.decide("record") and game.story.react("batista") and game.story.react("rita") and game.story.finish(),"Valid completed chapter-three record")
	seed_finale(game,"official")
	check(game.finale.submit_official(),"Earned testimony state")
	title(game,"THE LAST LEDGER / COURTROOM TESTIMONY","Continue The Last Ledger")
	check(game.finale.testify_official(),"Earned court outcome state")
	title(game,"THE LAST LEDGER / COURTROOM OUTCOME","Continue The Last Ledger")
	seed_finale(game,"dark")
	check(game.finale.set_cinematic("fade"),"Earned harbor arrival state")
	title(game,"THE LAST LEDGER / HARBOR ARRIVAL","Continue The Last Ledger")
	check(game.finale.board_boat(),"Earned aboard state")
	title(game,"THE LAST LEDGER / HARBOR - ABOARD THE BOAT","Continue The Last Ledger")
	check(game.finale.reflect("accept"),"Earned reflection aftermath state")
	title(game,"THE LAST LEDGER / HARBOR AFTERMATH","Continue The Last Ledger")
	game.checkpoint_read_failures.append("finale (unreadable)")
	game.show_main_menu()
	check(game.visible_body.begins_with("INVESTIGATION CHECKPOINT UNAVAILABLE") and not ("HARBOR AFTERMATH" in game.visible_body),"Unverified records never disclose a checkpoint-specific location")
	game.audio.cancel_voice();game.queue_free()
	await process_frame
	await process_frame
	await create_timer(.1).timeout
	print("V9 REVIEW PRESENTATION: ",failures," failures")
	quit(1 if failures else 0)
