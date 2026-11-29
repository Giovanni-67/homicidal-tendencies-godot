extends RefCounted
# Coordinates the existing reader, dialogue and travel UI; holds no duplicate mission state.
var host: Node
var state: RefCounted
func _init(game: Node, record: RefCounted) -> void:
	host=game;state=record
func choice(label: String, fn: Callable) -> Dictionary:return host.action(label,fn)
func panel(title: String, text: String, choices: Array) -> void:host.show_panel(title,text,choices)
func save() -> void:
	if not state.save_to():host.notify("Story decisions are session-only; storage write failed.")
func available() -> bool:return state.available(host.state,host.wetland)
func notebook() -> void:
	var text="CONFIRMED RECORDS / ATTRIBUTED ACCOUNTS\n"
	for id in state.evidence:text+="\n"+state.definition.documents[id].fact+"\n"
	text+="\nDEXTER'S INTERPRETATIONS\n"
	text+="The words 'no further contact' can refer to a vanished witness or to a safer contact arrangement. The omitted signature proves an incomplete record, not a killing.\n" if state.compared else "The omitted name, retained duplicate and two accounts need comparing. Intent remains unproven.\n"
	if state.misjudged:text+="An earlier private assessment overstated the evidence. Harry challenged it; the assessment can be reconsidered before any interview.\n"
	if state.rash:text+="A premature accusation damaged Quinn's confidence. Rechecking the evidence can repair the interview, but he remembers the accusation.\n"
	if state.reviewed:text+="Personal assessment: concealment merits an interview. Harry's Code does not justify treating Quinn as a murderer.\n"
	if not state.approach.is_empty():text+="Meeting arranged in Metro's southeast interview room: "+state.approach+" approach. Quinn is waiting beside the table.\n"
	if not state.outcome.is_empty():text+="Decision: "+("put the signed statement on the record" if state.outcome=="record" else "retain the signed statement as private leverage")+".\nAfter the interview, speak to Batista at Metro, then Rita at home. Your personal notes close the evening.\n"
	if state.ended:text+="\nFIRST STORY LOOP COMPLETE / "+ending_title()+"\nThe original custody correction and Mile Nine findings remain filed."
	var choices=[choice("Compare signature, timings and accounts",compare_records)]
	if not state.outcome.is_empty():choices.append(choice("Review the evening's decision",reflection))
	choices.append(choice("Close notebook",host.close_panel))
	host.show_panel("THE SECOND SIGNATURE / NOTEBOOK",text,choices,true)
func compare_records() -> void:
	if state.compare():save();notebook()
	else:panel("INCOMPLETE COMPARISON","The callback, retained duplicate, Cruz's message and Quinn's own account are distinct sources. Batista, the laboratory bench, your telephone and Quinn can supply them in any order after the callback. The notebook cannot invent a missing account.",[choice("Back to story notebook",notebook)])
func laboratory() -> void:
	panel("LABORATORY / RETAINED RECORDS","Masuka: Your original analysis still stands. Batista's callback gives us a different question: does the retained carbon copy support a missing signature? Read the limits before deciding what it proves.",[choice("Read the retained duplicate review",host.open_document.bind("trace_review")),choice("Read original laboratory analysis",host.open_document.bind("lab")),choice("Leave the bench",host.close_panel)])
func telephone() -> void:
	panel("ANSWERING MACHINE","A new message waits under the laboratory's callback number. Rita has left the light on, but she has stopped setting a second place at the table.",[choice("Listen to Cruz's message",host.open_document.bind("voicemail")),choice("Put down receiver",host.close_panel)])
func personal_notes() -> void:
	if not state.outcome.is_empty():reflection();return
	var text="DEXTER / PRIVATE NOTES\n\nThe lab gives me an omission. The phone gives me fear. Part of me wants those two things to be permission. They aren't.\n\nQuinn has offered an interview at Metro. I can invite Lundy and preserve the witness's request, or meet Quinn alone and keep control of the envelope. Neither choice belongs in my blood-spatter report."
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
	else:panel("HARRY / NOT THE CODE","Harry: You have an incomplete witness record. No victim, no verified killing, no proof Quinn harmed her. Calling that certainty is how an innocent person becomes your justification. Check what the two accounts actually agree on. You can still conduct a fair interview.",[choice("Reconsider the evidence",personal_notes)])
