extends RefCounted
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const KEY := "homicidal-tendencies-godot.relationships.v1"
const IDS := ["batista","debra","doakes","masuka"]
const TOPICS := ["custody","correction","signature_record","signature_private","analysis","scrutiny","forensic_returned","forensic_corrected","chronology"]
var rapport := {"batista":0,"debra":0,"doakes":0,"masuka":0}
var responses: Array[String]=[]
var offered: Array[String]=[]
var pending := ""
func valid_event(event: String) -> bool:
	var parts=event.split(":")
	return parts.size()==2 and parts[0] in IDS and parts[1] in TOPICS
func offer(event: String) -> bool:
	if not valid_event(event) or event in offered or event in responses or not pending.is_empty():return false
	offered.append(event);pending=event;return true
func respond(event: String, candid: bool) -> bool:
	if not valid_event(event) or event in responses:return false
	responses.append(event)
	var id=event.get_slice(":",0)
	rapport[id]=clampi(rapport[id]+(1 if candid else -1),-2,2)
	if pending==event:pending=""
	return true
func record() -> Dictionary:
	return {"version":1,"rapport":rapport,"responses":responses,"offered":offered,"pending":pending}
func restore(d: Variant) -> bool:
	if not d is Dictionary or not CheckpointIO.is_v1(d.get("version")) or not d.get("rapport") is Dictionary:return false
	if d.rapport.size()!=IDS.size():return false
	for id in IDS:
		var n=d.rapport.get(id)
		if not (n is int or n is float) or not is_finite(n) or absf(n)>2 or n!=int(n):return false
	for key in ["responses","offered"]:
		if not d.get(key) is Array or d[key].size()>IDS.size()*TOPICS.size():return false
		var seen=[]
		for event in d[key]:
			if not event is String or not valid_event(event) or event in seen:return false
			seen.append(event)
	if not d.get("pending") is String:return false
	if not d.pending.is_empty() and d.pending not in d.offered:return false
	# v0.10.0 could offer a manually answered topic later. Preserve all valid
	# rapport/history and clear only that redundant pending offer.
	var restored_pending="" if d.pending in d.responses else d.pending
	for id in IDS:rapport[id]=int(d.rapport[id])
	responses.assign(d.responses);offered.assign(d.offered);pending=restored_pending
	return true
func save_to(path: String="user://relationships.json") -> bool:
	var s=JSON.stringify(record())
	if OS.has_feature("web") and path=="user://relationships.json":
		return JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(KEY)+","+JSON.stringify(s)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
	return CheckpointIO.write_text(path,s)
func load_from(path: String="user://relationships.json") -> bool:
	var s
	if OS.has_feature("web") and path=="user://relationships.json":s=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
	elif FileAccess.file_exists(path):s=FileAccess.get_file_as_string(path)
	return false if s==null else restore(JSON.parse_string(s))
