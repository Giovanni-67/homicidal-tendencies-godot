extends RefCounted
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const ComparisonProgress = preload("res://scripts/comparison_progress.gd")
const KEY := "homicidal-tendencies-godot.story.v1"
var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
var evidence: Array[String]=[]
var compared := false
var reviewed := false
var rash := false
var misjudged := false
var approach := ""
var beat := 0
var outcome := ""
var reactions: Array[String]=[]
var repaired := false
var ended := false
func available(case_state: RefCounted, field: RefCounted) -> bool:
	return case_state.stage==5 and field.completed
func collect(id: String) -> bool:
	if not definition.documents.has(id) or id in evidence:return false
	if id!="callback" and "callback" not in evidence:return false
	evidence.append(id);return true
func comparison_progress() -> Dictionary:
	return ComparisonProgress.evaluate(evidence,definition.documents.keys(),compared)
func compare() -> bool:
	var progress := comparison_progress()
	if progress.collected!=progress.required:return false
	compared=true;return true
func review(correct: bool) -> bool:
	if not compared or not approach.is_empty() or not outcome.is_empty():return false
	if not correct:misjudged=true;reviewed=false;return false
	reviewed=true;return true
func prepare(value: String) -> bool:
	if not reviewed or value not in ["witnessed","private"] or not outcome.is_empty():return false
	approach=value;return true
func advance() -> bool:
	if approach.is_empty() or not outcome.is_empty() or beat>=2:return false
	beat+=1;return true
func decide(value: String) -> bool:
	if beat!=2 or not reviewed or value not in ["record","leverage"] or not outcome.is_empty():return false
	if value=="leverage" and approach!="private":return false
	outcome=value;beat=3;return true
func react(id: String) -> bool:
	if outcome.is_empty() or id not in ["batista","debra","doakes","rita"] or id in reactions:return false
	reactions.append(id);return true
func finish() -> bool:
	if "batista" not in reactions or "rita" not in reactions:return false
	ended=true;return true
func record() -> Dictionary:
	return {"version":1,"evidence":evidence,"compared":compared,"reviewed":reviewed,"rash":rash,"misjudged":misjudged,"approach":approach,"beat":beat,"outcome":outcome,"reactions":reactions,"repaired":repaired,"ended":ended}
func save_to(path: String="user://story.json") -> bool:
	var serialized:=JSON.stringify(record())
	if OS.has_feature("web") and path=="user://story.json":
		return JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(KEY)+","+JSON.stringify(serialized)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
	return CheckpointIO.write_text(path,serialized)
func load_from(path: String="user://story.json") -> bool:
	var serialized
	if OS.has_feature("web") and path=="user://story.json":serialized=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
	elif FileAccess.file_exists(path):serialized=FileAccess.get_file_as_string(path)
	if serialized==null:return false
	return restore(JSON.parse_string(serialized))
func restore(d: Variant) -> bool:
	# Validate into a candidate so a partial/corrupt checkpoint cannot erase progress.
	if not d is Dictionary or not CheckpointIO.is_v1(d.get("version")) or not d.get("evidence") is Array or not d.get("reactions") is Array:return false
	var candidate=get_script().new()
	if not d.evidence.is_empty() and (not d.evidence[0] is String or d.evidence[0]!="callback"):return false
	for id in d.evidence:
		if not id is String or not candidate.collect(id):return false
	for key in ["compared","reviewed","rash","misjudged","repaired","ended"]:
		if not d.get(key) is bool:return false
		candidate.set(key,d[key])
	if not d.get("approach") is String or not d.get("outcome") is String:return false
	if d.approach not in ["","witnessed","private"] or d.outcome not in ["","record","leverage"]:return false
	var n=d.get("beat")
	if not (n is int or n is float) or not is_finite(n) or n<0 or n>3 or n!=int(n):return false
	candidate.approach=d.approach;candidate.outcome=d.outcome;candidate.beat=int(n)
	if candidate.compared and not candidate.compare():return false
	if candidate.reviewed and not candidate.compared:return false
	if (not candidate.approach.is_empty() or candidate.beat>0) and not candidate.reviewed:return false
	if candidate.beat>0 and candidate.approach.is_empty():return false
	if candidate.outcome.is_empty()!=(candidate.beat<3):return false
	for id in d.reactions:
		if not id is String or not candidate.react(id):return false
	if candidate.outcome=="leverage" and candidate.approach!="private":return false
	if candidate.repaired and candidate.outcome!="leverage":return false
	if candidate.ended and not candidate.finish():return false
	for key in record():
		if key!="version":set(key,candidate.get(key))
	return true