func prepare(value: String) -> void:
	if not state.prepare(value):return
	save()
	panel("MEETING ARRANGED","You set out copies of the callback, duplicate and message, leaving the original case undisturbed.\n\n"+("Lundy confirms he will witness the interview. Cruz's request will be preserved." if value=="witnessed" else "Quinn agrees to meet alone. Harry: Privacy isn't permission. You can still put this on record.")+"\n\nThe Metro interview room is beyond the southeast door. Return through the apartment entrance when ready.",[choice("Leave personal notes",host.close_panel)])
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
		host.conversation_panel("batista","BATISTA / A SECOND SIGNATURE","The cooler wasn't our missing sample. That part is settled. But the survey witness called. Quinn has a signed copy that isn't in the file. This callback is addressed to you. Keep it separate from the custody correction.",[choice("Read the sealed callback",host.open_document.bind("callback")),choice("End conversation",host.close_panel)]);return true
	if "callback" not in state.evidence:return false
	if id=="quinn":
		if not state.outcome.is_empty():
			panel("QUINN / AFTER THE ENVELOPE","The statement is in Lundy's file. I have to answer for leaving it out. At least she gets to speak for herself." if state.outcome=="record" or state.repaired else "You have the copy, Morgan. You made your point. Now let her give the statement she asked to give.",[choice("End conversation",host.close_panel)]);return true
		if not state.approach.is_empty():encounter()
		else:panel("QUINN / BEFORE THE INTERVIEW","Quinn drops his voice. 'Don't make a scene over that form. Ask me what I actually did.'",[choice("Ask Quinn to explain the missing signature",host.open_document.bind("quinn_account")),choice("End conversation",host.close_panel)])
		return true
	if id in ["masuka","debra","doakes","batista","rita"]:
		var lines={"masuka":"The retained duplicate is on the west analysis bench. It can authenticate a signature, not a motive.","debra":"Quinn should have told Batista about the witness. But protecting a source and hurting one are different accusations. Ask him with the evidence in front of you.","doakes":"Morgan, when you stop doing your job and start choosing what other people get to know, I notice. Keep the interview on record.","batista":"The callback is separate from your completed report. Compare the lab copy with the message and Quinn's account. The interview room is available when you're ready.","rita":"Someone called for you. She sounded scared. You don't have to tell me her story, Dexter. Just tell me whether you're coming back tonight."}
		var choices=[choice("Story notebook",notebook),choice("End conversation",host.close_panel)]
		if id in ["batista","debra","doakes","masuka"]:choices.insert(0,choice("Discuss the original investigation",host.talk.bind(id)))
		host.conversation_panel(id,id.to_upper()+" / THE EVENING",lines[id],choices);return true
	return false
func encounter() -> void:
	var setting="Lundy waits across the room, listening." if state.approach=="witnessed" else "The other chair is empty. The door stays unlocked."
	if state.beat==0:
		panel("INTERVIEW / THE ENVELOPE",setting+"\n\nQuinn rests a sealed envelope beside the table. 'You think I made her disappear. I took her name off a copy. That's what I did. There's a difference.'\n\nDEXTER: There is always a difference. Tonight I have to decide whether I care about it.",[choice("Place the duplicate and callback beside the envelope",encounter_next),choice("Leave the meeting open",host.close_panel)])
	elif state.beat==1:
		panel("INTERVIEW / TWO ACCOUNTS","Quinn: 'No further contact meant her house. The contractor had her address. I was moving the interview.'\n\nDEXTER: The message says she asked for another witness, not for silence. And you left Batista out.\n\nQuinn's hand leaves the envelope. 'I know. Read her request before you tell me what I am.'",[choice("Play Cruz's request for a witnessed interview",encounter_next),choice("Accuse Quinn of silencing her permanently",rash_interview),choice("Pause to review the evidence",notebook)])
	else:
		var choices=[choice("Put the signed statement on the record",decide.bind("record"))]
		if state.approach=="private":choices.append(choice("Keep the copy as private leverage",confirm_leverage))
		choices.append(choice("Leave the decision open",host.close_panel))
		panel("INTERVIEW / YOUR DECISION","The signed statement is inside. Cruz reports a contractor asking her to alter a time, but identifies no killing. Quinn has concealed a witness request. There is enough to preserve testimony and investigate misconduct. There is not enough for Harry's Code.\n\nQuinn: 'Give it to Lundy. Or keep it, if this is really about having something on me.'\n\nDEXTER: A part of me wants a monster. The man in this room is something harder to excuse: fallible. So am I.",choices)
func encounter_next() -> void:
	if state.advance():save()
	encounter()
func rash_interview() -> void:
	state.rash=true;save()
	panel("QUINN / PROVE IT","'Then produce a victim. You can't.' Quinn pushes the envelope away. The interview can continue if you return to the actual evidence; the accusation will remain in his memory.",[choice("Withdraw the accusation and hear the message",encounter_next),choice("Pause the interview",host.close_panel)])
func confirm_leverage() -> void:
	panel("HARRY / THE COST","Harry: You can preserve this statement without owning the man who withheld it. Keep it as leverage and the witness waits while you hold the power. You can later hand it over, but you won't erase this choice.",[choice("Keep the copy and accept the cost",decide.bind("leverage")),choice("Return to the interview decision",encounter)])
func decide(value: String) -> void:
	if not state.decide(value):return
	save()
	panel("INTERVIEW / "+ending_title(),"Quinn leaves the envelope on the table.\n\n"+("You call Lundy to countersign the receipt. The witness gets a protected interview and Quinn must explain his omission. There is no satisfying certainty, only a process that might keep her safe. Dexter puts the private verdict aside." if value=="record" else "You take a copy and tell Quinn you will decide when it becomes official. He agrees too quickly. The silence feels like control, until you remember whose testimony you are holding.")+"\n\nThe meeting is over. Batista needs to know what happened. Then there is someone waiting at home.",[choice("Leave the interview",host.close_panel)])
