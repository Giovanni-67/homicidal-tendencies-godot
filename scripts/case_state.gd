extends RefCounted
const WEB_CASE_KEY := "homicidal-tendencies-godot.case.v2"
var stage: int = 0
var suspicion: int = 0
var notes: Array[String] = []
var evidence: Array[String] = []
var comparisons: Array[String] = []
var accused := false
var corrected := false
var trust := 2
var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/case.json"))
func has(id: String) -> bool:
 return id in evidence
func collect(id: String) -> bool:
 if not (definition.documents.has(id) or definition.statements.has(id)) or has(id): return false
 evidence.append(id)
 refresh()
 return true
func refresh() -> void:
 notes.clear()
 for id in evidence:
  notes.append((definition.documents[id] if definition.documents.has(id) else definition.statements[id]).fact)
 if stage<4: stage=0 if evidence.is_empty() else 3 if supported() else 2 if evidence.size()>1 else 1
func compare(id: String) -> bool:
 var pairs := {"identifiers":["file","sample"],"custody":["lab","transfer"],"access":["access","duty","doakes"]}
 if not pairs.has(id): return false
 for clue in pairs[id]:
  if not has(clue): return false
 if id in comparisons: return false
 comparisons.append(id)
 refresh()
 return true
func supported() -> bool:
 return "identifiers" in comparisons and "custody" in comparisons and (has("debra") or has("doakes"))
func can_correct() -> bool:
 return accused and not corrected and "access" in comparisons
func advance(event: String) -> bool:
 if event=="file" or event=="sample": return collect(event)
 if event=="deduce_voss" and stage<4 and has("access") and evidence.size()>=2:
  if accused: return false
  accused=true
  trust=0
  suspicion=1
  refresh()
  return true
 if event=="correct_accusation" and can_correct():
  corrected=true
  trust=1
  return true
 if event=="deduce_transfer" and stage<4 and supported():
  stage=4
  return true
 if event=="report" and stage==4 and (not accused or corrected):
  stage=5
  return true
 return false
func save_to(path: String) -> bool:
 var serialized=JSON.stringify({"version":2,"stage":stage,"evidence":evidence,"comparisons":comparisons,"accused":accused,"corrected":corrected,"trust":trust,"suspicion":suspicion})
 # Godot's browser filesystem sync is asynchronous. Keep this tiny checkpoint
 # synchronous so a refresh immediately after a decision cannot roll it back.
 var browser_case=OS.has_feature("web") and path=="user://case.json"
 var checkpoint_ok=false
 if browser_case:
  checkpoint_ok=JavaScriptBridge.eval("(()=>{try{localStorage.setItem("+JSON.stringify(WEB_CASE_KEY)+","+JSON.stringify(serialized)+");return 'saved';}catch(e){return 'failed';}})()") == "saved"
 var f=FileAccess.open(path,FileAccess.WRITE)
 if f==null: return checkpoint_ok
 f.store_string(serialized)
 var ok=f.get_error()==OK
 f.close()
 return checkpoint_ok if browser_case else ok
func load_from(path: String) -> bool:
 var serialized
 if OS.has_feature("web") and path=="user://case.json":
  serialized=JavaScriptBridge.eval("(()=>{try{return localStorage.getItem("+JSON.stringify(WEB_CASE_KEY)+");}catch(e){return null;}})()")
 if serialized==null:
  if not FileAccess.file_exists(path): return false
  serialized=FileAccess.get_file_as_string(path)
 var d=JSON.parse_string(serialized)
 if not d is Dictionary: return false
 for key in ["stage","suspicion"]:
  var n=d.get(key)
  if not (n is float or n is int) or not is_finite(n) or n!=int(n): return false
 if d.stage<0 or d.stage>5 or d.suspicion<0 or d.suspicion>100: return false
 var candidate=get_script().new()
 if d.get("version")==1:
  if d.stage>=1: candidate.collect("file")
  if d.stage>=3: candidate.collect("sample")
  if d.stage>=4:
   for id in ["lab","transfer","debra"]: candidate.collect(id)
   candidate.compare("identifiers");candidate.compare("custody")
   candidate.stage=int(d.stage)
 elif d.get("version")==2:
  var saved_trust=d.get("trust")
  if not (saved_trust is int or saved_trust is float): return false
  if not is_finite(saved_trust) or saved_trust!=int(saved_trust) or saved_trust<0 or saved_trust>2: return false
  if not d.get("evidence") is Array or not d.get("comparisons") is Array: return false
  for id in d.evidence:
   if not id is String or not candidate.collect(id): return false
  for id in d.comparisons:
   if not id is String or not candidate.compare(id): return false
  if not d.get("accused") is bool or not d.get("corrected") is bool: return false
  if d.accused:
   if not candidate.advance("deduce_voss"): return false
  if d.corrected:
   if not candidate.advance("correct_accusation"): return false
  if d.stage>=4:
   if not candidate.advance("deduce_transfer"): return false
   if d.stage==5 and not candidate.advance("report"): return false
  if candidate.stage!=d.stage or candidate.trust!=d.get("trust") or candidate.suspicion!=d.suspicion: return false
 else: return false
 stage=candidate.stage;evidence=candidate.evidence;comparisons=candidate.comparisons
 accused=candidate.accused;corrected=candidate.corrected;trust=candidate.trust;suspicion=candidate.suspicion
 refresh()
 return true
func hint(tier: int) -> String:
 var hints: Array
 if stage==5: return "The report is filed. You can start a fresh investigation from the main menu."
 if accused and not corrected:
  hints=["An accusation needs a fair review.","What else could explain corridor access?","Compare the security log with the facilities sheet, and ask the detective who observed the crew."]
 elif not has("file") or not has("sample"):
  hints=["Copies can disagree without either telling the whole story.","Find the original request and intake copy.","The request is at your desk; the intake receipt is at Masuka's desk."]
 elif not has("lab") or not has("transfer"):
  hints=["A label is not the same thing as the contents or the route.","Look for independent analysis and a transport record.","Check the lab bench report and the transport copy in the bullpen."]
 elif not (has("debra") or has("doakes")):
  hints=["Records cannot describe everything a person saw.","Ask someone who was there.","Debra and Doakes can give different views of the evening."]
 elif not supported():
  hints=["Collecting facts is only half the work.","Which records describe the same seal?","Use the notebook comparisons to connect identifiers and custody."]
 else: hints=["What explanation survives all the evidence?","Separate a handling error from an intentional act.","Review your hypothesis, then take a supported conclusion to Batista."]
 return hints[clampi(tier,0,2)]
