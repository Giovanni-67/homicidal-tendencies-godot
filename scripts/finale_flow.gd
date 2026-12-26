extends RefCounted
## Original, text-only fourth chapter. The record owns every progression gate.
const SOURCES := {
	"referral": {
		"title": "THE LAST LEDGER / REFERRAL",
		"label": "Harbor referral",
		"location": "Batista at Miami Metro",
		"action": "Record the referral",
		"body": "BATISTA / INDEPENDENT REFERRAL\n\nA separate review from the harbor authority identifies Elias Mercer in two documented fatal incidents. An independent investigator has verified the report references and identified Mercer by name.\n\nBatista: This isn't the missing sample or the survey cooler. Those findings stand. Cruz's earlier account was about a different omission. Her new statement and the retained harbor ledger may help us understand this referral. Don't turn a name on paper into a verdict.",
		"fact": "An independent referral identifies Elias Mercer in two documented fatal incidents. The earlier custody and survey findings are unchanged."
	},
	"ledger": {
		"title": "THE LAST LEDGER / LEDGER",
		"label": "Retained ledger",
		"location": "Laboratory records at Miami Metro",
		"action": "Record the ledger",
		"body": "RETAINED HARBOR LEDGER / ARCHIVE DUPLICATE\n\nThe archived duplicate names Elias Mercer beside two dated incident reference numbers. The records office confirms that the entries predate this investigation.\n\nThe ledger establishes an association between Mercer and these record references. It cannot establish motive or a verdict by itself. Preserve the duplicate for comparison with the independent sources.",
		"fact": "The independently retained ledger names Mercer beside two dated incident references; the archive confirms that the entries predate this investigation."
	},
	"account": {
		"title": "THE LAST LEDGER / ACCOUNT",
		"label": "Attributed witness account",
		"location": "The apartment telephone",
		"action": "Record the account",
		"body": "ANSWERING MACHINE / CRUZ FOLLOW-UP\n\nElena Cruz: I recognized Mercer when I went to give my statement. I heard him threaten another witness and insist that nobody would believe us. I gave the investigator the dates I remembered. I can tell you what I witnessed; I won't invent what I did not.\n\nHer account names Mercer and describes coercion firsthand. She asks for the statement to remain on the record.",
		"fact": "Cruz identifies Mercer, describes a firsthand threat and provides incident dates in her attributed account."
	}
}
const SOURCE_IDS := ["referral","ledger","account"]
var host: Node
var state: RefCounted
var save_warning := ""
var observation_feedback := ""
# Optional completed-ending review is intentionally transient, never persisted.
var courtroom_review := 0

func _init(game: Node, record: RefCounted) -> void:
	host=game;state=record

func choice(label: String, fn: Callable) -> Dictionary:
	return host.action(label,fn)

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
	if host.story.outcome=="record":
		return "You put Cruz's earlier statement where someone else could review it. The new referral does not change that decision."
	if host.story.repaired:
		return "You handed over Cruz's earlier copy late. That correction remains on record; it does not undo the delay."
	return "You retained Cruz's earlier copy. That private debt remains; a new referral does not erase the choice."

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
	if id=="account" and id not in state.evidence and state.puzzle_step<3:
		if not state.route.is_empty():return false
		observation()
		return true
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
	if not state.collect(id):
		host.notify("This source could not be recorded; review the current investigation.")
		return
	var saved := save()
	host.close_panel()
	host.notify("Last Ledger record added. Review the notebook when all three sources are collected." if saved else save_warning)

# An abstract quiet-attention exercise before recording the witness account.
# It is explicitly not evidence, a real surveillance task, or time pressure.
func observation() -> void:
	var expected: String=state.puzzle_prompt()
	if expected.is_empty():
		if state.puzzle_step==3:offer_source("account")
		else:resume()
		return
	var body="A quiet moment to settle your attention before listening to the account. Match the displayed symbol. This abstract exercise does not establish any case fact.\n\nMATCH: "+expected.capitalize()+"\nMatched symbols: "+str(state.puzzle_step)+" / 3."
	if not observation_feedback.is_empty():body+="\n\n"+observation_feedback
	panel("THE LAST LEDGER / QUIET OBSERVATION",body,[choice("Circle",choose_symbol.bind("circle")),choice("Diamond",choose_symbol.bind("diamond")),choice("Square",choose_symbol.bind("square")),choice("Leave the telephone",host.close_panel)])

func choose_symbol(value: String) -> void:
	var expected: String=state.puzzle_prompt()
	if not state.choose_symbol(value):return
	save()
	if state.puzzle_step==3:
		observation_feedback=""
		offer_source("account")
		return
	observation_feedback="That symbol matched." if value==expected else "That symbol did not match. Take another moment; you can always try again."
	observation()

