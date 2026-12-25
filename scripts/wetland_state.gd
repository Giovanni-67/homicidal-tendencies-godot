extends RefCounted
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const ComparisonProgress = preload("res://scripts/comparison_progress.gd")
const COMPARISON_REQUIREMENTS := ["cooler_tag","survey_log"]
const KEY := "homicidal-tendencies-godot.wetland.v1"
var definition: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/wetland.json"))
var evidence: Array[String]=[]
var compared := false
var premature := false
var finding := false
var completed := false
var escorted := false
var seen := false
var catches := 0
var location := "metro"
func collect(id: String) -> bool:
	if not definition.documents.has(id) or id in evidence:return false
	evidence.append(id);return true
func lead_ready(case_state: RefCounted) -> bool:
	return "field_lead" in evidence and case_state.has("file") and case_state.has("lab")
func comparison_progress() -> Dictionary:
	return ComparisonProgress.evaluate(evidence,COMPARISON_REQUIREMENTS,compared)
func compare() -> bool:
	var progress := comparison_progress()
	if progress.collected!=progress.required:return false
	compared=true;return true
func conclude() -> bool:
	if not compared or (premature and "screening" not in evidence):return false
	finding=true;return true
func record() -> Dictionary:
	return {"version":1,"evidence":evidence,"compared":compared,"premature":premature,"finding":finding,"completed":completed,"escorted":escorted,"seen":seen,"catches":catches,"location":location}
func save_to(path: String="user://wetland.json") -> bool:
	var s:=JSON.stringify(record())
	if OS.has_feature("web") and path=="user://wetland.json":
		return JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(KEY)+","+JSON.stringify(s)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
	return CheckpointIO.write_text(path,s)
func load_from(path: String="user://wetland.json") -> bool:
	var s
	if OS.has_feature("web") and path=="user://wetland.json":s=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
	elif FileAccess.file_exists(path):s=FileAccess.get_file_as_string(path)
	if s==null:return false
	var d=JSON.parse_string(s)
	if not d is Dictionary or not CheckpointIO.is_v1(d.get("version")) or not d.get("evidence") is Array:return false
	var candidate=get_script().new()
	for id in d.evidence:
		if not id is String or not candidate.collect(id):return false
	for key in ["compared","premature","finding","completed","escorted","seen"]:
		if not d.get(key) is bool:return false
		candidate.set(key,d[key])
	var n=d.get("catches")
	if not (n is int or n is float) or not is_finite(n) or n<0 or n>100000 or n!=int(n):return false
	if not d.get("location") is String or d.location not in ["metro","swamp","apartment"]:return false
	if candidate.compared and not candidate.compare():return false
	if candidate.finding and not candidate.conclude():return false
	if candidate.completed and not candidate.finding:return false
	if "field_lead" not in candidate.evidence and (candidate.finding or d.location=="swamp"):return false
	for key in ["evidence","compared","premature","finding","completed","escorted","seen"]:set(key,candidate.get(key))
	catches=int(n);location=d.location
	return true
