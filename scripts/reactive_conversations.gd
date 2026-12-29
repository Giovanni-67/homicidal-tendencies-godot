extends RefCounted
const Lines = preload("res://scripts/voice_lines.gd")
# Authored original text, never a new recorded line or a source of evidence.
# All conditions below are projections of the existing durable game records.
const CONTEXT := {
	"analysis": {
		"batista":"The lab got a match, Dex. Before I sign my name, I need to know what that result can support. It doesn't establish intent.",
		"debra":"So one damn bag matches the reference. That doesn't tell me who knew what, Dex.",
		"doakes":"The contents match, Morgan. Now write down what you can prove. Don't put a motive on a lab result.",
		"masuka":"Good lab result. Matching contents, intact seal. The instrument can't read minds, no matter how expensive it was."
	},
	"accusation": {
		"batista":"Someone's name is on an unsupported allegation, Dex. I'm not signing off until that's addressed.",
		"debra":"You made the allegation. Now you've got to deal with it, Dex. Being sure isn't the same as being right.",
		"doakes":"You named somebody without the support, Morgan. That allegation is still outstanding.",
		"masuka":"Our paperwork has an unsupported allegation on it. No amount of confidence makes that good lab work."
	},
	"correction": {
		"batista":"The allegation was corrected, and the correction is on record. I needed that from you, Dex.",
		"debra":"Okay, you corrected it. I'm glad. Let's not pretend the first allegation never happened.",
		"doakes":"The allegation was corrected in the record. The original error is still there, Morgan.",
		"masuka":"The unsupported allegation's corrected on record. That's how you fix bad work, not by pretending it didn't happen."
	},
	"custody": {
		"batista":"The missing evidence package (seal Q442) reached Cold Storage 2 with its seal intact. I can stand behind our custody report, Dex.",
		"debra":"The missing evidence package (seal Q442), Cold Storage 2, intact. After all that damn noise, I'm glad we have a custody report that actually holds up.",
		"doakes":"The missing evidence package (seal Q442) arrived intact in Cold Storage 2. That's what the custody report establishes, Morgan.",
		"masuka":"The missing evidence package (seal Q442) reached Cold Storage 2 intact. Nice to have the paperwork agree with the lab for once."
	},
	"signature_record": {
		"batista":"Cruz gets her witnessed interview. Quinn still owes the department an explanation for that missing signature.",
		"debra":"Cruz asked for a witnessed interview, and she got one. Quinn's still got explaining to do, Dex.",
		"doakes":"Cruz has a witnessed interview on record. Quinn still has to answer for the omission.",
		"masuka":"Cruz's witnessed interview is on record. I can talk about the missing signature, but Quinn has to explain the omission."
	},
	"signature_private": {
		"batista":"That signed copy from Quinn is still being held as leverage. We owe Cruz better than silence.",
		"debra":"That signed copy is still being held. You know what Cruz asked for, Dex. I'm not okay with the silence.",
		"doakes":"The signed copy is still being held as leverage. That's a gap in the department's record, Morgan.",
		"masuka":"We have a signed copy that's being held as leverage. The record can't account for that silence."
	},
	"signature_repaired": {
		"batista":"The signed copy came in late. Cruz can be heard, but the delay's still my responsibility to record.",
		"debra":"The signed copy came in late. I'm glad Cruz can be heard, Dex. That doesn't make the wait okay.",
		"doakes":"The signed copy arrived late. Access to the witness is repaired; the delay remains on record.",
		"masuka":"The signed copy came in late. Cruz can be heard now, but nobody gets to erase the delay from the history."
	},
	"forensic_returned": {
		"batista":"I still need a documented correction to the returned R3 lab draft before I can stand behind it.",
		"debra":"The R3 draft was returned, Dex. Give me something documented, not another guess.",
		"doakes":"The returned R3 lab draft still needs a documented correction, Morgan.",
		"masuka":"The R3 draft came back. We need documented examinations before we correct the lab record."
	},
	"forensic_corrected": {
		"batista":"The R3 draft was corrected with documented examinations. Thanks for putting the lab record right.",
		"debra":"The R3 draft's corrected, with the examinations to back it up. Good, Dex.",
		"doakes":"The R3 draft was corrected and the examinations are documented. That's what the record needed.",
		"masuka":"The R3 draft's corrected. The actual examinations are in the record now. That's what counts."
	},
	"rapport_positive": {
		"batista":"I appreciate that you've been straight with me.",
		"debra":"Thanks for talking to me like I'm your sister, Dex.",
		"doakes":"You've been willing to answer me directly, Morgan.",
		"masuka":"I appreciate somebody actually listening when I talk about work."
	},
	"rapport_negative": {
		"batista":"I didn't appreciate being brushed off, Dex.",
		"debra":"You've been shutting me out, Dex. I notice.",
		"doakes":"You keep brushing off the conversation, Morgan. I remember.",
		"masuka":"Hey, I was serious about work. I didn't appreciate getting brushed off."
	}
}
var host: Node
var record: RefCounted
var save_path := "user://relationships.json"
func _init(game: Node, saved: RefCounted) -> void:host=game;record=saved
func topic(id: String) -> String:
	if id=="doakes" and host.social.question_pending:return "scrutiny"
	if host.story.outcome=="leverage":return "signature_private"
	if host.story.outcome=="record":return "signature_record"
	if host.state.accused:return "correction"
	if host.state.stage==5:return "custody"
	return "analysis" if host.state.has("lab") else "custody"
