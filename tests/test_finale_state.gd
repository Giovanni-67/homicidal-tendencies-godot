extends SceneTree

const STATE_PATH := "res://scripts/finale_state.gd"
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)

func roundtrip(state: RefCounted, path: String) -> void:
	check(state.save_to(path),"Finale checkpoint written")
	var before := FileAccess.get_file_as_string(path)
	var restored=state.get_script().new()
	check(restored.load_from(path) and restored.record()==state.record(),"Finale state reloads exactly")
	check(restored.save_to(path) and FileAccess.get_file_as_string(path)==before,"Reload preserves serialized checkpoint bytes")

func reject(state: RefCounted, key: String, value: Variant) -> void:
	var before: Dictionary=state.record()
	var invalid:=before.duplicate(true)
	invalid[key]=value
	check(not state.restore(invalid) and state.record()==before,"Invalid "+key+" rejected atomically")

func observe(state: RefCounted, trial: bool) -> void:
	check(state.puzzle_prompt()=="circle" and not state.choose_symbol("unknown"),"Observation accepts only known abstract symbols")
	check(state.choose_symbol("circle") and state.puzzle_step==1 and state.puzzle_prompt()=="diamond","Correct symbol advances exactly one observation step")
	if trial:
		check(state.choose_symbol("square") and state.mistakes==1 and state.puzzle_step==1,"Wrong symbol increments mistakes without advancement")
		roundtrip(state,"user://finale-observation-partial-test.json")
		check(state.choose_symbol("square") and state.mistakes==2 and state.puzzle_step==1,"Second mistake is recoverable")
		var evidence_before: Array=state.evidence.duplicate()
		check(state.choose_symbol("square") and state.mistakes==3 and state.puzzle_step==0 and state.puzzle_prompt()=="circle" and state.beat==0,"Third mistake resets only observation progress")
		check(state.choose_symbol("diamond") and state.mistakes==3 and state.puzzle_step==0 and state.evidence==evidence_before,"Additional mistakes are capped and never erase evidence or lock a retry")
		roundtrip(state,"user://finale-observation-retry-test.json")
		check(state.choose_symbol("circle"),"Retry first observation symbol")
	check(state.choose_symbol("diamond") and state.choose_symbol("square") and state.puzzle_step==3 and state.beat==0,"Completed challenge stays in investigation; no automatic evidence or route")
	check(state.puzzle_prompt()=="" and not state.choose_symbol("circle") and not ("account" in state.evidence),"Completing observation does not auto-collect the account")
	roundtrip(state,"user://finale-observation-complete-test.json")

