extends RefCounted
const Lines = preload("res://scripts/voice_lines.gd")
const ComparisonProgress = preload("res://scripts/comparison_progress.gd")
# Coordinates the existing reader, dialogue and travel UI; holds no duplicate mission state.
var host: Node
var state: RefCounted
var save_warning := ""
func _init(game: Node, record: RefCounted) -> void:
	host=game;state=record
func choice(label: String, fn: Callable) -> Dictionary:return host.action(label,fn)
func with_save_warning(text: String) -> String:
	return text if save_warning.is_empty() else text+"\n\n"+save_warning
func panel(title: String, text: String, choices: Array) -> void:host.show_panel(title,with_save_warning(text),choices)
func conversation_panel(id: String, title: String, text: String, choices: Array) -> void:
	host.conversation_panel(id,title,with_save_warning(text),choices)
func save() -> bool:
	var ok: bool = state.save_to()
	if host.has_method("record_storage_result"):host.record_storage_result("story",ok)
	save_warning = "" if ok else "Story decisions are session-only; storage write failed."
	if not ok:host.notify(save_warning)
	return ok
func available() -> bool:return state.available(host.state,host.wetland)
func notebook() -> void:
	var text="CONFIRMED RECORDS / ATTRIBUTED ACCOUNTS\n"
	for id in state.evidence:text+="\n"+state.definition.documents[id].fact+"\n"
	var comparison_label := "Compare signature, timings and accounts"
	text+="\nCOMPARISON READINESS\n"+ComparisonProgress.description(comparison_label,state.comparison_progress())+"\n"
	text+="\nDEXTER'S INTERPRETATIONS\n"
	text+="The words 'no further contact' can refer to a vanished witness or to a safer contact arrangement. The omitted signature proves an incomplete record, not a killing.\n" if state.compared else "The omitted name, retained duplicate and two accounts need comparing. Intent remains unproven.\n"
	if state.misjudged:text+="An earlier private assessment overstated the evidence. Harry challenged it; the assessment can be reconsidered before any interview.\n"
	if state.rash:text+="A premature accusation damaged Quinn's confidence. Rechecking the evidence can repair the interview, but he remembers the accusation.\n"
	if state.reviewed:text+="Personal assessment: concealment merits an interview. Harry's Code does not justify treating Quinn as a murderer.\n"
	if not state.approach.is_empty():text+="Meeting arranged in Metro's southeast interview room: "+state.approach+" approach. Quinn is waiting beside the table.\n"
	if not state.outcome.is_empty():text+="Decision: "+("put the signed statement on the record" if state.outcome=="record" else "retain the signed statement as private leverage")+".\nAfter the interview, speak to Batista at Metro, then Rita at home. Your personal notes close the evening.\n"
	if state.ended:text+="\nFIRST STORY LOOP COMPLETE / "+ending_title()+"\nThe original custody correction and Mile Nine findings remain filed."
	var choices=[choice(comparison_label,compare_records)]
	if not state.outcome.is_empty():choices.append(choice("Review the evening's decision",reflection))
	if not host.recorded_document_ids("story").is_empty():choices.append(choice("Review recorded documents",host.show_recorded_documents.bind("story")))
	choices.append(choice("Close notebook",host.close_panel))
	host.show_panel("THE SECOND SIGNATURE / NOTEBOOK",with_save_warning(text),choices,true)
func compare_records() -> void:
	if state.compare():save();notebook()
	else:panel("INCOMPLETE COMPARISON","The callback, retained duplicate, Cruz's message and Quinn's own account are distinct sources. Batista, the laboratory bench, your telephone and Quinn can supply them in any order after the callback. The notebook cannot invent a missing account.",[choice("Back to story notebook",notebook)])
func laboratory() -> void:
	panel("LABORATORY / RETAINED RECORDS",Lines.text("masuka_carbon"),[choice("Read the retained duplicate review",host.open_document.bind("trace_review")),choice("Read original laboratory analysis",host.open_document.bind("lab")),choice("Leave the bench",host.close_panel)])
