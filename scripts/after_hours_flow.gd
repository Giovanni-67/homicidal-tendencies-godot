extends RefCounted
## The after-hours reconstruction is a fictional timed training room, not real surveillance.
var host: Node
const Arc = preload("res://scripts/after_hours_state.gd")
const PRACTICE_ACTION = "Practice After Hours from beginning (not saved)"
# Practice is deliberately transient and never replaces host.after_hours.
var practice: RefCounted
# A synchronous practice-owned reader replacement is not leaving the
# temporary attempt. Other panel changes and actual closure discard it.
var presenting_practice_panel:=false
const TITLE = "A CASE AFTER HOURS / "
const FINDINGS = {
	"volunteer":"FIRST WITNESS - I saw the memorial mural fall. I told them a worker was there. That became a name in the report. I never actually recognized Leon.",
	"coordinator":"EVENT COORDINATOR - I greeted Leon at the entrance afterward. The mural was already down. The volunteers had canceled the unveiling before he got here.",
	"display":"DISPLAY RECONSTRUCTION - The original on-site photographer's opening image records a broken support with the mural already on the floor. A second image shows Leon arriving afterward."
}
func _init(game: Node) -> void: host = game
func available() -> bool: return host.knows_flow.available() and host.knows.finished and not host.knows.unreadable
func action(label: String, cb: Callable) -> Dictionary: return host.action(label, cb)
func active_attempt() -> RefCounted:
	return practice if is_instance_valid(practice) else host.after_hours
func attempt_action(label: String, cb: Callable) -> Dictionary:
	# A practice callback must not target the existing saved attempt after
	# an exit/reopen. The same check also prevents stale saved buttons from
	# mutating a practice session.
	var expected:=active_attempt()
	return action(label,func():
		if active_attempt()==expected:cb.call()
	)
func persist_attempt(s: RefCounted) -> void:
	if not is_instance_valid(practice) and s==host.after_hours:s.save_to()
func practice_start() -> void:
	if not available() or not host.after_hours.started() or host.after_hours.unreadable:return
	practice=Arc.new()
	render_attempt()
func discard_practice() -> void:
	practice=null
	presenting_practice_panel=false
func return_saved_attempt() -> void:
	discard_practice()
	render_attempt()
func panel(title: String, body: String, actions: Array, in_person: bool=false) -> void:
	var s = active_attempt()
	if is_instance_valid(practice):
		body="PRACTICE ONLY: This temporary rehearsal does not save or change the existing attempt. Return to saved attempt discards practice.\n\n"+body
		actions.append(attempt_action("Return to saved attempt",return_saved_attempt))
		actions.append(attempt_action("Leave exercise",host.close_panel))
	else:
		var branch: String=host.review_after_hours_branch()
		if not branch.is_empty():body="Review checkpoint: "+branch+"\n\n"+body
		if s.dirty:
			body = "SESSION ONLY: This exercise is not confirmed saved. Retry before reloading. Earlier cases are unchanged.\n\n"+body
			actions.push_front(attempt_action("Retry saving the exercise", retry_save))
		actions.append(attempt_action("Leave exercise", host.close_panel))
	if is_instance_valid(host.routines):host.routines.face_speaker("debra" if in_person else "",in_person)
	presenting_practice_panel=is_instance_valid(practice)
	host.show_panel(TITLE+title, body, actions, true, [], "debra" if in_person else "")
	presenting_practice_panel=false

# Context is derived only from the prior arrangement and persisted exercise;
# opening a review checkpoint never creates a greeting/observation as a save beat.
func greeting() -> String:
	var s = host.after_hours
	if s.unreadable:return "DEBRA: We can take another look at the exercise when the checkpoint is available."
	if s.result=="complete":
		return "DEBRA: Thanks for taking the mural review seriously. Let's keep Friday simple." if host.knows.plan=="chair" else "DEBRA: Thanks for listening. Call when you get off shift."
	if host.knows.plan=="chair":
		return "DEBRA: Hey, Dex. Got a minute? About that Friday lunch we agreed on. I want to make sure we're on the same page before I leave." if s.interruption() else "DEBRA: Hey, Dex. I've got a mural statement to revisit. Let's get that squared away, then we can talk about Friday."
	return "DEBRA: Hey, Dex. Before your shift ends, about that call we agreed on. Can we talk for a minute?" if s.interruption() else "DEBRA: Hey, Dex. We have a short appointment to review the mural statement. Once we're done, the call can wait until you're off shift."

