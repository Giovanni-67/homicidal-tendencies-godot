extends Node
## Fixed pools and imported streams: no per-frame decoding buffers or live TTS.
const Lines = preload("res://scripts/voice_lines.gd")
const CHANNELS := ["Dialogue", "Music", "Environment", "SFX"]
const CLIPS := ["click_001", "switch_002", "close_001", "bookOpen", "bookClose", "bookFlip1", "bookFlip2", "doorOpen_1", "doorClose_1", "footstep00", "footstep01", "creak1", "metro_air", "apartment_air", "street", "lab_motor", "telephone", "typing", "tension"]
const EFFECTS := {"menu":"click_001", "close":"close_001", "folder":"bookOpen", "page":"bookFlip1", "paper":"bookFlip2", "door":"doorOpen_1", "chair":"creak1", "scope":"switch_002", "computer":"typing", "step":"footstep00"}
var settings: RefCounted
var host: Node
var streams: Dictionary = {}
var effects: Array[AudioStreamPlayer] = []
var spatial: Array[AudioStreamPlayer3D] = []
var bed: AudioStreamPlayer
var music: AudioStreamPlayer
var voice: AudioStreamPlayer
var manifest: Dictionary = {}
var voice_queue: Array = []
var voice_id := ""
var captions: Array = []
var caption_index := 0
var caption_speaker := ""
var recent: Array[String] = []
var chatter: AudioStreamPlayer3D
var background_queue: Array = []
var background_actor: Node3D
var voice_actor: Node3D
var voice_caption := ""
var room := ""
var started := false
var event_timer := 5.0
var step_timer := 0.0
var cue_cooldown := 0.0
var step_cooldown := 0.0
var duck := 0.0
var music_level := -80.0
var bed_level := -60.0
# Slot zero belongs to footsteps; the remaining slots prioritize interactions.
var next_effect_index := 1
var npc_step_elapsed := 0.0
var events_played := 0

func initialize(game: Node, preferences: RefCounted) -> void:
	host = game; settings = preferences
	for channel in CHANNELS:
		if AudioServer.get_bus_index(channel) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count-1, channel)
		AudioServer.set_bus_send(AudioServer.get_bus_index(channel), "Master")
	# Exported resources may enumerate as .remap files; load canonical paths.
	for clip in CLIPS: streams[clip] = load("res://assets/audio/"+clip+".ogg")
	for i in range(4): effects.append(make_player("SFX"))
	for i in range(5):
		var source := AudioStreamPlayer3D.new()
		source.bus = "Environment"; source.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		source.max_distance = 14; source.unit_size = 3; source.volume_db = -14
		add_child(source); spatial.append(source)
	chatter = spatial.back()
	chatter.bus = "Dialogue"
	chatter.playback_type = dialogue_playback_type(OS.has_feature("web"))
	chatter.finished.connect(next_background)
	bed = make_player("Environment"); music = make_player("Music"); voice = make_player("Dialogue")
	voice.playback_type = dialogue_playback_type(OS.has_feature("web"))
	voice.finished.connect(next_voice)
	if FileAccess.file_exists("res://assets/audio/voices/manifest.json"):
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/voices/manifest.json"))
		if data is Array:
			for line in data: manifest[line.text] = line
	apply_settings()

# Imported short dialogue uses the WebAudio sample scheduler on Web rather
# than the non-threaded stream ring buffer, which can underrun during slow
# rendering. Preserve native playback and every other existing audio pool.
static func dialogue_playback_type(web: bool) -> AudioServer.PlaybackType:
	return AudioServer.PLAYBACK_TYPE_SAMPLE if web else AudioServer.PLAYBACK_TYPE_STREAM

func make_player(bus_name: String) -> AudioStreamPlayer:
	var source := AudioStreamPlayer.new(); source.bus = bus_name
	source.playback_type = AudioServer.PLAYBACK_TYPE_STREAM; add_child(source)
	return source

func apply_settings() -> void:
	chatter.volume_db = -9+linear_to_db(maxf(.0001,settings.ambient_volume))
	for item in [["Master",settings.master_volume],["Dialogue",settings.dialogue_volume],["Music",settings.music_volume],["Environment",settings.ambient_volume],["SFX",settings.sfx_volume]]:
		var index := AudioServer.get_bus_index(item[0])
		AudioServer.set_bus_mute(index, item[1] <= 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(.0001,item[1])))

