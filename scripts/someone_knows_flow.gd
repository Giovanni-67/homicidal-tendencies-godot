extends RefCounted
## Original, unvoiced dialogue presented in the existing accessible panel.
var host: Node
func _init(game: Node) -> void: host = game
func available() -> bool:
	return host.playing and host.location == "metro" and host.state.stage == 5 and not host.finale_mode and host.checkpoint_read_failures.is_empty()

func action(label: String, cb: Callable) -> Dictionary: return host.action(label, cb)
func panel(title: String, body: String, actions: Array, in_person: bool=false) -> void:
	if host.knows.dirty:
		body = "SESSION ONLY: This conversation is not confirmed saved. Retry before reloading. Earlier cases are unchanged.\n\n"+body
		actions.push_front(action("Retry saving this conversation", retry_save))
	actions.append(action("Back to the bullpen", host.close_panel))
	if is_instance_valid(host.routines):host.routines.face_speaker("debra" if in_person else "",in_person)
	host.show_panel("SOMEONE KNOWS / " + title, body, actions, true, [], "debra" if in_person else "")

func retry_save() -> void:
	if not available(): return
	host.knows.save_to()
	note()

func talk() -> void:
	if not available(): return
	var s = host.knows
	if s.unreadable:
		panel("CLOSED ENVELOPE", "This optional checkpoint could not be read. No other case is affected. The old conversation will not be overwritten.", [action("Retry reading the conversation", retry_read)])
	elif s.finished:
		ending()
	elif s.stance.is_empty():
		panel("THE SECOND CUP", "DEBRA: Three lunches, Dex. I bought one coffee today. Then I went back for the other because I felt like a jerk for counting you out.\n\nDEXTER: You could have called.\n\nDEBRA: I did. I don't need a list of where you've been. I need to know if I'm the reason you don't come back.", [action("Tell her what the quiet hours are for", answer.bind("open")), action("Say you need those hours to yourself", answer.bind("boundary"))],true)
	elif s.plan.is_empty():
		panel("THE THING SHE LEFT", "DEBRA: I put the lunch receipt in your case notebook. Look at the back first. I was trying to tell you something and the coffee got in the way.", [],true)
	else:
		var text := "DEBRA: You've got that report voice again. I don't need the tidy version.\n\nDEXTER: Then here's the untidy one. I like having someone who would notice an empty chair." if s.stance == "open" else "DEBRA: I didn't ask Batista where you went. I almost did. Then I thought, that's his time, too.\n\nDEXTER: Not asking doesn't mean I don't want you here."
		var promise := "DEXTER: Friday. Window seat. If I can't make it, you hear it from me before lunch.\n\nDEBRA: Friday. I'll keep the window seat open." if s.plan == "chair" else "DEXTER: Don't wait at lunch. Let me call you on the way home tonight. No case talk.\n\nDEBRA: Okay. I'll go home when my shift ends."
		panel("BACK AT HER DESK", text + "\n\n" + promise, [action("Keep the arrangement", finish), action("Think it over before promising", host.close_panel)],true)

func retry_read() -> void:
	if not available(): return
	host.knows.load_from()
	talk()

func answer(value: String) -> void:
	if not available() or not host.knows.first_answer(value): return
	host.knows.save_to()
	var reply := "DEXTER: I read my reports alone before I sign them. It's quieter. You weren't what I was getting away from.\n\nDEBRA: The missing hour didn't scare me. Thinking you could walk past me and feel nothing did." if value == "open" else "DEXTER: Sometimes I need an hour that's just mine. I should have said that before I let you wait through it.\n\nDEBRA: Keep the hour, Dex. Just don't make me find out by ordering lunch for an empty chair."
	panel("NOT THE COFFEE", reply + "\n\nDEBRA: I put the receipt in your case notebook. Read the back when you've got a moment.", [],true)

func note() -> void:
	if not available() or host.knows.stance.is_empty() or host.knows.unreadable: return
	if host.knows.finished: ending(); return
	var body := "The front lists two coffees. The earlier order is crossed out. On the back, in Debra's cramped block letters:\n\n“I got the apartment key back today. First time the place is just mine again. I sat down across from you twice to tell you. You were already gone both times.”"
	if not host.knows.plan.is_empty(): body += "\n\nYour penciled reply: " + ("I'll save the seat on Friday." if host.knows.plan == "chair" else "Call after shift, no work talk.") + " You can change it before speaking to her."
	var actions: Array = []
	if host.knows.plan != "chair": actions.append(action("Offer a standing Friday lunch", pencil.bind("chair")))
	if host.knows.plan != "call": actions.append(action("Offer a call after the shift", pencil.bind("call")))
	panel("ON THE BACK", body, actions)

func pencil(value: String) -> void:
	if not available() or not host.knows.mark_note(value): return
	host.knows.save_to()
	panel("IN PENCIL", "The reply is yours to give, not a promise until she hears it. Go back to Debra in the bullpen. You can revise the note first.", [action("Read the receipt again", note)])

func finish() -> void:
	if not available() or not host.knows.meet_again(): return
	host.knows.save_to()
	ending()

func ending() -> void:
	var body: String
	if host.knows.plan == "chair":
		body = "DEBRA: Friday, window seat. If plans change, tell me. I want to talk about the new apartment when we have time.\n\nDEXTER: Friday it is."
	else:
		body = "DEBRA: Then call after shift. I want to tell you about the new place, not hear another case report.\n\nDEXTER: I can do that."
	panel("TWO CUPS" if host.knows.plan == "chair" else "ONE RING", body + "\n\nOptional story complete. No case evidence or verdict changed. Review your arrangement in the case notebook.", [])
