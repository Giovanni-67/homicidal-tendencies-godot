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
const PERSONAL_SOURCES := {"share":"p06_index","review":"p06_provenance"}
var p06_inferred := false
func personal_branch() -> String:
	for branch in PERSONAL_SOURCES:
		if PERSONAL_SOURCES[branch] in evidence:return branch
	return ""
func personal_source_available(id:String,case_state:RefCounted)->bool:
	return not completed and case_state.stage==5 and "field_lead" in evidence and PERSONAL_SOURCES.get(case_state.hook_choice,"")==id and id in PERSONAL_SOURCES.values()
func _record_personal_source(id:String)->bool:
	if id not in PERSONAL_SOURCES.values() or not personal_branch().is_empty() or "field_lead" not in evidence:return false
	evidence.append(id);return true
func collect_personal_source(id:String,case_state:RefCounted)->bool:
	return personal_source_available(id,case_state) and _record_personal_source(id)
func personal_requirements(branch:String)->Array:
	if branch not in PERSONAL_SOURCES:return []
	var required=["field_lead","cooler_tag","survey_log",PERSONAL_SOURCES[branch]]
	if branch=="review":required.append("screening")
	return required
func personal_progress(branch:String)->Dictionary:
	var requirements=personal_requirements(branch)
	if requirements.is_empty():return {}
	return ComparisonProgress.evaluate(evidence,requirements,p06_inferred)
func _personal_supported(branch:String)->bool:
	if not compared or personal_branch()!=branch or branch.is_empty():return false
	var progress=personal_progress(branch)
	return progress.collected==progress.required
func record_personal_inference(value:String,case_state:RefCounted)->bool:
	if completed or case_state.stage!=5 or p06_inferred or value!="survey_link" or not _personal_supported(case_state.hook_choice):return false
	p06_inferred=true;return true
func can_submit(case_state:RefCounted)->bool:
	return finding and not completed and (case_state.hook_choice.is_empty() or (p06_inferred and personal_branch()==case_state.hook_choice))
func collect(id: String) -> bool:
	if not definition.documents.has(id) or id in evidence or id in PERSONAL_SOURCES.values():return false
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
	var result={"version":1,"evidence":evidence,"compared":compared,"premature":premature,"finding":finding,"completed":completed,"escorted":escorted,"seen":seen,"catches":catches,"location":location}
	if p06_inferred:result["p06_inferred"]=true
	return result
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
		if not id is String:return false
		if id in PERSONAL_SOURCES.values():
			if not candidate._record_personal_source(id):return false
		elif not candidate.collect(id):return false
	for key in ["compared","premature","finding","completed","escorted","seen"]:
		if not d.get(key) is bool:return false
		candidate.set(key,d[key])
	var n=d.get("catches")
	if not (n is int or n is float) or not is_finite(n) or n<0 or n>100000 or n!=int(n):return false
	if not d.get("location") is String or d.location not in ["metro","swamp","apartment"]:return false
	if candidate.compared and not candidate.compare():return false
	if candidate.finding and not candidate.conclude():return false
	if candidate.completed and not candidate.finding:return false
	var inferred=d.get("p06_inferred",false)
	if not inferred is bool:return false
	if inferred and not candidate._personal_supported(candidate.personal_branch()):return false
	if candidate.completed and not candidate.personal_branch().is_empty() and not inferred:return false
	candidate.p06_inferred=inferred
	if "field_lead" not in candidate.evidence and (candidate.finding or d.location=="swamp"):return false
	for key in ["evidence","compared","premature","finding","completed","escorted","seen","p06_inferred"]:set(key,candidate.get(key))
	catches=int(n);location=d.location
	return true
