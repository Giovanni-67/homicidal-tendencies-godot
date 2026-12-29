extends SceneTree
const Arc = preload("res://scripts/after_hours_state.gd")
var failures := 0
func _initialize() -> void: call_deferred("verify")
func check(ok: bool, detail: String) -> void:
	if not ok: failures+=1; push_error(detail)
func choose(game: Node,label: String) -> void:
	for b in game.modal.find_children("*","Button",true,false):
		if b.text==label: b.pressed.emit(); return
	check(false,"Missing exercise choice "+label)
func physical_tab(back:bool=false) -> void:
	var key:=InputEventKey.new();key.physical_keycode=KEY_TAB;key.keycode=KEY_TAB;key.shift_pressed=back;key.pressed=true
	Input.parse_input_event(key);Input.flush_buffered_events();await process_frame
	var release:=key.duplicate() as InputEventKey;release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events();await process_frame
func click_visible(game:Node,label:String) -> void:
	for i in range(5):await process_frame
	var target:Button
	for button:Button in game.modal.find_children("*","Button",true,false):
		if button.text==label:target=button;break
	if not is_instance_valid(target):
		check(false,"Missing actual pointer target "+label);return
	var footer:=game.modal.find_child("DialogueReaderActions",true,false) as Control
	var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	var bounds:=target.get_global_rect()
	check(is_instance_valid(footer) and footer.is_ancestor_of(target) and footer.get_global_rect().grow(1).encloses(bounds),"Actual primary action is visible in pinned dialogue footer: "+label)
	check(bounds.end.y<=root.get_visible_rect().size.y+1 and reader.get_global_rect().end.y<=footer.get_global_rect().position.y+1,"Readable scroll and pointer action remain within viewport")
	var p:=bounds.get_center()
	var motion:=InputEventMouseMotion.new();motion.position=p;motion.global_position=p
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.global_position=p;event.pressed=down
		root.push_input(event,true);await process_frame

func solve(s: RefCounted) -> void:
	for id in s.CLUES:
		if s.interruption(): check(s.move("listen"),"Acknowledge interruption")
		if id not in s.clues: check(s.move(id),"Collect independent observation")
	if s.interruption(): check(s.move("listen"),"Acknowledge interruption before conclusion")
func files() -> Dictionary:
	var snapshot := {}
	for name in ["case","wetland","story","social","relationships","forensics","finale","calibration","someone-knows"]:
		var path: String = "user://"+name+".json"
		snapshot[path]=FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	return snapshot
