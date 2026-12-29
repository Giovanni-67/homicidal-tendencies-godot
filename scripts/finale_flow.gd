extends RefCounted
## Original, text-only fourth chapter. The record owns every progression gate.
const SOURCES := {
	"referral": {
		"title": "THE LAST LEDGER / REFERRAL",
		"label": "Harbor referral",
		"location": "Batista at Miami Metro",
		"action": "Record the referral",
		"body": "BATISTA / INDEPENDENT REFERRAL\n\nHARBOR AUTHORITY / CASE CROSS-REFERENCE\nIncident reference / incident date\nHA-26-041 / 2026-10-04\nHA-26-058 / 2026-10-29\n\nAn independent investigator verified both documented fatal incident reports and identified Elias Mercer by name in both. This is a referral, not a finding of responsibility.\n\nBatista: This isn't the missing sample or the survey cooler. Those findings stand. Cruz's earlier account concerned a different omission. Compare her new statement with the retained harbor ledger. Don't turn a name on paper into a verdict.",
		"fact": "Independent referral: Elias Mercer identified in HA-26-041 / 2026-10-04 and HA-26-058 / 2026-10-29. The referral verifies the reports; it does not establish responsibility."
	},
	"ledger": {
		"title": "THE LAST LEDGER / LEDGER",
		"label": "Retained ledger",
		"location": "Laboratory records at Miami Metro",
		"action": "Record the ledger",
		"body": "RETAINED HARBOR LEDGER / ARCHIVE DUPLICATE\n\nRECORDS OFFICE / TRANSCRIBED ENTRIES\nIncident reference / incident date / recorded name\nHA-26-041 / 2026-10-04 / Elias Mercer\nHA-26-058 / 2026-10-29 / Elias Mercer\n\nThe records office confirms that the original entries and their archived duplicate predate the current investigation.\n\nThe ledger establishes an association between Mercer and these record references. It cannot establish motive, responsibility or a verdict by itself. Preserve the duplicate for comparison with the independent sources.",
		"fact": "Independent archive duplicate: HA-26-041 / 2026-10-04 and HA-26-058 / 2026-10-29 both name Elias Mercer. The archive confirms the entries predate this investigation."
	},
	"account": {
		"title": "THE LAST LEDGER / ACCOUNT",
		"label": "Attributed witness account",
		"location": "The apartment telephone",
		"action": "Record the account",
		"body": "ANSWERING MACHINE / CRUZ FOLLOW-UP\n\nElena Cruz: I recognized Mercer when I went to give my statement. I heard him threaten another witness and insist that nobody would believe us. I gave the investigator the two dates I remembered: October fourth and October twenty-ninth, 2026. I can tell you what I witnessed; I won't invent what I did not.\n\nDATES RECALLED / ATTRIBUTED STATEMENT\n2026-10-04\n2026-10-29\n\nHer account identifies Mercer and describes coercion firsthand. She asks for the statement to remain on the record. It does not establish what happened in either fatal incident.",
		"fact": "Cruz identifies Mercer, describes a firsthand threat and recalls 2026-10-04 and 2026-10-29. Her statement is attributed; it does not establish the circumstances of either incident."
	}
}
const SOURCE_IDS := ["referral","ledger","account"]
const PHONE_TITLE := "THE LAST LEDGER / ANSWERING MACHINE"
const ACCOUNT_TITLE := "THE LAST LEDGER / ACCOUNT"
var host: Node
var state: RefCounted
var save_warning := ""
var phone_session_open := false
var account_transcript_open := false
# Optional completed-ending review is intentionally transient, never persisted.
var courtroom_review := 0

func _init(game: Node, record: RefCounted) -> void:
	host=game;state=record

func choice(label: String, fn: Callable, consequential:bool=false) -> Dictionary:
	var entry:Dictionary=host.action(label,fn)
	if consequential:entry["requires_explicit_choice"]=true
	return entry