func telephone() -> void:
	panel("ANSWERING MACHINE","A new message waits under the laboratory's callback number. Rita has left the light on, but she has stopped setting a second place at the table.",[choice("Listen to Cruz's message",host.open_document.bind("voicemail")),choice("Put down receiver",host.close_panel)])
func personal_notes() -> void:
	if not state.outcome.is_empty():reflection();return
	var text="DEXTER / PRIVATE NOTES\n\n"+Lines.text("dexter_private")+"\n\n"+Lines.text("dexter_choice")
	var choices=[choice("Review the story evidence",notebook)]
	if state.compared and state.approach.is_empty():
		choices.append(choice("Assessment: this warrants an interview, not a verdict",assess.bind(true)))
		choices.append(choice("Assessment: concealment proves he fits the Code",assess.bind(false)))
	if state.reviewed and state.approach.is_empty():
		choices.append(choice("Prepare a witnessed interview with Lundy",prepare.bind("witnessed")))
		choices.append(choice("Prepare a private meeting with Quinn",prepare.bind("private")))
	choices.append(choice("Leave personal notes",host.close_panel))
	panel("APARTMENT / THE LINE",text,choices)
func assess(correct: bool) -> void:
	state.review(correct);save()
	if correct:personal_notes()
	else:panel("HARRY / NOT THE CODE",Lines.text("harry_code"),[choice("Reconsider the evidence",personal_notes)])
func prepare(value: String) -> void:
	if not state.prepare(value):return
	save()
	panel("MEETING ARRANGED","You set out copies of the callback, duplicate and message, leaving the original case undisturbed.\n\n"+("Lundy confirms he will witness the interview. Cruz's request will be preserved." if value=="witnessed" else "Quinn agrees to meet alone.\n\n"+Lines.text("harry_private"))+"\n\nThe Metro interview room is beyond the southeast door. Return through the apartment entrance when ready.",[choice("Leave personal notes",host.close_panel)])
func stage_meeting() -> void:
	if host.location!="metro":return
	var staged=not state.approach.is_empty() and state.outcome.is_empty()
	# Relocate the existing actor AND its physical interaction body together.
	for node in host.office.get_children():
		if node is Node3D and node.get_meta("cast_id","")=="quinn":node.position=Vector3(10.3,0,7.5) if staged else Vector3(4.5,0,-1.5);node.rotation.y=PI/2 if staged else 0
		if node is StaticBody3D and node.get_meta("interaction","")=="quinn":node.position=Vector3(10.3,.95,7.5) if staged else Vector3(4.5,.95,-1.5)
		if node is Node3D and node.get_meta("cast_id","")=="lundy":node.position=Vector3(7.1,0,7.35) if staged and state.approach=="witnessed" else Vector3(4.5,0,-9.5);node.rotation.y=-PI/2 if staged and state.approach=="witnessed" else 0
		if node is StaticBody3D and node.get_meta("interaction","")=="lundy":node.position=Vector3(7.1,.95,7.35) if staged and state.approach=="witnessed" else Vector3(4.5,.95,-9.5)
