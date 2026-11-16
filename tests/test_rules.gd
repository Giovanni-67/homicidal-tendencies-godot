extends SceneTree
var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1
func _initialize() -> void:
	var state_script = load("res://scripts/case_state.gd")
	var settings_script = load("res://scripts/game_settings.gd")
	if state_script == null or settings_script == null:
		push_error("Case and settings modules are missing")
		quit(1)
		return
	var state = state_script.new()
	check(not state.advance("report"), "Cannot report before investigating")
	check(not state.advance("batista"), "Cannot follow a lead before reading the file")
	check(state.advance("file"), "Reading case file advances investigation")
	check(not state.advance("file"), "Repeated reading cannot advance twice")
	check(state.advance("batista"), "Batista unlocks lab work")
	check(not state.advance("deduce_transfer"), "Deduction requires sample analysis")
	check(state.advance("sample"), "Sample examination advances")
	check(not state.advance("deduce_voss") and state.suspicion == 1, "Unsupported accusation has consequences")
	check(state.advance("deduce_transfer"), "Correct evidence-based deduction works")
	check(state.advance("report") and state.stage == 5, "Investigation has an ending")
	check(state.save_to("user://test-case.json"), "Case save succeeds")
	var restored = state_script.new()
	check(restored.load_from("user://test-case.json") and restored.stage == 5, "Case reload restores completion")
	var f = FileAccess.open("user://test-case.json", FileAccess.WRITE)
	f.store_string('{"version":1,"stage":999,"suspicion":0}')
	f.close()
	check(not restored.load_from("user://test-case.json") and restored.stage == 5, "Invalid save rejected atomically")
	var settings = settings_script.new("user://test-controls.cfg")
	settings.reset_defaults()
	check(not settings.rebind("interact", KEY_W), "Duplicate binding rejected")
	check(not settings.rebind("interact", KEY_ESCAPE), "Escape reserved for release")
	check(settings.rebind("interact", KEY_F), "Free key rebind succeeds")
	var loaded = settings_script.new("user://test-controls.cfg")
	check(loaded.bindings.interact == KEY_F, "Remapping survives settings reload")
	check(not loaded.rebind("unknown", KEY_L), "Unknown action rejected")
	print("RULE TESTS: ", "PASS" if failures == 0 else "FAIL", " (", failures, " failures)")
	quit(0 if failures == 0 else 1)
