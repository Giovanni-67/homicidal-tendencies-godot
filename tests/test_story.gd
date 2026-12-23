extends SceneTree
var failures := 0
const Story=preload("res://scripts/story_state.gd")
const Flow=preload("res://scripts/story_flow.gd")

class SaveProbe extends RefCounted:
	var outcome := "record"
	var reactions := ["batista","rita"]
	var repaired := false
	var ended := false
	var rash := false
	var write_ok := false
	func finish() -> bool:
		ended = true
		return true
	func save_to() -> bool: return write_ok
	func react(_id: String) -> bool: return false

class PanelProbe extends Node:
	var body := ""
	var toast := ""
	func action(label: String, fn: Callable) -> Dictionary: return {"label":label,"fn":fn}
	func show_panel(_title: String, text: String, _choices: Array, _wide: bool=false) -> void: body=text
	func conversation_panel(_id: String,_title: String,text: String,_choices: Array) -> void: body=text
	func close_panel() -> void:pass
	func notify(text: String) -> void:toast=text

func verify_save_warning() -> void:
	var host := PanelProbe.new()
	var probe := SaveProbe.new()
	var flow := Flow.new(host,probe)
	flow.reflection()
	check(probe.ended and host.body.contains(flow.save_warning) and not flow.save_warning.is_empty(),"Blocked save is visible in the completion panel")
	check(not host.body.contains("are saved on this browser/device"),"Blocked save never claims completion is saved")
	flow.aftermath("batista")
	check(host.body.contains(flow.save_warning),"Blocked save remains visible in conversation")
	check(flow.with_save_warning("Document") == "Document\n\n"+flow.save_warning,"Story document uses same warning")
	probe.write_ok=true
	flow.reflection()
	check(flow.save_warning.is_empty() and host.body.contains("are saved on this browser/device"),"Successful save clears warning and restores normal completion copy")
	check(flow.with_save_warning("Document")=="Document","Successful save leaves existing panel text unchanged")
	host.free()

func check(ok: bool, message: String) -> void:
	if not ok:push_error(message);failures+=1
func roundtrip(s: RefCounted) -> void:
	check(s.save_to("user://story-test.json"),"Story native checkpoint written")
	var restored=Story.new()
	check(restored.load_from("user://story-test.json") and restored.record()==s.record(),"Exact story checkpoint survives reload")
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	verify_save_warning()
	var original=load("res://scripts/case_state.gd").new()
	var field=load("res://scripts/wetland_state.gd").new()
	var s=Story.new()
	check(not s.available(original,field),"No premature continuation")
	original.stage=5;check(not s.available(original,field),"Both original findings required")
	field.completed=true;check(s.available(original,field),"Completed legacy saves unlock continuation without changes")
	var preserved=[original.stage,original.trust,original.evidence.duplicate(),original.comparisons.duplicate()]
	check(not s.load_from("user://nonexistent-story-checkpoint.json") and s.evidence.is_empty(),"Absent legacy story save stays fresh")
	for order in [["voicemail","quinn_account","trace_review"],["trace_review","voicemail","quinn_account"]]:
		for outcome in ["record","leverage"]:
			s=Story.new()
			check(not s.collect("trace_review") and not s.collect("unknown"),"Callback and valid IDs required")
			check(not s.compare() and not s.review(true) and not s.prepare("private") and not s.decide(outcome),"Evidence and preparation gate the encounter")
			check(s.collect("callback"),"Callback discovery")
			for id in order:
				check(s.collect(id),"Independent discovery order: "+id)
				check(not s.collect(id),"Duplicate discovery harmless")
				roundtrip(s)
			check(s.compare(),"Compare all attributed sources")
			check(not s.review(false) and s.misjudged and not s.rash and not s.reviewed,"Unsupported Code assessment has a recorded consequence")
			roundtrip(s)
			check(s.review(true),"Incorrect assessment recoverable")
			check(s.prepare("witnessed" if outcome=="record" else "private"),"Preparation selects interview participants")
			roundtrip(s)
			check(not s.decide(outcome) and s.advance() and not s.decide(outcome) and s.advance(),"Both encounter beats required")
			check(s.decide(outcome) and not s.decide(outcome),"Consequential choice is idempotent")
			check(not s.finish(),"An interview alone is not an ending")
			check(s.react("batista") and s.react("debra") and s.react("doakes"),"Professional aftermath available")
			check(not s.react("batista") and not s.finish(),"Repeat reactions harmless; personal aftermath required")
			check(s.react("rita") and s.finish(),"Return home completes story")
			if outcome=="leverage":s.repaired=true
			roundtrip(s)
			var before=s.record().duplicate(true)
			for key in ["beat","evidence","outcome","reviewed","reactions","version"]:
				var corrupt=before.duplicate(true)
				corrupt[key]={"beat":99,"evidence":["unknown"],"outcome":"kill","reviewed":false,"reactions":["rita","rita"],"version":2}[key]
				check(not s.restore(corrupt) and s.record()==before,"Corrupt record rejected atomically: "+key)
	check([original.stage,original.trust,original.evidence,original.comparisons]==preserved,"Story never mutates prior findings/trust")
	var game=load("res://scripts/metro.gd").new();root.add_child(game)
	await physics_frame
	game.story=Story.new();game.story_flow=load("res://scripts/story_flow.gd").new(game,game.story)
	game.state.stage=5;game.wetland.completed=true
	game.story.collect("callback")
	for id in ["trace_review","voicemail","quinn_account"]:game.story.collect(id)
	game.story.compare();game.story.review(true);game.story.prepare("witnessed")
	game.story_flow.stage_meeting()
	var actors=0;var colliders=0
	for node in game.office.get_children():
		if node.get_meta("cast_id","")=="quinn":
			actors+=1;check(node.position.is_equal_approx(Vector3(10.3,0,7.5)),"Existing Quinn model staged")
		if node.get_meta("interaction","")=="quinn":
			colliders+=1;check(node.position.is_equal_approx(Vector3(10.3,.95,7.5)),"Quinn collider follows visual")
	check(actors==1 and colliders==1,"No duplicated cast or interaction bodies")
	game.story_flow.encounter();check(game.visible_choices.has("Place the duplicate and callback beside the envelope"),"Existing panel presents encounter")
	game.story.advance();game.story.advance();game.story.decide("record")
	game.story_flow.aftermath("doakes")
	check(game.visible_choices.has("Discuss Doakes's concerns"),"Aftermath preserves the existing professional scrutiny conversation")
	game.state.collect("file")
	game.discuss_doakes()
	check(game.visible_choices.has("Explain the recorded case work"),"Recorded work remains available as a response after story completion")
	game.story.approach="";game.story_flow.stage_meeting()
	for node in game.office.get_children():
		if node.get_meta("cast_id","")=="quinn":check(node.position.is_equal_approx(Vector3(4.5,0,-1.5)),"Reset restores bullpen cast position")
	game.close_panel(false)
	var apartment=load("res://scripts/apartment.gd").new();root.add_child(apartment);apartment.position=Vector3(50,0,0)
	game.player.position=Vector3(43,0,3.1);game.player.yaw=-PI/2;game.player.pitch=-.43
	for i in range(5):await physics_frame
	check(game.player.focus_hit().get("id")=="home_notes","Apartment notes reachable from beside solid chair")
	print("STORY PASS / failures ",failures)
	game.queue_free()
	await process_frame
	await create_timer(.1).timeout
	quit(0 if failures==0 else 1)