func set_room(value: String) -> void:
	if value == room: return
	room = value; started = false; bed.stop(); music.stop(); cancel_voice()
	bed.stream = null
	bed_level = -60.0; bed.volume_db = bed_level
	music_level = -80.0; music.volume_db = music_level
	duck = 0.0
	for source in spatial: source.stop()
	effects[0].stop()
	event_timer = 5.0; step_timer = 0.0; npc_step_elapsed = 0.0
	step_cooldown = 0.0

func cue(id: String, quiet_step: bool = false) -> void:
	# Keep footsteps from starving interface feedback. The interaction pool
	# reuses its oldest slot when full.
	var is_step := id == "step"
	if (step_cooldown if is_step else cue_cooldown) > 0: return
	var key: String = ["footstep00","footstep01"].pick_random() if is_step else EFFECTS.get(id, id)
	if not streams.has(key): return
	var source: AudioStreamPlayer
	if is_step:
		source = effects[0]
		if source.playing: return
		step_cooldown = .07
	else:
		var chosen := next_effect_index
		var count := effects.size()-1
		for offset in range(count):
			var index: int = 1+(next_effect_index-1+offset)%count
			if not effects[index].playing:
				chosen = index
				break
		source = effects[chosen]
		next_effect_index = 1+chosen%count
		if source.playing: source.stop()
		cue_cooldown = .07
	source.stream = streams[key]
	source.volume_db = (-24.0 if quiet_step else -18.0) if is_step else -13.0
	source.pitch_scale = randf_range(.94,.99) if is_step and quiet_step else randf_range(.97,1.03)
	source.play()

func spatial_event(key: String, position: Vector3) -> void:
	if not streams.has(key): return
	for source in spatial:
		if source == chatter or source.playing: continue
		source.position = position
		source.stream = streams[key]
		source.play()
		events_played += 1
		return

func recording(file: String) -> AudioStream:
	var path := "res://assets/audio/voices/"+file
	if not streams.has(path):
		if not ResourceLoader.exists(path): return null
		# Small LRU for streamed lines. Never retain the full dialogue library.
		if recent.size() >= 12: streams.erase(recent.pop_front())
		streams[path] = load(path)
	recent.erase(path)
	recent.append(path)
	return streams[path]

func exchange(index: int) -> void:
	if room != "metro" or menu_paused() or not host.player.active or voice.playing or chatter.playing: return
	if host.player.global_position.distance_to(Vector3(4.7,1,.4)) > 10: return
	for id in ["debra","batista"]:
		var text := Lines.text(id+"_shift_"+str(index%3))
		if manifest.has(text): background_queue.append(manifest[text])
	next_background()

func release_background_speaker() -> void:
	# This actor is separate from the panel speaker. Only the owner of
	# the active ambient line may release its gesture.
	if is_instance_valid(background_actor) and background_actor != voice_actor and background_actor.has_method("set_speaking"):
		background_actor.set_speaking(false)
	background_actor = null

func stop_background() -> void:
	chatter.stop()
	background_queue.clear()
	release_background_speaker()
	if not voice.playing and voice_queue.is_empty(): clear_captions()

func background_partner(actor: Node3D, speaker_id: String) -> Node3D:
	var routines: Node = host.routines
	if not is_instance_valid(actor) or not is_instance_valid(routines): return null
	# Production exchanges require the pair to still be at the shared
	# conversation station. Lightweight AudioDirector hosts may omit routing.
	if routines.has_method("exchange_partner") and not is_instance_valid(routines.exchange_partner(actor.get_parent())):
		return null
	var other: Node3D = routines.actor_for("batista" if speaker_id=="debra" else "debra")
	return other

func place_background_source() -> void:
	if is_instance_valid(background_actor):
		chatter.global_position = background_actor.view_origin() if background_actor.has_method("view_origin") else background_actor.global_position+Vector3.UP*1.5

