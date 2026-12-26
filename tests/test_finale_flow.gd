extends SceneTree
const Flow = preload("res://scripts/finale_flow.gd")
const State = preload("res://scripts/finale_state.gd")

class Prior extends RefCounted:
	var ended := false
	var outcome := "record"
	var repaired := false

class Host extends Node:
	var story := Prior.new()
	var title := ""
	var body := ""
	var choices: Array = []
	var scene := ""
	var scene_events: Array[String] = []
	var writes := 0
	var notices: Array[String] = []
	func action(label: String, callback: Callable) -> Dictionary:
		return {"label":label,"call":callback}
	func show_panel(next_title: String, next_body: String, next_choices: Array, _document: bool=false) -> void:
		title=next_title;body=next_body;choices=next_choices
	func close_panel() -> void:
		title="";body="";choices=[]
	func show_main_menu() -> void:
		title="TITLE";body="";choices=[]
	func notify(message: String) -> void:
		notices.append(message)
	func record_storage_result(id: String, ok: bool) -> void:
		if id=="finale" and ok:writes+=1
	func enter_finale_scene(kind: String) -> void:
		if scene!=kind:scene=kind;scene_events.append(kind)
	func leave_finale_scene() -> void:
		if not scene.is_empty():scene="";scene_events.append("leave")
	func labels() -> Array:
		return choices.map(func(c):return c.label)
	func select(label: String) -> bool:
		for c in choices:
			if c.label==label:c.call.call();return true
		return false

var failures := 0
func check(value: bool, message: String) -> void:
	if not value:failures+=1;push_error(message)
func _initialize() -> void:call_deferred("verify")

func gather(host: Host, flow: RefCounted, state: RefCounted, wrong: bool=false) -> void:
	flow.notebook()
	check(not ("Mercer" in host.body),"Empty notebook omits uncollected evidence details")
	check(flow.offer_source("ledger") and host.title=="THE LAST LEDGER / LEDGER" and state.evidence.is_empty(),"Physical ledger reader does not automatically collect")
	check(host.select("Record the ledger") and state.evidence==["ledger"],"Explicit ledger record")
	var writes:=host.writes
	check(flow.offer_source("ledger") and not ("Record the ledger" in host.labels()) and host.writes==writes,"Recorded ledger is read-only on revisit")
	check(flow.offer_source("account") and host.title=="THE LAST LEDGER / QUIET OBSERVATION","Telephone starts pre-route quiet observation")
	check(not ("Record the account" in host.labels()) and state.beat==0,"Account withheld until abstract observation completes")
	if wrong:
		check(host.select("Square"),"Wrong abstract symbol accepted")
		check(host.select("Square"),"Second wrong abstract symbol accepted")
		check(host.select("Square") and state.puzzle_step==0 and state.mistakes==3,"Bounded mismatch can recover")
	for symbol in ["Circle","Diamond","Square"]:
		check(host.select(symbol),"Actual symbol action: "+symbol)
	check(state.puzzle_step==3 and state.beat==0 and not ("account" in state.evidence) and host.title=="THE LAST LEDGER / ACCOUNT","Observation completion opens account without recording it or advancing route")
	check(host.select("Record the account") and "account" in state.evidence,"Explicit account record")
	flow.notebook()
	check(not ("Harbor referral" in host.body) and not state.compared,"Notebook contains only earned records")
	flow.select_route("official")
	check(state.route.is_empty(),"Route cannot be selected before comparison")
	check(flow.offer_source("referral") and host.select("Record the referral"),"Explicit referral record")
	flow.notebook()
	check(host.select("Compare the three recorded sources") and state.compared,"Compare all three independent sources")
	check(host.select("Continue The Last Ledger") and host.title=="THE LAST LEDGER / YOUR DECISION","Comparison unlocks route view")