func conversation(id: String) -> bool:
	if not available():return false
	if not state.outcome.is_empty() and id in ["batista","debra","doakes","rita"]:aftermath(id);return true
	if id=="batista" and state.evidence.is_empty():
		conversation_panel("batista","BATISTA / A SECOND SIGNATURE",Lines.text("batista_callback"),[choice("Read the sealed callback",host.open_document.bind("callback")),choice("End conversation",host.close_panel)]);return true
	if "callback" not in state.evidence:return false
	if id=="quinn":
		if not state.outcome.is_empty():
			panel("QUINN / AFTER THE ENVELOPE",Lines.text("quinn_public") if state.outcome=="record" or state.repaired else Lines.text("quinn_debt"),[choice("End conversation",host.close_panel)]);return true
		if not state.approach.is_empty():encounter()
		else:panel("QUINN / BEFORE THE INTERVIEW",Lines.text("quinn_form"),[choice("Ask Quinn to explain the missing signature",host.open_document.bind("quinn_account")),choice("End conversation",host.close_panel)])
		return true
	if id in ["masuka","debra","doakes","batista","rita"]:
		var lines={"masuka":Lines.text("masuka_evening"),"debra":Lines.text("debra_evening"),"doakes":Lines.text("doakes_evening"),"batista":Lines.text("batista_evening"),"rita":Lines.text("rita_evening")}
		var choices=[choice("Story notebook",notebook),choice("End conversation",host.close_panel)]
		if id in ["batista","debra","doakes","masuka"]:choices.insert(0,choice("Discuss the original investigation",host.talk.bind(id)))
		conversation_panel(id,id.to_upper()+" / THE EVENING",lines[id],choices);return true
	return false
func encounter() -> void:
	var setting="Lundy waits across the room, listening." if state.approach=="witnessed" else "The other chair is empty. The door stays unlocked."
	if state.beat==0:
		panel("INTERVIEW / THE ENVELOPE",setting+"\n\n"+"Quinn rests a sealed envelope beside the table."+"\n\n"+Lines.text("quinn_envelope")+"\n\n"+Lines.text("dexter_envelope"),[choice("Place the duplicate and callback beside the envelope",encounter_next),choice("Leave the meeting open",host.close_panel)])
	elif state.beat==1:
		panel("INTERVIEW / TWO ACCOUNTS",Lines.text("quinn_account")+"\n\n"+Lines.text("dexter_account")+"\n\n"+"Quinn takes his hand off the envelope."+"\n\n"+Lines.text("quinn_request"),[choice("Play Cruz's request for a witnessed interview",encounter_next),choice("Accuse Quinn of silencing her permanently",rash_interview),choice("Pause to review the evidence",notebook)])
	else:
		var choices=[choice("Put the signed statement on the record",decide.bind("record"))]
		if state.approach=="private":choices.append(choice("Keep the copy as private leverage",confirm_leverage))
		choices.append(choice("Leave the decision open",host.close_panel))
		panel("INTERVIEW / YOUR DECISION","The signed statement is inside. Cruz reports a contractor asking her to alter a time, but identifies no killing. Quinn has concealed a witness request. There is enough to preserve testimony and investigate misconduct. There is not enough for Harry's Code."+"\n\n"+Lines.text("quinn_choice")+"\n\n"+Lines.text("dexter_monster"),choices)
func encounter_next() -> void:
	if state.advance():save()
	encounter()
func rash_interview() -> void:
	state.rash=true;save()
	panel("QUINN / PROVE IT",Lines.text("quinn_proof")+"\n\n"+"Quinn pushes the envelope away. The interview can continue if you return to the evidence. He will remember the accusation.",[choice("Withdraw the accusation and hear the message",encounter_next),choice("Pause the interview",host.close_panel)])
func confirm_leverage() -> void:
	panel("HARRY / THE COST",Lines.text("harry_cost"),[choice("Keep the copy and accept the cost",decide.bind("leverage")),choice("Return to the interview decision",encounter)])
func decide(value: String) -> void:
	if not state.decide(value):return
	save()
	panel("INTERVIEW / "+ending_title(),"Quinn leaves the envelope on the table.\n\n"+(Lines.text("dexter_record") if value=="record" else Lines.text("dexter_debt"))+"\n\nThe meeting is over. Batista needs to know what happened. Then there is someone waiting at home.",[choice("Leave the interview",host.close_panel)])