func summary(id: String) -> String:
	if id not in record.IDS:return ""
	var parts: Array[String]=[]
	if host.state.accused:parts.append(CONTEXT["correction" if host.state.corrected else "accusation"][id])
	if host.state.stage==5:parts.append(CONTEXT.custody[id])
	elif not host.state.accused and host.state.has("lab"):parts.append(CONTEXT.analysis[id])
	if host.story.outcome=="leverage":parts.append(CONTEXT["signature_repaired" if host.story.repaired else "signature_private"][id])
	elif host.story.outcome=="record":parts.append(CONTEXT.signature_record[id])
	if id=="batista" and host.state.trust<2:parts.append("I'm still recovering from that allegation, Dex. Trust takes time.")
	if id=="doakes" and host.social.scrutiny>=1:parts.append("I'm paying closer attention to your work, Morgan. A documented explanation still matters.")
	if host.forensics.rejected:parts.append(CONTEXT["forensic_corrected" if host.forensics.corrected else "forensic_returned"][id])
	if record.rapport[id]!=0:parts.append(CONTEXT["rapport_positive" if record.rapport[id]>0 else "rapport_negative"][id])
	# Separate paragraph from the immutable recorded lines: this is an unvoiced
	# contextual reaction, not a second transcript or a new clue.
	return "" if parts.is_empty() else "\n\n"+id.capitalize()+" (written follow-up): "+" ".join(parts)
func persist() -> void:
	var ok: bool=record.save_to(save_path)
	if host.has_method("record_storage_result"):host.record_storage_result("relationships",ok)
	if not ok:host.notify("Colleague reactions are session-only; storage write failed.")
func discuss(id: String) -> void:
	var event=id+":"+topic(id)
	if record.pending.begins_with(id+":"):event=record.pending

	var choices=[]
	if event not in record.responses:
		choices.append(host.action("Acknowledge the concern honestly",answer.bind(event,true)))
		choices.append(host.action("Brush the concern aside",answer.bind(event,false)))
	choices.append(host.action("End conversation",host.close_panel))
	if is_instance_valid(host.routines):host.routines.face_speaker(id,id=="debra")
	host.show_panel(id.to_upper()+" / BETWEEN CASES",Lines.text(id+"_rapport")+summary(id)+"\n\nColleague rapport: "+str(record.rapport[id])+" (relationship only; no evidence is added).",choices,false,[],id)
func answer(event: String, candid: bool) -> void:
	if record.respond(event,candid):persist()
	discuss(event.get_slice(":",0))
func offer_nearby() -> void:
	if not record.pending.is_empty() or host.location!="metro":return
	for id in record.IDS:
		# Case records are authoritative. No polling duplicates their saved history.
		var relevant=host.state.stage==5 or host.state.accused or host.state.has("lab") or (id=="doakes" and host.social.question_pending)
		if not relevant:continue
		var actor=host.routines.actor_for(id)
		if actor==null or actor.global_position.distance_to(host.player.global_position)>3.2:continue
		var ray=PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*1.4,host.player.global_position+Vector3.UP*1.4,16)
		if not actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
		var event=id+":"+topic(id)
		if record.offer(event):
			persist();host.routines.face_speaker(id)
			host.notify(id.capitalize()+": Dexter, a moment about "+topic(id).replace("_"," ")+"? ["+host.settings.key_label("interact")+"] to talk.")
			return