func objective() -> String:
	return objective_for(host.after_hours)

# The HUD can project valid saved records before a room/flow is mounted.
# Keep one shared pure objective, with no dialogue or progression side effects.
static func objective_for(s) -> String:
	if s.unreadable:return "Speak to Debra in the bullpen to retry loading the exercise."
	if s.result=="complete":return "Correction requested. Review the recorded observations."
	if not s.result.is_empty():return "Speak to Debra in the bullpen to review the setback or retry."
	if not s.started():return "Speak to Debra in the bullpen (east desks) to open the reconstruction briefing."
	if s.interruption():return "Debra has arrived. Open the reconstruction and respond to her."
	if s.clues.size()==s.CLUES.size() and s.listened:return "Return to the reconstruction to submit a supported conclusion."
	return "Continue the reconstruction: %d/3 observations, %d moves left." % [s.clues.size(),s.remaining()]

func progress_context() -> String:
	return progress_context_for(active_attempt(),not is_instance_valid(practice))
func saved_progress_context() -> String:
	return progress_context_for(host.after_hours,true)
func progress_context_for(s:RefCounted, saved:bool) -> String:
	if not s.started():return ""
	var used: int=s.moves.size()
	var context: String="Attempt: %d move%s used; %d left. %d/3 observations recorded." % [used,"" if used==1 else "s",s.remaining(),s.clues.size()]
	if saved and not host.review_after_hours_branch().is_empty() and used>0:
		context="Resumed already-started review checkpoint: %d move%s used; %d left. %d/3 observations recorded." % [used,"" if used==1 else "s",s.remaining(),s.clues.size()]
	return context

func open() -> void:
	# Reopening from Debra (including after Escape/Pause) intentionally
	# returns to the durable attempt. Practice is session-only.
	discard_practice()
	render_attempt()

func render_attempt() -> void:
	if not available(): return
	var s = active_attempt()
	if s.unreadable:
		panel("CHECKPOINT UNAVAILABLE","The existing optional exercise record could not be read. Other investigations and your conversation with Debra remain intact.",[attempt_action("Retry reading exercise", retry_load)]); return
	if not s.started():
		panel("LATE SHIFT", "An eyewitness account wrongly put mural caretaker Leon Ruiz at the scene before the unveiling. Leon lost his job. Nobody was injured. The witness agreed to revisit the statement. Batista assigned an independent review.\n\nYOUR TASK\nInterview the two witnesses and examine the reconstructed display. Compare what they actually observed before deciding whether to request a correction.\n\nSEVEN MOVES\nA new observation, response or submission costs one move. Reading and leaving are free. An interruption is announced one move ahead. The exercise can be retried; your campaign remains intact.", [attempt_action("Begin reconstruction", begin)]); return
	if not s.result.is_empty():
		result(); return
	if s.interruption():
		var callback := "DEBRA: Hey, Dex. We said Friday. I don't want to end up sitting alone at that window again. Can we talk for a minute?" if host.knows.plan == "chair" else "DEBRA: Hey, Dex. I kept the phone close. I know the call was for after shift; I just don't want us to forget it again."
		if host.knows.stance == "boundary": callback += "\n\nDEBRA: I heard you about needing quiet time. I'm asking for a minute, not an explanation for every hour."
		else: callback += "\n\nDEBRA: You said I wasn't the reason you needed quiet. I want to believe that."
		var practice_hint: String="" if is_instance_valid(practice) else "\nFor a fresh no-save practice, leave the exercise and ask Debra to Practice After Hours from beginning."
		panel("DEBRA ARRIVES", progress_context()+"\n\n"+callback+"\n\n"+meter()+"\nChoose how to respond. The exercise waits while you read."+practice_hint,[attempt_action("Acknowledge her and invite her to review", advance.bind("listen")),attempt_action("Dismiss her concern", advance.bind("dismiss"))],true); return
	var body := meter()+"\n"+progress_context()+"\n\nRECONSTRUCTION\nTwo witnesses and a reconstructed display are available. Consult the stations in any order."
	if s.approaching(): body += "\n\nCUE: Debra will ask for a moment after your next move."
	elif s.listened:
		body += "\n\nDEBRA: Let's get the record right. Friday can wait until we're done." if host.knows.plan=="chair" else "\n\nDEBRA: All right. Review the statements first; we'll make that call after shift."
	body += "\n\nOBSERVATIONS ("+str(s.clues.size())+"/3)\n"
	for id in s.clues: body += FINDINGS[id]+"\n"
	var actions: Array = []
	if "volunteer" not in s.clues: actions.append(attempt_action("Interview the first witness", advance.bind("volunteer")))
	if "coordinator" not in s.clues: actions.append(attempt_action("Ask the event coordinator", advance.bind("coordinator")))
	if "display" not in s.clues: actions.append(attempt_action("Inspect the reconstructed mural scene", advance.bind("display")))
	actions.append(attempt_action("Review an unrelated unveiling program", advance.bind("extra")))
	if s.clues.size() == s.CLUES.size() and s.listened:
		actions.append(attempt_action("Submit a reconstructed outcome", assess))
	panel("RECONSTRUCTION",body,actions)

