extends RefCounted
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const MIX_KEY := "homicidal-tendencies-godot.mix.v1"
const CONTROLS_KEY := "homicidal-tendencies-godot.controls.v1"
const LEVELS := ["master_volume","dialogue_volume","music_volume","ambient_volume","sfx_volume"]
const DEFAULTS := {"forward":KEY_W,"back":KEY_S,"left":KEY_A,"right":KEY_D,"interact":KEY_E,"crouch":KEY_C,"peek_left":KEY_Z,"peek_right":KEY_X,"camera":KEY_V,"notebook":KEY_J,"hint":KEY_H,"look_left":KEY_LEFT,"look_right":KEY_RIGHT,"look_up":KEY_UP,"look_down":KEY_DOWN}
# Older checkpoints saved exactly the 11 pre-look actions. Reserve each
# arrow for its natural direction if available; otherwise choose a free
# letter, never overriding a player's movement/interact binding.
const LOOK_ACTIONS := ["look_left","look_right","look_up","look_down"]
const LOOK_FALLBACK_KEYS := [KEY_U,KEY_O,KEY_I,KEY_K,KEY_L,KEY_Y,KEY_P,KEY_M,KEY_N,KEY_B,KEY_G,KEY_T,KEY_R,KEY_Q,KEY_J,KEY_F]
var bindings: Dictionary = DEFAULTS.duplicate()
var text_scale: float = 1.0
var sensitivity: float = 1.0
var invert_mouse_y: bool = false
# Low is the persistent default. An old Auto value is not High consent.
var low_graphics: bool = true
var high_graphics_opt_in: bool = false
# Distinguishes old/new default settings from an explicit persisted preference.
var graphics_preference_present: bool = false
var hints_enabled: bool = true
# Compact objective HUD by default. Explicit saved visibility preferences
# still restore the full optional control legend without changing key handling.
var hud_movement_help: bool = false
var ambient_volume: float = .65
var master_volume: float = .8
var dialogue_volume: float = 1.0
var music_volume: float = .4
var sfx_volume: float = .7
var path: String
var load_warning: String = ""
func _init(save_path: String = "user://controls.cfg") -> void:
	path = save_path
	# The browser filesystem is asynchronous. Prefer the complete, synchronous
	# checkpoint, but fall back to the preceding native config + legacy mix.
	var web := _uses_web_checkpoint()
	var web_raw: Variant=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(CONTROLS_KEY)+")}catch(e){return null}})()") if web else null
	if web and _restore_web_config(web_raw):
		apply()
		return
	var cfg := ConfigFile.new()
	var load_result := cfg.load(path) if FileAccess.file_exists(path) else ERR_FILE_NOT_FOUND
	if load_result == OK:
		_load_config(cfg)
	elif load_result != ERR_FILE_NOT_FOUND:
		load_warning = "Saved settings could not be read; defaults restored."
	if web:
		var raw = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(MIX_KEY)+")}catch(e){return null}})()")
		if raw is String:
			var parsed := JSON.new()
			if parsed.parse(raw)==OK and parsed.data is Dictionary:
				for channel in LEVELS:
					var level = parsed.data.get(channel)
					if (level is float or level is int) and is_finite(level): set(channel,clampf(level,0,1))
	apply()
	# Persist the fresh real-device default, without rewriting an existing
	# legacy/malformed record or writing test-owned paths on construction.
	if path=="user://controls.cfg" and load_result==ERR_FILE_NOT_FOUND and web_raw==null:
		save()

func _uses_web_checkpoint() -> bool:
	return OS.has_feature("web") and path=="user://controls.cfg"

