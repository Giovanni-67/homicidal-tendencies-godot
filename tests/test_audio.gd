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
	for source in director.get_children(): check(source.playback_type==AudioServer.PLAYBACK_TYPE_STREAM,"Stream playback preserves browser audio lifecycle")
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
	director.tick(2,false,false,false,true)
	check(director.music.playing and director.duck<0,"Interview music is lowered under speech")
	game.close_panel()
	check(not speaker.speaking and director.voice_queue.is_empty(),"Dismissal releases gestures and queue")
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
