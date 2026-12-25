extends SceneTree
var failures := 0
func check(value: bool, message: String) -> void:
	if not value: failures += 1; push_error(message)
func _initialize() -> void: call_deferred("verify")
func verify() -> void:
	var Settings = load("res://scripts/game_settings.gd")
	var legacy := ConfigFile.new(); legacy.set_value("settings","ambient_volume",.25)
	legacy.save("user://m8-audio-test.cfg")
	var preferences = Settings.new("user://m8-audio-test.cfg")
	check(preferences.ambient_volume == .25 and preferences.dialogue_volume == 1,"Legacy environment level and new defaults preserved")
	preferences.master_volume=.5; preferences.dialogue_volume=.75; preferences.music_volume=0; preferences.sfx_volume=.25
	check(preferences.save(),"Five-channel settings save")
	var restored = Settings.new("user://m8-audio-test.cfg")
	for name in ["master_volume","dialogue_volume","music_volume","ambient_volume","sfx_volume"]:
		check(restored.get(name)==preferences.get(name),"Independent level survives reload: "+name)
	var game = load("res://scenes/metro.tscn").instantiate(); root.add_child(game)
	await process_frame
	var director = game.audio
	check(director.get_child_count()==12,"Fixed twelve-player pool")
	check(director.dialogue_playback_type(true)==AudioServer.PLAYBACK_TYPE_SAMPLE and director.dialogue_playback_type(false)==AudioServer.PLAYBACK_TYPE_STREAM,"Only browser dialogue selects non-streaming WebAudio sample")
	for source in director.get_children(): check(source.playback_type==AudioServer.PLAYBACK_TYPE_STREAM,"Native playback stays streaming for all existing players")
	director.apply_settings()
	game.playing=true; game.close_panel()
	for i in range(200): director.tick(.02,true,true,false,false); director.cue("menu")
	check(director.get_child_count()==12,"Repeated footsteps and menus do not allocate players")
	director.speak("unknown","Unavailable recording")
	check(not director.voice.playing and director.voice_caption.is_empty(),"Missing voice uses subtitles without stale playback")
	var lines = preload("res://scripts/voice_lines.gd")
	check(director.manifest.size()==lines.entries.size()+2,"All authored lines plus both witness statements")
	for key in lines.entries:
		var row = director.manifest.get(lines.text(key),{})
		check(row.get("speaker","")==key.get_slice("_",0),"Speaker matches "+key)
		check(ResourceLoader.exists("res://assets/audio/voices/"+row.file),"Imported voice "+key)
	for id in game.state.definition.statements:
		check(director.manifest[game.state.definition.statements[id].text].speaker==id,"Witness recording "+id)
	for id in ["masuka","debra","batista","doakes"]:
		game.talk(id)
		check(director.voice.playing and director.voice_id==id and director.voice_actor.speaking,"Live conversation "+id)
		game.access_question(id)
		check(director.voice_id==id,"Access follow-up "+id)
		game.custody_question(id)
		check(director.voice_id==id,"Route follow-up "+id)
		game.forensic_conversation(id)
		check(director.voice_id==id,"Laboratory response "+id)
		game.reactions.discuss(id)
		check(director.voice_id==id and director.voice_queue.is_empty(),"No narration of colleague metadata")
	game.close_panel()
	for id in ["lundy","matthews"]:
		game.interact(id)
		check(director.voice_id==id and director.voice_actor.speaking,"Office interaction "+id)
	game.close_panel()
	game.settings.hints_enabled=true
	game.show_hint()
	check(director.voice_id=="harry" and director.voice.playing and director.voice_actor==game.harry.actor,"Harry appears and speaks a recorded hint")
	# A newly applicable text-only hint must not retain the prior recorded
	# line, caption, speaker pose, or skip reservation.
	var original_case_stage: int=game.state.stage
	game.state.stage=5
	game.show_hint()
	check(game.active_dialog=="HARRY / FIELD FOLLOW-UP" and not ("fresh case" in game.visible_body),"Actual Harry panel follows the active unfinished field case")
	check(not director.voice.playing and director.voice_caption.is_empty() and director.voice_queue.is_empty() and not game.modal_speech_skip_reserved,"Text-only field guidance cancels stale voice and skip reservation")
	game.state.stage=original_case_stage
	game.show_hint()
	check(director.voice_id=="harry" and director.voice.playing,"Recorded guidance resumes when the original context becomes applicable")
	game.show_pause()
	check(director.voice_caption.is_empty() and not director.voice.playing,"Pause clears speech")
	game.close_panel()
	game.show_panel("INTERVIEW / CHECK",lines.text("quinn_account")+"\n\n"+lines.text("dexter_account")+"\n\n"+lines.text("quinn_request"),[])
	check(director.voice_id=="quinn" and director.voice_queue.size()==2,"Both sides of interview queued in order")
	var speaker=director.voice_actor
	director.next_voice()
	check(director.voice_id=="dexter" and not speaker.speaking,"Switching speakers releases gesture")
	director.next_voice()
	check(director.voice_id=="quinn" and speaker.speaking,"Return to Quinn")
	# Replay restarts every approved paragraph, preserving speaker ordering
	# and subtitles even with the existing Dialogue channel muted.
	var replay_button: Button=game.modal.get_child(0).get_child(0).get_child(2)
	check(replay_button.text=="Replay recorded dialogue","A voiced panel without decisions still offers replay")
	var previous_dialogue_volume: float=game.settings.dialogue_volume
	game.settings.dialogue_volume=0;director.apply_settings()
	replay_button.pressed.emit()
	check(director.voice_id=="quinn" and director.voice_queue.size()==2 and director.voice_queue[0].speaker=="dexter" and director.voice_queue[1].speaker=="quinn","Replay restores the entire ordered interview queue")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Dialogue")) and director.voice_caption.begins_with("Quinn: "),"Muted replay retains captions without unmuting the Dialogue channel")
	game.settings.dialogue_volume=previous_dialogue_volume;director.apply_settings()
	director.tick(2,false,false,false,true)
	check(director.music.playing and director.duck<0,"Interview music is lowered under speech")
	game.close_panel()
	check(not speaker.speaking and director.voice_queue.is_empty(),"Dismissal releases gestures and queue")
	# An actual coworker exchange owns exactly one speaking pose, and the
	# speaker switches together with existing recorded lines/captions.
	var debra=game.routines.colleagues.debra
	var batista=game.routines.colleagues.batista
	var original_debra: Vector3=debra.global_position
	var original_batista: Vector3=batista.global_position
	var original_player: Vector3=game.player.global_position
	var debra_mode: String=debra.mode
	var batista_mode: String=batista.mode
	game.player.global_position=Vector3(4.7,0,2.3)
	debra.global_position=Vector3(5.2,0,.5)
	batista.global_position=Vector3(4.2,0,.3)
	debra.mode="Coworker exchange";batista.mode="Coworker exchange"
	director.exchange(0)
	check(director.background_actor==debra.actor and debra.actor.speaking and not batista.actor.speaking and debra.actor.look_target==batista.actor,"Ambient line owns the actual speaking colleague and eye-line")
	check(director.chatter.global_position.distance_to(debra.actor.view_origin())<.01,"Chatter starts at the posed head")
	debra.global_position.x+=.16
	director.tick(.05,false,false,false,false)
	check(director.chatter.global_position.distance_to(debra.actor.view_origin())<.01,"Chatter source follows the speaker instead of remaining at an old position")
	director.next_background()
	check(director.background_actor==debra.actor and director.background_queue.size()==1,"Stale callback cannot interrupt an active background line")
	director.chatter.stop();director.chatter.finished.emit()
	check(director.background_actor==batista.actor and batista.actor.speaking and not debra.actor.speaking and batista.actor.look_target==debra.actor,"Background line completion releases Debra and activates Batista")
	director.chatter.stop();director.chatter.finished.emit()
	check(director.background_actor==null and not batista.actor.speaking and director.voice_caption.is_empty(),"Final background line releases every gesture and caption")
	director.exchange(1)
	batista.mode="Walking"
	director.tick(.05,false,false,false,false)
	check(director.background_actor==null and not debra.actor.speaking and not director.chatter.playing and director.background_queue.is_empty(),"Interrupted coworker exchange cannot continue in an empty station")
	batista.mode="Coworker exchange"
	director.exchange(2)
	# Same actor now speaks in a foreground interaction. The old background
	# finished callback must not steal the new focus or clear its caption.
	game.talk("debra")
	check(director.background_actor==null and director.voice_actor==debra.actor and debra.actor.speaking and debra.actor.look_target==game.player,"Foreground takes ownership of the same actor")
	director.next_background()
	check(debra.actor.speaking and director.voice_caption.begins_with("Debra:"),"Background callback cannot clear an active foreground actor")
	game.close_panel()
	director.exchange(0)
	game.show_pause()
	check(director.background_actor==null and not debra.actor.speaking and not director.chatter.playing,"Pause cancels ambient speaker focus")
	game.close_panel()
	debra.global_position=original_debra;batista.global_position=original_batista;game.player.global_position=original_player
	debra.mode=debra_mode;batista.mode=batista_mode
	game.settings.dialogue_volume=0; director.apply_settings()
	game.show_panel("RITA",lines.text("rita_home"),[])
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Dialogue")) and game.visible_body==lines.text("rita_home") and director.voice_caption.begins_with("Rita:"),"Dialogue off retains text")
	game.settings.dialogue_volume=1; director.apply_settings()
	check(director.recent.size()<=12 and director.streams.size()<=director.CLIPS.size()+12,"Voice cache bounded")
	director.set_room("apartment"); director.tick(.1,true,false,false,false)
	check(director.room=="apartment" and director.bed.stream==director.streams.apartment_air,"Apartment uses its own room ambience")
	game.show_audio_settings(); await process_frame
	check(game.modal.get_child(0).get_child(0).find_children("*","HSlider",true,false).size()==5,"All five volume controls rendered")
	game.close_panel()
	var actor=game.player.cast
	actor.animation.advance(0)
	var foot=actor.skeleton.find_bone("mixamorig_LeftFoot")
	var standing_foot=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(foot).origin).y
	game.player.cast.set_crouch(true)
	for i in range(8): game.player.cast._process(.1)
	var lowered_foot=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(foot).origin).y
	print("Crouch foot-height delta: ",lowered_foot-standing_foot)
	var knee=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftLeg).origin)
	var hip=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids.LeftUpLeg).origin)
	check(actor.to_local(knee).z>actor.to_local(hip).z+.2,"Crouch bends the knees forward")
	check(absf(lowered_foot-standing_foot)<.12,"Crouched feet stay near the standing floor level")
	check(game.player.cast.crouch_amount==1 and game.player.cast.scale==Vector3.ONE,"Crouch bends rig without squashing the model")
	director.cancel_voice(); game.queue_free(); await process_frame; await process_frame
	await create_timer(.1).timeout
	DirAccess.remove_absolute("user://m8-audio-test.cfg")
	print("Audio settings, fixed pools, legacy migration, room lifecycle and animation checks: ","PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