func _load_config(cfg: ConfigFile) -> void:
	var proposed := _read_bindings(cfg,false)
	if not proposed.is_empty(): bindings = proposed
	else: load_warning = "Invalid saved controls; defaults restored."
	var scale_value = cfg.get_value("settings", "text_scale", 1.0)
	if (scale_value is float or scale_value is int) and is_finite(scale_value): text_scale = clampf(scale_value, 1.0, 1.5)
	var sens_value = cfg.get_value("settings", "sensitivity", 1.0)
	if (sens_value is float or sens_value is int) and is_finite(sens_value): sensitivity = clampf(sens_value, 0.3, 2.0)
	# This additive preference is absent in older checkpoints. Default to
	# the original mouse direction while retaining every other preference.
	var inversion_value = cfg.get_value("settings", "invert_mouse_y", false)
	if inversion_value is bool: invert_mouse_y = inversion_value
	else:
		invert_mouse_y = false
		load_warning = "Invalid saved settings; defaults restored where needed."
	var graphics_value = cfg.get_value("settings", "low_graphics", true)
	var high_value = cfg.get_value("settings", "high_graphics_opt_in", false)
	graphics_preference_present=cfg.has_section_key("settings","low_graphics") or cfg.has_section_key("settings","high_graphics_opt_in")
	# Legacy Auto (low=false) is not affirmative permission to download
	# optional assets. Only the new, consistent explicit High key opts in.
	high_graphics_opt_in=false
	low_graphics=true
	if graphics_value is bool and high_value is bool:
		if high_value and not graphics_value and cfg.has_section_key("settings","high_graphics_opt_in"):
			high_graphics_opt_in=true
			low_graphics=false
		elif high_value:
			load_warning="Invalid graphics preference; Low restored."
	else:
		load_warning="Invalid saved settings; defaults restored where needed."
	var hints_value = cfg.get_value("settings", "hints", true)
	if hints_value is bool: hints_enabled = hints_value
	else: load_warning = "Invalid saved settings; defaults restored where needed."
	var help_value = cfg.get_value("settings", "hud_movement_help", false)
	if help_value is bool: hud_movement_help=help_value
	else:
		hud_movement_help=false
		load_warning="Invalid saved settings; defaults restored where needed."
	for channel in LEVELS:
		var value = cfg.get_value("settings",channel,get(channel))
		if (value is float or value is int) and is_finite(value): set(channel,clampf(value,0,1))

func _valid_mirror(cfg: ConfigFile) -> bool:
	if _read_bindings(cfg,true).is_empty(): return false
	if not cfg.has_section_key("settings","hints") or not cfg.get_value("settings","hints") is bool: return false
	# Legacy complete mirrors are valid without the new field; reject a
	# malformed value if supplied, rather than shadowing a valid config.
	if cfg.has_section_key("settings","invert_mouse_y") and not cfg.get_value("settings","invert_mouse_y") is bool: return false
	if cfg.has_section_key("settings","low_graphics") and not cfg.get_value("settings","low_graphics") is bool: return false
	if cfg.has_section_key("settings","hud_movement_help") and not cfg.get_value("settings","hud_movement_help") is bool: return false
	if cfg.has_section_key("settings","high_graphics_opt_in"):
		var high = cfg.get_value("settings","high_graphics_opt_in")
		if not high is bool: return false
		if high and (not cfg.has_section_key("settings","low_graphics") or cfg.get_value("settings","low_graphics")!=false):return false
	for field in ["text_scale","sensitivity"] + LEVELS:
		if not cfg.has_section_key("settings",field): return false
		var value = cfg.get_value("settings",field)
		if not (value is int or value is float) or not is_finite(value): return false
		var minimum := 1.0 if field=="text_scale" else .3 if field=="sensitivity" else 0.0
		var maximum := 1.5 if field=="text_scale" else 2.0 if field=="sensitivity" else 1.0
		if value < minimum-.00001 or value > maximum+.00001: return false
	return true

func _restore_web_config(raw: Variant) -> bool:
	if not raw is String or raw.is_empty(): return false
	var cfg := ConfigFile.new()
	if cfg.parse(raw)!=OK or not _valid_mirror(cfg): return false
	# Validate the entire mirror before touching any loaded settings. A partial
	# or malformed checkpoint cannot shadow an older complete config.
	_load_config(cfg)
	load_warning = ""
	return true

func _core_actions() -> Array:
	var actions := DEFAULTS.keys()
	for action in LOOK_ACTIONS: actions.erase(action)
	return actions