func ending_title() -> String:return "ON THE RECORD" if state.outcome=="record" else "A PRIVATE DEBT"
func aftermath(id: String) -> void:
	state.react(id);save()
	var public_route=state.outcome=="record" or state.repaired
	var lines={"batista":"Lundy has the signed statement. Cruz's protected interview is arranged. Quinn's omission gets a separate review. You kept your findings and your suspicions apart." if public_route else "You tell me there's nothing to add, but Quinn says you have the signed copy. I can't protect a witness whose request isn't in the file. Bring it back. This is damaging my trust, Dexter.","debra":"You made Quinn answer for the gap without pretending it proved murder. That's the difference between asking questions and deciding who people are." if public_route else "Quinn went quiet when your name came up. Don't tell me this is just lab work. I know what it looks like when someone owes a favor.","doakes":"The receipt has witnesses. I'll check it. Keep doing work I can verify, Morgan." if public_route else "An empty interview chair, a missing copy, Quinn looking over his shoulder. I'm going to keep asking you about this, Morgan.","rita":"You came back. I don't need the details. I needed to know you would stop and come home. Sit with me before you open that notebook again." if public_route else "You said the case was finished. Then you checked the phone twice while I was talking. You can be in this room and still leave me waiting, Dexter."}
	var text=lines[id]
	if state.rash:text+="\n\nThe withdrawn accusation remains part of the evening. Quinn cooperated, but did not forget it."
	var choices=[]
	if id=="batista" and state.outcome=="leverage" and not state.repaired:choices.append(choice("Hand over the retained copy and acknowledge the omission",repair))
	if id=="doakes":choices.append(choice("Discuss Doakes's concerns",host.discuss_doakes))
	choices.append(choice("End conversation",host.close_panel))
	host.conversation_panel(id,id.to_upper()+" / AFTER THE INTERVIEW",text,choices)
func repair() -> void:
	state.repaired=true;save()
	panel("BATISTA / LATE RECEIPT","The statement is logged with a late receipt. Cruz gets the witnessed interview she requested. Batista accepts the correction, but the delay and your decision remain on record. Doakes still has questions. Repair is possible; erasure isn't.",[choice("End conversation",host.close_panel)])
func reflection() -> void:
	if "batista" not in state.reactions or "rita" not in state.reactions:
		panel("PERSONAL NOTES / UNFINISHED EVENING","The encounter ended, but its consequences haven't. Speak to Batista at Metro and Rita at home before deciding what this evening meant.",[choice("Leave personal notes",host.close_panel)]);return
	state.finish();save()
	var text="DEXTER / "+ending_title()+"\n\n"
	text+="Tonight I found a mistake, a frightened witness and a man trying to hide his own failure. None of them gave me permission. I left the envelope where other people could see it. Coming home felt less like an alibi.\n\nHARRY: The Code has limits. Knowing when to stop is one of them." if state.outcome=="record" else "I wanted the truth in my hands. I got it, along with a debt I can call in and a silence I have to explain. Rita noticed the part of me that didn't come home.\n\nHARRY: You can call it control. That doesn't make it justice."
	if state.repaired:text+="\n\nI handed the copy back. The witness no longer waits on my permission. The late receipt still has my name on it."
	text+="\n\nFIRST STORY LOOP COMPLETE\nMissing Sample and Mile Nine remain resolved. Your decision, preparation and reactions are saved on this browser/device. You may revisit characters; a fresh investigation resets the story."
	panel("EPILOGUE / "+ending_title(),text,[choice("Close the notebook for tonight",host.close_panel),choice("Review story evidence",notebook)])
func hint(tier: int) -> String:
	if state.ended:
		if state.outcome=="record":return "Harry: You put the statement where it could be checked, then came home. The Code includes knowing when to stop. Tonight is finished."
		return "Harry: Handing the copy over late repaired the witness's access. It did not erase your choice. You can remember that tomorrow; tonight is finished." if state.repaired else "Harry: The private debt is still yours to answer for. You can still return the signed copy to Batista. The evening is over, but the choice remains."
	if state.evidence.is_empty():return "Harry: Batista has a separate callback after the two reports. Closing one question doesn't make every other question disappear."
	if not state.compared:return ["Harry: Paper tells one part of this. People tell the rest.","Harry: Quinn's wording, the retained lab copy and the message at home concern the same omitted name.","Harry: Record Batista's callback, the lab review, Quinn's account and Cruz's voicemail, then compare them in the story notebook."][tier]
	if state.approach.is_empty():return ["Harry: Consider what this evidence can justify before you arrange anything.","Harry: Your private notes at home are where you draw that line.","Harry: Compare the accounts, assess them in your apartment notes, and choose who should witness the interview."][tier]
	if state.outcome.is_empty():return "Harry: Quinn is waiting in the southeast Metro interview room. The door opens normally. Bring the accounts into the conversation, and keep the difference between an omission and a killing in mind."
	return "Harry: Consequences don't end at the interview door. Hear Batista at work and Rita at home. Then return to your personal notes."