func next_background() -> void:
	# Ignore a stale callback while a different line is already in flight.
	if chatter.playing: return
	release_background_speaker()
	if voice.playing or not voice_queue.is_empty():
		background_queue.clear()
		return
	clear_captions()
	if not is_instance_valid(host.routines):
		background_queue.clear()
		return
	while not background_queue.is_empty():
		var line: Dictionary = background_queue.pop_front()
		var actor: Node3D = host.routines.actor_for(line.speaker)
		var partner := background_partner(actor,line.speaker)
		if not is_instance_valid(actor) or not is_instance_valid(partner): continue
		chatter.stream = recording(line.file)
		if chatter.stream == null: continue
		background_actor=actor
		if actor.has_method("set_speaking"): actor.set_speaking(true,partner)
		place_background_source()
		chatter.play()
		begin_captions(line)
		return

func panel_recordings(body: String, speaker: String = "") -> Array:
	# Match complete authored paragraphs only, never instructions, menu labels,
	# relationship summaries or text interpolated from the player's save.
	var available: Array = []
	for paragraph in body.split("\n",false):
		var line: Dictionary = manifest.get(paragraph.strip_edges(),{})
		if not line.is_empty() and (speaker.is_empty() or line.speaker == speaker):
			if ResourceLoader.exists("res://assets/audio/voices/"+line.file, "AudioStream"):
				available.append(line)
	return available

func has_panel_recording(body: String) -> bool:
	return not panel_recordings(body).is_empty()

func speak_panel(body: String, speaker: String = "") -> void:
	cancel_voice()
	voice_queue = panel_recordings(body, speaker)
	if not voice_queue.is_empty(): next_voice()

func speak(speaker: String, text: String) -> void:
	speak_panel(text,speaker)

func release_speaker() -> void:
	if is_instance_valid(voice_actor): voice_actor.set_speaking(false)
	voice_actor = null

func next_voice() -> void:
	release_speaker()
	if voice_queue.is_empty():
		cancel_voice()
		return
	var line: Dictionary = voice_queue.pop_front()
	voice.stream = recording(line.file)
	if voice.stream == null:
		cancel_voice()
		return
	voice_id = line.speaker
	if voice_id == "harry" and is_instance_valid(host.harry):
		voice_actor = host.harry.actor
	elif voice_id != "dexter":
		for candidate in get_tree().get_nodes_in_group("miami_metro_cast"):
			if candidate.get_meta("cast_id","") == voice_id and host.office.is_ancestor_of(candidate):
				voice_actor = candidate
				break
	if is_instance_valid(voice_actor):
		voice_actor.set_speaking(true,host.player)
		if is_instance_valid(host.routines): host.routines.face_speaker(voice_id)
	begin_captions(line)
	voice.play()

func begin_captions(line: Dictionary) -> void:
	captions = line.get("captions",[])
	if captions.is_empty(): captions = [[0,line.text]]
	caption_speaker = String(line.speaker).capitalize()
	caption_index = 0
	voice_caption = caption_speaker+": "+captions[0][1]

func advance_captions(at: float) -> void:
	while caption_index + 1 < captions.size() and at >= captions[caption_index+1][0]:
		caption_index += 1
		voice_caption = caption_speaker+": "+captions[caption_index][1]

func clear_captions() -> void:
	voice_caption = ""
	caption_speaker = ""
	caption_index = 0
	captions = []

func cancel_voice() -> void:
	if is_instance_valid(voice): voice.stop()
	if is_instance_valid(chatter): chatter.stop()
	background_queue.clear()
	release_background_speaker()
	voice_queue.clear()
	clear_captions()
	voice_id = ""
	release_speaker()

func menu_paused() -> bool:
	return not host.playing or host.active_dialog in ["PAUSED","SETTINGS","AUDIO SETTINGS","HOMICIDAL TENDENCIES","KEYBINDINGS","PRESS A KEY","ASSET CREDITS","ABOUT THE PREVIEW","HOW TO INVESTIGATE"]

