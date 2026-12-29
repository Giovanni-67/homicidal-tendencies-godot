extends SceneTree
func _initialize() -> void:
	var settings = load("res://scripts/game_settings.gd").new("user://test-controls.cfg")
	if settings.bindings.interact != KEY_F:
		push_error("Fresh process lost saved interact binding")
		quit(1)
		return
	# Simulate the exact prior full checkpoint, with all four arrows already
	# occupied by a player's movement rebinds.
	var legacy := ConfigFile.new()
	legacy.parse(settings._config().encode_to_text())
	var old := {"forward":KEY_UP,"back":KEY_DOWN,"left":KEY_LEFT,"right":KEY_RIGHT,"interact":KEY_F}
	for action in old: legacy.set_value("bindings",action,old[action])
	for action in settings.LOOK_ACTIONS: legacy.erase_section_key("bindings",action)
	legacy.set_value("settings","text_scale",1.5)
	var checkpoint: String=legacy.encode_to_text()
	if not settings._restore_web_config(checkpoint) or settings.text_scale!=1.5:
		push_error("Legacy complete web mirror rejected");quit(1);return
	for action in old:
		if settings.bindings[action]!=old[action]:
			push_error("Migration replaced existing key: "+action);quit(1);return
	if settings.bindings.size()!=15 or settings._valid(settings.bindings)==false:
		push_error("Migration collided with previous controls");quit(1);return
	var before: String=settings._config().encode_to_text()
	legacy.set_value("bindings","look_left",KEY_U)
	if settings._restore_web_config(legacy.encode_to_text()) or before!=settings._config().encode_to_text():
		push_error("Partial look mirror replaced a valid checkpoint");quit(1);return
	# The native partial-config recovery keeps all legacy keys while using
	# safe defaults for the damaged look group.
	settings._load_config(legacy)
	for action in old:
		if settings.bindings[action]!=old[action]:
			push_error("Native recovery replaced existing key: "+action);quit(1);return
	if not settings._valid(settings.bindings) or settings.load_warning.is_empty():
		push_error("Native partial controls not safely recovered");quit(1);return
	# Verify a real separate native file save+reload including a look remap.
	var path := "user://test-look-migration.cfg"
	var fresh=load("res://scripts/game_settings.gd").new(path)
	fresh.bindings=settings.bindings.duplicate()
	if fresh.rebind("look_left",KEY_UP) or not fresh.rebind("look_left",KEY_SEMICOLON):
		push_error("Look remap conflict detection failed");quit(1);return
	var restored=load("res://scripts/game_settings.gd").new(path)
	if restored.bindings.look_left!=KEY_SEMICOLON or restored.bindings.forward!=KEY_UP or not restored._valid(restored.bindings):
		push_error("Saved remapped look bindings did not reload");quit(1);return
	# An older complete checkpoint without the graphics field is distinct
	# from an explicit saved Auto (false), and neither changes controls.
	var graphics_legacy:=ConfigFile.new()
	graphics_legacy.parse(restored._config().encode_to_text())
	graphics_legacy.erase_section_key("settings","low_graphics")
	graphics_legacy.erase_section_key("settings","high_graphics_opt_in")
	var original_bindings:Dictionary=restored.bindings.duplicate()
	if not restored._restore_web_config(graphics_legacy.encode_to_text()) or restored.graphics_preference_present or not restored.low_graphics or restored.get("high_graphics_opt_in") or restored.bindings!=original_bindings:
		push_error("Pre-graphics checkpoint must use Low, preserve bindings, and never request High");quit(1);return
	graphics_legacy.set_value("settings","low_graphics",false)
	if not restored._restore_web_config(graphics_legacy.encode_to_text()) or not restored.graphics_preference_present or not restored.low_graphics or restored.get("high_graphics_opt_in"):
		push_error("Legacy Auto must migrate safely to Low rather than silently enable High");quit(1);return
	graphics_legacy.set_value("settings","low_graphics",true)
	if not restored._restore_web_config(graphics_legacy.encode_to_text()) or not restored.graphics_preference_present or not restored.low_graphics or restored.bindings!=original_bindings:
		push_error("Explicit saved Low preference or controls were lost");quit(1);return

	DirAccess.remove_absolute(path)
	print("FRESH PROCESS PERSISTENCE: PASS")
	quit(0)
