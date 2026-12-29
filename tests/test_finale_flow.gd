extends SceneTree
const Flow = preload("res://scripts/finale_flow.gd")
const State = preload("res://scripts/finale_state.gd")

class Prior extends RefCounted:
	var ended := false
	var outcome := "record"
	var repaired := false

class Host extends Node:
	var story := Prior.new()
	var review_session := false
	func is_private_review_session() -> bool:return review_session
	var title := ""
	var active_dialog: String:
		get: return title
	var body := ""
	var choices: Array = []
	var scene := ""
	var scene_events: Array[String] = []
	var harbor_presentation: Array[String] = []
	var writes := 0
	var notices: Array[String] = []
	func action(label: String, callback: Callable) -> Dictionary:
		return {"label":label,"call":callback}
	func show_panel(next_title: String, next_body: String, next_choices: Array, _document: bool=false) -> void:
		title=next_title;body=next_body;choices=next_choices
	func show_finale_notebook(next_body:String,next_choices:Array)->void:
		show_panel("THE LAST LEDGER / NOTEBOOK",next_body,next_choices+[action("Close notebook",close_panel)],true)
	func close_panel() -> void:
		title="";body="";choices=[]
	func show_main_menu() -> void:
		leave_finale_scene()
		title="TITLE";body="";choices=[]
	func notify(message: String) -> void:
		notices.append(message)
	func record_storage_result(id: String, ok: bool) -> void:
		if id=="finale" and ok:writes+=1
	func enter_finale_scene(kind: String) -> void:
		if scene!=kind:scene=kind;scene_events.append(kind)
	func leave_finale_scene() -> void:
		if not scene.is_empty():scene="";scene_events.append("leave")
	func present_harbor_transition(kind: String) -> void:
		harbor_presentation.append(kind)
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

# These are fictional dossier display fields, not additional evidence gates.
# Checking source text and notebook output prevents a later edit from silently
# changing a date/reference in only one of the independent records.
func verify_source_records() -> void:
	var host:=Host.new();host.story.ended=true
	var state:=State.new();state.start(true)
	var flow:=Flow.new(host,state)
	var sources: Dictionary=Flow.SOURCES
	var refs: Array[String]=["HA-26-041","HA-26-058"]
	var dates: Array[String]=["2026-10-04","2026-10-29"]
	var story_date:String=load("res://scripts/story_state.gd").new().definition.documents.callback.date.substr(0,10)
	for i in range(refs.size()):
		check(dates[i]<story_date,"Fictional incident date predates the separate follow-up")
		for id in ["referral","ledger"]:
			var exact_row:=refs[i]+" / "+dates[i]
			check(exact_row in sources[id].body and exact_row in sources[id].fact,"Every record and notebook summary consistently pairs the same incident reference with its date: "+id)
		check(dates[i] in sources.account.body and dates[i] in sources.account.fact,"Witness dates appear in the actual attributed account and its notebook entry")
		check(not refs[i] in sources.account.body and not refs[i] in sources.account.fact,"Witness recollection does not invent official report references")
	check("not a finding of responsibility" in sources.referral.body and "cannot establish" in sources.ledger.body and "does not establish" in sources.account.body,"All three source readers clearly distinguish their evidence limits")
	flow.notebook()
	check(not "HA-26-" in host.body and not "2026-10-" in host.body and not "Mercer" in host.body,"Uncollected dossiers reveal no case identifiers, dates or suspect")
	check(flow.offer_source("referral") and "HA-26-041 / 2026-10-04" in host.body and "HA-26-058 / 2026-10-29" in host.body and state.evidence.is_empty(),"Actual referral reader exposes both reference/date pairs without automatically recording anything")
	check(state.collect("referral"),"Referral fixture")
	flow.notebook()
	check("HA-26-041 / 2026-10-04" in host.body and "HA-26-058 / 2026-10-29" in host.body and not "RETAINED LEDGER" in host.body and not "ATTRIBUTED WITNESS ACCOUNT" in host.body,"Only earned referral facts are visible")
	check(flow.offer_source("ledger") and "HA-26-041 / 2026-10-04" in host.body and "HA-26-058 / 2026-10-29" in host.body and state.evidence==["referral"],"Actual archive reader independently shows matching pairs before collection")
	check(state.collect("ledger"),"Ledger fixture")
	flow.notebook()
	check("RETAINED LEDGER" in host.body and not "ATTRIBUTED WITNESS ACCOUNT" in host.body and not "MATCHED SOURCES" in host.body,"Archive details do not expose any uncollected witness account or completed comparison")
	var before_account:=state.record()
	check(flow.offer_source("account") and host.title==Flow.PHONE_TITLE and not "2026-10-04" in host.body and not "2026-10-29" in host.body,"The phone inbox does not expose the unread witness dates")
	check(state.record()==before_account and host.writes==0,"Opening the saved message does not record new evidence")
	check(host.select("Read Cruz's message transcript") and host.title==Flow.ACCOUNT_TITLE and "2026-10-04" in host.body and "2026-10-29" in host.body and not "HA-26-" in host.body and state.evidence==["referral","ledger"],"Actual attributed account reader displays the dates, not invented official identifiers")
	check(state.record()==before_account and host.writes==0,"Reading the witness dates does not record or compare any evidence")
	check(state.record_reviewed_account() and state.compare(),"Existing explicit three-source comparison gate remains")
	var before:=state.record()
	flow.notebook()
	check(host.body.begins_with("COMPARISON STATUS\n3 / 3") and "MATCHED SOURCES" in host.body.split("CONFIRMED RECORDS / ATTRIBUTED ACCOUNTS")[0],"Completed comparison appears at the top of the reader, before the long source list")
	check("HA-26-041 / 2026-10-04" in host.body and "HA-26-058 / 2026-10-29" in host.body and "not a verdict" in host.body and "does not establish" in host.body,"Comparison presents actual matching fields and bounded conclusion, not proof of guilt")
	check(state.record()==before and host.writes==0,"Displaying source details and comparison never mutates checkpoints")
	host.free()

