extends RefCounted

const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const KEY := "homicidal-tendencies-godot.finale.v1"
const PATH := "user://finale.json"
const EVIDENCE_IDS := ["referral","ledger","account"]
const SYMBOLS := ["circle","diamond","square"]

var started := false
var evidence: Array[String]=[]
var compared := false
var route := ""
var beat := 0
var cinematic := ""
var puzzle_step := 0
var mistakes := 0
var harbor_boarded := false
var reflection := ""
var ending := ""

func start(story_finished: bool) -> bool:
	if not story_finished or started:return false
	started=true
	return true

func collect(id: String) -> bool:
	if not started or beat!=0 or not route.is_empty() or id not in EVIDENCE_IDS or id in evidence:return false
	if id=="account" and puzzle_step!=SYMBOLS.size():return false
	evidence.append(id)
	return true


# The saved v1 fields retain their original shape and strict replay rules.
# puzzle_step=3 remains the durable marker for a deliberately recorded
# account, but live message review no longer requires the obsolete exercise.
func record_reviewed_account() -> bool:
	if not started or beat!=0 or not route.is_empty() or "account" in evidence:return false
	puzzle_step=SYMBOLS.size()
	return collect("account")

func puzzle_prompt() -> String:
	if not started or beat!=0 or not route.is_empty() or "account" in evidence or puzzle_step>=SYMBOLS.size():return ""
	return SYMBOLS[puzzle_step]

func choose_symbol(value: String) -> bool:
	# Legacy v1 observation replay only; no live phone panel calls this.
	# Keep the old partial, completed and bounded-mistake records valid.
	var expected:=puzzle_prompt()
	if expected.is_empty() or value not in SYMBOLS:return false
	if value==expected:
		puzzle_step+=1
	else:
		mistakes=mini(3,mistakes+1)
		if mistakes==3:puzzle_step=0
	return true

func compare() -> bool:
	if not started or beat!=0 or not route.is_empty() or compared:return false
	for id in EVIDENCE_IDS:
		if id not in evidence:return false
	compared=true
	return true

func choose_route(value: String) -> bool:
	if not started or not compared or beat!=0 or not route.is_empty() or value not in ["official","dark"]:return false
	route=value
	beat=1
	return true

func submit_official() -> bool:
	if route!="official" or beat!=1:return false
	beat=2
	return true

func testify_official() -> bool:
	if route!="official" or beat!=2:return false
	beat=3
	return true

func acknowledge_court() -> bool:
	if route!="official" or beat!=3:return false
	beat=4
	return true

func set_cinematic(value: String) -> bool:
	if route!="dark" or beat!=1 or value not in ["fade","exterior"]:return false
	cinematic=value
	beat=3
	return true

func board_boat() -> bool:
	# Ordinary harbor arrival is a narrative transition, not an escape puzzle.
	if route!="dark" or beat!=3 or harbor_boarded:return false
	harbor_boarded=true
	return true

func reflect(value: String) -> bool:
	if route!="dark" or beat!=3 or not harbor_boarded or value not in ["accept","distance"]:return false
	reflection=value
	beat=4
	return true

func finish() -> bool:
	if beat!=4 or route not in ["official","dark"] or not ending.is_empty():return false
	ending=route
	beat=5
	return true

func record() -> Dictionary:
	return {"version":1,"started":started,"evidence":evidence.duplicate(),"compared":compared,"route":route,"beat":beat,"cinematic":cinematic,"puzzle_step":puzzle_step,"mistakes":mistakes,"harbor_boarded":harbor_boarded,"reflection":reflection,"ending":ending}

func valid_integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=low and value<=high and value==int(value)

func restore(data: Variant) -> bool:
	# Replay a temporary candidate through the same guards instead of trusting
	# serialized phases. Nothing is assigned until every field is consistent.
	if not data is Dictionary or not CheckpointIO.is_v1(data.get("version")):return false
	if data.size()!=record().size():return false
	for key in record():
		if not data.has(key):return false
	for key in ["started","compared","harbor_boarded"]:
		if not data[key] is bool:return false
	for key in ["route","cinematic","reflection","ending"]:
		if not data[key] is String:return false
	if not data.evidence is Array:return false
	if not valid_integer(data.beat,0,5):return false
	if not valid_integer(data.puzzle_step,0,SYMBOLS.size()) or not valid_integer(data.mistakes,0,3):return false

	var candidate=get_script().new()
	if data.started and not candidate.start(true):return false
	# No detailed challenge history is saved. Replay a reachable equivalent:
	# the recorded number of wrong answers at step zero, then the correct
	# prefix. Counts, evidence order and all committed narrative choices remain.
	for i in range(int(data.mistakes)):
		if not candidate.choose_symbol("square"):return false
	for i in range(int(data.puzzle_step)):
		if not candidate.choose_symbol(SYMBOLS[i]):return false
	for id in data.evidence:
		if not id is String or not candidate.collect(id):return false
	if data.compared and not candidate.compare():return false
	if not data.route.is_empty() and not candidate.choose_route(data.route):return false
	if data.route=="official":
		# The unchanged v1 format already recorded beats 4/5 for filed or
		# completed referrals. Replay their equivalent transitions in memory;
		# old checkpoints therefore retain their exact records and never force
		# a completed player back into the added courtroom sequence.
		if data.beat>=2 and not candidate.submit_official():return false
		if data.beat>=3 and not candidate.testify_official():return false
		if data.beat>=4 and not candidate.acknowledge_court():return false
	if not data.cinematic.is_empty() and not candidate.set_cinematic(data.cinematic):return false
	if data.harbor_boarded and not candidate.board_boat():return false
	if not data.reflection.is_empty() and not candidate.reflect(data.reflection):return false
	if not data.ending.is_empty() and not candidate.finish():return false

	# JSON numbers may deserialize as floats. Normalize only the bounded
	# integer fields already validated above; reject every other mismatch.
	var normalized: Dictionary=data.duplicate(true)
	for key in ["version","beat","puzzle_step","mistakes"]:
		normalized[key]=int(data[key])
	if candidate.record()!=normalized:return false
	for key in record():
		if key!="version":set(key,candidate.get(key))
	return true

func save_to(path: String=PATH) -> bool:
	var serialized:=JSON.stringify(record())
	if OS.has_feature("web") and path==PATH:
		return JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(KEY)+","+JSON.stringify(serialized)+");return 'saved';}catch(e){return 'failed';}})()")=="saved"
	return CheckpointIO.write_text(path,serialized)

func load_from(path: String=PATH) -> bool:
	var serialized
	if OS.has_feature("web") and path==PATH:
		serialized=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
	elif FileAccess.file_exists(path):serialized=FileAccess.get_file_as_string(path)
	if serialized==null:return false
	var parser:=JSON.new()
	if not serialized is String or parser.parse(serialized)!=OK:return false
	return restore(parser.data)