func panel(title: String, body: String, choices: Array, document: bool = false) -> void:
	if not save_warning.is_empty():body+="\n\n"+save_warning
	host.show_panel(title,body,choices,document)

func save() -> bool:
	var ok: bool=state.save_to()
	if host.has_method("record_storage_result"):host.record_storage_result("finale",ok)
	save_warning="" if ok else "The Last Ledger progress is session-only; storage write failed."
	if not ok:host.notify(save_warning)
	return ok

func previous_decision() -> String:
	# The prior case may come from a review fixture, not choices made by
	# the current player. Describe the actual record without inventing one.
	var context := "Earlier Second Signature case record: "
	if host.has_method("is_private_review_session") and host.is_private_review_session():
		context="Earlier Second Signature case record (prior record included in this review checkpoint): "
	if not host.story.ended:return context+"No completed earlier decision is available."
	if host.story.outcome=="record":
		return context+"Cruz's earlier statement was made available for independent review. That earlier decision still stands."
	if host.story.outcome=="leverage" and host.story.repaired:
		return context+"Cruz's earlier copy was handed over late. That correction remains on record; it does not undo the delay."
	if host.story.outcome=="leverage":
		return context+"Cruz's earlier copy was retained privately. That private debt remains; later events do not erase the choice."
	return context+"No completed earlier decision is available."

func open_reference() -> void:
	if not host.story.ended:
		panel("THE LAST LEDGER / NOT YET AVAILABLE","Complete the current evening before opening the separate referral.",[choice("Back to title",host.show_main_menu)])
		return
	if not state.started:
		if not state.start(host.story.ended):return
		save()
	resume()

# Only the host's physical sources invoke this view. Merely opening or
# revisiting a document is never collection or a route decision.
func offer_source(id: String) -> bool:
	if not state.started or not host.story.ended or id not in SOURCE_IDS or not state.ending.is_empty():return false
	if id=="account":
		if not state.route.is_empty() and id not in state.evidence:return false
		phone_session_open=true
		phone_message()
		return true
	phone_session_open=false
	account_transcript_open=false

	var source: Dictionary=SOURCES[id]
	var body: String=source.body
	var choices: Array=[]
	if id in state.evidence:
		body+="\n\nRECORDED COPY / No new finding."
	elif state.route.is_empty():
		choices.append(choice(source.action,record_source.bind(id)))
	else:
		return false
	choices.append(choice("Return to investigation",host.close_panel))
	panel(source.title,body,choices,true)
	return true

func record_source(id: String) -> void:
	var accepted: bool
	if id=="account":
		# Recording is a distinct action from opening or reading the message.
		# Also reject a stale callback after closing/pausing the actual reader.
		accepted=account_transcript_open and host.active_dialog==ACCOUNT_TITLE and state.record_reviewed_account()
	else:
		accepted=state.collect(id)
	if not accepted:
		host.notify("This source could not be recorded; review the current investigation.")
		return
	phone_session_open=false
	account_transcript_open=false

	var saved := save()
	host.close_panel()
	host.notify("Last Ledger record added. Review the notebook when all three sources are collected." if saved else save_warning)


# No symbol challenge is exposed by the live telephone. The saved witness
# message is deliberately opened as a transcript (there is no compatible
# voice recording of this authored account in the shipped voice manifest).
func phone_message() -> void:
	if not phone_session_open:return
	account_transcript_open=false
	var body="SAVED MESSAGE / ELENA CRUZ FOLLOW-UP\n\nTranscript available. Voice playback is unavailable for this message."
	if "account" in state.evidence:body+="\n\nRECORDED COPY / Review the message again without changing your record."
	else:body+="\n\nRead the attributed account before deciding whether to record it."
	panel(PHONE_TITLE,body,[choice("Read Cruz's message transcript",phone_transcript),choice("Put down receiver",close_phone)])

