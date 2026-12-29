extends RefCounted
## Optional relationship vignette. Its only durable state is its own sidecar.
const IO = preload("res://scripts/checkpoint_io.gd")
const KEY = "homicidal-tendencies-godot.someone-knows.v1"
const FILE = "someone-knows.json"
const STANCES = ["open", "boundary"]
const PLANS = ["chair", "call"]
var stance := ""
var plan := ""
var finished := false
var unreadable := false
var dirty := false

func first_answer(value: String) -> bool:
	if unreadable or not stance.is_empty() or value not in STANCES: return false
	stance = value
	dirty = true
	return true

func mark_note(value: String) -> bool:
	if unreadable or stance.is_empty() or finished or value not in PLANS or value == plan: return false
	plan = value
	dirty = true
	return true

func meet_again() -> bool:
	if unreadable or finished or plan.is_empty(): return false
	finished = true
	dirty = true
	return true

func record() -> Dictionary:
	return {"version": 1, "stance": stance, "plan": plan, "finished": finished}

func restore(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 4 or not IO.is_v1(data.get("version")): return false
	if not data.get("stance") is String or not data.get("plan") is String or not data.get("finished") is bool: return false
	var candidate = get_script().new()
	if data.stance != "" and not candidate.first_answer(data.stance): return false
	if data.plan != "" and not candidate.mark_note(data.plan): return false
	if data.finished and not candidate.meet_again(): return false
	stance = candidate.stance
	plan = candidate.plan
	finished = candidate.finished
	return true

func load_from(prefix: String = "user://") -> bool:
	var path := prefix + FILE
	var web := OS.has_feature("web") and prefix == "user://"
	var presence := IO.record_presence(path, KEY if web else "")
	if presence == "missing":
		stance = ""; plan = ""; finished = false; dirty = false; unreadable = false
		return true
	var serialized: Variant = null
	if presence == "present":
		if web:
			serialized = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
		else:
			serialized = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	unreadable = not (serialized is String and parser.parse(serialized) == OK and restore(parser.data))
	if not unreadable: dirty = false
	return not unreadable

func save_to(prefix: String = "user://") -> bool:
	if unreadable: return false
	var serialized := JSON.stringify(record())
	var success: bool
	if OS.has_feature("web") and prefix == "user://":
		success = IO.write_web_verified(KEY,serialized)
	else: success = IO.write_text(prefix + FILE, serialized)
	dirty = not success
	return success

func outcome() -> String:
	if not finished: return ""
	var rapport := "Dexter explained that his quiet hours were not a rejection." if stance == "open" else "Debra respects the quiet hours Dexter asked for; they agreed to keep each other informed."
	if plan == "chair":
		return rapport + " Arrangement recorded: they agreed to try a Friday lunch at the window seat."
	return rapport + " Arrangement recorded: they agreed on a call after shift, without case talk."