func review_entry_fixture(game: Node) -> void:
	var prior_wetland=game.wetland
	var prior_knows=game.knows
	var prior_hours=game.after_hours
	var prior_pose: Transform3D=game.player.global_transform
	var prior_pivot: Transform3D=game.player.pivot.transform
	var prior_camera: Transform3D=game.player.camera.transform
	var prior_yaw: float=game.player.yaw
	var prior_pitch: float=game.player.pitch
	game.wetland=load("res://scripts/wetland_state.gd").new()
	for id in ["field_lead","screening","cooler_tag","survey_log"]:game.wetland.collect(id)
	check(game.wetland.compare() and game.wetland.conclude(),"Valid field follow-up for explicit entry fixture")
	game.wetland.completed=true
	check(game.private_review_entry().is_empty(),"Ordinary native game has no private selector marker")
	for entry in ["someone-knows","after-hours-open","after-hours-boundary"]:
		game.knows=load("res://scripts/someone_knows.gd").new()
		game.after_hours=Arc.new()
		if entry!="someone-knows":
			check(game.knows.first_answer("open" if entry=="after-hours-open" else "boundary") and game.knows.mark_note("chair" if entry=="after-hours-open" else "call") and game.knows.meet_again(),"After Hours review prerequisite is earned, not unlocked")
			var seed:int=1 if entry=="after-hours-open" else 2
			check(game.after_hours.start(seed) and game.after_hours.move("volunteer") and game.after_hours.move("coordinator"),"Earned review observations")
			if seed==2:check(game.after_hours.move("extra"),"Third earned move on after-shift checkpoint")
			check(game.after_hours.interruption(),"Actual earned interruption fixture")
			game.knows.dirty=false;game.after_hours.dirty=false
		check(game.review_entry_matches(entry) and not game.review_entry_matches("unknown"),"Only matching unlocked review fixture is allowed")
		for other in ["someone-knows","after-hours-open","after-hours-boundary"]:
			if other!=entry:check(not game.review_entry_matches(other),"Wrong branch cannot request review placement: "+other)
		var before=files()
		var before_case=game.state.evidence.duplicate()
		var before_knows=game.knows.record().duplicate(true)
		var before_hours=game.after_hours.record().duplicate(true)
		game.review_entry_pending=entry
		game.review_entry_active=""
		game.show_main_menu()
		check(game.review_entry_label(entry) in game.visible_body,"Title identifies selected review branch")
		game.start_case()
		await physics_frame
		await physics_frame
		var target: Node3D=game.routines.actor_for("debra")
		var hit: Dictionary=game.player.focus_hit()
		check(game.review_entry_pending.is_empty() and game.review_entry_active==entry and game.player.active,"Valid request consumed once without opening dialogue")
		check(game.player.global_position.distance_to(target.global_position)<3 and hit.get("id","")=="debra","Real actor interaction ray and physical reach at review spawn: "+entry)
		check(game.review_entry_label(entry).to_upper() in game.mission_status() and "Main case:" in game.mission_status(),"Compact branch HUD preserves case access: "+entry)
		var prior_help:bool=game.settings.hud_movement_help
		game.settings.hud_movement_help=true
		check(game.keyboard_controls_hint() in game.review_hud(),"Review HUD shows current movement help when enabled: "+entry)
		game.settings.hud_movement_help=false
		check(game.keyboard_controls_hint() not in game.review_hud() and "Main case:" in game.review_hud() and game.review_entry_label(entry).to_upper() in game.review_hud(),"Review HUD keeps branch and main access without full movement boilerplate: "+entry)
		game.settings.hud_movement_help=prior_help
		check(files()==before and game.state.evidence==before_case and game.knows.record()==before_knows and game.after_hours.record()==before_hours,"Placement and guidance do not write or grant any record")
		print("Review entry ",entry," / spawn ",game.player.global_position," / distance ",game.player.global_position.distance_to(target.global_position)," / physical hit ",hit.get("id",""))
		game.show_notebook()
		if entry=="someone-knows":
			check(game.active_dialog=="SOMEONE KNOWS / NOTEBOOK" and "Speak to Debra" in game.visible_body and not "Arrangement recorded" in game.visible_body,"Fresh optional notebook never spoils a later arrangement")
		else:
			check(game.active_dialog=="A CASE AFTER HOURS / NOTEBOOK" and "OBSERVATIONS RECORDED / 2 OF 3" in game.visible_body and "FIRST WITNESS" in game.visible_body and "EVENT COORDINATOR" in game.visible_body and not "DISPLAY RECONSTRUCTION" in game.visible_body,"Current optional notebook shows only earned observations")
			check("No story records" not in game.visible_body and "Debra has arrived" in game.visible_body and "%d move"%game.after_hours.moves.size() in game.visible_body,"Optional notebook explains pending response and exact resumed move count")
			choose(game,"Case index")
			check("A Case After Hours (optional)" in game.visible_choices and "The Second Signature" in game.visible_choices,"Optional exercise and main story remain separately accessible")
			choose(game,"Back to notebook")
		game.close_panel()
		var old_scale:float=game.settings.text_scale
		game.settings.text_scale=1.5
		game.interact(str(hit.get("id","")))
		if entry=="someone-knows":
			check(not "A Case After Hours / reconstruction" in game.visible_choices,"Fresh Someone Knows does not expose the later exercise")
			await click_visible(game,"Someone Knows / speak privately")
			check(game.active_dialog=="SOMEONE KNOWS / THE SECOND CUP","First conversation remains actual uncompleted arc")
		else:
			check(("Friday lunch" if entry=="after-hours-open" else "call we agreed on") in game.visible_body and not "seal Q442" in game.visible_body,"Resumed conversation begins with distinct branch-specific greeting")
			for i in range(4):await process_frame
			await physical_tab()
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text==game.visible_choices[1],"Old-case secondary action remains reachable after pinned primary")
			await physical_tab(true)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text==game.visible_choices[0],"Reverse Tab returns to the same visible primary")
			await click_visible(game,"A Case After Hours / reconstruction")
			check(game.active_dialog=="A CASE AFTER HOURS / DEBRA ARRIVES" and ("Review checkpoint: Friday lunch" if entry=="after-hours-open" else "Review checkpoint: After-shift call") in game.visible_body,"Earned distinct interruption reachable through actual click")
			check("already-started review checkpoint" in game.visible_body and "%d move"%game.after_hours.moves.size() in game.visible_body and ("We said Friday" if entry=="after-hours-open" else "kept the phone close") in game.visible_body,"Interruption explains actual used moves and arrangement")
			for i in range(4):await process_frame
			var chosen:=root.gui_get_focus_owner()
			check(chosen==game.modal_reader_scroll(game.modal),"Consequential interruption opens in neutral transcript focus")
			await physical_tab()
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Acknowledge her and invite her to review","First Tab explicitly selects primary response")
			await physical_tab()
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Dismiss her concern","Second Tab preserves original optional choice order")
		game.settings.text_scale=old_scale
		check(files()==before and game.after_hours.record()==before_hours,"Reading the checkpoint cannot advance it")
		game.close_panel(false)
		game.player.global_position=Vector3(-8.5,.1,5.5)
		game.show_main_menu();game.start_case()
		check(game.player.global_position.x<0,"Continuing the same session never teleports player again")
	game.close_panel(false)
	# The clearly separate Fresh entry must require the same already earned
	# completed relationship, but never reset an existing exercise.
	game.knows=load("res://scripts/someone_knows.gd").new()
	game.after_hours=Arc.new()
	check(not game.review_entry_matches("after-hours-fresh"),"Fresh exercise entry cannot unlock an unfinished relationship")
	check(game.knows.first_answer("open") and game.knows.mark_note("call") and game.knows.meet_again(),"Fresh exercise uses genuine earned relationship prerequisite")
	game.knows.dirty=false
	check(game.review_entry_matches("after-hours-fresh") and not game.review_entry_matches("after-hours-open") and not game.review_entry_matches("after-hours-boundary"),"Only the actually unstarted Fresh entry matches")
	var before_fresh=files()
	var before_exercise:Dictionary=game.after_hours.record().duplicate(true)
	var fresh_bytes=FileAccess.get_file_as_bytes("user://after-hours.json") if FileAccess.file_exists("user://after-hours.json") else PackedByteArray()
	game.review_entry_active=""
	game.review_entry_pending="after-hours-fresh"
	game.show_main_menu()
	check("Fresh reconstruction" in game.visible_body,"Title visibly identifies fresh exercise checkpoint")
	game.start_case()
	check(game.review_entry_active=="after-hours-fresh" and not game.after_hours.started() and game.after_hours.moves.is_empty(),"Fresh checkpoint enters before Begin with zero moves and no progression")
	check("FRESH RECONSTRUCTION" in game.review_hud() and "briefing" in game.review_hud(),"Fresh HUD names the genuine briefing, not a resumed interruption")
	check(game.player.focus_hit().get("id","")=="debra","Fresh review uses verified physical Debra placement")
	game.show_notebook()
	check(game.active_dialog=="A CASE AFTER HOURS / NOTEBOOK" and "OBSERVATIONS RECORDED / 0 OF 3" in game.visible_body and not ("FIRST WITNESS" in game.visible_body),"Fresh notebook shows no unearned observations")
	game.close_panel()
	game.interact("debra")
	check(game.visible_choices.has("A Case After Hours / reconstruction"),"Physical Debra offers the now-available fresh exercise")
	await click_visible(game,"A Case After Hours / reconstruction")
	check(game.active_dialog=="A CASE AFTER HOURS / LATE SHIFT" and game.visible_choices.has("Begin reconstruction") and not game.after_hours.started() and not ("Resumed" in game.visible_body),"Fresh checkpoint opens full briefing before Begin, not a mid-exercise interruption")
	check(files()==before_fresh and game.after_hours.record()==before_exercise and (FileAccess.get_file_as_bytes("user://after-hours.json") if FileAccess.file_exists("user://after-hours.json") else PackedByteArray())==fresh_bytes,"Fresh review start and inspection never reset or write any owner record")
	game.close_panel(false)
	check(game.after_hours.start(1) and not game.review_entry_matches("after-hours-fresh"),"A started exercise cannot pass the Fresh fixture guard or silently reset")
	game.review_entry_active="";game.review_entry_pending=""
	game.wetland=prior_wetland;game.knows=prior_knows;game.after_hours=prior_hours
	game.player.global_transform=prior_pose;game.player.pivot.transform=prior_pivot;game.player.camera.transform=prior_camera
	game.player.yaw=prior_yaw;game.player.pitch=prior_pitch;game.player.camera.force_update_transform()

