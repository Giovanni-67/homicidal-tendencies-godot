extends SceneTree

const FinaleState=preload("res://scripts/finale_state.gd")
const RECORDS := ["case","wetland","story","social","relationships","forensics","finale"]
var failures:=0
var capture_dir:=OS.get_environment("DEXTER_FINALE_CAPTURE_DIR")
func _initialize() -> void:call_deferred("verify")
func check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures+=1
func choose(game: Node, label: String) -> void:
	for button in game.modal.find_children("*","Button",true,false):
		if button.text==label:
			button.pressed.emit()
			return
	check(false,"Missing host action: "+label)
func bytes_snapshot(include_finale: bool=true) -> Dictionary:
	var out:={}
	var names:=RECORDS.duplicate()
	if not include_finale:names.erase("finale")
	names.append("controls")
	for name in names:
		var path: String="user://"+name+(".cfg" if name=="controls" else ".json")
		out[path]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
	return out
func restore_bytes(prior: Dictionary) -> void:
	for path in prior:
		if prior[path][0]:
			var file:=FileAccess.open(path,FileAccess.WRITE)
			check(file!=null,"Restore isolated suite fixture "+path)
			if file!=null:file.store_buffer(prior[path][1]);file.close()
		elif FileAccess.file_exists(path):
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"Remove isolated suite fixture "+path)
func seed_prior(game: Node, outcome: String) -> void:
	game.reset_case_records()
	game.reset_save_failures.clear();game.checkpoint_read_failures.clear()
	for id in ["file","sample","lab","transfer","debra"]:game.state.collect(id)
	check(game.state.compare("identifiers") and game.state.compare("custody") and game.state.advance("deduce_transfer") and game.state.advance("report"),"Valid chapter-one fixture")
	for id in ["field_lead","cooler_tag","survey_log"]:game.wetland.collect(id)
	check(game.wetland.compare() and game.wetland.conclude(),"Valid field fixture")
	game.wetland.completed=true
	for id in ["callback","trace_review","voicemail","quinn_account"]:game.story.collect(id)
	check(game.story.compare() and game.story.review(true) and game.story.prepare("witnessed" if outcome=="record" else "private"),"Valid chapter-three fixture")
	check(game.story.advance() and game.story.advance() and game.story.decide(outcome),"Valid earlier choice")
	check(game.story.react("batista") and game.story.react("rita") and game.story.finish(),"Valid chapter-three completion")
	game.wetland.location="metro"
	if outcome=="leverage":
		game.social.scrutiny=2
		game.social.suspicion=30
	game.show_main_menu()
	check(game.write_case_snapshot(),"Persist all seven isolated records")

# Use the existing world collider and actual physical focus/input dispatch,
# not a direct collection method. This is a positioned native fixture, not
# an earned browser traversal (the latter is a separate acceptance gate).
func inspect_source(game: Node, id: String) -> void:
	var body: Node3D
	for collider in game.office.find_children("*","CollisionObject3D",true,false):
		if collider.get_meta("interaction","")==id:body=collider;break
	check(is_instance_valid(body),"Existing source collider: "+id)
	if not is_instance_valid(body):return
	game.player.set_physics_process(false)
	game.player.third_person=false
	game.player.active=true
	if is_instance_valid(game.observer):game.observer.enabled=false
	if is_instance_valid(game.routines):game.routines.enabled=false
	var focused:=false
	for angle in range(8):
		var direction:=Vector3(cos(angle*PI/4.0),0,sin(angle*PI/4.0))
		game.player.position=Vector3(body.global_position.x,.1,body.global_position.z)+direction*1.35
		game.player.pivot.global_position=game.player.position+Vector3(0,1.62,0)
		game.player.camera.position=Vector3.ZERO
		game.player.camera.look_at(body.global_position)
		await physics_frame
		if game.player.focus_hit().get("id","")==id:
			focused=true
			break
	check(focused,"Physical camera can focus existing "+id+" collider")
	if focused:
		var event:=InputEventKey.new()
		event.physical_keycode=game.settings.bindings.interact
		event.keycode=game.settings.bindings.interact
		event.pressed=true
		game._unhandled_input(event)

