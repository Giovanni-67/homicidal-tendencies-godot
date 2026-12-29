extends RefCounted
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const WEB_KEY := "homicidal-tendencies-godot.social.v1"
var suspicion := 0.0
var scrutiny := 0.0
var actions_recorded := 0
var question_pending := false
var questions_answered := 0
var work_credits: Array[String]=[]
var allegation_noted := false
var exercise_carried := false
var exercise_seen := false
var exercise_caught := false
var exercise_completed := false
var exercise_unobserved := false
var exercise_catches := 0
var dirty := false
var forensic_events: Array[String]=[]
var chronology_response := ""
func chronology_result(value: String) -> bool:
	if value not in ["share","review"] or not chronology_response.is_empty():return false
	chronology_response=value
	if value=="review":
		suspicion=minf(100,suspicion+8);scrutiny=minf(5,scrutiny+.75)
	else:suspicion=maxf(0,suspicion-6)
	if suspicion>=45:question_pending=true
	dirty=true;return true
func forensic_result(event: String) -> bool:
	if event not in ["returned","corrected"] or event in forensic_events:return false
	if event=="corrected" and "returned" not in forensic_events:return false
	forensic_events.append(event)
	suspicion=clampf(suspicion+(10 if event=="returned" else -10),0,100)
	scrutiny=clampf(scrutiny+(.5 if event=="returned" else -.5),0,5)
	if suspicion>=45:question_pending=true
	dirty=true;return true
var last_action := -1
func observe_action(serial: int) -> void:
	if serial==last_action:return
	last_action=serial;actions_recorded+=1;scrutiny=minf(5,scrutiny+.35)
	suspicion=minf(100,suspicion+12*(1+scrutiny*.1))
	if suspicion>=45:question_pending=true
	dirty=true
func credit_work(id: String) -> bool:
	if id in work_credits:return false
	work_credits.append(id);suspicion=maxf(0,suspicion-14);dirty=true
	return true
func tick(delta: float, normal_work: bool, outstanding_allegation: bool) -> void:
	if outstanding_allegation and not allegation_noted:
		allegation_noted=true;scrutiny=minf(5,scrutiny+1);suspicion=minf(100,suspicion+15);dirty=true
	var floor_value := 15.0 if outstanding_allegation else 0.0
	var next := maxf(floor_value,suspicion-delta*(2.0 if normal_work else .5))
	if not is_equal_approx(next,suspicion):suspicion=next;dirty=true
func answer(explain_work: bool) -> void:
	if not question_pending:return
	questions_answered+=1;question_pending=false
	if explain_work:suspicion=maxf(0,suspicion-20);scrutiny=maxf(0,scrutiny-.2)
	else:suspicion=minf(100,suspicion+10);scrutiny=minf(5,scrutiny+.4)
	dirty=true
func record() -> Dictionary:
	var result={"version":1,"suspicion":suspicion,"scrutiny":scrutiny,"actions_recorded":actions_recorded,"question_pending":question_pending,"questions_answered":questions_answered,"work_credits":work_credits,"allegation_noted":allegation_noted,"exercise_carried":exercise_carried,"exercise_seen":exercise_seen,"exercise_caught":exercise_caught,"exercise_completed":exercise_completed,"exercise_unobserved":exercise_unobserved,"exercise_catches":exercise_catches,"forensic_events":forensic_events}
	if not chronology_response.is_empty():result["chronology_response"]=chronology_response
	return result
func save_to(path: String="user://social.json") -> bool:
	var serialized := JSON.stringify(record())
	var web := OS.has_feature("web") and path=="user://social.json"
	var checkpoint := false
	if web:
		# This export's JavaScript bool is marshalled as an int. A string marker
		# avoids reporting failure after a successful synchronous checkpoint.
		checkpoint=JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(WEB_KEY)+","+JSON.stringify(serialized)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
	var ok := CheckpointIO.write_text(path,serialized)
	ok=checkpoint if web else ok
	if ok:dirty=false
	return ok
func load_from(path: String="user://social.json") -> bool:
	var serialized
	if OS.has_feature("web") and path=="user://social.json":serialized=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(WEB_KEY)+")}catch(e){return null}})()")
	if serialized==null:
		if not FileAccess.file_exists(path):return false
		serialized=FileAccess.get_file_as_string(path)
	var data=JSON.parse_string(serialized)
	if not data is Dictionary or not CheckpointIO.is_v1(data.get("version")):return false
	for key in ["suspicion","scrutiny","actions_recorded","questions_answered","exercise_catches"]:
		var number=data.get(key)
		if not (number is int or number is float) or not is_finite(number) or number<0:return false
		if key not in ["suspicion","scrutiny"] and (number>1000000 or number!=int(number)):return false
	if data.suspicion>100 or data.scrutiny>5:return false
	for key in ["question_pending","allegation_noted","exercise_carried","exercise_seen","exercise_caught","exercise_completed","exercise_unobserved"]:
		if not data.get(key) is bool:return false
	if data.exercise_caught and data.exercise_carried:return false
	if data.exercise_unobserved and not data.exercise_completed:return false
	if not data.get("work_credits") is Array or data.work_credits.size()>9:return false
	var credits: Array[String]=[]
	for id in data.work_credits:
		if not id is String or id not in ["file","sample","lab","transfer","access","duty","debra","doakes","correction"] or id in credits:return false
		credits.append(id)
	var events=data.get("forensic_events",[])
	if not events is Array or events not in [[],["returned"],["returned","corrected"]]:return false
	var response=data.get("chronology_response","")
	if not response is String or response not in ["","share","review"]:return false
	chronology_response=response
	forensic_events.assign(events)
	for key in ["suspicion","scrutiny","actions_recorded","questions_answered","exercise_catches","question_pending","allegation_noted","exercise_carried","exercise_seen","exercise_caught","exercise_completed","exercise_unobserved"]:set(key,data[key])
	work_credits=credits;last_action=-1;dirty=false
	return true
