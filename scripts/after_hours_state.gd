extends RefCounted
## A turn-based fictional reconstruction exercise. Replay saved moves to enforce legal state.
const IO = preload("res://scripts/checkpoint_io.gd")
const KEY = "homicidal-tendencies-godot.after-hours.v1"
const FILE = "after-hours.json"
const LIMIT = 7
const CLUES = ["volunteer", "coordinator", "display"]
var seed := -1
var moves: Array[String] = []
var retries := 0
var clues: Array[String] = []
var encountered := false
var listened := false
var result := ""
var unreadable := false
var dirty := false

func appearance_beat() -> int: return 1 + seed
func started() -> bool: return seed >= 0
func remaining() -> int: return maxi(0, LIMIT - moves.size())
func approaching() -> bool:
	return started() and result.is_empty() and not encountered and moves.size() + 1 == appearance_beat()
func interruption() -> bool:
	return started() and result.is_empty() and encountered and not listened

func start(value: int) -> bool:
	if unreadable or started() or value < 0 or value > 2: return false
	seed = value; dirty = true
	return true

func move(value: String) -> bool:
	if unreadable or not started() or not result.is_empty() or remaining() <= 0: return false
	if interruption():
		if value == "listen": listened = true
		elif value == "dismiss": result = "confrontation"
		else: return false
	elif value in CLUES:
		if value in clues: return false
		clues.append(value)
	elif value == "extra":
		pass
	elif value in ["resolve", "accuse", "undelivered"]:
		if not listened or clues.size() != CLUES.size(): return false
		result = "complete" if value == "resolve" else "unsupported"
	else: return false
	moves.append(value)
	if not encountered and moves.size() == appearance_beat(): encountered = true
	if result.is_empty() and remaining() == 0: result = "clock"
	dirty = true
	return true

func retry() -> bool:
	if unreadable or not started() or result.is_empty() or result == "complete": return false
	moves.clear(); clues.clear(); encountered = false; listened = false; result = ""
	retries = mini(retries + 1, 999999); dirty = true
	return true

func record() -> Dictionary:
	return {"version":1, "seed":seed, "moves":moves.duplicate(), "retries":retries}

static func exact_int(value: Variant) -> bool:
	return (value is int or value is float) and value >= -1 and value <= 999999 and value == int(value)

func restore(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 4 or not IO.is_v1(data.get("version")): return false
	if not exact_int(data.get("seed")) or not exact_int(data.get("retries")) or data.retries < 0: return false
	if not data.get("moves") is Array or data.moves.size() > LIMIT: return false
	var candidate = get_script().new()
	if data.seed == -1:
		if not data.moves.is_empty() or data.retries != 0: return false
	else:
		if not candidate.start(int(data.seed)): return false
		for event in data.moves:
			if not event is String or not candidate.move(event): return false
	seed = candidate.seed; moves.assign(candidate.moves); clues.assign(candidate.clues)
	encountered = candidate.encountered; listened = candidate.listened; result = candidate.result; retries = int(data.retries)
	return true

func load_from(prefix: String="user://") -> bool:
	var path := prefix + FILE
	var web := OS.has_feature("web") and prefix == "user://"
	var presence := IO.record_presence(path, KEY if web else "")
	if presence == "missing":
		restore({"version":1,"seed":-1,"moves":[],"retries":0})
		dirty = false; unreadable = false
		return true
	var serialized: Variant = null
	if presence == "present":
		serialized = JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()") if web else FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	unreadable = not (serialized is String and parser.parse(serialized) == OK and restore(parser.data))
	if not unreadable: dirty = false
	return not unreadable

func save_to(prefix: String="user://") -> bool:
	if unreadable: return false
	var serialized := JSON.stringify(record())
	var success: bool
	if OS.has_feature("web") and prefix == "user://":
		success = IO.write_web_verified(KEY,serialized)
	else: success = IO.write_text(prefix + FILE, serialized)
	dirty = not success
	return success