func verify() -> void:
	var host:=Host.new()
	var state:=State.new()
	var flow:=Flow.new(host,state)
	flow.open_reference()
	check(not state.started and host.writes==0,"Prior chapter gate blocks start")
	host.story.ended=true
	flow.open_reference()
	check(state.started and host.writes==1,"Explicit fourth-chapter start records state")
	gather(host,flow,state,true)
	check(host.select("Refer the corroborated record") and state.route=="official" and state.beat==1,"Official route selected")
	check(host.select("File the corroborated referral") and state.beat==2 and host.scene=="courtroom","Official referral enters expert testimony")
	check(host.title=="THE LAST LEDGER / EXPERT TESTIMONY" and "not a verdict" in host.body,"Expert describes evidence limits")
	var reload:=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Testimony checkpoint round trips")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="courtroom" and host.scene_events==["courtroom"],"Testimony resumes without rebuilding the scene")
	check(host.select("Give the expert testimony") and state.beat==3 and host.scene=="courtroom_outcome","Testimony enters custody decision")
	check("custody" in host.body.to_lower() and "not a conviction" in host.body,"Court distinguishes custody from conviction")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Court outcome checkpoint round trips")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="courtroom_outcome" and host.scene_events==["courtroom","courtroom_outcome"],"Court decision resumes without rebuilding")
	check(host.select("Acknowledge the court outcome") and state.beat==4 and host.scene.is_empty(),"Court acknowledgment leaves stage")
	check(host.select("Close The Last Ledger") and state.beat==5 and state.ending=="official","Official ending completed")
	check(host.scene_events==["courtroom","courtroom_outcome","leave"] and host.story.outcome=="record" and not host.story.repaired,"Official path uses only courtroom and preserves earlier decision")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Official state round trips")
	var finished:=state.record()
	var saved_writes:=host.writes
	check(host.select("Review courtroom aftermath") and host.scene=="courtroom" and state.record()==finished,"Completed official review is optional and read-only")
	flow.resume()
	check(host.title=="THE LAST LEDGER / EXPERT TESTIMONY","Review resume stays on selected page")
	check(host.select("Continue to court outcome") and host.scene=="courtroom_outcome","Read-only review shows court decision")
	check(host.select("Return to ending") and host.scene.is_empty() and host.title=="THE LAST LEDGER / ON THE RECORD","Review returns to completed ending")
	check(state.record()==finished and host.writes==saved_writes,"Review does not mutate or save")
	# Legacy v1 beat4 and beat5 records predate the new courtroom sequence.
	var legacy:=finished.duplicate(true)
	legacy.beat=4;legacy.ending=""
	var old:=State.new()
	check(old.restore(legacy),"Legacy official beat4 remains valid")
	flow=Flow.new(host,old);flow.resume()
	check(host.title=="THE LAST LEDGER / AFTERMATH" and host.scene.is_empty(),"Legacy pending aftermath does not force courtroom replay")
	check(host.select("Close The Last Ledger") and old.ending=="official","Legacy pending aftermath can complete")
	old=State.new();check(old.restore(finished),"Legacy official beat5 remains valid")
	flow=Flow.new(host,old);flow.resume()
	check(host.title=="THE LAST LEDGER / ON THE RECORD" and host.scene.is_empty(),"Legacy completed ending does not force courtroom replay")
	host.free()
	host=Host.new();host.story.ended=true;host.story.outcome="leverage";host.story.repaired=true
	state=State.new();flow=Flow.new(host,state);flow.open_reference()
	gather(host,flow,state)
	check(host.select("Choose private reckoning") and state.route.is_empty(),"Dark confirmation does not commit route")
	check(host.select("Proceed with the private choice") and state.beat==1 and host.scene=="dark_room","Dark choice enters separate room")
	flow.resume()
	check(host.scene_events==["dark_room"],"Resuming a room does not rebuild its scene")
	check(host.select("Cut to exterior") and state.beat==3 and host.scene=="harbor","Framing cuts directly to ordinary harbor arrival")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Harbor-before-boarding checkpoint reloads")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.labels()==["Board the boat"] and host.scene_events==["dark_room","harbor"],"Resume reconstructs the actual harbor arrival")
	check(host.labels()==["Board the boat"] and state.puzzle_prompt().is_empty(),"No symbol challenge after the outcome")
	check(host.select("Board the boat") and state.harbor_boarded and host.scene=="boat","Ordinary boarding is a distinct persisted beat")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Boarded harbor checkpoint reloads")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="boat" and host.scene_events==["dark_room","harbor","boat"] and host.labels().size()==2,"Resume gives only the existing reflection choices after boarding")
	check(host.select("Accept responsibility for your choice") and state.beat==4 and host.scene.is_empty(),"Reflection leaves scene")
	check("handed over Cruz's earlier copy late" in host.body,"Aftermath reads earlier repaired route")
	check(host.select("Close The Last Ledger") and state.ending=="dark" and state.beat==5,"Dark ending completed")
	check(host.scene_events==["dark_room","harbor","boat","leave"] and host.story.outcome=="leverage" and host.story.repaired,"Dark route scenes and prior decision preserved")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Dark state round trips")
	host.free()
	print("FINALE FLOW / BOTH ROUTES: ",failures," failures")
	quit(0 if failures==0 else 1)