func notebook() -> void:
	var body="CONFIRMED RECORDS / ATTRIBUTED ACCOUNTS\n"
	for id in state.evidence:
		body+="\n"+SOURCES[id].label.to_upper()+"\n"+SOURCES[id].fact+"\n"
	if state.evidence.is_empty():body+="\nNo Last Ledger records collected."
	body+="\n\nCOMPARISON STATUS\n"+str(state.evidence.size())+" / 3 independently recorded sources."
	if state.compared:
		body+="\nThe referral, archive duplicate and attributed witness account independently corroborate Mercer's identity and the reported incidents. The packet warrants an official investigation; it is not a verdict."
	else:
		body+="\nThe notebook cannot supply an uncollected source or infer a conclusion from a single account."
	if not state.route.is_empty():
		body+="\n\nDECISION\n"+("Official referral selected." if state.route=="official" else "Private reckoning selected.")
	var choices: Array=[]
	if state.route.is_empty() and not state.compared:choices.append(choice("Compare the three recorded sources",compare_records))
	choices.append(choice("Continue The Last Ledger",resume))
	choices.append(choice("Close notebook",host.close_panel))
	panel("THE LAST LEDGER / NOTEBOOK",body,choices,true)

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
				host.leave_finale_scene()
				aftermath()
			5:
				host.leave_finale_scene()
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
			host.leave_finale_scene()
			aftermath()
		5:
			host.leave_finale_scene()
			completion()

func decision() -> void:
	panel("THE LAST LEDGER / YOUR DECISION","The three separately recorded sources corroborate Mercer's identity and the reported incidents. The case packet can now be referred for independent review.\n\nDexter: The evidence is there. I can put it in someone else's hands, or make this a choice that belongs only to me.\n\nHarry: The evidence gives you a responsibility. It doesn't give you permission.",[choice("Refer the corroborated record",select_route.bind("official")),choice("Choose private reckoning",confirm_dark),choice("Review Last Ledger notebook",notebook),choice("Return to investigation",host.close_panel)])

func confirm_dark() -> void:
	panel("THE LAST LEDGER / PERSONAL CHOICE","A formal route is available. A private confrontation rejects that accountability. It is not another way to file the same finding. The choice will be remembered, and the confrontation itself will remain offscreen.",[choice("Proceed with the private choice",select_route.bind("dark")),choice("Return to the decision",resume)])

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
	var text="At a later hearing, Dexter takes the witness stand. The retained ledger is before the court.\n\nProsecutor: Mr. Morgan, what can you establish from these records?\n\nDexter: The archive confirms the duplicate predates our investigation. Mercer's name and the incident references agree with the independent referral.\n\nDefense: Does that establish what happened, or that he caused it?\n\nDexter: No. Cruz's account is corroborating testimony, not a verdict. I can establish the records' consistency, not the events themselves."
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
	var text="The courtroom falls quiet as the judge addresses the parties.\n\nJudge: The record supports further proceedings. Mr. Mercer will be taken into custody pending those proceedings. This is not a conviction.\n\nAn officer accompanies Mercer from the courtroom. Batista exchanges a restrained nod with Dexter.\n\nDexter: For once, I put the decision in hands that could question mine."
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
	host.leave_finale_scene()
	completion()

func dark_room() -> void:
	panel("THE LAST LEDGER / THE ROOM","An unfamiliar room. The air feels still. Mercer is present.\n\nDexter: There was a record. There was a choice. I chose to be alone with it.\n\nMercer: You had enough to let someone else decide.\n\nHarry: What happens when nobody can question you?\n\nThe cinematic cuts away before the confrontation. Choose the framing only.",[choice("Fade before the encounter",set_cinematic.bind("fade")),choice("Cut to exterior",set_cinematic.bind("exterior"))])

func set_cinematic(framing: String) -> void:
	if not state.set_cinematic(framing):return
	save()
	resume()

func harbor_arrival() -> void:
	var transition="The room fades into silence. " if state.cinematic=="fade" else "The view cuts to an exterior light. "
	panel("THE LAST LEDGER / HARBOR ARRIVAL",transition+"Later, the harbor is quiet. A boat waits at the boarding point. Lights ripple across the water.",[choice("Board the boat",board_boat)])

func board_boat() -> void:
	if not state.board_boat():return
	save()
	resume()

func harbor_reflection() -> void:
	panel("THE LAST LEDGER / REFLECTION","The horizon is still. There is no task left except to face the choice.\n\nDexter: I wanted an ending that could not be questioned. The silence doesn't answer what I did with that choice.",[choice("Accept responsibility for your choice",reflect.bind("accept")),choice("Keep yourself distant from the choice",reflect.bind("distance"))])

func reflect(value: String) -> void:
	if not state.reflect(value):return
	save()
	resume()

func aftermath() -> void:
	var body: String
	if state.route=="official":
		body="The corroborated packet has been referred. The case now belongs to the official investigation, with the witness's account available for scrutiny. A filed referral is not a conviction."
	elif state.reflection=="accept":
		body="You chose a private outcome rather than the available official referral. You acknowledge the choice, but acknowledgement cannot make it accountable or undo what it means."
	else:
		body="You chose a private outcome rather than the available official referral. You hold the choice at a distance. Silence is not an explanation and it cannot close the public record."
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