func warning_visibility_fixture(game:Node) -> void:
	var original_knows=game.knows
	var original_hours=game.after_hours
	var original_scale:float=game.settings.text_scale
	game.settings.text_scale=1.5
	game.knows=preload("res://scripts/someone_knows.gd").new()
	check(game.knows.first_answer("open") and game.knows.mark_note("chair") and game.knows.meet_again(),"Warning test has legal prior relationship")
	game.knows.dirty=false
	game.after_hours=Arc.new()
	check(game.after_hours.start(0) and game.after_hours.move("volunteer") and game.after_hours.move("listen"),"Warning test has legal independent progress")
	var before:=files()
	check(not game.after_hours.save_to("user://missing-warning-dir/") and game.after_hours.dirty,"Actual native optional write fails without touching prior case files")
	game.after_hours_flow.open()
	for i in range(5):await process_frame
	var warning:=game.modal.find_child("DialogueSaveWarning",true,false) as Label
	check(game.visible_body.begins_with("SESSION ONLY") and game.visible_choices[0]=="Retry saving the exercise","Unsaved exercise warning and retry take priority over further actions")
	check(is_instance_valid(warning) and warning.visible and warning.text.begins_with("SESSION ONLY"),"Persistent visible save warning is separate from scrollable body")
	if is_instance_valid(warning):
		var footer:=game.modal.find_child("DialogueReaderActions",true,false) as Control
		check(footer.get_global_rect().grow(1).encloses(warning.get_global_rect()) and warning.get_global_rect().end.y<=root.get_visible_rect().size.y,"150 percent warning is actually fitted on screen")
		await click_visible(game,"Retry saving the exercise")
		check(not game.after_hours.dirty and "Retry saving the exercise" not in game.visible_choices,"Actual retry saves only this exercise and clears alert")
		check(game.modal.find_child("DialogueSaveWarning",true,false)==null and files()==before,"Successful retry removes warning without changing prior files")
	game.close_panel(false)
	game.knows=preload("res://scripts/someone_knows.gd").new()
	check(game.knows.first_answer("boundary") and not game.knows.save_to("user://missing-warning-dir/") and game.knows.dirty,"Independent conversation write fails safely")
	before=files();before.erase("user://someone-knows.json")
	game.knows_flow.talk()
	for i in range(5):await process_frame
	warning=game.modal.find_child("DialogueSaveWarning",true,false) as Label
	check(game.visible_body.begins_with("SESSION ONLY") and game.visible_choices[0]=="Retry saving this conversation" and is_instance_valid(warning),"Personal arc uses the same genuinely visible persistent warning and retry")
	if is_instance_valid(warning):
		await click_visible(game,"Retry saving this conversation")
		var later:=files();later.erase("user://someone-knows.json")
		check(not game.knows.dirty and later==before and game.modal.find_child("DialogueSaveWarning",true,false)==null,"Actual personal retry saves only that record and removes warning")
	game.close_panel(false)
	game.knows=original_knows;game.after_hours=original_hours;game.settings.text_scale=original_scale