func gather(host: Host, flow: RefCounted, state: RefCounted, wrong: bool=false) -> void:
	flow.notebook()
	check(not ("Mercer" in host.body),"Empty notebook omits uncollected evidence details")
	check(flow.offer_source("ledger") and host.title=="THE LAST LEDGER / LEDGER" and state.evidence.is_empty(),"Physical ledger reader does not automatically collect")
	check(host.select("Record the ledger") and state.evidence==["ledger"],"Explicit ledger record")
	var writes:=host.writes
	check(flow.offer_source("ledger") and not ("Record the ledger" in host.labels()) and host.writes==writes,"Recorded ledger is read-only on revisit")
	# The former symbol counts must still load and survive, but an older
	# save halfway through that exercise can review the same saved message.
	if wrong:
		check(state.choose_symbol("circle") and state.choose_symbol("square") and state.puzzle_step==1 and state.mistakes==1,"Legacy partial observation fixture remains valid")
		check(flow.save(),"Persist a legacy partially reviewed account")
	writes=host.writes
	var before_phone: Dictionary=state.record()
	check(flow.offer_source("account") and host.title=="THE LAST LEDGER / ANSWERING MACHINE","Physical telephone opens its saved message, not a symbol matching game")
	check(host.labels()==["Read Cruz's message transcript","Put down receiver"] and "Transcript" in host.body and "voice playback" in host.body.to_lower(),"Phone offers accessible transcript and honest audio availability")
	check(state.record()==before_phone and host.writes==writes,"Opening answering machine writes nothing")
	flow.record_source("account")
	check(state.record()==before_phone and host.writes==writes,"Inbox cannot directly record an unread account")
	check(host.select("Read Cruz's message transcript") and host.title=="THE LAST LEDGER / ACCOUNT","Deliberate transcript action opens the authored message")
	check(Flow.SOURCES.account.body in host.body and "TRANSCRIPT" in host.body and "Record the account" in host.labels(),"Reviewed message includes exactly the real attributed account")
	check(state.record()==before_phone and host.writes==writes,"Reading is not automatic evidence, gate completion or a route choice")
	check(host.select("Return to answering machine"),"Read-only back navigation returns to saved message")
	check(host.select("Put down receiver") and host.title.is_empty() and state.record()==before_phone,"Leaving a message unread/unfiled preserves checkpoint")
	flow.record_source("account")
	check(state.record()==before_phone and host.writes==writes,"Stale review cannot record after leaving the telephone")
	check(flow.offer_source("account") and host.select("Read Cruz's message transcript"),"Reopen transcript for a pause regression check")
	host.show_panel("PAUSED","",[])
	flow.record_source("account")
	check(state.record()==before_phone and host.writes==writes,"Paused or replaced transcript cannot dispatch a stale Record action")
	check(flow.offer_source("account") and host.select("Read Cruz's message transcript") and host.select("Record the account"),"Read actual transcript and explicitly record the account")
	check(state.evidence==["ledger","account"] and state.puzzle_step==3 and state.mistakes==before_phone.mistakes and state.beat==0 and host.writes==writes+1,"One deliberate record commits only the account and compatible completion flag")
	var after_phone: Dictionary=state.record()
	check(flow.offer_source("account") and host.select("Read Cruz's message transcript"),"Recorded account can be reread")
	check(not ("Record the account" in host.labels()) and "RECORDED COPY" in host.body and host.writes==writes+1 and state.record()==after_phone,"Recorded transcript revisit is read-only")
	check(host.select("Put down receiver"),"Close the recorded message")

	flow.notebook()
	check(not ("Harbor referral" in host.body) and not state.compared,"Notebook contains only earned records")
	flow.select_route("official")
	check(state.route.is_empty(),"Route cannot be selected before comparison")
	check(flow.offer_source("referral") and host.select("Record the referral"),"Explicit referral record")
	flow.notebook()
	check(host.select("Compare the three recorded sources") and state.compared,"Compare all three independent sources")
	check(host.select("Continue The Last Ledger") and host.title=="THE LAST LEDGER / YOUR DECISION","Comparison unlocks route view")