func phone_transcript() -> void:
	if not phone_session_open or host.active_dialog!=PHONE_TITLE or not state.ending.is_empty():return
	if not state.route.is_empty() and "account" not in state.evidence:return
	account_transcript_open=true
	var source: Dictionary=SOURCES.account
	var body: String="RECORDED MESSAGE / TRANSCRIPT\n\n"+source.body
	var choices: Array=[]
	if "account" in state.evidence:body+="\n\nRECORDED COPY / No new finding."
	else:choices.append(choice(source.action,record_source.bind("account")))
	choices.append(choice("Return to answering machine",phone_message))
	choices.append(choice("Put down receiver",close_phone))
	panel(ACCOUNT_TITLE,body,choices,true)

func close_phone() -> void:
	phone_session_open=false
	account_transcript_open=false
	host.close_panel()

func notebook() -> void:
	# Put the result first so the player's Compare action reveals the actual
	# matched fields without requiring another scroll through earned records.
	var body="COMPARISON STATUS\n"+str(state.evidence.size())+" / 3 independently recorded sources."
	if state.compared:
		body+="\n\nMATCHED SOURCES\nHA-26-041 / 2026-10-04\nHA-26-058 / 2026-10-29\n\nThe independent referral and archive duplicate match on Mercer, the two report references and incident dates. Cruz names Mercer and independently recalls those dates. Her account describes coercion but does not establish what happened in either fatal incident. The packet warrants an official investigation; it is not a verdict."
	else:
		body+="\nThe notebook cannot supply an uncollected source or infer a conclusion from a single account."
	body+="\n\nCONFIRMED RECORDS / ATTRIBUTED ACCOUNTS\n"
	for id in state.evidence:
		body+="\n"+SOURCES[id].label.to_upper()+"\n"+SOURCES[id].fact+"\n"
	if state.evidence.is_empty():body+="\nNo Last Ledger records collected."
	if not state.route.is_empty():
		body+="\n\nDECISION\n"+("Official referral selected." if state.route=="official" else "Private reckoning selected.")
	var choices: Array=[]
	if state.route.is_empty() and not state.compared:choices.append(choice("Compare the three recorded sources",compare_records))
	choices.append(choice("Continue The Last Ledger",resume))
	host.show_finale_notebook(body+("\n\n"+save_warning if not save_warning.is_empty() else ""),choices)

func compare_records() -> void:
	if state.compare():
		save()
		notebook()
	else:
		panel("THE LAST LEDGER / COMPARISON NEEDS RECORDS","Collect the three independent sources before comparing them. The notebook cannot infer an absent witness account.",[choice("Back to Last Ledger notebook",notebook)],true)

func source_checklist() -> String:
	var lines: Array[String]=[]
	for id in SOURCE_IDS:
		var source: Dictionary=SOURCES[id]
		lines.append(("RECORDED / " if id in state.evidence else "TO REVIEW / ")+source.label+" / "+source.location)
	return "\n".join(lines)

func resume() -> void:
	if not state.started or not host.story.ended:
		open_reference()
		return
	if state.route.is_empty():
		host.leave_finale_scene()
		if state.compared:decision()
		else:
			panel("THE LAST LEDGER / INVESTIGATION","A separate harbor referral awaits review. The previous case results stand.\n\n"+previous_decision()+"\n\n"+source_checklist()+"\n\nCollect the sources in the world; compare them in the Last Ledger notebook.",[choice("Open Last Ledger notebook",notebook),choice("Return to investigation",host.close_panel)])
		return
	if state.route=="official":
		if state.ending=="official" and courtroom_review>0:
			if courtroom_review==1:expert_testimony(true)
			else:court_outcome(true)
			return
		match state.beat:
			1:
				host.leave_finale_scene()
				official_referral()
			2: expert_testimony()
			3: court_outcome()
			4:
				host.enter_finale_scene("courtroom_closing")
				aftermath()
			5:
				host.enter_finale_scene("courtroom_closing")
				completion()
		return
	match state.beat:
		1:
			host.enter_finale_scene("dark_room")
			dark_room()
		3:
			if state.harbor_boarded:
				host.enter_finale_scene("boat")
				harbor_reflection()
			else:
				host.enter_finale_scene("harbor")
				harbor_arrival()
		4:
			host.enter_finale_scene("boat")
			aftermath()
		5:
			host.enter_finale_scene("boat")
			completion()