func physical_practice_key(code:Key) -> void:
	var key:=InputEventKey.new();key.keycode=code;key.physical_keycode=code;key.pressed=true
	Input.parse_input_event(key);Input.flush_buffered_events();await process_frame
	var release:=key.duplicate() as InputEventKey;release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events();await process_frame

func saved_practice_notebook(game:Node) -> void:
	await physical_practice_key(game.settings.bindings.notebook)
	check(game.active_dialog=="A CASE AFTER HOURS / NOTEBOOK" and "MOVES REMAINING: 5 / 7" in game.visible_body and "2 moves used; 5 left" in game.visible_body and "OBSERVATIONS RECORDED / 2 OF 3" in game.visible_body and not "PRACTICE ONLY" in game.visible_body,"Actual notebook after practice exit shows only the saved attempt's meter, moves and clues")
	game.close_panel()

func practice_fixture(game:Node) -> void:
	var old_knows=game.knows
	var old_hours=game.after_hours
	game.knows=preload("res://scripts/someone_knows.gd").new()
	check(game.knows.first_answer("open") and game.knows.mark_note("chair") and game.knows.meet_again(),"Valid prior relationship before practice")
	game.after_hours=Arc.new()
	check(game.after_hours.start(1) and game.after_hours.move("volunteer") and game.after_hours.move("coordinator") and game.after_hours.interruption() and game.after_hours.save_to(),"Persist the genuine legal two-move interruption fixture")
	var original: Dictionary=game.after_hours.record().duplicate(true)
	var prior:=files()
	var optional_bytes:=FileAccess.get_file_as_bytes("user://after-hours.json")
	game.talk("debra")
	var practice_action:="Practice After Hours from beginning (not saved)"
	check(practice_action in game.visible_choices,"A saved attempt offers a fresh temporary practice from Debra")
	if practice_action in game.visible_choices:
		choose(game,practice_action)
		check(game.active_dialog=="A CASE AFTER HOURS / LATE SHIFT" and "PRACTICE ONLY" in game.visible_body and "Begin reconstruction" in game.visible_choices,"Fresh practice offers actual zero-move briefing, explicitly not saved")
		choose(game,"Begin reconstruction")
		check("MOVES REMAINING: 7 / 7" in game.visible_body and "OBSERVATIONS (0/3)" in game.visible_body,"Practice begins its own genuine seven-move attempt")
		choose(game,"Interview the first witness")
		if "Acknowledge her and invite her to review" not in game.visible_choices:
			for i in range(2):
				if "Acknowledge her and invite her to review" in game.visible_choices:break
				choose(game,"Review an unrelated unveiling program")
				if "Return to reconstruction" in game.visible_choices:choose(game,"Return to reconstruction")
		check(game.visible_choices.has("Dismiss her concern"),"Practice uses the same real interruption rule")
		# Dismiss would be a legal mutating move in BOTH interruption states;
		# keeping this real old practice callback tests the attempt guard,
		# not an accidental rejection from an already-recorded observation.
		var stale:Callable
		for b in game.modal.find_children("*","Button",true,false):
			if b.text=="Dismiss her concern":
				stale=b.pressed.get_connections()[0].callable;break
		check(stale.is_valid(),"Actual mutating practice callback exists before leaving")
		choose(game,"Dismiss her concern")
		check("PRACTICE ONLY" in game.visible_body and "Retry from exercise checkpoint" in game.visible_choices,"Practice failure allows practice-only retry")
		choose(game,"Retry from exercise checkpoint")
		check("MOVES REMAINING: 7 / 7" in game.visible_body and "OBSERVATIONS (0/3)" in game.visible_body,"Practice retry resets only the practice attempt")
		for label in ["Interview the first witness","Ask the event coordinator","Inspect the reconstructed mural scene"]:
			if "Acknowledge her and invite her to review" in game.visible_choices:choose(game,"Acknowledge her and invite her to review")
			choose(game,label)
		if "Acknowledge her and invite her to review" in game.visible_choices:choose(game,"Acknowledge her and invite her to review")
		choose(game,"Submit a reconstructed outcome")
		choose(game,"The evidence contradicts the identification; request a correction")
		check("Practice complete" in game.visible_body and not game.after_hours.result=="complete","Completing practice cannot complete the durable exercise")
		choose(game,"Return to saved attempt")
		check(game.active_dialog=="A CASE AFTER HOURS / DEBRA ARRIVES" and "2 moves used; 5 left" in game.visible_body and not "PRACTICE ONLY" in game.visible_body,"Explicit exit restores precisely the interrupted saved attempt")
		if stale.is_valid():stale.call()
		check(game.after_hours.record()==original and FileAccess.get_file_as_bytes("user://after-hours.json")==optional_bytes and files()==prior,"Practice, retry, exit and any stale practice callback cannot change saved case or exercise")
		var reloaded=Arc.new()
		check(reloaded.load_from() and reloaded.record()==original,"Durable exercise reload still restores the exact two-move interruption")
		game.close_panel()
		game.talk("debra");choose(game,practice_action);choose(game,"Begin reconstruction")
		check("MOVES REMAINING: 7 / 7" in game.visible_body and is_instance_valid(game.after_hours_flow.practice),"Internal practice panel switch keeps the temporary attempt active")
		choose(game,"Leave exercise")
		check(not is_instance_valid(game.after_hours_flow.practice),"Explicit Leave discards practice immediately")
		await saved_practice_notebook(game)
		game.talk("debra");choose(game,practice_action);choose(game,"Begin reconstruction")
		await physical_practice_key(KEY_ESCAPE)
		check(game.active_dialog=="PAUSED" and not is_instance_valid(game.after_hours_flow.practice),"Physical Escape exits practice into Pause without keeping temporary state")
		choose(game,"Resume")
		await saved_practice_notebook(game)
		game.talk("debra");choose(game,"A Case After Hours / reconstruction")
		check(game.active_dialog=="A CASE AFTER HOURS / DEBRA ARRIVES" and not "PRACTICE ONLY" in game.visible_body and game.after_hours.record()==original and FileAccess.get_file_as_bytes("user://after-hours.json")==optional_bytes and files()==prior,"Leave, Escape, notebooks and reopening preserve the exact original bytes")
		game.close_panel(false)
	game.knows=old_knows;game.after_hours=old_hours