func tick(delta: float, active: bool, moving: bool, crouched: bool, tense: bool) -> void:
	cue_cooldown = maxf(0,cue_cooldown-delta)
	step_cooldown = maxf(0,step_cooldown-delta)
	var paused := menu_paused()
	for source in spatial:
		if source.stream_paused != paused: source.stream_paused = paused
	for source in [bed,music]:
		if source.stream_paused != paused: source.stream_paused = paused
	if paused:
		# Suspend room and score at their existing level. Interface clicks
		# still work in settings; footsteps and timed world events do not.
		if voice.playing or chatter.playing or not voice_caption.is_empty(): cancel_voice()
		if effects[0].playing: effects[0].stop()
		step_timer = 0
		return
	# Browser playback starts following Begin/Continue, never on page load.
	if not started:
		var key := "apartment_air" if room == "apartment" else "metro_air"
		if room != "swamp" and streams.has(key):
			bed.stream = streams[key]; bed.stream.loop = true; bed.volume_db = bed_level; bed.play()
		music.stream = streams.get("tension"); music.stream.loop = true
		started = true
	if chatter.playing:
		# A coworker may yield to the player or leave the station while a
		# line is playing. Don't leave a disembodied conversation behind.
		if not is_instance_valid(background_partner(background_actor,caption_speaker.to_lower())):
			stop_background()
		else:
			place_background_source()
	if caption_index + 1 < captions.size():
		if voice.playing: advance_captions(voice.get_playback_position())
		elif chatter.playing: advance_captions(chatter.get_playback_position())
	# A fast duck protects the first words, with slower recovery to avoid
	# the room and score pumping in the gaps between paragraphs.
	var speech_audible: bool = settings.dialogue_volume > 0
	var target_duck := -9.0 if voice.playing and speech_audible else (-3.0 if chatter.playing and speech_audible and settings.ambient_volume > 0 else 0.0)
	duck = move_toward(duck,target_duck,delta*(36.0 if target_duck < duck else 10.0))
	bed_level = move_toward(bed_level,-9.0,delta*48.0)
	bed.volume_db = bed_level+duck
	# Start/release the score gradually without restarting as tension flickers.
	music_level = move_toward(music_level,-23.0+duck if tense else -80.0,delta*(28.0 if tense else 16.0))
	music.volume_db = music_level
	if music_level > -70 and not music.playing: music.play()
	if music_level <= -75 and music.playing: music.stop()
	if not active: step_timer = 0; return
	npc_step_elapsed += delta
	if room=="metro" and npc_step_elapsed>=.62 and is_instance_valid(host.routines):
		npc_step_elapsed=0
		for colleague in host.routines.colleagues.values():
			if colleague.velocity.length()>.4 and colleague.global_position.distance_to(host.player.global_position)<9:
				spatial_event("footstep01",colleague.global_position); break
	step_timer += delta if moving else -step_timer
	if room != "swamp" and step_timer >= (.7 if crouched else .46): cue("step",crouched); step_timer = 0
	event_timer -= delta
	if event_timer <= 0:
		event_timer = randf_range(8,16) if room == "metro" else randf_range(22,40)
		if voice.playing or chatter.playing: return
		if room == "metro":
			var stations := [Vector3(.3,1,-1.5),Vector3(6.5,1,1.2),Vector3(-9.6,1,-1.5),Vector3(9,1,-1)]
			var sound: String = ["typing","bookFlip2","telephone","lab_motor","creak1"].pick_random()
			spatial_event(sound,stations[2] if sound == "lab_motor" else stations.pick_random())
		elif room == "apartment":
			match randi_range(0,3):
				0: spatial_event("telephone",Vector3(-4.8,1,3))
				1: spatial_event("creak1",Vector3(2,1,1))
				_: spatial_event("street",Vector3(0,1,-5))

func diagnostics() -> Dictionary:
	var controls: Array=[]
	if host.active_dialog=="AUDIO SETTINGS" and is_instance_valid(host.modal):
		for slider in host.modal.find_children("*","HSlider",true,false):
			var rect: Rect2=slider.get_global_rect(); controls.append({"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"value":slider.value})
	return {"controls":controls,"levels":[settings.master_volume,settings.dialogue_volume,settings.music_volume,settings.ambient_volume,settings.sfx_volume],"room":room,"voice":voice.playing,"caption":voice_caption,"speaker":voice_id,"lines":manifest.size(),"queued":voice_queue.size(),"players":get_child_count(),"events":events_played,"streams":streams.size(),"voice_playback":"sample" if voice.playback_type==AudioServer.PLAYBACK_TYPE_SAMPLE else "stream","chatter_playback":"sample" if chatter.playback_type==AudioServer.PLAYBACK_TYPE_SAMPLE else "stream","voice_position":voice.get_playback_position() if voice.playing else 0.0,"voice_length":voice.stream.get_length() if voice.stream!=null else 0.0}

func _exit_tree() -> void:
	cancel_voice()
	for source in get_children():
		source.stop()
		source.stream = null
	streams.clear()
