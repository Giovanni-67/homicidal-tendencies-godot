extends RefCounted
## Fictional archive review. Deliberately no connection to campaign outcomes.
const CheckpointIO=preload("res://scripts/checkpoint_io.gd")
const KEY="homicidal-tendencies-godot.calibration.v1"
const PATH="user://calibration.json"
const SOURCES={
	"log": {"bench":"K4", "title":"Service log / original", "body":"Run A-16 | Bench K2 | archived\nRun A-17 | Bench K4 | archived\nRun A-18 | Bench K7 | archived", "fact":"Original service log: A-17 is associated with K4."},
	"index": {"bench":"K7", "title":"Archive index / copied record", "body":"Run A-18 | Bench K7 | copied\nRun A-17 | Bench K7 | copied\nRun A-16 | Bench K2 | copied", "fact":"Archive index: A-17 is associated with K7."},
	"repeat": {"bench":"K4", "title":"Independent reference register", "body":"Run A-16 | Bench K2 | verified reference\nRun A-18 | Bench K7 | verified reference\nRun A-17 | Bench K4 | verified reference", "fact":"Independent reference register: A-17 is associated with K4."}
}
const FINDING="The copied index disagrees with the two independent records for A-17. Flag that entry for review; the records do not establish a bench fault or a cause."
var evidence:Array[String]=[]
var compared:=false
var filed:=false

func collect(source:String, row:String) -> bool:
	if filed or compared or not SOURCES.has(source) or source in evidence or row!=SOURCES[source].bench:return false
	evidence.append(source);return true

func compare(disagreement:String) -> bool:
	if compared or filed or evidence.size()!=SOURCES.size() or disagreement!="index":return false
	compared=true;return true

func file_finding(value:String) -> bool:
	if not compared or filed or value!="record_discrepancy":return false
	filed=true;return true

func record() -> Dictionary:return {"version":1,"evidence":evidence.duplicate(),"compared":compared,"filed":filed}

func restore(data:Variant) -> bool:
	if not data is Dictionary or data.size()!=4 or not CheckpointIO.is_v1(data.get("version")) or not data.get("evidence") is Array:return false
	if not data.get("compared") is bool or not data.get("filed") is bool:return false
	var candidate=get_script().new()
	for source in data.evidence:
		if not source is String or not SOURCES.has(source) or not candidate.collect(source,SOURCES[source].bench):return false
	if data.compared and not candidate.compare("index"):return false
	if data.filed and not candidate.file_finding("record_discrepancy"):return false
	evidence.assign(candidate.evidence);compared=candidate.compared;filed=candidate.filed
	return true

func save_to(path:String=PATH) -> bool:
	var serialized:=JSON.stringify(record())
	if OS.has_feature("web") and path==PATH:
		return JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(KEY)+","+JSON.stringify(serialized)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
	return CheckpointIO.write_text(path,serialized)

func load_from(path:String=PATH) -> bool:
	var serialized
	if OS.has_feature("web") and path==PATH:serialized=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
	elif FileAccess.file_exists(path):serialized=FileAccess.get_file_as_string(path)
	if not serialized is String:return false
	var parser:=JSON.new()
	return parser.parse(serialized)==OK and restore(parser.data)
