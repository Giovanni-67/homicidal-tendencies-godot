extends RefCounted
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
	var text="\n\n"+{"batista":"Batista sets down the file.","debra":"Debra lowers her voice.","doakes":"Doakes watches your reaction.","masuka":"Masuka glances back at the bench."}[id]
	if host.state.accused:text+=" The earlier accusation was corrected; the correction is still on record." if host.state.corrected else " The unsupported accusation is still unresolved. A confident tone won't repair it."
	elif host.state.stage==5:text+=" The custody report stands. Q442 reached Cold Storage 2 intact."
	elif host.state.has("lab"):text+=" The independent analysis has narrowed the problem; an intact sample isn't proof of anyone's motive."
	if host.story.outcome=="leverage":text+=" The signed copy was handed over late. That repairs access to the witness, not the delay." if host.story.repaired else " Quinn's signed copy is still being held as leverage. That silence is affecting the department."
	elif host.story.outcome=="record":text+=" Cruz has a witnessed interview and Quinn must account for the omission."
	if id=="batista" and host.state.trust<2:text+=" Batista's professional trust is still recovering from the allegation."
	if id=="doakes" and host.social.scrutiny>=1:text+=" Your earlier behavior has earned closer scrutiny; a documented explanation still matters."
	if host.forensics.rejected:text+=" The R3 draft was corrected with documented examinations." if host.forensics.corrected else " The returned R3 lab draft still needs a documented correction."
	if record.rapport[id]!=0:text+=" He remembers your candid response." if record.rapport[id]>0 and id!="debra" else " She remembers your candid response." if record.rapport[id]>0 else " Your earlier brush-off hasn't been forgotten."
	return text
func persist() -> void:
	if not record.save_to(save_path):host.notify("Colleague reactions are session-only; storage write failed.")
func discuss(id: String) -> void:
	var event=id+":"+topic(id)
	if record.pending.begins_with(id+":"):event=record.pending
	var lines={"batista":"A correction isn't just paperwork. Someone has to be able to trust the next thing you put your name on.","debra":"I can handle an ugly answer. I don't want to have to guess which part of the story you're leaving out.","doakes":"Facts I can check, Morgan. Not how certain you sound. If you're being questioned, use the professional-scrutiny conversation to explain your work.","masuka":"I made a mistake on a form. Checking it was the right call. Turning uncertainty into a person to blame wouldn't be."}
	var choices=[]
	if event not in record.responses:
		choices.append(host.action("Acknowledge the concern honestly",answer.bind(event,true)))
		choices.append(host.action("Brush the concern aside",answer.bind(event,false)))
	choices.append(host.action("End conversation",host.close_panel))
	host.show_panel(id.to_upper()+" / BETWEEN CASES",lines[id]+summary(id)+"\n\nColleague rapport: "+str(record.rapport[id]),choices)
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
