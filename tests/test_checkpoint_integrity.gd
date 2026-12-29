extends SceneTree
const CaseState = preload("res://scripts/case_state.gd")
const StoryState = preload("res://scripts/story_state.gd")
const ForensicState = preload("res://scripts/forensic_state.gd")
const WetlandState = preload("res://scripts/wetland_state.gd")
const SocialState = preload("res://scripts/social_state.gd")
const Relationships = preload("res://scripts/relationship_state.gd")
const Settings = preload("res://scripts/game_settings.gd")
const FinaleState = preload("res://scripts/finale_state.gd")

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var folder := "user://checkpoint-test-" + str(Time.get_ticks_usec())
	var absolute := ProjectSettings.globalize_path(folder)
	check(DirAccess.make_dir_absolute(absolute) == OK, "Isolated test directory created")
	var case_state := CaseState.new()
	var story := StoryState.new()
	var lab := ForensicState.new()
	var field := WetlandState.new()
	var social := SocialState.new()
	var relationships := Relationships.new()
	var finale := FinaleState.new()
	var cases := [
		[case_state, case_state.collect.bind("file")],
		[story, story.collect.bind("callback")],
		[lab, lab.add.bind("photos")],
		[field, field.collect.bind("field_lead")],
		[social, social.credit_work.bind("file")],
		[relationships, relationships.respond.bind("batista:custody",true)],
		[finale, finale.start.bind(true)]
	]
	for i in range(cases.size()):
		var state = cases[i][0]
		var path := folder + "/record-" + str(i) + ".json"
		var pending := ProjectSettings.globalize_path(path + ".pending")
		check(state.save_to(path), "Initial save " + str(i))
		var before := FileAccess.get_file_as_string(path)
		check(cases[i][1].call(), "Valid progression " + str(i))
		# A directory at the stage path prevents writing, without touching the
		# existing file; that complete checkpoint must survive the failure.
		check(DirAccess.make_dir_absolute(pending) == OK, "Simulated write failure setup")
		check(not state.save_to(path), "Write failure reported " + str(i))
		check(FileAccess.get_file_as_string(path) == before, "Previous save unchanged " + str(i))
		check(DirAccess.remove_absolute(pending) == OK, "Remove simulated blocker")
		check(state.save_to(path), "Replacement save succeeds " + str(i))
		var after := FileAccess.get_file_as_string(path)
		check(after != before and not FileAccess.file_exists(path + ".pending"), "Replacement committed without residue " + str(i))
		var restored = state.get_script().new()
		check(restored.load_from(path), "Replacement reloads " + str(i))
		check(restored.save_to(path) and FileAccess.get_file_as_string(path) == after, "Reload preserves exact state " + str(i))
		var invalid: Dictionary = JSON.parse_string(after)
		invalid["version"] = {"broken": true}
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file == null:
			check(false,"Malformed checkpoint setup")
		else:
			file.store_string(JSON.stringify(invalid))
			file.close()
			check(not restored.load_from(path), "Malformed version rejected " + str(i))
			check(restored.save_to(path) and FileAccess.get_file_as_string(path) == after, "Malformed load preserves current progress " + str(i))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	var controls := folder + "/controls.cfg"
	var settings := Settings.new(controls)
	check(settings.rebind("interact",KEY_F),"Custom controls saved")
	var control_before := FileAccess.get_file_as_string(controls)
	var control_pending := ProjectSettings.globalize_path(controls + ".pending")
	check(DirAccess.make_dir_absolute(control_pending) == OK,"Blocked config stage")
	check(not settings.rebind("interact",KEY_G),"Failed keybinding save reported")
	check(settings.bindings.interact == KEY_F and FileAccess.get_file_as_string(controls) == control_before,"Keybinding and previous configuration preserved")
	check(not settings.swap_binding("interact",KEY_W),"Failed two-key swap save reported")
	check(settings.bindings.interact==KEY_F and settings.bindings.forward==KEY_W and FileAccess.get_file_as_string(controls)==control_before,"Failed swap keeps both saved controls intact")
	check(InputMap.action_get_events("interact")[0].physical_keycode==KEY_F and InputMap.action_get_events("forward")[0].physical_keycode==KEY_W,"Failed swap leaves the active physical input map unchanged")
	DirAccess.remove_absolute(control_pending)
	check(not settings.swap_binding("interact",KEY_ESCAPE) and not settings.swap_binding("interact",KEY_G) and not settings.swap_binding("interact",KEY_F),"Swap rejects reserved, unoccupied and identical keys")
	check(settings.swap_binding("interact",KEY_W),"Confirmed occupied key swap saves")
	var swapped := Settings.new(controls)
	check(swapped.bindings.interact==KEY_W and swapped.bindings.forward==KEY_F and swapped._valid(swapped.bindings),"Both swapped controls reload as unique bindings")
	check(InputMap.action_get_events("interact")[0].physical_keycode==KEY_W and InputMap.action_get_events("forward")[0].physical_keycode==KEY_F,"Successful swap updates the active input map")
	check(swapped.swap_binding("interact",KEY_F),"Controls can be swapped back without a spare key")
	var cfg := ConfigFile.new()
	cfg.set_value("settings","hints","invalid")
	cfg.set_value("settings","master_volume",.4)
	check(cfg.save(controls) == OK,"Wrong-type hints fixture")
	var recovered := Settings.new(controls)
	check(recovered.hints_enabled and is_equal_approx(recovered.master_volume,.4) and not recovered.load_warning.is_empty(),"Invalid hint keeps default without losing valid audio settings")
	check(recovered.save() and recovered.load_warning.is_empty(),"Successful save clears obsolete warning")
	# Complete web checkpoint uses the same encoding as controls.cfg. Check
	# full restore and prove partial/wrong-type mirrors leave all fields intact.
	recovered.text_scale = 1.1
	recovered.sensitivity = 1.5
	recovered.hints_enabled = false
	check(recovered.rebind("interact",KEY_F),"Web checkpoint source rebind")
	recovered.dialogue_volume = .35
	check(recovered.get("invert_mouse_y")==false,"Older or absent mouse inversion preference defaults to off")
	check(recovered.low_graphics and not recovered.get("high_graphics_opt_in"),"Older or absent graphics preference starts Low without High opt-in")
	recovered.low_graphics=true
	recovered.set("invert_mouse_y",true)
	check(recovered.save(),"Inverted mouse look saves with other controls")
	check(Settings.new(controls).get("invert_mouse_y")==true,"Inverted mouse preference reloads from native config")
	check(Settings.new(controls).low_graphics,"Low graphics preference reloads from native config")
	var encoded := recovered._config().encode_to_text()
	var mirrored := Settings.new(folder + "/new-controls.cfg")
	check(mirrored._restore_web_config(encoded),"Complete synchronous web config restored")
	check(mirrored.bindings.interact == KEY_F and is_equal_approx(mirrored.text_scale,1.1) and is_equal_approx(mirrored.sensitivity,1.5) and not mirrored.hints_enabled and is_equal_approx(mirrored.master_volume,.4) and is_equal_approx(mirrored.dialogue_volume,.35),"All settings and bindings preserved in web encoding")
	check(mirrored.get("invert_mouse_y")==true,"Inverted mouse preference is part of synchronous web checkpoint")
	var legacy := recovered._config()
	check(mirrored.low_graphics,"Low graphics is part of the synchronous web checkpoint")
	var legacy_graphics := recovered._config()
	legacy_graphics.erase_section_key("settings","low_graphics")
	check(mirrored._restore_web_config(legacy_graphics.encode_to_text()) and mirrored.low_graphics and not mirrored.get("high_graphics_opt_in") and mirrored.invert_mouse_y and mirrored.bindings.interact==KEY_F and is_equal_approx(mirrored.dialogue_volume,.35),"Pre-graphics mirror defaults to Low without losing preferences")
	var invalid_graphics := recovered._config()
	invalid_graphics.set_value("settings","low_graphics","invalid")
	check(mirrored._restore_web_config(encoded) and mirrored.low_graphics,"Restore complete Low graphics checkpoint")
	check(not mirrored._restore_web_config(invalid_graphics.encode_to_text()) and mirrored.low_graphics and mirrored._config().encode_to_text()==encoded,"Malformed graphics cannot override valid browser preferences")
	legacy.erase_section_key("settings","invert_mouse_y")
	legacy.erase_section_key("settings","low_graphics")
	check(mirrored._restore_web_config(legacy.encode_to_text()) and mirrored.get("invert_mouse_y")==false and mirrored.low_graphics and not mirrored.get("high_graphics_opt_in"),"Legacy complete browser settings migrate with Low graphics and ordinary mouse look")
	var malformed_inversion := recovered._config()
	malformed_inversion.set_value("settings","invert_mouse_y","invalid")
	check(mirrored._restore_web_config(encoded),"Restore the valid new complete checkpoint")
	check(not mirrored._restore_web_config(malformed_inversion.encode_to_text()) and mirrored.get("invert_mouse_y")==true,"Invalid new inversion field cannot shadow saved settings")
	var malformed := recovered._config()
	malformed.erase_section_key("settings","text_scale")
	malformed.set_value("settings","master_volume",0.0)
	check(not mirrored._restore_web_config(malformed.encode_to_text()) and mirrored._config().encode_to_text() == encoded,"Partial mirror cannot mutate otherwise valid settings")
	malformed.set_value("settings","text_scale","invalid")
	check(not mirrored._restore_web_config(malformed.encode_to_text()) and mirrored._config().encode_to_text() == encoded,"Wrong-type web data cannot shadow valid settings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(controls))
	verify_fresh_reset(folder)
	verify_guarded_checkpoint_load(folder)
	DirAccess.remove_absolute(absolute)
	print("CHECKPOINT INTEGRITY: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(0 if failures == 0 else 1)

# Exercise the same reset routine invoked by explicit confirmation, without
# touching the running player's save or control files.
func verify_fresh_reset(folder: String) -> void:
	var game = preload("res://scripts/metro.gd").new()
	var controls := folder + "/fresh-controls.cfg"
	var settings := Settings.new(controls)
	settings.text_scale=1.5
	check(settings.rebind("interact",KEY_F),"Fresh-case fixture controls")
	game.settings=settings
	var saved_controls := FileAccess.get_file_as_string(controls)
	game.player=preload("res://scripts/player.gd").new()
	game.add_child(game.player)
	game.player.suspicious_actions=9
	game.observer=preload("res://scripts/doakes_observer.gd").new()
	game.add_child(game.observer)
	game.observer.record=game.social
	game.observer.case_state=game.state
	game.observer.previous_serial=8

	game.state.collect("file")
	game.wetland.collect("field_lead")
	game.story.collect("callback")
	game.forensics.add("photos")
	game.relationships.respond("batista:custody",true)
	game.finale.start(true);game.finale.collect("referral")
	game.social.credit_work("file")
	game.social.observe_action(4)
	game.social.forensic_result("returned")
	game.social.question_pending=true
	game.social.questions_answered=2
	game.social.allegation_noted=true
	game.social.exercise_seen=true
	game.social.exercise_caught=true
	game.social.exercise_completed=true
	game.social.exercise_unobserved=true
	game.social.exercise_catches=2
	game.question_announced=true
	game.social_save_elapsed=2
	game.offer_elapsed=1
	game.forensic_context=true
	game.hint_tier=2

	var before := [game.state,game.wetland,game.story,game.forensics,game.relationships,game.social,game.finale]
	for i in range(before.size()):
		check(before[i].save_to(folder+"/fresh-"+str(i)+".json"),"Pre-restart progressed record "+str(i))
	game.reset_case_records()
	var after := [game.state,game.wetland,game.story,game.forensics,game.relationships,game.social,game.finale]
	for i in range(after.size()):
		var path := folder+"/fresh-"+str(i)+".json"
		var progressed := FileAccess.get_file_as_string(path)
		check(after[i]!=before[i] and after[i].save_to(path),"Replace case progress record "+str(i))
		var reset := FileAccess.get_file_as_string(path)
		check(reset!=progressed,"Fresh record loses old progress "+str(i))
		var fresh = after[i].get_script().new()
		check(fresh.save_to(path) and FileAccess.get_file_as_string(path)==reset,"Fresh record equals defaults "+str(i))
		var loaded = after[i].get_script().new()
		check(loaded.load_from(path) and loaded.save_to(path) and FileAccess.get_file_as_string(path)==reset,"Fresh record round trips "+str(i))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(game.observer.record==game.social and game.observer.case_state==game.state and game.observer.previous_serial==9,"Observer rebound without replaying stale player action")
	check(game.story_flow.state==game.story and game.reactions.record==game.relationships and game.finale_flow.state==game.finale,"Controllers rebound to current records")
	check(not game.question_announced and game.social_save_elapsed==0 and game.offer_elapsed==0 and not game.forensic_context and game.hint_tier==0,"Transient case context reset")
	check(game.social.credit_work("file"),"Previously completed work earns credit in fresh case")
	check(game.settings==settings and settings.bindings.interact==KEY_F and is_equal_approx(settings.text_scale,1.5) and FileAccess.get_file_as_string(controls)==saved_controls,"Fresh-case reset keeps chosen controls and settings")
	verify_partial_reset_storage(game,folder)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(controls))
	game.free()

func verify_partial_reset_storage(game, folder: String) -> void:
	var prefix := folder+"/"
	var social_path := prefix+"social.json"
	var old_social := SocialState.new()
	old_social.observe_action(2)
	check(old_social.save_to(social_path),"Previous social checkpoint")
	var prior := FileAccess.get_file_as_string(social_path)
	var pending := ProjectSettings.globalize_path(social_path+".pending")
	check(DirAccess.make_dir_absolute(pending)==OK,"Block exactly one sidecar write")
	check(not game.write_case_snapshot(prefix),"Aggregate partial reset fails")
	check(game.reset_save_failures==["social"],"Later successful record never masks failing sidecar")
	check(FileAccess.get_file_as_string(social_path)==prior,"Prior social record protected")
	check("older progress may return after reload" in game.reset_storage_notice(),"Partial reset warning describes reload risk")
	var restored_case := CaseState.new()
	check(restored_case.load_from(prefix+"case.json"),"Other successful sidecar remains valid")
	check(Relationships.new().load_from(prefix+"relationships.json"),"Later successful sidecar remains valid after social failure")
	check(game.state.collect("file"),"Continue current session before retry")
	check(game.state.save_to(prefix+"case.json"),"Later ordinary save succeeds")
	check(not game.reset_storage_notice().is_empty(),"Later individual success does not dismiss warning")
	DirAccess.remove_absolute(pending)
	check(game.write_case_snapshot(prefix),"Explicit full retry now succeeds")
	check(game.reset_storage_notice().is_empty() and game.reset_save_failures.is_empty(),"Only successful full retry clears warning")
	game.record_storage_result("relationships",false)
	game.record_storage_result("case",true)
	game.record_storage_result("relationships",true)
	game.record_storage_result("relationships",false)
	check(game.reset_save_failures==["relationships"],"Ordinary failures stay visible without duplicate records after individual success")
	check(game.write_case_snapshot(prefix) and game.reset_storage_notice().is_empty(),"Confirmed complete ordinary-checkpoint recovery clears warning")
	check("file" in game.state.evidence and "file" in game.social.work_credits,"Retry retains current in-memory progress")
	var loaded_social := SocialState.new()
	check(loaded_social.load_from(social_path) and "file" in loaded_social.work_credits and loaded_social.actions_recorded==0,"Retry replaces stale social checkpoint with current record")
	check(restored_case.load_from(prefix+"case.json") and "file" in restored_case.evidence,"Retry writes progress earned after reset")
	# A failed optional report does not apply consequences until durable.
	check(game.forensics.add("r3_slide") and game.forensics.add("obverse") and game.forensics.report("blood"),"Optional report fixture")
	var lab_pending := ProjectSettings.globalize_path(prefix+"forensics.json.pending")
	check(DirAccess.make_dir_absolute(lab_pending)==OK,"Block forensic checkpoint")
	check(not game.write_case_snapshot(prefix) and game.reset_save_failures==["forensics"],"Failed forensic write remains reported")
	check(game.social.forensic_events.is_empty() and game.relationships.responses.is_empty(),"Unsaved report has no new durable consequences")
	DirAccess.remove_absolute(lab_pending)
	check(game.write_case_snapshot(prefix) and game.reset_save_failures.is_empty(),"Recovered forensic snapshot succeeds")
	check(game.social.forensic_events==["returned"] and "batista:forensic_returned" in game.relationships.responses and "masuka:forensic_returned" in game.relationships.responses,"Recovered report immediately reconciles existing reactions")
	var social_after := FileAccess.get_file_as_string(social_path)
	var relationships_after := FileAccess.get_file_as_string(prefix+"relationships.json")
	check(game.write_case_snapshot(prefix) and FileAccess.get_file_as_string(social_path)==social_after and FileAccess.get_file_as_string(prefix+"relationships.json")==relationships_after,"Repeating recovered write does not duplicate consequences")
	var lab := ForensicState.new()
	var related := Relationships.new()
	check(lab.load_from(prefix+"forensics.json") and lab.rejected and loaded_social.load_from(social_path) and loaded_social.forensic_events==["returned"] and related.load_from(prefix+"relationships.json") and related.responses.size()==2,"Reload agrees with reconciled same-session state")
	for name in ["case","wetland","story","relationships","forensics","social","finale"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix+name+".json"))


