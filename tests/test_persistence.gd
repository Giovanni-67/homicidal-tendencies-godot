extends SceneTree
func _initialize() -> void:
	var settings = load("res://scripts/game_settings.gd").new("user://test-controls.cfg")
	if settings.bindings.interact != KEY_F:
		push_error("Fresh process lost saved interact binding")
		quit(1)
		return
	print("FRESH PROCESS PERSISTENCE: PASS")
	quit(0)