func _initialize() -> void:
	if not ResourceLoader.exists(STATE_PATH):
		check(false,"The fourth chapter must have an independent validated finale state")
		quit(1)
		return
	var Finale=load(STATE_PATH)
	verify_reviewed_account_contract(Finale)
	var fresh=Finale.new()
	check(fresh.record()=={"version":1,"started":false,"evidence":[],"compared":false,"route":"","beat":0,"cinematic":"","puzzle_step":0,"mistakes":0,"harbor_boarded":false,"reflection":"","ending":""},"Absent older checkpoint defaults to fresh finale")
	check(not fresh.load_from("user://absent-finale-test.json") and not fresh.started,"Absent older checkpoint leaves finale fresh")
	check(not fresh.start(false) and not fresh.collect("referral") and not fresh.compare() and not fresh.choose_route("official") and not fresh.finish() and not fresh.choose_symbol("circle") and fresh.puzzle_prompt()=="","Chapter three completion gates the finale")
	check(fresh.start(true) and not fresh.start(true),"Fourth chapter starts only once after prior story completion")
	check(not fresh.collect("unknown") and not fresh.collect("account") and not fresh.compare() and not fresh.choose_route("dark"),"Account and routes require completed observation and original evidence")
	check(fresh.collect("ledger") and not fresh.collect("ledger") and not fresh.compare(),"Independent first record does not imply a comparison")
	check(fresh.collect("referral") and not fresh.compare() and not fresh.collect("account"),"Other sources never bypass account observation gate")
	observe(fresh,true)
	check(fresh.collect("account") and not fresh.collect("account") and not fresh.choose_route("official"),"Account is a separate earned interaction, not an automatic route")
	check(fresh.compare() and not fresh.compare() and not fresh.choose_symbol("circle"),"Explicit comparison required before route; no post-observation challenge")
	var detached: Dictionary=fresh.record()
	detached.evidence.clear()
	check(fresh.evidence==["ledger","referral","account"],"Read-only record cannot mutate authoritative evidence")
	roundtrip(fresh,"user://finale-compared-test.json")
	check(not fresh.choose_route("other") and fresh.choose_route("official") and fresh.beat==1,"Official route commits after explicit comparison")
	check(not fresh.choose_route("dark") and not fresh.collect("account") and not fresh.set_cinematic("fade") and not fresh.choose_symbol("circle") and not fresh.board_boat() and not fresh.reflect("accept") and not fresh.finish(),"Committed official route cannot switch, perform dark steps, or skip phases")
	var legacy_pending: Dictionary=fresh.record()
	legacy_pending.beat=4 # Exact old v0.16 submission record.
	var legacy_finished: Dictionary=legacy_pending.duplicate(true)
	legacy_finished.beat=5
	legacy_finished.ending="official"
	check(not fresh.has_method("testify_official") or not fresh.testify_official(),"Testimony cannot occur before referral")
	check(fresh.submit_official() and fresh.beat==2 and fresh.ending=="" and not fresh.submit_official(),"Official filing opens durable courtroom testimony")
	roundtrip(fresh,"user://finale-official-testimony-test.json")
	if not fresh.has_method("testify_official") or not fresh.has_method("acknowledge_court"):
		check(false,"Courtroom transition methods must exist")
		quit(1)
		return
	check(not fresh.acknowledge_court() and not fresh.finish() and fresh.testify_official() and fresh.beat==3 and not fresh.testify_official(),"Testimony advances exactly once to fictional court outcome")
	roundtrip(fresh,"user://finale-official-outcome-test.json")
	check(not fresh.finish() and fresh.acknowledge_court() and fresh.beat==4 and not fresh.acknowledge_court(),"Court acknowledgment opens prior aftermath without auto-finishing")
	roundtrip(fresh,"user://finale-official-pending-test.json")
	check(fresh.finish() and fresh.beat==5 and fresh.ending=="official" and not fresh.finish(),"Official ending files exactly once")
	roundtrip(fresh,"user://finale-official-test.json")
	for legacy in [legacy_pending,legacy_finished]:
		var loaded=Finale.new()
		check(loaded.restore(legacy) and loaded.record()==legacy,"Legacy official beat 4/5 restored unchanged without forced replay")
	for invalid in [["beat",0],["cinematic","fade"],["puzzle_step",1],["mistakes",4],["reflection","distance"],["harbor_boarded",true],["ending","dark"],["started",false],["compared",false],["evidence",["referral","referral","account"]],["route","other"],["version",true]]:
		reject(fresh,invalid[0],invalid[1])
	var missing: Dictionary=fresh.record();missing.erase("ending")
	check(not fresh.restore(missing),"Missing required checkpoint field rejected")
	var extra: Dictionary=fresh.record();extra["unknown"]=true
	check(not fresh.restore(extra),"Unrecognized field rejected in v1 record")

	for cinematic in ["fade","exterior"]:
		var dark=Finale.new()
		check(dark.start(true),"Independent candidate starts")
		observe(dark,false)
		for id in ["account","ledger","referral"]:check(dark.collect(id),"Evidence permits alternate acquisition order: "+id)
		check(dark.compare() and dark.choose_route("dark"),"Dark route is explicitly chosen")
		check(not dark.submit_official() and not dark.testify_official() and not dark.acknowledge_court() and dark.puzzle_prompt()=="" and not dark.choose_symbol("circle") and not dark.board_boat() and not dark.reflect("distance"),"Post-route challenge is impossible; ordinary arrival waits for cinematic")
		check(not dark.set_cinematic("unknown") and dark.set_cinematic(cinematic) and dark.beat==3 and not dark.set_cinematic(cinematic),"Cinematic alternative commits exactly once without observation or evasion after route")
		check(not dark.choose_symbol("circle") and not dark.reflect("distance") and not dark.finish(),"Dark route requires ordinary harbor arrival before reflection")
		roundtrip(dark,"user://finale-dark-before-arrival-test.json")
		check(dark.board_boat() and dark.harbor_boarded and dark.beat==3 and not dark.board_boat(),"Ordinary arrival records once, without advancing reflection or ending")
		roundtrip(dark,"user://finale-dark-arrival-test.json")
		check(not dark.reflect("unknown") and dark.reflect("accept" if cinematic=="fade" else "distance") and dark.beat==4,"Explicit reflection accepts both authored alternatives")
		check(dark.finish() and dark.ending=="dark" and dark.beat==5,"Dark ending finishes after arrival and reflection")
		roundtrip(dark,"user://finale-dark-final-test.json")
		for invalid in [["beat",2],["beat",3.5],["cinematic",""],["puzzle_step",2],["mistakes",4],["mistakes",-1],["reflection",""],["harbor_boarded",false],["ending","official"],["evidence",["referral","ledger","unknown"]],["compared",false]]:
			reject(dark,invalid[0],invalid[1])
		var pending: String = "user://finale-atomic-"+cinematic+".json"
		check(dark.save_to(pending),"Initial complete checkpoint saved")
		var bytes:=FileAccess.get_file_as_string(pending)
		check(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(pending+".pending"))==OK,"Simulated atomic checkpoint failure setup")
		check(not dark.save_to(pending) and FileAccess.get_file_as_string(pending)==bytes,"Failed save preserves complete previous checkpoint")
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path(pending+".pending"))==OK,"Temporary obstruction removed")
		check(dark.save_to(pending),"Retry save succeeds after obstruction clears")
		var old_record: Dictionary=dark.record()
		var file:=FileAccess.open(pending,FileAccess.WRITE)
		file.store_string("{broken");file.close()
		check(not dark.load_from(pending) and dark.record()==old_record,"Unreadable checkpoint cannot replace current finale state")
	print("FINALE STATE / CHECKPOINTS: "+("PASS" if failures==0 else "FAIL")+" / failures "+str(failures))
	quit(0 if failures==0 else 1)

