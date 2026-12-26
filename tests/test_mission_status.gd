extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	# Instantiate only the controller, without creating the scene or reading
	# durable checkpoints. Every progression state below is an isolated fixture.
	var game=preload("res://scripts/metro.gd").new()
	var settings_type=preload("res://scripts/game_settings.gd")
	var scale:float=1.0
	for tenth in range(11,16):
		scale=game.next_text_scale(scale)
		check(is_equal_approx(scale,float(tenth)/10.0),"Text-size cycle reaches "+str(tenth*10)+" percent")
	check(game.next_text_scale(scale)==1.0,"150 percent wraps to 100")
	check(game.next_text_scale(1.4000000000000004)==1.5,"Rounded 140 percent never skips 150")
	var mirror=settings_type.new("user://test-mission-missing-config.cfg")
	mirror.text_scale=scale
	var encoded:String=mirror._config().encode_to_text()
	mirror.text_scale=1.0
	check(mirror._restore_web_config(encoded) and mirror.text_scale==1.5,"Complete web settings mirror accepts and restores 150 percent")
	game.settings.bindings["notebook"]=KEY_N
	game.settings.hints_enabled=true
	check("Begin with the case file." in game.mission_status(),"Fresh case has its starting objective")
	check("[N] Notebook" in game.mission_status(),"Status respects remapped notebook control")
	check(not ("SECOND SIGNATURE" in game.mission_status()),"Future case remains undisclosed")
	game.location="apartment"
	check("Return to Miami Metro" in game.mission_status() and "case file" in game.mission_status(),"Going home early retains the unfinished first-case objective")
	game.location="metro"
	game.state.stage=3
	check("Review your comparisons" in game.mission_status(),"Supported records prompt a notebook review")
	game.state.stage=4
	check("Submit your supported finding." in game.mission_status(),"A finding prompts submission")
	game.state.accused=true
	check("Revisit the record" in game.mission_status(),"Unresolved correction takes priority over submission")
	game.location="apartment"
	check("Return to Miami Metro" in game.mission_status() and "correction" in game.mission_status(),"Home status retains the unresolved correction")
	game.location="metro"
	game.state.corrected=true
	check("Submit your supported finding." in game.mission_status(),"Corrected record allows return to submission prompt")
	game.state.stage=5
	check("THE MISSING SAMPLE FILED" in game.mission_status(),"Resume reflects the closed case")
	check("field-origin record" in game.mission_status(),"Missing field supplement has a physical destination")
	game.location="apartment"
	check("Return to Miami Metro" in game.mission_status() and "field-origin record" in game.mission_status(),"Early trip home does not conceal the next field lead")
	game.location="metro"
	check(game.current_hint_topic()=="field","Closed custody report must route Harry to unfinished field follow-up, not restart guidance")
	var Lines=preload("res://scripts/voice_lines.gd")
	var first_field: Dictionary=game.next_hint_panel()
	check(first_field.title=="HARRY / FIELD FOLLOW-UP" and not ("fresh case" in first_field.body),"Closed report no longer suggests restarting the active investigation")
	check("field-origin record" in game.next_hint_panel().body,"Second field hint identifies the actual source")
	check("travel briefing" in game.next_hint_panel().body and game.hint_tier==2,"Escalating field hint remains capped")
	game.state.collect("file");game.state.collect("lab");game.wetland.collect("field_lead")
	check("travel briefing" in game.next_hint_panel().body and game.hint_tier==1,"A new lead resets the hint sequence")
	game.location="apartment"
	check("Return to Miami Metro" in game.mission_status() and "Mile Nine travel briefing" in game.mission_status(),"Home status retains the already available travel objective")
	game.location="metro"
	game.location="swamp"
	check(game.current_hint_topic()=="swamp","Field hints never expose the later story")
	check(game.next_hint_panel().body==Lines.text("harry_marsh_1"),"Entering the field retains the approved first recorded hint")
	game.wetland.evidence.assign(["field_lead","cooler_tag"])
	check(game.next_hint_panel().body==Lines.text("harry_marsh_2"),"Collected tag directs Harry to the uncollected survey log")
	game.wetland.evidence.assign(["cooler_tag","survey_log"])
	check("Compare the collected records" in game.mission_status(),"Both field sources prompt comparison")
	check("Compare the collected records" in game.next_hint_panel().body,"Both field records direct the optional hint to the notebook")
	game.wetland.compared=true
	game.wetland.premature=true
	check("screening note" in game.mission_status(),"Correction requires the missing field screening note")
	check("screening note" in game.next_hint_panel().body,"Harry identifies the recovery step after a premature claim")
	game.wetland.evidence.append("screening")
	check("Review your findings" in game.mission_status(),"After collecting screening the player returns to the notebook")
	check("choose a finding" in game.next_hint_panel().body,"Completed screening returns the hint to the notebook without revealing the answer")
	game.wetland.finding=true
	check("Return to Miami Metro" in game.mission_status(),"Recorded field finding permits a clear return prompt")
	check("Return to Miami Metro" in game.next_hint_panel().body,"Recorded field finding stops repeating exploration clues")
	game.settings.hints_enabled=false
	check(not ("Harry" in game.mission_status()),"Disabled hints have no visible shortcut")
	game.location="metro"
	check("File the field follow-up" in game.mission_status(),"Returned field case prompts filing")
	game.location="apartment"
	check("Return to Miami Metro" in game.mission_status() and "Batista" in game.mission_status(),"Returning home early preserves the unfinished field report objective")
	game.location="metro"
	check(game.current_hint_topic()=="field","Returning from field with an unfiled finding still routes Harry to the follow-up")
	check("Batista" in game.next_hint_panel().body and not ("fresh case" in game.next_hint_panel().body),"The pending report stays available in Harry's guidance")
	game.wetland.completed=true
	check("THE SECOND SIGNATURE" in game.mission_status() and "Batista" in game.mission_status(),"Completed prerequisite shows the new case")
	check(game.current_hint_topic()=="story","New continuation activates its own hints")
	game.player=CharacterBody3D.new()
	game.add_child(game.player)
	game.player.position=Vector3(-12,0,1)
	game.forensic_hint_anchor=game.player.position
	game.forensic_context=true
	check(game.current_hint_topic()=="forensics","Explicit R3 session permits its own hint at the workstation")
	game.player.position=Vector3(4,0,1)
	check(game.current_hint_topic()=="story","Walking away restores the active story's guidance")
	game.player.position=game.forensic_hint_anchor
	game.forensics.submitted=true
	check(game.current_hint_topic()=="story","Filed R3 addendum cannot steal main-story hints")
	game.forensics.submitted=false
	game.location="apartment"
	check(game.current_hint_topic()=="story","Apartment progression must not use R3 hints")
	game.location="swamp"
	check(game.current_hint_topic()=="swamp","Field revisit takes precedence over optional lab or story")
	check("already filed" in game.next_hint_panel().body,"Completed field revisit does not request recollection")
	game.location="archive"
	check(game.current_hint_topic()=="archive","Exercise guidance stays separate")
	game.forensic_context=false
	game.location="metro"
	game.story.collect("callback")
	game.story_flow=preload("res://scripts/story_flow.gd").new(game,game.story)
	var story_before: Dictionary=game.story.record().duplicate(true)
	check(game.next_hint_panel().body.begins_with(Lines.text("harry_story_5")),"New story task begins with a general recorded hint")
	check(game.next_hint_panel().body.begins_with(Lines.text("harry_story_6")),"Repeated asks reveal more detail")
	check(game.next_hint_panel().body.begins_with(Lines.text("harry_story_7")) and game.hint_tier==2,"Story hint is capped on the third level")
	check(story_before==game.story.record(),"Hints cannot mutate the story checkpoint")
	check("laboratory bench" in game.mission_status(),"Callback introduces a physical source without revealing its findings")
	check(not ("signature proves" in game.mission_status()),"Uncollected details remain hidden")
	game.story.collect("trace_review")
	check(game.next_hint_panel().body.begins_with(Lines.text("harry_story_5")) and game.hint_tier==1,"Collecting a new story record resets hint escalation")
	check("Speak with Quinn" in game.mission_status(),"Collected review advances to remaining Metro source")
	game.story.collect("quinn_account")
	check("Return home" in game.mission_status(),"Last remote source points to home, not another notebook task")
	game.location="apartment"
	check("DEXTER'S APARTMENT" in game.mission_status() and not ("MISSING SAMPLE" in game.mission_status()),"Home status names the current location")
	check("answering machine" in game.mission_status(),"Uncollected voicemail points to its physical object")
	game.story.collect("voicemail")
	check("story notebook" in game.mission_status(),"All records now permit notebook comparison")
	game.story.compare()
	check("personal notes" in game.mission_status() and not ("story notebook" in game.mission_status()),"Assessment belongs to apartment notes rather than the story notebook")
	game.location="metro"
	check("Return home to review your interpretation" in game.mission_status(),"Apartment-only assessment directs travel")
	game.story.review(false)
	check("Return home to review your interpretation" in game.mission_status(),"Incorrect assessment retains the recovery path")
	game.story.review(true)
	check("Return home to prepare" in game.mission_status(),"Preparation directs back to the apartment")
	game.location="apartment"
	check("Prepare for the interview in your personal notes." in game.mission_status(),"Prepared assessment names the actual interaction")
	for route in ["witnessed","private"]:
		var branch=preload("res://scripts/story_state.gd").new()
		for id in ["callback","trace_review","quinn_account","voicemail"]:branch.collect(id)
		branch.compare();branch.review(true);branch.prepare(route)
		game.story=branch
		game.location="apartment"
		check("Return to Miami Metro" in game.mission_status(),"Arranged "+route+" meeting prompts travel")
		game.location="metro"
		check("southeast interview room" in game.mission_status(),"Arranged "+route+" meeting identifies the room")
		branch.advance();branch.advance()
		branch.decide("record" if route=="witnessed" else "leverage")
		check("Speak to Batista" in game.mission_status(),"Interview aftermath points to Batista")
		game.location="apartment"
		check("Return to Miami Metro to speak to Batista" in game.mission_status(),"Premature trip home does not hide unfinished professional aftermath")
		game.location="metro"
		branch.react("batista")
		check("Return home and check in with Rita" in game.mission_status(),"After Batista the player is directed home")
		game.location="apartment"
		check("Check in with Rita" in game.mission_status(),"Home objective names the personal aftermath")
		branch.react("rita")
		check("Open your personal notes to close the evening" in game.mission_status(),"Both reactions point to the epilogue")
		branch.finish()
		check("Case complete" in game.mission_status(),"Both routes reach a clear completion state")
	var prior=game.story.record().duplicate(true)
	game.mission_status()
	check(prior==game.story.record(),"Reading status cannot mutate the underlying story")
	game.free()
	print("MISSION STATUS: ", "PASS" if failures==0 else "FAIL", " / failures ", failures)
	quit(0 if failures==0 else 1)
