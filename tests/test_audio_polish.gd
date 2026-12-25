extends SceneTree
## Narrow integration check; no full level load, save file, or UI required.
const Director = preload("res://scripts/audio_director.gd")
const Lines = preload("res://scripts/voice_lines.gd")

class Preferences extends RefCounted:
	var master_volume := 1.0
	var dialogue_volume := 1.0
	var ambient_volume := 1.0
	var music_volume := 1.0
	var sfx_volume := 1.0

class Listener extends Node3D:
	var active := true

class Routines extends Node3D:
	func actor_for(id: String) -> Node3D:
		return self if id in ["debra","batista"] else null

class Host extends Node:
	var player := Listener.new()
	var routines := Routines.new()
	var playing := true
	var active_dialog := ""
	var toast := "Notebook updated"
	func _ready() -> void:
		add_child(player)
		add_child(routines)
	func notify(message: String) -> void:
		toast = message

var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)

func _initialize() -> void: call_deferred("verify")

func verify() -> void:
	var host := Host.new()
	root.add_child(host)
	var director := Director.new()
	host.add_child(director)
	director.initialize(host,Preferences.new())
	director.set_room("metro")
	host.playing = false
	director.tick(.5,true,true,false,true)
	check(not director.started and not director.bed.playing and not director.music.playing,"Title screen cannot start world playback")
	host.playing = true

	director.cue("step")
	director.cue("folder")
	director.cue("folder")
	director.cue("step")
	var steps := 0
	var folios := 0
	for source in director.effects:
		if source.stream == director.streams.bookOpen: folios += 1
		if source.stream in [director.streams.footstep00,director.streams.footstep01]: steps += 1
	check(steps == 1 and folios == 1,"A step and interaction each sound once in the same frame")
	director.tick(.1,false,false,false,false)
	check(director.step_cooldown == 0 and director.cue_cooldown == 0,"Both cooldowns recover")
	check(director.started and director.bed.playing and director.bed_level > -60 and director.bed_level < -9,"Room tone fades in after Begin")
	for source in director.effects: source.stop()
	director.cue("step",true)
	check(director.effects[0].volume_db == -24.0,"Crouch footsteps are quieter")
	for id in ["folder","page","paper","door"]:
		director.cue_cooldown = 0
		director.cue(id)
	var door_sounded := false
	for source in director.effects:
		if source.stream == director.streams.doorOpen_1: door_sounded = true
	check(door_sounded and director.effects[0].volume_db == -24.0,"Busy interaction pool retains newest feedback without stealing the footstep")
	director.tick(2,false,false,false,true)
	var score_level: float = director.music_level
	var event_time: float = director.event_timer
	host.active_dialog = "PAUSED"
	director.tick(10,true,true,false,false)
	director.exchange(0)
	check(director.music.stream_paused and director.bed.stream_paused,"Pause suspends ambience and score")
	check(director.music_level == score_level and director.event_timer == event_time and director.voice_caption.is_empty(),"Pause freezes world timing and cannot trigger office chatter")
	host.active_dialog = ""
	director.tick(.1,false,false,false,true)
	check(not director.music.stream_paused and not director.bed.stream_paused,"Resume restores streaming playback")

	director.exchange(0)
	check(director.voice_caption.begins_with("Debra: ") and director.background_queue.size() == 1,"First office speaker is captioned")
	check(host.toast == "Notebook updated","Overheard conversation preserves case notifications")
	director.chatter.stop()
	director.chatter.finished.emit()
	check(director.voice_caption.begins_with("Batista: ") and director.background_queue.is_empty(),"Caption follows second speaker")
	director.chatter.stop()
	director.chatter.finished.emit()
	check(director.voice_caption.is_empty(),"Last ambient caption clears as the recording finishes")

	director.exchange(0)
	director.speak("dexter",Lines.text("dexter_account"))
	check(director.voice_caption.begins_with("Dexter: ") and director.background_queue.is_empty() and not director.chatter.playing,"Foreground speech interrupts background audio and text together")
	director.next_background()
	check(director.voice_caption.begins_with("Dexter: "),"A stale background callback cannot clear a foreground line")
	director.cancel_voice()
	director.begin_captions({"speaker":"debra","text":"One. Two.","captions":[[0,"One."],[.75,"Two."]]})
	director.advance_captions(.74)
	check(director.voice_caption == "Debra: One.","Caption holds until its cue")
	director.advance_captions(.75)
	check(director.voice_caption == "Debra: Two.","Caption advances at its cue")
	director.set_room("apartment")
	check(director.voice_caption.is_empty() and director.captions.is_empty(),"Changing room clears subtitle state")
	check(not director.started and director.bed.stream == null and director.music_level == -80.0 and director.duck == 0,"Room change clears previous mix and transitions")
	director.tick(.1,false,false,false,false)
	check(director.bed.stream == director.streams.apartment_air and director.bed.playing,"New room fades in its own ambience")
	# Stop and detach playback while its owning nodes are still alive. The
	# dummy audio driver releases playback asynchronously during its mix.
	director.cancel_voice()
	for source in director.get_children():
		source.stop()
		source.stream = null
	director.streams.clear()
	var settle_until := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < settle_until:
		await process_frame
	host.queue_free()
	await process_frame
	await process_frame
	check(not is_instance_valid(host) and not is_instance_valid(director),"Audio host and director are freed before test exit")
	# Allow any final dummy-driver removal to settle after node destruction.
	await create_timer(.12).timeout
	print("Office subtitles and interaction sounds: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