func _read_bindings(cfg: ConfigFile, strict: bool) -> Dictionary:
	var proposed := {}
	var core := _core_actions()
	for action in core:
		if strict and not cfg.has_section_key("bindings",action): return {}
		proposed[action] = cfg.get_value("bindings",action,DEFAULTS[action])
	if not _valid_keys(proposed,core): return {}
	var look_count := 0
	for action in LOOK_ACTIONS:
		if cfg.has_section_key("bindings",action):
			look_count+=1
			proposed[action]=cfg.get_value("bindings",action)
	if look_count==LOOK_ACTIONS.size() and _valid(proposed): return proposed
	# A mirror with partially written look actions must not shadow the
	# last valid native configuration. All four absent is a legacy mirror.
	if look_count>0:
		if strict: return {}
		load_warning="Invalid saved look controls; look defaults restored."
	for action in LOOK_ACTIONS: proposed.erase(action)
	var used := proposed.values()
	for action in LOOK_ACTIONS:
		var key: int = DEFAULTS[action]
		if key in used:
			for spare in LOOK_FALLBACK_KEYS:
				if spare not in used:
					key=spare
					break
		if key in used: return {}
		proposed[action]=key
		used.append(key)
	return proposed if _valid(proposed) else {}

func _valid_keys(candidate: Dictionary,actions: Array) -> bool:
	var used: Array = []
	for action in actions:
		var key = candidate.get(action)
		if not key is int or key <= 0 or key == KEY_ESCAPE or OS.get_keycode_string(key).is_empty() or key in used: return false
		used.append(key)
	return true

func _valid(candidate: Dictionary) -> bool:
	return _valid_keys(candidate,DEFAULTS.keys())

func request_high_graphics(enabled: bool) -> bool:
	high_graphics_opt_in=enabled
	low_graphics=not enabled
	graphics_preference_present=true
	return true

func requested_graphics_mode() -> String:
	return "high" if high_graphics_opt_in else "low"

func apply() -> void:
	for action in DEFAULTS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		InputMap.action_erase_events(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)

func _config() -> ConfigFile:
	var cfg := ConfigFile.new()
	for action in bindings: cfg.set_value("bindings", action, bindings[action])
	cfg.set_value("settings", "text_scale", text_scale)
	cfg.set_value("settings", "sensitivity", sensitivity)
	cfg.set_value("settings", "invert_mouse_y", invert_mouse_y)
	cfg.set_value("settings", "low_graphics", not high_graphics_opt_in)
	cfg.set_value("settings", "high_graphics_opt_in", high_graphics_opt_in)
	cfg.set_value("settings", "hints", hints_enabled)
	cfg.set_value("settings", "hud_movement_help", hud_movement_help)
	for channel in LEVELS: cfg.set_value("settings",channel,get(channel))
	return cfg

func save() -> bool:
	var cfg := _config()
	if _uses_web_checkpoint():
		if not _valid_mirror(cfg): return false
		# Commit all preferences at once before touching the asynchronous
		# filesystem or legacy audio key. Failed browser writes must not
		# persist a rejected rebind via a separate fallback file.
		var stored = JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(CONTROLS_KEY)+","+JSON.stringify(cfg.encode_to_text())+");return 'saved';}catch(e){return 'failed';}})()")
		if stored != "saved": return false
		var levels := {}
		for channel in LEVELS: levels[channel] = get(channel)
		JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(MIX_KEY)+","+JSON.stringify(JSON.stringify(levels))+")}catch(e){}})()")
		CheckpointIO.write_config(path,cfg)
		load_warning = ""
		return true
	var ok := CheckpointIO.write_config(path,cfg)
	if ok: load_warning = ""
	return ok
func binding_owner(key: int) -> String:
	for action in DEFAULTS:
		if bindings.get(action)==key: return action
	return ""

func rebind(action: String, key: int) -> bool:
	if not DEFAULTS.has(action): return false
	var proposed := bindings.duplicate()
	proposed[action] = key
	return _commit_bindings(proposed)

func swap_binding(action: String, key: int) -> bool:
	# This is only called after explicit confirmation of an occupied key.
	# Never turn a stale or invalid swap into a different rebind.
	if not DEFAULTS.has(action): return false
	var other := binding_owner(key)
	if other.is_empty() or other==action: return false
	var proposed := bindings.duplicate()
	proposed[other] = bindings[action]
	proposed[action] = key
	return _commit_bindings(proposed)

func _commit_bindings(proposed: Dictionary) -> bool:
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