func check_scene(game: Node, kind: String, camera_name: String, scale: float) -> void:
	check(game.finale_scene_kind==kind and is_instance_valid(game.finale_stage),"Scene checkpoint selects "+kind)
	if not is_instance_valid(game.finale_stage):return
	check(root.get_camera_3d()==game.finale_stage.get_node(camera_name),"Fixed current camera: "+camera_name)
	check(not game.office.visible and not game.player.visible and not game.player.active and not game.player.is_physics_processing(),"Legacy world and controls suspended during "+kind)
	check(game.get_children().filter(func(child):return child.name=="LastLedgerStage").size()==1,"Exactly one scenic stage instance")
	var heading: Label=game.modal.get_child(0).get_child(0).get_child(0)
	check(heading.get_theme_font_size("font_size")==int(30*scale),"Scenic reader respects selected text size")
	check(game.modal.position.x==32 and game.modal.custom_minimum_size.x==540 and game.modal_scrim.color.a<.4,"Scenic reader leaves the central camera composition visible")
	# Camera must still look toward its relocated scene, not toward legacy world origin.
	var camera:=root.get_camera_3d()
	var toward: Vector3=game.finale_stage.global_position-camera.global_position
	check((-camera.global_basis.z).dot(toward.normalized())>0.0,"Fixed camera still faces relocated tableau")
func capture(game: Node, name: String) -> void:
	if capture_dir.is_empty():return
	game.set_process(true)
	for i in range(3):await process_frame
	await RenderingServer.frame_post_draw
	check(not game.crosshair.visible and not game.status.visible and not game.toast.visible,"Gameplay HUD is hidden during scenic panels")
	game.set_process(false)
	var image:=root.get_texture().get_image()
	check(image!=null and image.save_png(capture_dir.path_join(name+".png"))==OK,"Captured actual scenic host "+name)
	if name.begins_with("courtroom-") and game.settings.text_scale==1.5:
		var court_scroll: ScrollContainer=game.modal.get_child(0)
		var end_key:=InputEventKey.new()
		end_key.keycode=KEY_END;end_key.physical_keycode=KEY_END;end_key.pressed=true
		game._input(end_key)
		check(court_scroll.scroll_vertical>0,"150% courtroom reader scrolls to actions with End")
		check(root.gui_get_focus_owner() is Button,"Courtroom action retains keyboard focus")

