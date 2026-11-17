extends RefCounted
const DEFAULTS := {"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D,"interact":KEY_E,"crouch":KEY_C,"peek_left":KEY_Z,"peek_right":KEY_X,"camera":KEY_V,"notebook":KEY_J,"hint":KEY_H}
var bindings: Dictionary = DEFAULTS.duplicate()
var text_scale: float = 1.0
var sensitivity: float = 1.0
var hints_enabled: bool = true
var ambient_volume: float = .65
var path: String
var load_warning: String = ""
func _init(save_path: String = "user://controls.cfg") -> void:
	path = save_path
	var cfg = ConfigFile.new()
	if cfg.load(path) == OK:
		var proposed := {}
		for action in DEFAULTS: proposed[action] = cfg.get_value("bindings", action, DEFAULTS[action])
		if _valid(proposed): bindings = proposed
		else: load_warning = "Invalid saved controls; defaults restored."
		var scale_value = cfg.get_value("settings", "text_scale", 1.0)
		if (scale_value is float or scale_value is int) and is_finite(scale_value): text_scale = clampf(scale_value, 1.0, 1.5)
		var sens_value = cfg.get_value("settings", "sensitivity", 1.0)
		if (sens_value is float or sens_value is int) and is_finite(sens_value): sensitivity = clampf(sens_value, 0.3, 2.0)
		hints_enabled = cfg.get_value("settings", "hints", true) == true
		var volume_value=cfg.get_value("settings","ambient_volume",.65)
		if (volume_value is float or volume_value is int) and is_finite(volume_value):ambient_volume=clampf(volume_value,0,1)
	apply()
func _valid(candidate: Dictionary) -> bool:
	var used: Array = []
	for action in DEFAULTS:
		var key = candidate.get(action)
		if not key is int or key <= 0 or key == KEY_ESCAPE or OS.get_keycode_string(key).is_empty() or key in used: return false
		used.append(key)
	return true
func apply() -> void:
	for action in DEFAULTS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)
func save() -> bool:
	var cfg := ConfigFile.new()
	for action in bindings: cfg.set_value("bindings", action, bindings[action])
	cfg.set_value("settings", "text_scale", text_scale)
	cfg.set_value("settings", "sensitivity", sensitivity)
	cfg.set_value("settings", "hints", hints_enabled)
	cfg.set_value("settings","ambient_volume",ambient_volume)
	return cfg.save(path) == OK
func rebind(action: String, key: int) -> bool:
	if not DEFAULTS.has(action): return false
	var proposed := bindings.duplicate()
	proposed[action] = key
	if not _valid(proposed): return false
	var previous := bindings
	bindings = proposed
	if not save():
		bindings = previous
		return false
	apply()
	return true
func reset_defaults() -> bool:
	bindings = DEFAULTS.duplicate()
	apply()
	return save()
func key_label(action: String) -> String:
	return OS.get_keycode_string(bindings[action])