func ending_title() -> String:return "ON THE RECORD" if state.outcome=="record" else "A PRIVATE DEBT"
func aftermath(id: String) -> void:
	state.react(id);save()
	var public_route=state.outcome=="record" or state.repaired
	var lines={"batista":Lines.text("batista_after_public") if public_route else Lines.text("batista_after_private"),"debra":Lines.text("debra_after_public") if public_route else Lines.text("debra_after_private"),"doakes":Lines.text("doakes_after_public") if public_route else Lines.text("doakes_after_private"),"rita":Lines.text("rita_after_public") if public_route else Lines.text("rita_after_private")}
	var text=lines[id]
	if state.rash:text+="\n\nThe withdrawn accusation remains part of the evening. Quinn cooperated, but did not forget it."
	var choices=[]
	if id=="batista" and state.outcome=="leverage" and not state.repaired:choices.append(choice("Hand over the retained copy and acknowledge the omission",repair))
	if id=="doakes":choices.append(choice("Discuss Doakes's concerns",host.discuss_doakes))
	choices.append(choice("End conversation",host.close_panel))
	conversation_panel(id,id.to_upper()+" / AFTER THE INTERVIEW",text,choices)
func repair() -> void:
	state.repaired=true;save()
	panel("BATISTA / LATE RECEIPT",Lines.text("batista_late"),[choice("End conversation",host.close_panel)])
func reflection() -> void:
	if "batista" not in state.reactions or "rita" not in state.reactions:
		panel("PERSONAL NOTES / UNFINISHED EVENING","The encounter ended, but its consequences haven't. Speak to Batista at Metro and Rita at home before deciding what this evening meant.",[choice("Leave personal notes",host.close_panel)]);return
	# Finish and persist only on the first earned epilogue. Later review is
	# read-only; failed storage has its own explicit retry in Pause/title.
	if not state.ended:
		state.finish()
		save()
	show_completed_ending()

func show_completed_ending(from_title: bool=false) -> void:
	if not state.ended:return
	var storage_notice: String = host.reset_storage_notice() if host.has_method("reset_storage_notice") else ""
	var text="DEXTER / "+ending_title()+"\n\n"
	text+=Lines.text("dexter_end_record")+"\n\n"+Lines.text("harry_end_record") if state.outcome=="record" else Lines.text("dexter_end_debt")+"\n\n"+Lines.text("harry_end_debt")
	if state.repaired:text+="\n\n"+Lines.text("dexter_repaired")
	text+="\n\nCHAPTER THREE COMPLETE\nThe Missing Sample: filed\nMile Nine: filed\nThe Second Signature: complete"
	if save_warning.is_empty() and storage_notice.is_empty():text+="\nYour decision, preparation and reactions are saved on this browser/device."
	else:text+="\nSAVE NOT CONFIRMED - completion remains in this session. Retry saving before closing."
	text+="\nYou may revisit characters; a fresh investigation resets the story."+storage_notice
	var choices := [choice("Back to title",host.show_main_menu)] if from_title else [choice("Close the notebook for tonight",host.close_panel),choice("Review story evidence",notebook),choice("Return to title",host.show_main_menu)]
	if not from_title and host.has_method("start_finale") and not host.campaign_completed():choices.append(choice("Continue The Last Ledger",host.start_finale))
	panel("EPILOGUE / "+ending_title(),text,choices)
func hint(tier: int) -> String:
	if state.ended:
		if state.outcome=="record":return Lines.text("harry_story_1")
		return Lines.text("harry_story_2") if state.repaired else Lines.text("harry_story_3")
	if state.evidence.is_empty():return Lines.text("harry_story_4")
	if not state.compared:return [Lines.text("harry_story_5"),Lines.text("harry_story_6"),Lines.text("harry_story_7")][tier]
	if state.approach.is_empty():return [Lines.text("harry_story_8"),Lines.text("harry_story_9"),Lines.text("harry_story_10")][tier]
	if state.outcome.is_empty():return Lines.text("harry_story_11")
	return Lines.text("harry_story_12")