func verify() -> void:
	var initial_files:=bytes_snapshot()
	var game=load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false);game.set_physics_process(false)
	game.reset_case_records()
	game.show_main_menu()
	check(not game.visible_choices.has("Begin The Last Ledger"),"Finale absent before chapter-three completion")
	game.start_finale()
	check(not game.finale.started and game.active_dialog=="HOMICIDAL TENDENCIES","Premature entry rejected by host")
	for route in ["official","dark"]:
		if game.location!="metro":await game.change_location("metro")
		seed_prior(game,"record" if route=="official" else "leverage")
		# Existing six-record saves migrate without inventing chapter-four progress.
		var legacy:=bytes_snapshot(false)
		check(DirAccess.remove_absolute(ProjectSettings.globalize_path("user://finale.json"))==OK,"Legacy fixture omits seventh record")
		check(game.load_checkpoint_records() and not game.finale.started and bytes_snapshot(false)==legacy,"Legacy save loads unchanged and finale starts blank")
		game.show_main_menu()
		check(game.visible_choices[0]=="Begin The Last Ledger" and "CHAPTER THREE COMPLETE" in game.visible_body,"Chapter-three title is not final campaign completion")
		check(not game.visible_choices.has("Review ending"),"No final ending until chapter four is finished")
		if route=="official":
			# A failed new record must not replace the older six checkpoints.
			var pending:=ProjectSettings.globalize_path("user://finale.json.pending")
			check(DirAccess.make_dir_absolute(pending)==OK,"Block one finale write")
			choose(game,"Begin The Last Ledger")
			check(game.finale.started and "finale" in game.reset_save_failures and bytes_snapshot(false)==legacy,"Failed finale write leaves all older checkpoint bytes")
			game.show_main_menu()
			check("SAVE NOT CONFIRMED" in game.visible_body and game.visible_choices.has("Retry saving current investigation"),"Title advertises retry after finale write failure")
			DirAccess.remove_absolute(pending)
			choose(game,"Retry saving current investigation")
			check(game.reset_save_failures.is_empty(),"Explicit retry persists seven records")
			choose(game,"Continue The Last Ledger")
		else:choose(game,"Begin The Last Ledger")
		check(game.finale_mode and game.finale.started and game.active_dialog=="THE LAST LEDGER / INVESTIGATION","Host starts correct new chapter without altering older story")
		choose(game,"Return to investigation")
		await inspect_source(game,"batista")
		check(game.active_dialog=="THE LAST LEDGER / REFERRAL" and game.finale.evidence.is_empty(),"Physical Batista referral does not auto-record")
		choose(game,"Record the referral")
		await inspect_source(game,"lab")
		check(game.active_dialog=="THE LAST LEDGER / LEDGER","Existing lab collider opens fourth chapter retained record")
		choose(game,"Record the ledger")
		check(game.finale.evidence.size()==2 and not game.finale.compared,"Two records cannot compare prematurely")
		await game.change_location("apartment")
		await inspect_source(game,"home_phone")
		check(game.active_dialog=="THE LAST LEDGER / QUIET OBSERVATION","Apartment phone opens abstract observation")
		choose(game,"Square")
		check(game.finale.mistakes==1 and game.finale.puzzle_step==0,"Wrong observation answer remains recoverable")
		for symbol in ["Circle","Diamond","Square"]:choose(game,symbol)
		check(game.active_dialog=="THE LAST LEDGER / ACCOUNT" and not ("account" in game.finale.evidence),"Completed observation only unlocks real account")
		choose(game,"Record the account")
		# Read-only examination of earlier files continues to use the original record.
		var old_bytes:=bytes_snapshot(false)
		game.show_notebook()
		choose(game,"Compare the three recorded sources")
		check(game.finale.compared,"All three independent physical sources compare")
		choose(game,"Continue The Last Ledger")
		if route=="official":
			choose(game,"Refer the corroborated record")
			check(game.finale.route=="official" and game.finale_scene_kind.is_empty(),"Official route begins with formal referral, never the private scene")
			game.player.set_physics_process(true)
			var court_world: Node3D=game.office
			var court_location: String=game.wetland.location
			game.settings.text_scale=1.0
			choose(game,"File the corroborated referral")
			check(game.finale.beat==2 and game.active_dialog=="THE LAST LEDGER / EXPERT TESTIMONY","New official referral enters testimony")
			check_scene(game,"courtroom","CourtroomCamera",1.0)
			await capture(game,"courtroom-testimony-100")
			var courtroom: Node3D=game.finale_stage
			game.settings.text_scale=1.5;game.finale_flow.resume()
			check_scene(game,"courtroom","CourtroomCamera",1.5)
			check(game.finale_stage==courtroom,"Testimony resume reuses one courtroom")
			await capture(game,"courtroom-testimony-150")
			var court_escape:=InputEventKey.new()
			court_escape.physical_keycode=KEY_ESCAPE;court_escape.keycode=KEY_ESCAPE;court_escape.pressed=true
			game._input(court_escape)
			check(game.active_dialog=="PAUSED" and game.visible_choices.has("Resume"),"Live official cinematic pauses without movement")
			choose(game,"Resume")
			check(game.finale_stage==courtroom and game.finale.beat==2,"Official pause/resume does not advance the checkpoint")
			var testimony_bytes:=bytes_snapshot()
			game.show_main_menu()
			check(not is_instance_valid(game.finale_stage) and game.office==court_world and root.get_camera_3d()==game.player.camera and game.player.is_physics_processing() and not game.player.active,"Courtroom title exit restores the old world and camera")
			check(game.load_checkpoint_records() and game.finale.beat==2 and bytes_snapshot()==testimony_bytes,"Testimony reload preserves all seven checkpoint bytes")
			game.show_main_menu();choose(game,"Continue The Last Ledger")
			check_scene(game,"courtroom","CourtroomCamera",1.5)
			courtroom=game.finale_stage
			choose(game,"Give the expert testimony")
			check(game.finale.beat==3 and game.active_dialog=="THE LAST LEDGER / COURT OUTCOME","Live testimony advances to court outcome")
			check_scene(game,"courtroom_outcome","WitnessCamera",1.5)
			check(game.finale_stage==courtroom,"Outcome switches the fixed camera in the same courtroom")
			await capture(game,"courtroom-outcome-150")
			game.settings.text_scale=1.0;game.finale_flow.resume()
			check_scene(game,"courtroom_outcome","WitnessCamera",1.0)
			await capture(game,"courtroom-outcome-100")
			var outcome_bytes:=bytes_snapshot()
			game.show_main_menu()
			check(game.load_checkpoint_records() and game.finale.beat==3 and bytes_snapshot()==outcome_bytes,"Outcome reload preserves all seven checkpoint bytes")
			game.show_main_menu();choose(game,"Continue The Last Ledger")
			check_scene(game,"courtroom_outcome","WitnessCamera",1.0)
			choose(game,"Acknowledge the court outcome")
			check(game.finale.beat==4 and game.finale_scene_kind.is_empty() and not is_instance_valid(game.finale_stage) and root.get_camera_3d()==game.player.camera and game.office==court_world and game.wetland.location==court_location,"Acknowledged outcome restores legacy world/location")
			var legacy_referral_bytes:=bytes_snapshot()
			game.show_main_menu()
			check(game.load_checkpoint_records() and game.finale.beat==4 and bytes_snapshot()==legacy_referral_bytes,"Prior version's equivalent official beat-four record reloads without rewriting")
			game.show_main_menu();choose(game,"Continue The Last Ledger")
			check(game.active_dialog=="THE LAST LEDGER / AFTERMATH" and not is_instance_valid(game.finale_stage) and bytes_snapshot()==legacy_referral_bytes,"Filed legacy referral does not force courtroom replay")
		else:
			choose(game,"Choose private reckoning")
			game.player.set_physics_process(true)
			var legacy_position: Vector3=game.player.position
			var legacy_world: Node3D=game.office
			var legacy_location: String=game.wetland.location
			game.settings.text_scale=1.0
			choose(game,"Proceed with the private choice")
			check_scene(game,"dark_room","FinaleCamera",1.0)
			await capture(game,"last-ledger-room-100")
			var first_stage: Node3D=game.finale_stage
			game.finale_flow.resume()
			check(game.finale_stage==first_stage,"Resuming same scenic checkpoint is idempotent")
			var escape:=InputEventKey.new()
			escape.physical_keycode=KEY_ESCAPE;escape.keycode=KEY_ESCAPE;escape.pressed=true
			game._input(escape)
			check(game.active_dialog=="PAUSED" and game.visible_choices.has("Resume") and game.visible_choices.has("Main menu"),"Scenic pause offers safe resume or title exit")
			choose(game,"Main menu")
			check(not is_instance_valid(game.finale_stage) and root.get_camera_3d()==game.player.camera and game.office==legacy_world and game.office.visible and game.player.visible and game.player.is_physics_processing() and not game.player.active,"Scenic title exit restores old world and camera without active movement")
			check(game.wetland.location==legacy_location and game.player.position.is_equal_approx(legacy_position),"Scenic title exit preserves old location and position")
			game.settings.text_scale=1.5
			choose(game,"Continue The Last Ledger")
			check_scene(game,"dark_room","FinaleCamera",1.5)
			await capture(game,"last-ledger-room-150")
			choose(game,"Fade before the encounter")
			check_scene(game,"harbor","HarborCamera",1.5)
			await capture(game,"last-ledger-harbor-150")
			game.settings.text_scale=1.0;game.finale_flow.resume()
			check_scene(game,"harbor","HarborCamera",1.0)
			await capture(game,"last-ledger-harbor-100")
			game.settings.text_scale=1.5
			var harbor: Node3D=game.finale_stage
			choose(game,"Board the boat")
			check_scene(game,"boat","BoatCamera",1.5)
			check(game.finale_stage==harbor,"Ordinary boarding switches camera in the single harbor instance")
			await capture(game,"last-ledger-boat-150")
			game.settings.text_scale=1.0;game.finale_flow.resume()
			check_scene(game,"boat","BoatCamera",1.0)
			await capture(game,"last-ledger-boat-100")
			game.settings.text_scale=1.5
			choose(game,"Accept responsibility for your choice")
			check(game.finale_scene_kind.is_empty() and not is_instance_valid(game.finale_stage) and root.get_camera_3d()==game.player.camera and game.office==legacy_world and game.wetland.location==legacy_location,"Aftermath restores legacy world without modifying location")
		check(game.finale.beat==4 and not game.campaign_completed(),"Aftermath alone is not completion")
		choose(game,"Close The Last Ledger")
		check(game.campaign_completed() and game.finale.ending==route,"Confirmed fourth ending completes campaign")
		check(bytes_snapshot(false)==old_bytes,"Fourth route preserves six preceding checkpoint files and controls")
		choose(game,"Return to title")
		check("INVESTIGATION COMPLETE" in game.visible_body and game.visible_choices[0]=="Revisit completed investigation" and game.visible_choices.has("Review ending"),"Final title names a completed four-case campaign")
		var complete_bytes:=bytes_snapshot()
		choose(game,"Review ending")
		check(game.active_dialog.begins_with("THE LAST LEDGER /") and not game.playing and not game.player.active,"Final title review is read-only")
		if route=="official":
			check(game.visible_choices.has("Review courtroom aftermath"),"Completed official v1 save offers optional read-only courtroom review")
			choose(game,"Review courtroom aftermath")
			check_scene(game,"courtroom","CourtroomCamera",game.settings.text_scale)
			check(game.finale_flow.courtroom_review==1 and game.campaign_completed() and bytes_snapshot()==complete_bytes,"Read-only testimony preserves completed beat and every checkpoint byte")
			game.close_panel()
			check(game.active_dialog=="THE LAST LEDGER / ON THE RECORD" and game.finale_flow.courtroom_review==0 and not is_instance_valid(game.finale_stage) and bytes_snapshot()==complete_bytes,"Closing courtroom review returns to completed ending, not gameplay or a save")
			choose(game,"Review courtroom aftermath")
			var review_stage: Node3D=game.finale_stage
			choose(game,"Continue to court outcome")
			check_scene(game,"courtroom_outcome","WitnessCamera",game.settings.text_scale)
			check(game.finale_stage==review_stage and game.finale_flow.courtroom_review==2 and game.finale.beat==5 and bytes_snapshot()==complete_bytes,"Read-only outcome reuses courtroom and does not write progress")
			choose(game,"Return to ending")
			check(game.active_dialog=="THE LAST LEDGER / ON THE RECORD" and game.finale_flow.courtroom_review==0 and not is_instance_valid(game.finale_stage),"Explicit review return restores ending and camera")
			choose(game,"Review courtroom aftermath")
			var review_escape:=InputEventKey.new()
			review_escape.keycode=KEY_ESCAPE;review_escape.physical_keycode=KEY_ESCAPE;review_escape.pressed=true
			game._input(review_escape)
			check(game.active_dialog=="THE LAST LEDGER / ON THE RECORD" and root.get_camera_3d()==game.player.camera and bytes_snapshot()==complete_bytes,"Escape exits read-only courtroom to ending without writes")
			game._input(review_escape)
			check(game.active_dialog=="HOMICIDAL TENDENCIES" and game.finale_flow.courtroom_review==0 and bytes_snapshot()==complete_bytes,"Second Escape returns to title without replay or saving")
			choose(game,"Review ending")
		else:
			check(not game.visible_choices.has("Review courtroom aftermath"),"Completed dark ending never offers official courtroom review")
			game.enter_finale_scene("courtroom")
			check(not is_instance_valid(game.finale_stage),"Courtroom cannot mount from a dark ending")
		choose(game,"Review Last Ledger notebook")
		choose(game,"Close notebook")
		check(game.active_dialog=="HOMICIDAL TENDENCIES" and bytes_snapshot()==complete_bytes,"Closing title-only finale notebook returns safely without rewriting")
		check(game.load_checkpoint_records() and game.campaign_completed() and game.finale.ending==route and bytes_snapshot()==complete_bytes,"Seven-record reload preserves selected finale and all earlier files")
		game.show_main_menu()
		# Malformed independent records block use; no implicit fresh start.
		var corrupt:=FileAccess.open("user://finale.json",FileAccess.WRITE)
		corrupt.store_string("{invalid");corrupt.close()
		var corrupt_bytes:=bytes_snapshot()
		check(not game.load_checkpoint_records() and "finale (unreadable)" in game.checkpoint_read_failures and not game.write_case_snapshot() and bytes_snapshot()==corrupt_bytes,"Unreadable finale protects every existing checkpoint")
		game.show_main_menu()
		check(not game.visible_choices.has("Begin The Last Ledger") and not game.visible_choices.has("Review ending"),"Corrupt record does not expose chapter entry or a false ending")
		restore_bytes(complete_bytes)
		check(game.load_checkpoint_records(),"Restored valid finale reloads")
		game.confirmed_fresh_records()
		check(not game.finale.started and game.finale.beat==0 and game.story.ended==false,"Explicit fresh reset clears the seventh record and prior campaign")
		check(game.write_case_snapshot() and not FinaleState.new().load_from("user://missing-finale-checkpoint.json"),"Fresh snapshot persists without reconstruction")
	game.close_panel(false)
	game.audio.cancel_voice()
	game.set_physics_process(false)
	game.leave_finale_scene()
	for i in range(3):await process_frame
	game.queue_free()
	for i in range(3):await process_frame
	restore_bytes(initial_files)
	print("FINALE HOST / failures ",failures)
	quit(1 if failures else 0)