func decision() -> void:
	panel("THE LAST LEDGER / YOUR DECISION","The three separately recorded sources corroborate Mercer's identity and the reported incidents. The case packet can now be referred for independent review.\n\nDexter: The evidence is there. I can put it in someone else's hands, or make this a choice that belongs only to me.\n\nHarry: The evidence gives you a responsibility. It doesn't give you permission.",[choice("Refer the corroborated record",select_route.bind("official"),true),choice("Choose private reckoning",confirm_dark),choice("Review Last Ledger notebook",notebook),choice("Return to investigation",host.close_panel)])

func confirm_dark() -> void:
	panel("THE LAST LEDGER / PERSONAL CHOICE","A formal route is available. A private confrontation rejects that accountability. It is not another way to file the same finding. The choice will be remembered, and the confrontation itself will remain offscreen.",[choice("Proceed with the private choice",select_route.bind("dark"),true),choice("Return to the decision",resume)])

func select_route(route: String) -> void:
	if not state.choose_route(route):
		host.notify("The decision needs all three recorded sources and their comparison.")
		return
	save()
	resume()

func official_referral() -> void:
	panel("THE LAST LEDGER / OFFICIAL REFERRAL","Batista: The packet is here, the sources can be reviewed, and the witness's account stays on record. I'll refer the case through the official investigation. The findings deserve scrutiny, not a promise of a verdict.",[choice("File the corroborated referral",submit_official),choice("Review Last Ledger notebook",notebook),choice("Return to investigation",host.close_panel)])

func submit_official() -> void:
	if not state.submit_official():return
	save()
	resume()

# A later fictional hearing, with the expert's testimony bounded by the
# records the player actually gathered. Neither the witness nor the scene
# declares guilt; the custody decision belongs to the court.
func expert_testimony(review: bool=false) -> void:
	host.enter_finale_scene("courtroom")
	var text="At the witness stand in a later hearing, Dexter faces the court. The retained ledger is before the court.\n\nProsecutor: Mr. Morgan, what can you establish from these records?\n\nDexter: The archive confirms the duplicate predates our investigation. Mercer's name and the incident references agree with the independent referral.\n\nDefense: Does that establish what happened, or that he caused it?\n\nDexter: No. Cruz's account is corroborating testimony, not a verdict. I can establish the records' consistency, not the events themselves."
	var next := choice("Continue to court outcome",advance_courtroom_review) if review else choice("Give the expert testimony",testify_official)
	var choices: Array=[next]
	if review:choices.append(choice("Return to ending",end_courtroom_review))
	panel("THE LAST LEDGER / EXPERT TESTIMONY",text,choices,true)

func testify_official() -> void:
	if not state.testify_official():return
	save()
	resume()

func court_outcome(review: bool=false) -> void:
	host.enter_finale_scene("courtroom_outcome")
	var text="The courtroom falls quiet as the judge addresses the parties.\n\nJudge: The record supports further proceedings. Mr. Mercer will be taken into custody pending those proceedings. This is not a conviction.\n\nAt the respondent's table, Mercer awaits the officer's escort. Dexter listens from the witness chair.\n\nDexter: For once, I put the decision in hands that could question mine."
	var next := choice("Return to ending",end_courtroom_review) if review else choice("Acknowledge the court outcome",acknowledge_court)
	panel("THE LAST LEDGER / COURT OUTCOME",text,[next],true)

func acknowledge_court() -> void:
	if not state.acknowledge_court():return
	save()
	resume()

func begin_courtroom_review() -> void:
	if state.route!="official" or state.ending!="official" or state.beat!=5:return
	courtroom_review=1
	resume()

