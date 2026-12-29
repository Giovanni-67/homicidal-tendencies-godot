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
	var help_path:="user://test-hud-movement.cfg"
	var help_settings=settings_type.new(help_path)
	check(not help_settings.hud_movement_help,"New settings default to a compact objective HUD")
	var legacy_help:ConfigFile=help_settings._config()
	legacy_help.erase_section_key("settings","hud_movement_help")
	help_settings.hud_movement_help=true
	check(help_settings._restore_web_config(legacy_help.encode_to_text()) and not help_settings.hud_movement_help,"Legacy mirror without an explicit help field remains valid and defaults to compact")
	help_settings.hud_movement_help=true;help_settings.bindings["interact"]=KEY_F
	check(help_settings.save(),"Explicit full help persists with the actual keybindings")
	var shown=settings_type.new(help_path)
	check(shown.hud_movement_help and shown.bindings.interact==KEY_F,"Explicit saved true is not overridden by the new compact default")
	help_settings.hud_movement_help=false;help_settings.bindings["interact"]=KEY_F
	check(help_settings.save(),"Dismissed visible help persists with current keybindings")
	var hidden=settings_type.new(help_path)
	check(not hidden.hud_movement_help and hidden.bindings.interact==KEY_F,"Reload keeps hidden movement help and actual interact binding")
	var invalid_help:ConfigFile=hidden._config()
	invalid_help.set_value("settings","hud_movement_help","not a boolean")
	check(not hidden._restore_web_config(invalid_help.encode_to_text()) and not hidden.hud_movement_help and hidden.bindings.interact==KEY_F,"Malformed complete mirror cannot replace valid saved preference or controls")
	var valid_hidden:String=hidden._config().encode_to_text()
	hidden.hud_movement_help=true
	check(hidden._restore_web_config(valid_hidden) and not hidden.hud_movement_help,"Complete mirror restores hidden preference atomically")
	game.settings.bindings["notebook"]=KEY_N
	game.settings.hints_enabled=true
	check("Begin with the case file." in game.mission_status(),"Fresh case has its starting objective")
	check(game.has_method("route_interaction_label"),"Prompt labels are resolved from active investigation state")
	if game.has_method("route_interaction_label"):
		check(game.route_interaction_label({"id":"lab","label":"Read analysis bench report"})=="Read analysis bench report","The original paper label remains correct before a callback")
		check("optional" in game.route_interaction_label({"id":"lab_microscope","label":"Examine retained slides"}).to_lower() and not ("R3" in game.route_interaction_label({"id":"lab_microscope","label":"Examine retained slides"})),"Early calibration is visibly optional without advertising a later case")
	var first_case=preload("res://scripts/metro.gd").new()
	first_case.state.collect("file")
	check("intake receipt" in first_case.mission_status().to_lower() and "Masuka" in first_case.mission_status(),"A suggested next record names its real source after the first file")
	var receipt_hit: Dictionary={"id":"sample","label":"Examine dispatch and lab receipt"}
	var masuka_hit: Dictionary={"id":"masuka","label":"Talk to Masuka"}
	var first_records: Array=[first_case.state.stage,first_case.state.evidence.duplicate(),first_case.state.comparisons.duplicate()]
	check(first_case.route_interaction_label(receipt_hit)=="Read intake receipt", "Receipt prompt uses the same name as its suggested lead")
	check(first_case.route_interaction_label(masuka_hit)=="Talk to Masuka (receipt on desk)", "NPC prompt distinguishes conversation from the unrecorded document")
	check([first_case.state.stage,first_case.state.evidence,first_case.state.comparisons]==first_records,"Showing the two distinct prompts does not award evidence")
	first_case.state.collect("sample")
	check(first_case.route_interaction_label(receipt_hit)=="Review recorded intake receipt" and first_case.route_interaction_label(masuka_hit)=="Talk to Masuka","Recorded receipt has a read-only label; conversation no longer points to a completed lead")
	check("analysis" in first_case.mission_status().to_lower() and "laboratory bench" in first_case.mission_status(),"The next suggested source uses the real west lab bench")
	first_case.state.collect("lab");first_case.state.collect("transfer")
	check("Debra" in first_case.mission_status() and not ("Voss" in first_case.mission_status()),"Outstanding witness guidance identifies a source without revealing an undiscovered suspect")
	first_case.state.collect("debra")
	check("compare" in first_case.mission_status().to_lower(),"After the primary records, the next step is comparing rather than repeated collection")
	first_case.free()
	game.playing=true
	check(not ("Someone Knows" in game.mission_status()),"Fresh game does not advertise an unavailable side quest")
	game.playing=false
	game.settings.hud_movement_help=true
	check("[N] Notebook" in game.mission_status(),"Full legend respects the remapped notebook control")
	game.settings.hud_movement_help=false
	check("Begin with the case file." in game.mission_status() and not ("[N] Notebook" in game.mission_status()),"Compact status keeps the objective without repeated control boilerplate")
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
	check("boardwalk" in game.mission_status().to_lower() and "access" in game.mission_status().to_lower(),"The pre-permission HUD identifies a public request point")
	check("EAST BANK CLOSED" in game.location_directory_text("swamp") and "request" in game.location_directory_text("swamp").to_lower(),"The directory identifies the legitimate access request while the east bank is closed")
	check(game.next_hint_panel().body.begins_with(Lines.text("harry_marsh_1")) and "access" in game.next_hint_panel().body.to_lower(),"Entering the field retains the approved first hint and names the legitimate access point")
	game.wetland.evidence.assign(["field_lead","cooler_tag"])
	check("request" in game.next_hint_panel().body.to_lower() and "survey log" in game.mission_status().to_lower(),"Collected tag points to the uncollected log through legitimate bank access")
	var unsupervised_key:String=game.hint_progress_key
	game.wetland.escorted=true
	game.wetland.location="swamp"
	check("supervised" in game.mission_status().to_lower() and "survey log" in game.mission_status().to_lower() and not ("request" in game.mission_status().to_lower()),"Permitted inspection advances the HUD without telling the player to ask again")
	check("SUPERVISED" in game.location_directory_text("swamp") and not ("EAST BANK CLOSED" in game.location_directory_text("swamp")),"Directory distinguishes the player's authorized access from public closure")
	check("supervised" in game.next_hint_panel().body.to_lower() and game.hint_progress_key!=unsupervised_key and game.hint_tier==1,"Permission changes the hint progress key and next action")
	check(game.wetland.save_to("user://test-route-guidance-permission.json"),"Permission already uses the field checkpoint")
	var resumed=preload("res://scripts/wetland_state.gd").new()
	check(resumed.load_from("user://test-route-guidance-permission.json") and resumed.record()==game.wetland.record(),"Reloading retains supervised access and all original field records")
	game.wetland=resumed
	var read_only:Dictionary=game.wetland.record().duplicate(true)
	check("supervised" in game.mission_status().to_lower() and "SUPERVISED" in game.location_directory_text("swamp"),"Reloaded guidance derives from saved permission")
	check(game.wetland.record()==read_only,"Reading access guidance does not mutate saved evidence or authorization")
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
	game.playing=true
	check("Main case: Check in with Batista in the bullpen" in game.mission_status() and "Optional: Someone Knows - talk to Debra in the bullpen (east desks)" in game.mission_status(),"Debra review and Chapter Three now distinguish both legitimate objectives")
	check(game.knows.first_answer("boundary") and "receipt in the [N] notebook" in game.mission_status(),"The next optional instruction follows the actual remapped notebook key")
	check(game.knows.mark_note("call") and "return to Debra in the bullpen" in game.mission_status(),"Drafted answer identifies the actual conversation target")
	check(game.knows.meet_again(),"Prior optional arrangement is earned")
	var before_optional:Dictionary=game.after_hours.record().duplicate(true)
	var next_optional:String=game.mission_status().to_lower()
	check("a case after hours - speak to debra in the bullpen (east desks)" in next_optional and "open the reconstruction briefing" in next_optional and game.after_hours.record()==before_optional,"Completed personal arc reveals the next optional case, actual distinct landmark and briefing without a live flow or record change")
	game.knows=preload("res://scripts/someone_knows.gd").new()
	game.playing=false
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
	var second_story:Dictionary=game.next_hint_panel()
	check(second_story.body.begins_with(Lines.text("harry_story_6")) and "RETAINED RECORDS" in second_story.body,"Repeated asks identify the actual physical paper")
	var third_story:Dictionary=game.next_hint_panel()
	check(third_story.body.begins_with(Lines.text("harry_story_7")) and "Read the retained duplicate review" in third_story.body and "optional" in third_story.body.to_lower() and game.hint_tier==2,"Third hint names the actual menu action and distinguishes optional R3")
	check(story_before==game.story.record(),"Hints cannot mutate the story checkpoint")
	check("laboratory bench" in game.mission_status() and "RETAINED RECORDS" in game.mission_status(),"Callback identifies the actual physical paper without revealing its findings")
	check(not ("signature proves" in game.mission_status()),"Uncollected details remain hidden")
	if game.has_method("route_interaction_label"):
		check(game.route_interaction_label({"id":"lab","label":"Read analysis bench report"})=="Review retained laboratory records","The callback fixes the old misleading paper prompt")
		check("optional" in game.route_interaction_label({"id":"lab_microscope","label":"Examine retained slides"}).to_lower() and "R3" in game.route_interaction_label({"id":"lab_microscope","label":"Examine retained slides"}),"Optical R3 remains accessible but distinct from the story paper")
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
	if game.has_method("route_interaction_label"):
		game.location="metro";game.finale_mode=true;game.finale.start(true)
		check(game.route_interaction_label({"id":"lab","label":"Read analysis bench report"})=="Review retained harbor ledger","Last Ledger's same physical source has its own accurate label")
		check("Batista" in game.mission_status() and "0 / 3" in game.mission_status(),"Last Ledger starts with an available independent referral")
		game.finale.collect("referral")
		check("RETAINED LEDGER" in game.mission_status() and "1 / 3" in game.mission_status(),"The next Last Ledger objective names the actual physical paper")
		game.finale.collect("ledger")
		check("answering machine" in game.mission_status() and "Return home" in game.mission_status(),"The last missing source points to the correct location")
		game.location="apartment"
		check("answering machine" in game.mission_status() and not ("Return home" in game.mission_status()),"Arriving home advances the travel prompt")
		for symbol in ["circle","diamond","square"]:game.finale.choose_symbol(symbol)
		game.finale.collect("account")
		check("Compare" in game.mission_status() and "3 / 3" in game.mission_status(),"Three independent sources lead to comparison")
		game.finale.compare()
		check("decision" in game.mission_status(),"Compared sources reveal the decision step, not more source collection")
		game.finale_mode=false
		check(game.route_interaction_label({"id":"lab","label":"Read analysis bench report"})=="Review retained laboratory records","Legacy revisits retain the selected chapter's document label")
	game.free()
	print("MISSION STATUS: ", "PASS" if failures==0 else "FAIL", " / failures ", failures)
	quit(0 if failures==0 else 1)