# Source fixture: V19 private stage after-hours-open.json, genuinely earned
# in the prior physical browser playthrough. Retain the exact raw strings.
func click_title_choice(game:Node,label:String) -> void:
	for i in range(5):await process_frame
	var target:Button
	for candidate:Button in game.modal.find_children("*","Button",true,false):
		if candidate.text==label:target=candidate;break
	if not is_instance_valid(target):check(false,"Missing actual title button "+label);return
	var rect:=target.get_global_rect()
	var visible:=root.get_visible_rect().grow(1).encloses(rect)
	check(visible,"Actual title shortcut visible in viewport: "+label)
	if not visible:return
	var point:=rect.get_center()
	var move:=InputEventMouseMotion.new();move.position=point;move.global_position=point;root.push_input(move,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=point;event.global_position=point;event.pressed=down
		root.push_input(event,true);await process_frame

func title_focus_is(label:String)->bool:
	return root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text==label

func check_home_title_layout(game:Node,labels:Array) -> bool:
	var prior_size:=root.content_scale_size
	var prior_scale:float=game.settings.text_scale
	var all_visible:=true
	for dimensions:Vector2i in [Vector2i(1440,900),Vector2i(600,900)]:
		root.content_scale_size=dimensions
		await process_frame
		for scale:float in [1.0,1.5]:
			game.settings.text_scale=scale;game.show_main_menu()
			for i in range(5):await process_frame
			var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
			var footer:=game.modal.find_child("TitleReaderActions",true,false) as VBoxContainer
			var view:=root.get_visible_rect().grow(1)
			var label_suffix:=" at "+str(dimensions)+" / "+str(scale)
			var fitted:=is_instance_valid(footer) and view.encloses(game.modal.get_global_rect()) and view.encloses(footer.get_global_rect()) and reader.get_global_rect().end.y<=footer.get_global_rect().position.y+1
			check(fitted,"Same-profile title scroller/footer fit actual canvas"+label_suffix)
			var first_body_at_heading:=reader.scroll_vertical==0
			check(first_body_at_heading and title_focus_is(labels[0]),"Heading starts at zero and ordinary primary owns the initial focus"+label_suffix)
			var pins_ok:=fitted and first_body_at_heading
			for label in labels+["How to investigate"]:
				var target:Button
				for candidate:Button in game.modal.find_children("*","Button",true,false):
					if candidate.text==label:target=candidate;break
				var visible:=is_instance_valid(target) and is_instance_valid(footer) and footer.is_ancestor_of(target) and footer.get_global_rect().grow(1).encloses(target.get_global_rect()) and view.encloses(target.get_global_rect())
				check(visible,"Pinned actual action fully visible: "+label+label_suffix)
				if is_instance_valid(target):print("Title action ",label,label_suffix," / ",target.get_global_rect()," / footer ",footer.get_global_rect() if is_instance_valid(footer) else Rect2())
				pins_ok=pins_ok and visible
			all_visible=all_visible and pins_ok
			# Do not activate or click a demonstrably clipped baseline control.
			if pins_ok:
				await physical_tab(true)
				check(title_focus_is("How to investigate"),"Reverse Tab from ordinary primary reaches existing help")
				await physical_tab()
				check(title_focus_is(labels[0]),"Forward Tab returns to primary")
				for i in range(1,labels.size()):
					await physical_tab()
					check(title_focus_is(labels[i]),"Physical Tab follows original title action order: "+str(labels[i]))
				await physical_tab()
				check(title_focus_is("Settings and controls"),"Primary pinned actions lead to remaining scrolled title choices")
				await physical_tab(true)
				check(title_focus_is(labels[-1]),"Reverse Tab returns from scrolled title settings to last pinned action")
				await physical_practice_key(KEY_HOME)
				check(reader.scroll_vertical==0,"Physical Home restores complete title heading")
	root.content_scale_size=prior_size;game.settings.text_scale=prior_scale
	game.show_main_menu()
	return all_visible

func same_profile_home_fixture(game:Node) -> void:
	# Synthetic legacy-compatible test records generated through game rules.
	# No captured playtest checkpoint is distributed with the public source.
	var prefix:="user://after-hours-home-synthetic/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(prefix))
	var case=load("res://scripts/case_state.gd").new()
	for id in ["file","sample","lab","transfer","debra"]:case.collect(id)
	check(case.compare("identifiers") and case.compare("custody") and case.advance("deduce_transfer") and case.advance("report"),"Synthetic valid completed case")
	var field=load("res://scripts/wetland_state.gd").new()
	for id in ["field_lead","screening","cooler_tag","survey_log"]:field.collect(id)
	check(field.compare() and field.conclude(),"Synthetic valid field follow-up")
	field.completed=true
	var knows=load("res://scripts/someone_knows.gd").new()
	check(knows.first_answer("open") and knows.mark_note("chair") and knows.meet_again(),"Synthetic completed relationship")
	var hours=Arc.new()
	check(hours.start(1) and hours.move("volunteer") and hours.move("coordinator") and hours.interruption(),"Synthetic two-move interruption")
	check(case.save_to(prefix+"case.json") and field.save_to(prefix+"wetland.json") and knows.save_to(prefix) and hours.save_to(prefix),"Persist synthetic legacy-compatible records")
	var social=load("res://scripts/social_state.gd").new()
	var relationships=load("res://scripts/relationship_state.gd").new()
	check(social.save_to(prefix+"social.json") and relationships.save_to(prefix+"relationships.json"),"Persist synthetic independent records")
	var from_fixture:Dictionary=hours.record().duplicate(true)
	var snapshot:Dictionary={}
	for name in ["case","wetland","social","relationships","someone-knows","after-hours"]:
		var filename:String=prefix+name+".json"
		snapshot[filename]=FileAccess.get_file_as_bytes(filename)
	var user_before:=files()
	var optional_before:=FileAccess.get_file_as_bytes("user://after-hours.json")
	check(game.load_checkpoint_records(prefix) and game.after_hours.moves.size()==2 and game.after_hours.remaining()==5 and game.after_hours.interruption(),"Synthetic two-move saved interruption reloads")
	game.player.position=Vector3(-8.5,.1,5.5);game.player.velocity=Vector3.ZERO
	game.show_main_menu()
	var fresh_label:="Fresh Practice - After Hours (not saved)"
	var resume_label:="Resume saved After Hours (2 used, 5 left)"
	check(not fresh_label in game.visible_choices and not resume_label in game.visible_choices,"Ordinary unmarked title never offers private review shortcuts")
	# The native host cannot receive a web iframe query. Simulate only the
	# accepted dedicated-shell marker at the same post-validation boundary.
	if game.has_method("configure_private_review_entry"):game.configure_private_review_entry("after-hours-home")
	else:game.review_entry_pending="after-hours-home"
	game.show_main_menu()
	check(game.visible_choices[0]=="Continue case" and fresh_label in game.visible_choices and resume_label in game.visible_choices and "2/7 moves used" in game.visible_body,"Saved review title visibly separates Fresh Practice and Resume, with actual saved count")
	if fresh_label not in game.visible_choices or resume_label not in game.visible_choices:return
	var old_size:=root.content_scale_size
	var old_scale:float=game.settings.text_scale
	var pins_ok:=await check_home_title_layout(game,["Continue case",fresh_label,resume_label])
	if not pins_ok:return
	root.content_scale_size=Vector2i(1440,900);game.settings.text_scale=1.5
	game.show_main_menu()
	for i in range(5):await process_frame
	await physical_tab(true)
	await physical_practice_key(KEY_ENTER)
	check(game.active_dialog=="HOW TO INVESTIGATE","Actual pinned Help remains accessible by keyboard")
	await physical_practice_key(KEY_ESCAPE)
	check(game.active_dialog=="HOMICIDAL TENDENCIES","Escape returns from Help to the marked title")
	var ordinary_pose:Vector3=game.player.position
	await click_title_choice(game,"Continue case")
	check(game.playing and game.player.position.distance_to(ordinary_pose)<.2 and not is_instance_valid(game.modal),"Ordinary Continue remains ordinary, without a review teleport or automatic exercise")
	game.show_main_menu()
	check(fresh_label in game.visible_choices and resume_label in game.visible_choices,"Same mounted Home retains explicit safe shortcuts")
	await click_title_choice(game,fresh_label)
	check(game.active_dialog=="A CASE AFTER HOURS / LATE SHIFT" and "PRACTICE ONLY" in game.visible_body and game.after_hours.moves.size()==2,"Direct fresh practice starts at briefing while existing two-move save remains intact")
	choose(game,"Begin reconstruction")
	check("MOVES REMAINING: 7 / 7" in game.visible_body and "OBSERVATIONS (0/3)" in game.visible_body,"Same-profile fresh practice uses actual zero-move reconstruction")
	choose(game,"Leave exercise")
	root.content_scale_size=Vector2i(600,900);await process_frame
	game.show_main_menu()
	for i in range(5):await process_frame
	await physical_tab();await physical_tab()
	check(title_focus_is(resume_label),"Actual narrow 150% Resume is selectable by two ordinary Tabs")
	await physical_practice_key(KEY_ENTER)
	check(game.active_dialog=="A CASE AFTER HOURS / DEBRA ARRIVES" and "2 moves used; 5 left" in game.visible_body and not "PRACTICE ONLY" in game.visible_body,"Direct Resume opens exactly the original saved interruption")
	var now:=files()
	for filename in user_before:
		check(now[filename]==user_before[filename],"Independent save file unchanged: "+filename)
	check(FileAccess.get_file_as_bytes("user://after-hours.json")==optional_before,"Independent optional save unchanged")
	for filename in snapshot:check(FileAccess.get_file_as_bytes(filename)==snapshot[filename],"Synthetic fixture file unchanged: "+filename)
	var exact_attempt:Dictionary=game.after_hours.record()
	check(exact_attempt.moves==from_fixture.moves and exact_attempt.seed==int(from_fixture.seed) and exact_attempt.retries==int(from_fixture.retries) and exact_attempt.version==int(from_fixture.version),"Synthetic in-memory two-move record remains unchanged")
	print("Same-profile synthetic fixture: ",exact_attempt," / original: ",from_fixture)
	game.close_panel()
	game.after_hours=Arc.new();game.show_main_menu()
	var begin_label:="Begin fresh After Hours (0/7 used)"
	check(begin_label in game.visible_choices and not fresh_label in game.visible_choices,"Already-earned unstarted prerequisite gets a true fresh Begin, not scratch instructions")
	var begin_pins_ok:=await check_home_title_layout(game,["Continue case",begin_label])
	if not begin_pins_ok:
		root.content_scale_size=old_size;game.settings.text_scale=old_scale;return
	await click_title_choice(game,begin_label)
	check(game.active_dialog=="A CASE AFTER HOURS / LATE SHIFT" and not game.after_hours.started() and not "PRACTICE ONLY" in game.visible_body,"Opening fresh ordinary briefing does not save or begin automatically")
	game.close_panel()
	game.knows=load("res://scripts/someone_knows.gd").new();game.show_main_menu()
	check(not begin_label in game.visible_choices and not fresh_label in game.visible_choices,"Accepted marker cannot bypass the genuine relationship prerequisite")
	root.content_scale_size=old_size;game.settings.text_scale=old_scale

func verify() -> void:
	if OS.get_environment("DEXTER_VERIFY_USER_DATA_ROOT").is_empty(): push_error("Isolated test root required");quit(1);return
	# Emit the real production expression to the offline VM acceptance probe.
	# Native cannot execute JavaScriptBridge itself; browser QA repeats the
	# actual write/readback using real localStorage, never fixture state mutation.
	var bridge_script:=preload("res://scripts/checkpoint_io.gd").web_write_verified_script(Arc.KEY,"{\"version\":1,\"seed\":0,\"moves\":[\"volunteer\"],\"retries\":0}")
	check("===value?'saved':'failed'" in bridge_script and "localStorage.getItem(key);localStorage.setItem" in bridge_script,"Web storage uses exact readback and explicit string, not ambiguous boolean")
	print("OPTIONAL_WEB_WRITE_SCRIPT ",JSON.stringify(bridge_script))
	var facts:Dictionary=preload("res://scripts/after_hours_flow.gd").FINDINGS
	for value:String in facts.values():check(not ("â" in value or "Ã" in value or "�" in value),"Observation text is valid and free of visible encoding artifacts")
	var prefix := "user://after-hours-unit/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(prefix))
	for seed in range(3):
		var s = Arc.new()
		check(s.load_from(prefix+"missing/") and not s.started(),"Legacy missing sidecar")
		check(not s.move("volunteer") and not s.start(3) and s.start(seed),"Gate invalid start and early move")
		check(not s.move("resolve") and not s.move("listen"),"Cannot submit before evidence or acknowledge a nonexistent encounter")
		for i in range(1,seed+2):
			check(s.approaching()==(i==seed+1),"Fair cue is exactly one beat before seeded encounter")
			check(s.move("extra"),"Spend an exercise move")
		check(s.interruption() and not s.move("volunteer"),"Required response cannot be bypassed")
		check(s.save_to(prefix),"Checkpoint interruption")
		var resumed=Arc.new()
		check(resumed.load_from(prefix) and resumed.interruption() and resumed.record()==s.record(),"Exact interruption survives save/reload")
		check(resumed.move("dismiss") and resumed.result=="confrontation","Dismissal ends the exercise")
		check(not resumed.move("listen") and resumed.save_to(prefix),"Failed checkpoint is durable")
		check(s.load_from(prefix) and s.result=="confrontation" and s.retry(),"Reload failure and retry")
		check(s.seed==seed and s.retries==1 and s.remaining()==7 and s.clues.is_empty(),"Retry preserves seed and resets only attempt")
		solve(s)
		check(s.clues.size()==3 and not s.move("volunteer"),"Duplicate observation cannot consume clock")
		check(s.move("accuse") and s.result=="unsupported" and s.retry(),"Unsupported accusation leads to recovery")
		for i in range(7):
			if s.interruption():check(s.move("listen"),"Respond during deadline test")
			else:check(s.move("extra"),"Spend turns during deadline test")
		check(s.result=="clock" and s.retry(),"Timer ends attempt; retry allowed")
		solve(s)
		check(s.move("resolve") and s.result=="complete" and not s.retry(),"Evidence-supported correction completes permanently")
		check(s.save_to(prefix) and resumed.load_from(prefix) and resumed.record()==s.record(),"Completed exercise persists")
		var original=s.record()
		check(not s.restore({"version":1,"seed":seed,"moves":["resolve"],"retries":0}) and s.record()==original,"Illegal movement history cannot be loaded")
		check(not s.restore({"version":1,"seed":seed,"moves":["extra"],"retries":1.4}),"Reject fractional retry count")
	var save_failure:=Arc.new()
	check(save_failure.start(0) and save_failure.move("volunteer"),"New optional exercise attempt")
	check(not save_failure.save_to(prefix+"not-created/") and save_failure.dirty,"Unconfirmed storage remains session-only")
	check(save_failure.save_to(prefix) and not save_failure.dirty,"Explicit retry writes only optional sidecar and clears warning")
	var corrupt = FileAccess.open(prefix+Arc.FILE,FileAccess.WRITE);corrupt.store_string("{oops");corrupt.close()
	var unreadable=Arc.new()
	check(not unreadable.load_from(prefix) and not unreadable.start(0) and not unreadable.save_to(prefix),"Corrupted sidecar is protected")
	check(FileAccess.get_file_as_string(prefix+Arc.FILE)=="{oops","Corrupt bytes unchanged")
	var game=load("res://scenes/metro.tscn").instantiate();root.add_child(game);await process_frame
	game.set_process(false);game.set_physics_process(false);game.reset_case_records();game.checkpoint_read_failures.clear();game.show_main_menu();game.start_case()
	check(not game.after_hours_flow.available(),"Campaign before Missing Sample cannot access exercise")
	for id in ["file","sample","lab","transfer","debra"]:game.state.collect(id)
	check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer") and game.state.advance("report"),"Legal case fixture")
	check(not game.after_hours_flow.available(),"Prior optional relationship must be complete")
	while not game.routines.ready_for_work:await physics_frame
	await review_entry_fixture(game)
	await warning_visibility_fixture(game)
	await practice_fixture(game)
	for stance in ["open","boundary"]:
		for plan in ["chair","call"]:
			game.knows=preload("res://scripts/someone_knows.gd").new()
			check(game.knows.first_answer(stance) and game.knows.mark_note(plan) and game.knows.meet_again(),"Valid independently completed relationship")
			game.after_hours=Arc.new()
			check(game.write_case_snapshot(),"Save prior records")
			var snapshot:=files()
			game.talk("debra");check(game.visible_choices[0]=="A Case After Hours / reconstruction","Active After Hours is the visible first Debra action, not buried below custody questions");choose(game,"A Case After Hours / reconstruction");choose(game,"Begin reconstruction")
			check(game.after_hours.started() and game.visible_body.contains("MOVES REMAINING: 7 / 7     [=======]"),"In-world conversation enters readable board")
			for id in game.after_hours.CLUES:
				if game.after_hours.interruption():
					check(game.visible_body.contains("We said Friday" if plan=="chair" else "kept the phone close"),"Encounter references prior plan")
					choose(game,"Acknowledge her and invite her to review")
				choose(game,{"volunteer":"Interview the first witness","coordinator":"Ask the event coordinator","display":"Inspect the reconstructed mural scene"}[id])
			if game.after_hours.interruption():choose(game,"Acknowledge her and invite her to review")
			choose(game,"Submit a reconstructed outcome")
			choose(game,"The evidence contradicts the identification; request a correction")
			check(game.after_hours.result=="complete" and files()==snapshot,"All previous case files and relationship remain unchanged")
			game.show_notebook()
			check(game.visible_body.contains("CORRECTION REQUESTED"),"Completed independent review is visible")
			game.close_panel(false)
	check(game.load_checkpoint_records() and game.after_hours.result=="complete","Host reload preserves completed exercise")
	game.confirmed_fresh_records();check(game.write_case_snapshot() and game.load_checkpoint_records() and not game.after_hours.started(),"Explicit fresh campaign resets optional exercise")
	await same_profile_home_fixture(game)
	game.close_panel(false);game.audio.cancel_voice();game.queue_free()
	await process_frame;await process_frame;await create_timer(.15).timeout
	print("AFTER HOURS / %d failures"%failures);quit(1 if failures else 0)