func meter() -> String:
	return meter_for(active_attempt())
func saved_meter() -> String:
	return meter_for(host.after_hours)
func meter_for(s:RefCounted) -> String:
	var n: int = s.remaining()
	return "MOVES REMAINING: %d / %d     %s" % [n, s.LIMIT, "["+"=".repeat(n)+"-".repeat(s.LIMIT-n)+"]"]

func begin() -> void:
	if not available(): return
	var s=active_attempt()
	if s.start(randi_range(0,2)):persist_attempt(s)
	render_attempt()

func advance(value: String) -> void:
	if not available(): return
	var s=active_attempt()
	if s.move(value):
		persist_attempt(s)
		if value == "extra" and s.result.is_empty() and not s.interruption():
			panel("UNRELATED PROGRAM",meter()+"\n\nA printed program lists speeches and artwork titles. It tells you nothing about Leon or the fallen mural.",[attempt_action("Return to reconstruction",render_attempt)]);return
	render_attempt()

func assess() -> void:
	if not available(): return
	var s = active_attempt()
	if s.clues.size()!=s.CLUES.size() or not s.listened or not s.result.is_empty():return
	panel("CONCLUSION",meter()+"\n"+progress_context()+"\n\n"+FINDINGS.volunteer+"\n\n"+FINDINGS.coordinator+"\n\n"+FINDINGS.display+"\n\nWhat best fits all three observations? Submitting uses a move.",[attempt_action("The evidence contradicts the identification; request a correction",advance.bind("resolve")),attempt_action("The witness identified Leon; uphold the accusation",advance.bind("accuse")),attempt_action("The coordinator deliberately damaged the mural",advance.bind("undelivered")),attempt_action("Review observations first",render_attempt)])

func result() -> void:
	var s = active_attempt()
	if s.result == "complete":
		var body := "Batista accepts the correction request: the witness did not identify Leon, and the independent account and photographed sequence put him there afterward. Leon is told the department will withdraw its unsupported identification and inform the employer. The cause remains unconfirmed; no replacement accusation is filed.\n\nDEBRA: Okay, that one's done. Now put the report voice away for a second."
		body += "\nDEXTER: Friday. I'll let you know if the time changes.\nDEBRA: Good. I won't order for an empty chair." if host.knows.plan == "chair" else "\nDEXTER: I'll call when I'm off shift.\nDEBRA: Okay. No case talk."
		var completion: String="Practice complete. The saved exercise and campaign are unchanged." if is_instance_valid(practice) else "Optional exercise complete. Your campaign and prior conversation stand."
		panel("AFTER THE BELL",body+"\n\n"+completion,[]); return
	var body: String
	match s.result:
		"confrontation":
			body = "DEBRA: I'm not a clock you're trying to beat.\n\nThe appointment closes without a useful finding. Reconstruct again from the exercise briefing, or return to the bullpen."
		"unsupported":
			body = "Batista returns the conclusion. The observations do not support it. Start this exercise again and use the evidence, not an assumption."
		_: body = "The event window closed before you filed a supported reconstruction. The exercise can be tried again."
	var retry_context: String="Only this temporary practice resets; saved records are unchanged." if is_instance_valid(practice) else "Only the exercise resets on retry. All previous records remain."
	panel("CHECKPOINT RETRY",body+"\n\n"+retry_context,[attempt_action("Retry from exercise checkpoint", retry)],s.result=="confrontation")

func retry() -> void:
	if not available(): return
	var s=active_attempt()
	if s.retry():persist_attempt(s)
	render_attempt()
func retry_load() -> void:
	if not available() or is_instance_valid(practice): return
	host.after_hours.load_from(); open()
func retry_save() -> void:
	if not available() or is_instance_valid(practice): return
	host.after_hours.save_to(); open()