func advance_courtroom_review() -> void:
	if courtroom_review!=1 or state.ending!="official":return
	courtroom_review=2
	resume()

func end_courtroom_review() -> void:
	courtroom_review=0
	# A live completion returns to the quiet closing camera in the same
	# stage. An explicit title-only review still restores the neutral
	# backdrop without mounting a scene or replaying the saved hearing.
	if host.has_method("finale_scene_for_checkpoint") and host.finale_scene_for_checkpoint().is_empty():
		host.leave_finale_scene()
		completion()
	else:resume()

func dark_room() -> void:
	panel("THE LAST LEDGER / THE ROOM","Across the table, Mercer sits in silence.\n\nDexter: There was a record. There was a choice. I chose to be alone with it.\n\nMercer: You had enough to let someone else decide.\n\nHarry: What happens when nobody can question you?\n\nThe cinematic cuts away before the confrontation. Choose the framing only.",[choice("Fade before the encounter",set_cinematic.bind("fade")),choice("Cut to exterior",set_cinematic.bind("exterior"))])

func set_cinematic(framing: String) -> void:
	if not state.set_cinematic(framing):return
	save()
	resume()
	host.present_harbor_transition("arrival_fade" if framing=="fade" else "arrival_exterior")

func harbor_arrival() -> void:
	var transition="The room fades into silence. " if state.cinematic=="fade" else "The view cuts to an exterior light. "
	panel("THE LAST LEDGER / HARBOR ARRIVAL",transition+"Later, the harbor is quiet. City lights ripple across the water. Board the boat begins a short cinematic view, then the reflection aboard.",[choice("Board the boat",board_boat)])

func board_boat() -> void:
	if not state.board_boat():return
	save()
	resume()
	host.present_harbor_transition("board")

func harbor_reflection() -> void:
	panel("THE LAST LEDGER / REFLECTION","The harbor settles into silence. City lights move on the water.\n\nDexter: I wanted an ending that could not be questioned. The silence doesn't answer what I did with that choice.",[choice("Accept responsibility for your choice",reflect.bind("accept"),true),choice("Keep yourself distant from the choice",reflect.bind("distance"),true)])

func reflect(value: String) -> void:
	if not state.reflect(value):return
	save()
	resume()
	host.present_harbor_transition("aftermath")

func aftermath() -> void:
	var body: String
	if state.route=="official":
		body="The corroborated packet has been referred. The case now belongs to the official investigation, with the witness's account available for scrutiny. A filed referral is not a conviction."
	elif state.reflection=="accept":
		body="The harbor remains quiet beyond the rail.\n\nYou chose a private outcome rather than the available official referral. You acknowledge the choice, but acknowledgement cannot make it accountable or undo what it means."
	else:
		body="The harbor remains quiet beyond the rail.\n\nYou chose a private outcome rather than the available official referral. You hold the choice at a distance. Silence is not an explanation and it cannot close the public record."
	body+="\n\n"+previous_decision()+"\n\nThe Missing Sample, Mile Nine and Second Signature decisions remain unchanged."
	panel("THE LAST LEDGER / AFTERMATH",body,[choice("Close The Last Ledger",finish)])

func finish() -> void:
	if not state.finish():return
	save()
	resume()

func completion() -> void:
	var title: String="THE LAST LEDGER / ON THE RECORD" if state.ending=="official" else "THE LAST LEDGER / A PRIVATE RECKONING"
	var body: String="FOURTH CHAPTER COMPLETE\nThe Last Ledger decision is recorded."
	body+="\n\n"+previous_decision()+"\n\nYour prior investigation outcomes remain intact."
	courtroom_review=0
	var choices: Array=[choice("Review Last Ledger notebook",notebook),choice("Return to title",host.show_main_menu)]
	if state.ending=="official":choices.insert(0,choice("Review courtroom aftermath",begin_courtroom_review))
	panel(title,body,choices)