# Prior choices are immutable and must be described accurately even after a
# private ending declined the offered official referral.
func verify_prior_decision_wording() -> void:
	for route in ["official","dark"]:
		var reflections: Array=[""] if route=="official" else ["accept","distance"]
		for reflection in reflections:
			for prior in [["record",false,"Cruz's earlier statement was made available for independent review."],["leverage",false,"Cruz's earlier copy was retained privately."],["leverage",true,"Cruz's earlier copy was handed over late."]]:
				var host:=Host.new();host.story.ended=true;host.story.outcome=prior[0];host.story.repaired=prior[1]
				var state:=State.new()
				check(state.start(true) and state.collect("referral") and state.collect("ledger") and state.record_reviewed_account() and state.compare() and state.choose_route(route),"Reach valid prior-choice fixture")
				if route=="official":check(state.submit_official() and state.testify_official() and state.acknowledge_court(),"Reach official aftermath")
				else:check(state.set_cinematic("fade") and state.board_boat() and state.reflect(reflection),"Reach actual private harbor aftermath")
				var flow:=Flow.new(host,state)
				var before:=state.record()
				flow.resume()
				check(prior[2] in host.body and "Earlier Second Signature case record:" in host.body and not "review checkpoint" in host.body and not "new referral" in flow.previous_decision().to_lower(),"Earlier case record distinguishes the actual prior choice from later referral: "+str([route,reflection,prior[0],prior[1]]))
				host.review_session=true
				flow.resume()
				check(prior[2] in host.body and "prior record included in this review checkpoint" in host.body and not ("You put Cruz" in host.body or "You retained Cruz" in host.body or "You handed over Cruz" in host.body),"Private review acknowledges the seeded prior record, not choices made by the current player")
				host.review_session=false
				flow.resume()
				check(("The corroborated packet has been referred" if route=="official" else "You chose a private outcome rather than the available official referral") in host.body,"Actual chosen route remains explicit")
				check(state.record()==before and host.writes==0 and host.story.outcome==prior[0] and host.story.repaired==prior[1],"Reading aftermath preserves both case records")
				check(state.finish(),"Finish valid aftermath fixture")
				before=state.record();flow.resume()
				check(prior[2] in host.body and state.record()==before and host.writes==0,"Read-only completed ending retains accurate earlier choice")
				host.free()