func verify_guarded_checkpoint_load(folder: String) -> void:
	var game=preload("res://scripts/metro.gd").new()
	var prefix:=folder+"/"
	check(game.load_checkpoint_records(prefix) and game.checkpoint_read_failures.is_empty(),"All missing records permit a clean first run")
	var case_path:=prefix+"case.json"
	var social_path:=prefix+"social.json"
	var field_path:=prefix+"wetland.json"
	var case_state:=CaseState.new()
	check(case_state.collect("file") and case_state.save_to(case_path),"Previously saved investigation fixture")
	var valid_case:=FileAccess.get_file_as_string(case_path)
	var future:=JSON.parse_string(valid_case) as Dictionary
	future["version"]=99
	var future_bytes:=JSON.stringify(future)
	var writer:=FileAccess.open(case_path,FileAccess.WRITE)
	writer.store_string(future_bytes);writer.close()
	writer=FileAccess.open(social_path,FileAccess.WRITE)
	var corrupt_bytes:="not a checkpoint"
	writer.store_string(corrupt_bytes);writer.close()
	var field:=WetlandState.new()
	check(field.collect("field_lead") and field.save_to(field_path),"Valid independent sidecar fixture")
	var field_bytes:=FileAccess.get_file_as_string(field_path)
	check(not game.load_checkpoint_records(prefix),"Existing invalid records block startup")
	check(game.checkpoint_read_failures==["case (unreadable)","social (unreadable)"],"Malformed and unsupported versions distinguished from missing")
	check("No investigation records have been replaced" in game.checkpoint_read_notice(),"Read failure warning clearly states preservation")
	check(game.state.stage==0 and "field_lead" in game.wetland.evidence,"In-memory defaults cannot masquerade as a playable fresh case")
	check(not game.write_case_snapshot(prefix),"Ordinary aggregate write refused while startup is blocked")
	check(FileAccess.get_file_as_string(case_path)==future_bytes and FileAccess.get_file_as_string(social_path)==corrupt_bytes and FileAccess.get_file_as_string(field_path)==field_bytes,"All preexisting checkpoint bytes unchanged while blocked")
	check(case_state.save_to(case_path) and SocialState.new().save_to(social_path),"Simulated external recovery of unreadable checkpoint files")
	check(game.load_checkpoint_records(prefix) and game.checkpoint_read_notice().is_empty(),"Retry loads coherent current records from disk")
	check("file" in game.state.evidence and "field_lead" in game.wetland.evidence,"Retry restores actual prior evidence, not fresh defaults")
	# Simulate a path inaccessible as a regular checkpoint file. Other
	# in-memory records must remain blocked rather than be resaved.
	var directory:=prefix+"forensics.json"
	check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(directory))==OK,"Unavailable checkpoint fixture")
	check(not game.load_checkpoint_records(prefix) and "forensics (unavailable)" in game.checkpoint_read_failures,"Unreadable file path is not a clean first run")
	check(not game.write_case_snapshot(prefix) and FileAccess.get_file_as_string(case_path)==valid_case,"Unavailable record protects other valid saves")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
	writer=FileAccess.open(social_path,FileAccess.WRITE)
	writer.store_string(corrupt_bytes);writer.close()
	check(not game.load_checkpoint_records(prefix),"Read guard still triggers after a later malformed record")
	var preferences=game.settings
	game.confirmed_fresh_records()
	check(game.settings==preferences and game.checkpoint_read_failures.is_empty(),"Only explicit fresh approval clears the guard while retaining preferences")
	check(game.write_case_snapshot(prefix),"Confirmed fresh snapshot may replace existing records")
	check(game.load_checkpoint_records(prefix) and game.state.stage==0 and game.wetland.evidence.is_empty(),"Explicit fresh replacement reloads as defaults")
	for name in ["case","wetland","story","relationships","forensics","social","finale"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix+name+".json"))
	game.free()
