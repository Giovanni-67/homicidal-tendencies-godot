extends RefCounted
const KEY="homicidal-tendencies-godot.forensics.v1"
const FACTS={
	"r3_slide":"R3: angular red-brown grains and blue fibres with parallel grooves, resolved at 400x.",
	"control_slide":"T-19 reference: blue packing fibres with regular longitudinal grooves.",
	"obverse":"Packet label: R3 residue / C9 field duplicate. This is not Q442.",
	"reverse":"Reverse label: T-19 packing stock / retained reference.",
	"photos":"The field tag and packing-reference photograph both carry C9; their blue bands share a pattern."
}
const CONNECTIONS={"morphology":"The R3 and T-19 fibres share a visible structure; resemblance does not establish a unique source.","provenance":"The packet and photographic C9 markings agree; R3 and Q442 are distinct items."}
var findings: Array[String]=[]
var comparisons: Array[String]=[]
var rejected:=false
var submitted:=false
var corrected:=false
func add(id: String) -> bool:
	if not FACTS.has(id) or id in findings:return false
	findings.append(id);return true
func slide(id: String, magnification: int, focus: float, observation: int) -> bool:
	if id not in ["r3","control"] or magnification!=400:return false
	var target:=.64 if id=="r3" else .32
	if absf(focus-target)>.065 or observation!=(0 if id=="r3" else 1):return false
	return add(id+"_slide")
func inspect(yaw: float, zoom: float) -> bool:
	if zoom<1.7:return false
	var angle:=absf(wrapf(yaw,-180,180))
	if angle<22:return add("obverse")
	if angle>158:return add("reverse")
	return false
func compare(id: String) -> bool:
	var required={"morphology":["r3_slide","control_slide"],"provenance":["obverse","reverse","photos"]}
	if not required.has(id) or id in comparisons:return false
	for fact in required[id]:
		if fact not in findings:return false
	comparisons.append(id);return true
func report(hypothesis: String) -> bool:
	if submitted:return false
	if hypothesis=="blood":
		if rejected or "r3_slide" not in findings or "obverse" not in findings:return false
		rejected=true;return true
	if hypothesis!="survey" or comparisons.size()!=2:return false
	submitted=true;corrected=rejected;return true
func hint(tier: int) -> String:
	if submitted:return "Harry: A result has limits. Keep the correction and the original findings on the record."
	if "obverse" not in findings or "reverse" not in findings:return ["Harry: A container has more than one side.","Harry: Read both sides of the retained packet. Its stock reference matters.","Harry: Turn the packet over and bring each label close enough to read."][tier]
	if "r3_slide" not in findings or "control_slide" not in findings:return ["Harry: Color is an impression. Look for structure.","Harry: Compare the retained sample with the packing reference. Each slide needs its own focus.","Harry: At the highest power, look at the grain edges and the grooves on the blue fibres."][tier]
	if "photos" not in findings:return "Harry: The photographs are independent records of the packaging. Check their markings."
	return "Harry: Connect shape to the reference, and the packet's identifiers to the photographs. A resemblance isn't an identity or a motive."
func record() -> Dictionary:
	return {"version":1,"findings":findings,"comparisons":comparisons,"rejected":rejected,"submitted":submitted,"corrected":corrected}
func restore(d: Variant) -> bool:
	if not d is Dictionary or d.get("version")!=1 or not d.get("findings") is Array or not d.get("comparisons") is Array:return false
	for k in ["rejected","submitted","corrected"]:
		if not d.get(k) is bool:return false
	var candidate=get_script().new()
	for id in d.findings:
		if not id is String or not candidate.add(id):return false
	for id in d.comparisons:
		if not id is String or not candidate.compare(id):return false
	if d.rejected and not candidate.report("blood"):return false
	if d.submitted and not candidate.report("survey"):return false
	if d.corrected!=candidate.corrected:return false
	findings.assign(candidate.findings);comparisons.assign(candidate.comparisons)
	rejected=candidate.rejected;submitted=candidate.submitted;corrected=candidate.corrected
	return true
func save_to(path: String="user://forensics.json") -> bool:
	var s:=JSON.stringify(record())
	if OS.has_feature("web") and path=="user://forensics.json":
		return JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(KEY)+","+JSON.stringify(s)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(s);return f.get_error()==OK
func load_from(path: String="user://forensics.json") -> bool:
	var s
	if OS.has_feature("web") and path=="user://forensics.json":s=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(KEY)+");}catch(e){return null;}})()")
	elif FileAccess.file_exists(path):s=FileAccess.get_file_as_string(path)
	return false if s==null else restore(JSON.parse_string(s))