func verify() -> void:
	verify_source_records()
	verify_prior_decision_wording()
	var host:=Host.new()
	var state:=State.new()
	var flow:=Flow.new(host,state)
	flow.open_reference()
	check(not state.started and host.writes==0 and "No completed earlier decision" in flow.previous_decision(),"Prior chapter gate blocks start and never attributes an incomplete earlier decision")
	host.story.ended=true
	flow.open_reference()
	check(state.started and host.writes==1,"Explicit fourth-chapter start records state")
	gather(host,flow,state,true)
	check(host.select("Refer the corroborated record") and state.route=="official" and state.beat==1,"Official route selected")
	check(host.select("File the corroborated referral") and state.beat==2 and host.scene=="courtroom","Official referral enters expert testimony")
	check(host.title=="THE LAST LEDGER / EXPERT TESTIMONY" and "not a verdict" in host.body,"Expert describes evidence limits")
	check("At the witness stand" in host.body and not "takes the witness stand" in host.body,"Static standing scene uses wording consistent with the actual pose")
	var reload:=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Testimony checkpoint round trips")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="courtroom" and host.scene_events==["courtroom"],"Testimony resumes without rebuilding the scene")
	check(host.select("Give the expert testimony") and state.beat==3 and host.scene=="courtroom_outcome","Testimony enters custody decision")
	check("custody" in host.body.to_lower() and "not a conviction" in host.body,"Court distinguishes custody from conviction")
	check("respondent" in host.body.to_lower() and "awaits" in host.body.to_lower() and not "accompanies Mercer from" in host.body,"Court outcome identifies seated Mercer and static officer without claiming unseen motion")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Court outcome checkpoint round trips")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="courtroom_outcome" and host.scene_events==["courtroom","courtroom_outcome"],"Court decision resumes without rebuilding")
	check(host.select("Acknowledge the court outcome") and state.beat==4 and host.scene=="courtroom_closing" and host.labels()==["Close The Last Ledger"],"Court acknowledgment retains a quiet closing view without replay")
	check(host.select("Close The Last Ledger") and state.beat==5 and state.ending=="official","Official ending completed")
	check(host.scene_events==["courtroom","courtroom_outcome","courtroom_closing"] and host.story.outcome=="record" and not host.story.repaired,"Official path uses only courtroom and preserves earlier decision")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Official state round trips")
	var finished:=state.record()
	var saved_writes:=host.writes
	check(host.select("Review courtroom aftermath") and host.scene=="courtroom" and state.record()==finished,"Completed official review is optional and read-only")
	flow.resume()
	check(host.title=="THE LAST LEDGER / EXPERT TESTIMONY","Review resume stays on selected page")
	check(host.select("Continue to court outcome") and host.scene=="courtroom_outcome","Read-only review shows court decision")
	check(host.select("Return to ending") and host.scene=="courtroom_closing" and host.title=="THE LAST LEDGER / ON THE RECORD","Review returns to completed ending")
	check(state.record()==finished and host.writes==saved_writes,"Review does not mutate or save")
	# Legacy v1 beat4 and beat5 records predate the new courtroom sequence.
	var legacy:=finished.duplicate(true)
	legacy.beat=4;legacy.ending=""
	var old:=State.new()
	check(old.restore(legacy),"Legacy official beat4 remains valid")
	flow=Flow.new(host,old);flow.resume()
	check(host.title=="THE LAST LEDGER / AFTERMATH" and host.scene=="courtroom_closing" and host.labels()==["Close The Last Ledger"],"Legacy pending aftermath does not force courtroom replay")
	check(host.select("Close The Last Ledger") and old.ending=="official","Legacy pending aftermath can complete")
	old=State.new();check(old.restore(finished),"Legacy official beat5 remains valid")
	flow=Flow.new(host,old);flow.resume()
	check(host.title=="THE LAST LEDGER / ON THE RECORD" and host.scene=="courtroom_closing","Legacy completed ending does not force courtroom replay")
	host.free()
	host=Host.new();host.story.ended=true;host.story.outcome="leverage";host.story.repaired=true
	state=State.new();flow=Flow.new(host,state);flow.open_reference()
	gather(host,flow,state)
	check(host.select("Choose private reckoning") and state.route.is_empty(),"Dark confirmation does not commit route")
	check(host.select("Proceed with the private choice") and state.beat==1 and host.scene=="dark_room","Dark choice enters separate room")
	flow.resume()
	check(host.scene_events==["dark_room"],"Resuming a room does not rebuild its scene")
	check(host.select("Cut to exterior") and state.beat==3 and host.scene=="harbor","Framing cuts directly to ordinary harbor arrival")
	check(host.harbor_presentation==["arrival_exterior"] and "short cinematic view" in host.body,"Explicit arrival includes a visual-only transition and honest cinematic instructions")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Harbor-before-boarding checkpoint reloads")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.labels()==["Board the boat"] and host.scene_events==["dark_room","harbor"],"Resume reconstructs the actual harbor arrival")
	check(host.harbor_presentation==["arrival_exterior"],"Reopening arrival does not replay or advance presentation")
	check(host.labels()==["Board the boat"] and state.puzzle_prompt().is_empty(),"No symbol challenge after the outcome")
	check(host.select("Board the boat") and state.harbor_boarded and host.scene=="boat","Ordinary boarding is a distinct persisted beat")
	check(host.harbor_presentation==["arrival_exterior","board"],"Explicit boarding adds only the visual handoff")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Boarded harbor checkpoint reloads")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="boat" and host.scene_events==["dark_room","harbor","boat"] and host.labels().size()==2,"Resume gives only the existing reflection choices after boarding")
	check(host.select("Accept responsibility for your choice") and state.beat==4 and host.scene=="boat","Acknowledgement keeps the same boat scene behind aftermath")
	check(host.harbor_presentation==["arrival_exterior","board","aftermath"],"Reflection to aftermath adds only the visual handoff")
	check("Cruz's earlier copy was handed over late" in host.body,"Aftermath reads earlier repaired route")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Aftermath checkpoint reloads without changing the recorded reflection")
	state=reload;flow=Flow.new(host,state);flow.resume()
	check(host.scene=="boat" and host.scene_events==["dark_room","harbor","boat"],"Resumed aftermath keeps the actual anchored boat scene")
	check(host.harbor_presentation==["arrival_exterior","board","aftermath"],"Resumed aftermath does not replay a visual transition")
	check(host.select("Close The Last Ledger") and state.ending=="dark" and state.beat==5,"Dark ending completed")
	check(host.scene=="boat" and host.scene_events==["dark_room","harbor","boat"],"Completion retains harbor framing until explicit title exit")
	check(host.select("Return to title") and host.title=="TITLE","Explicit title action retires the scenic stage")
	check(host.scene_events==["dark_room","harbor","boat","leave"] and host.story.outcome=="leverage" and host.story.repaired,"Dark route scenes and prior decision preserved")
	reload=State.new()
	check(reload.load_from() and reload.record()==state.record(),"Dark state round trips")
	host.free()
	print("FINALE FLOW / BOTH ROUTES: ",failures," failures")
	quit(0 if failures==0 else 1)