func verify_reviewed_account_contract(Finale: GDScript) -> void:
	var untouched=Finale.new()
	check(untouched.has_method("record_reviewed_account"),"Explicit reviewed-message state transition exists")
	if not untouched.has_method("record_reviewed_account"):return
	check(not untouched.record_reviewed_account() and not untouched.started,"Cannot record account before chapter gate")
	check(untouched.start(true) and not untouched.collect("account"),"Unchecked generic collection still rejects an unreviewed account")
	check(untouched.record_reviewed_account() and untouched.evidence==["account"] and untouched.puzzle_step==3 and untouched.mistakes==0 and not untouched.compared and untouched.route.is_empty(),"Explicitly recorded transcript commits just one source, without a symbol gate")
	var snapshot: Dictionary=untouched.record()
	check(not untouched.record_reviewed_account() and untouched.record()==snapshot,"Duplicate record is rejected atomically")
	roundtrip(untouched,"user://finale-reviewed-message-new-test.json")
	check(not untouched.compare() and not untouched.choose_route("official"),"Account by itself cannot unlock comparison or a verdict")
	# The original v1 checkpoint schema must still load exactly, even between
	# the old arbitrary symbols. The new view never changes those bytes on read.
	var old=Finale.new()
	check(old.start(true) and old.choose_symbol("circle") and old.choose_symbol("square") and old.collect("ledger"),"Legacy partial-reader state fixture")
	var old_bytes: Dictionary=old.record()
	var resumed=Finale.new()
	check(resumed.restore(old_bytes) and resumed.record()==old_bytes,"Legacy partial observation checkpoint restores unchanged")
	check(resumed.record_reviewed_account() and resumed.evidence==["ledger","account"] and resumed.puzzle_step==3 and resumed.mistakes==1,"Explicit transcript record completes the legacy field without losing mistakes or prior evidence")
	roundtrip(resumed,"user://finale-reviewed-message-legacy-test.json")
	check(resumed.collect("referral") and resumed.compare() and resumed.choose_route("official"),"Existing comparison and route guards still apply")
	var committed: Dictionary=resumed.record()
	check(not resumed.record_reviewed_account() and resumed.record()==committed,"Committed route forbids modifying the account")
