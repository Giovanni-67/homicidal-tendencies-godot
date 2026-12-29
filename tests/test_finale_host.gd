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
func physical_key(code:int,reverse:bool=false)->void:
	var key:=InputEventKey.new();key.physical_keycode=code;key.keycode=code;key.pressed=true;key.shift_pressed=reverse
	Input.parse_input_event(key);Input.flush_buffered_events();await process_frame
	var release:=key.duplicate() as InputEventKey;release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events();await process_frame
func read_without_commit(game:Node,title:String)->bool:
	for i in range(5):await process_frame
	var saved:=bytes_snapshot()
	var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	check(root.gui_get_focus_owner()==reader,"V18 neutral reading focus / "+title)
	await physical_key(KEY_ENTER)
	var unchanged:bool=game.active_dialog==title and bytes_snapshot()==saved
	check(unchanged,"V18 unselected physical Enter preserves modal and exact records / "+title)
	return unchanged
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
	var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	check(is_instance_valid(reader),"Scenic reader is reachable through actual modal reader lookup")
	if not is_instance_valid(reader):return
	var heading: Label=reader.get_child(0).get_child(0)
	check(heading.get_theme_font_size("font_size")==int(30*scale),"Scenic reader respects selected text size")
	if kind.begins_with("courtroom"):
		check(game.modal.get_meta("reader_layout","") in ["court_side","court_bottom"] and game.modal_scrim.color.a<.4,"Court-specific responsive scene reader")
	else:
		check(game.modal.position.x==32 and game.modal.custom_minimum_size.x==540 and game.modal_scrim.color.a<.4,"Scenic reader leaves the central camera composition visible")
	# Camera must still look toward its relocated scene, not toward legacy world origin.
	var camera:=root.get_camera_3d()
	var target: Node3D=game.finale_stage
	# Aboard, the camera deliberately faces outward, not back at (0,0,0).
	# Use the actual relocated skyline mesh to catch wrong world transforms.
	if kind=="boat":target=game.finale_stage.get_node("DistantBlock9")
	var toward: Vector3=target.global_position-camera.global_position
	check((-camera.global_basis.z).dot(toward.normalized())>0.0,"Fixed camera still faces relocated tableau")

func check_harbor_fade(game: Node, kind: String) -> void:
	var veil:=game.canvas.get_node_or_null("HarborSceneFade") as ColorRect
	check(veil!=null,"Explicit "+kind+" uses a real scenic fade overlay")
	if veil==null:return
	check(veil.color.a>.1 and veil.z_index<game.modal.z_index and veil.z_index<game.modal_scrim.z_index and veil.mouse_filter==Control.MOUSE_FILTER_IGNORE and veil.focus_mode==Control.FOCUS_NONE,"Fade sits behind immediately usable reader, never intercepts input")
	check(game.canvas.get_children().filter(func(child):return child.name=="HarborSceneFade").size()==1,"Single temporary fade, no accumulating layers")

func check_harbor_light_origin(game: Node) -> void:
	var water:=game.finale_stage.get_node("Water") as MeshInstance3D
	var material:=water.material_override as ShaderMaterial
	var origin: Variant=material.get_shader_parameter("harbor_origin")
	check(origin is Vector3 and origin==game.finale_stage.global_position and game.finale_stage.global_position.z>190,"Authored window glints follow relocated real stage origin")

# Actual full transcript and projected judge head must fit the chosen
# composition even at a narrow internal viewport and 150% font scale.
func check_court_composition(game:Node,actions:Array)->void:
	for i in 4:await process_frame
	var panel:PanelContainer=game.modal
	var rect:=root.get_visible_rect()
	var panel_rect:=panel.get_global_rect()
	var kind:String=panel.get_meta("reader_layout","")
	var bottom:=rect.size.x<1000 or rect.size.x/rect.size.y<1.25
	check(kind==("court_bottom" if bottom else "court_side"),"Court placement adapts to the actual internal viewport")
	check(rect.grow(1).encloses(panel_rect),"Actual court panel fits whole viewport "+str(rect.size))
	if bottom:check(panel_rect.position.y>rect.size.y*.40 and panel_rect.end.y<=rect.end.y,"Compact bottom reader leaves upper court visible")
	else:check(panel_rect.position.x<36 and panel_rect.size.x<=minf(505,rect.size.x*.365),"Court side reader leaves more scene than V16")
	var stage:Node3D=game.finale_stage
	var camera:=root.get_camera_3d()
	var judge:=stage.get_node("Judge") as Node3D
	var mesh:MeshInstance3D=stage.static_court_mesh(judge)
	var box:=mesh.get_aabb()
	var head:=Rect2(camera.unproject_position(mesh.to_global(Vector3(0,box.end.y-.10,0))),Vector2.ZERO)
	for x:float in [-.10,.10]:
		for y:float in [box.end.y-.22,box.end.y]:
			for z:float in [-.09,.09]:
				var pt:=mesh.to_global(Vector3(x,y,z))
				check(not camera.is_position_behind(pt),"Actual judge-head region is in front of court camera")
				head=head.expand(camera.unproject_position(pt))
	check(rect.encloses(head) and not panel_rect.intersects(head.grow(5)),"Full projected judge head stays outside actual court panel, not just center")
	var reader:=game.modal.find_child("CourtReaderScroll",true,false) as ScrollContainer
	var footer:=game.modal.find_child("CourtReaderActions",true,false) as VBoxContainer
	if reader==null or footer==null:return
	var guide:=footer.get_node_or_null("CourtReaderGuidance") as Label
	check(guide!=null and "Scroll" in guide.text and rect.encloses(guide.get_global_rect()),"Visible scroll instruction clarifies that no transcript is cut")
	var prose:=reader.get_child(0).get_child(1) as Label
	check(prose!=null and prose.text==game.visible_body,"Complete exact authored transcript retained in real reader")
	if prose==null:return
	var before:=bytes_snapshot()
	var end_key:=InputEventKey.new();end_key.keycode=KEY_END;end_key.physical_keycode=KEY_END;end_key.pressed=true
	game._input(end_key);await process_frame;await process_frame
	check(prose.get_global_rect().end.y<=reader.get_global_rect().end.y+2,
		"End reaches actual last transcript line at this size; text isn't clipped permanently")
	for button:Button in footer.find_children("*","Button",true,false):
		check(rect.grow(1).encloses(button.get_global_rect()),"All original court actions remain visible in viewport: "+button.text)
	check(game.visible_choices==actions and bytes_snapshot()==before,"Reading/full text scrolling makes no progress or save change")
	var home_key:=InputEventKey.new();home_key.keycode=KEY_HOME;home_key.physical_keycode=KEY_HOME;home_key.pressed=true
	game._input(home_key)
	check(reader.scroll_vertical==0,"Read full text, then Home returns to heading")

func check_narrow_court(game:Node,actions:Array)->void:
	var original:=root.content_scale_size
	var before:=bytes_snapshot()
	for size:Vector2i in [Vector2i(900,720),Vector2i(600,900)]:
		root.content_scale_size=size
		game.finale_flow.resume()
		await check_court_composition(game,actions)
		await check_pinned_court_actions(game,actions)
	root.content_scale_size=original
	game.finale_flow.resume()
	for i in 4:await process_frame
	check(bytes_snapshot()==before,"Resizing actual court reader leaves all saved files unchanged")

func check_pinned_court_actions(game: Node, expected_actions: Array, reader_prefix: String="CourtReader") -> void:
	# Wait for deferred panel fitting and actual Container layout. A button
	# in the document's scroll content is not visible at the opening frame.
	await process_frame
	await process_frame
	var reader:=game.modal.find_child(reader_prefix+"Scroll",true,false) as ScrollContainer
	var footer:=game.modal.find_child(reader_prefix+"Actions",true,false) as VBoxContainer
	check(reader!=null and footer!=null,"Courtroom has a dedicated scrolling text reader and pinned actions")
	if reader==null or footer==null:return
	check(reader.get_parent()==footer.get_parent() and not reader.is_ancestor_of(footer),"Court action footer is outside the text scroll viewport")
	var buttons:=footer.find_children("*","Button",true,false)
	check(buttons.size()==expected_actions.size(),"Courtroom retains exactly the original ordered actions")
	if buttons.size()!=expected_actions.size():return
	check(reader.scroll_vertical==0,"Court reader opens at the heading, not hidden beneath text")
	var panel_rect: Rect2=game.modal.get_global_rect()
	var reader_rect: Rect2=reader.get_global_rect()
	var button_rects: Array[Rect2]=[]
	for idx in range(buttons.size()):
		var b:=buttons[idx] as Button
		var rect:=b.get_global_rect()
		button_rects.append(rect)
		check(b.text==expected_actions[idx] and b.is_visible_in_tree(),"Court action remains readable: "+b.text)
		check(rect.size.x>0 and rect.size.y>0 and rect.position.y>=reader_rect.end.y-1 and rect.end.y<=panel_rect.end.y+1,
			"Court action is inside the on-screen footer, not below the scroll pane: "+b.text)
	check(root.gui_get_focus_owner()==buttons[0],"Court reader keeps the primary action keyboard-focused")
	var before:=bytes_snapshot()
	var end_key:=InputEventKey.new()
	end_key.keycode=KEY_END;end_key.physical_keycode=KEY_END;end_key.pressed=true
	game._input(end_key)
	var bar:=reader.get_v_scroll_bar()
	if bar.max_value>bar.page:
		check(reader.scroll_vertical>0,"Long courtroom text still scrolls with End")
	for idx in range(buttons.size()):
		check((buttons[idx] as Button).get_global_rect().is_equal_approx(button_rects[idx]),"Scrolling courtroom prose does not move or hide its action")
	check(bytes_snapshot()==before,"Reading the courtroom panel does not write any progress or controls")
	var home_key:=InputEventKey.new()
	home_key.keycode=KEY_HOME;home_key.physical_keycode=KEY_HOME;home_key.pressed=true
	game._input(home_key)
	check(reader.scroll_vertical==0,"Home returns to the top of courtroom prose")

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
		var court_scroll:=game.modal.find_child("CourtReaderScroll",true,false) as ScrollContainer
		if court_scroll==null:court_scroll=game.modal.get_child(0) as ScrollContainer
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
		check(game.active_dialog=="THE LAST LEDGER / ANSWERING MACHINE" and game.visible_choices==["Read Cruz's message transcript","Put down receiver"],"Apartment phone opens labeled message review without the symbol gate")
		var prior_phone_scale:float=game.settings.text_scale
		game.settings.text_scale=1.5
		var phone_before:=bytes_snapshot()
		var phone_state: Dictionary=game.finale.record()
		choose(game,"Read Cruz's message transcript")
		check(game.active_dialog=="THE LAST LEDGER / ACCOUNT" and "TRANSCRIPT" in game.visible_body and not ("account" in game.finale.evidence),"Read source directly from existing physical phone")
		check(bytes_snapshot()==phone_before and game.finale.record()==phone_state,"Reading the phone transcript never writes a record")
		for i in range(4):await process_frame
		var phone_reader:ScrollContainer=game.modal_reader_scroll(game.modal)
		var phone_focus:=root.gui_get_focus_owner() as Button
		check(is_instance_valid(phone_focus) and phone_focus.text=="Record the account","Phone transcript retains existing primary keyboard choice")
		if phone_focus!=null and phone_reader!=null:
			var focus_rect:=phone_focus.get_global_rect()
			var viewport_rect:=phone_reader.get_global_rect()
			var visible_action:=not phone_reader.is_ancestor_of(phone_focus) or viewport_rect.grow(1).encloses(focus_rect)
			check(visible_action,"At 150% the focused phone transcript record action must be visible at the heading, not below the scroll cut")
			print("Phone transcript 150% focus rect ",focus_rect," reader rect ",viewport_rect," visible ",visible_action," scroll ",phone_reader.scroll_vertical)
		await check_phone_transcript_actions(game,["Record the account","Return to answering machine","Put down receiver"])
		check(bytes_snapshot()==phone_before and game.finale.record()==phone_state,"Scrolling and physical Tab navigation never write the transcript")
		game.settings.text_scale=prior_phone_scale
		choose(game,"Return to answering machine")
		choose(game,"Put down receiver")
		check(bytes_snapshot()==phone_before and game.finale.record()==phone_state,"Abandoning review never writes evidence")
		await inspect_source(game,"home_phone")
		choose(game,"Read Cruz's message transcript")
		choose(game,"Record the account")
		check(game.finale.evidence==["referral","ledger","account"] and game.finale.puzzle_step==3 and game.finale.mistakes==phone_state.mistakes,"Physical phone record is deliberate and retains legacy checkpoint shape")
		var recorded_phone:=bytes_snapshot()
		game.settings.text_scale=1.5
		await inspect_source(game,"home_phone")
		choose(game,"Read Cruz's message transcript")
		await check_phone_transcript_actions(game,["Return to answering machine","Put down receiver"])
		check("RECORDED COPY" in game.visible_body and not ("Record the account" in game.visible_choices),"Previously recorded transcript never offers duplicate collection")
		choose(game,"Put down receiver")
		game.settings.text_scale=prior_phone_scale
		check(bytes_snapshot()==recorded_phone,"Reopening recorded phone transcript still changes no saved bytes")

		# Read-only examination of earlier files continues to use the original record.
		var old_bytes:=bytes_snapshot(false)
		game.show_notebook()
		choose(game,"Compare the three recorded sources")
		check(game.finale.compared,"All three independent physical sources compare")
		choose(game,"Continue The Last Ledger")
		if route=="official":
			if not await read_without_commit(game,"THE LAST LEDGER / YOUR DECISION"):quit(1);return
			await physical_key(KEY_TAB)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Refer the corroborated record","Primary route requires deliberate Tab")
			await physical_key(KEY_ENTER)
			check(game.finale.route=="official" and game.finale_scene_kind.is_empty(),"Official route begins with formal referral, never the private scene")
			game.player.set_physics_process(true)
			var court_world: Node3D=game.office
			var court_location: String=game.wetland.location
			game.settings.text_scale=1.0
			choose(game,"File the corroborated referral")
			check(game.finale.beat==2 and game.active_dialog=="THE LAST LEDGER / EXPERT TESTIMONY","New official referral enters testimony")
			check_scene(game,"courtroom","CourtroomCamera",1.0)
			await check_pinned_court_actions(game,["Give the expert testimony"])
			await check_court_composition(game,["Give the expert testimony"])
			await capture(game,"courtroom-testimony-100")
			var courtroom: Node3D=game.finale_stage
			game.settings.text_scale=1.5;game.finale_flow.resume()
			check_scene(game,"courtroom","CourtroomCamera",1.5)
			check(game.finale_stage==courtroom,"Testimony resume reuses one courtroom")
			await check_pinned_court_actions(game,["Give the expert testimony"])
			await check_court_composition(game,["Give the expert testimony"])
			await check_narrow_court(game,["Give the expert testimony"])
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
			await check_pinned_court_actions(game,["Acknowledge the court outcome"])
			await check_court_composition(game,["Acknowledge the court outcome"])
			await check_narrow_court(game,["Acknowledge the court outcome"])
			await capture(game,"courtroom-outcome-150")
			game.settings.text_scale=1.0;game.finale_flow.resume()
			check_scene(game,"courtroom_outcome","WitnessCamera",1.0)
			await check_pinned_court_actions(game,["Acknowledge the court outcome"])
			await check_court_composition(game,["Acknowledge the court outcome"])
			await capture(game,"courtroom-outcome-100")
			var outcome_bytes:=bytes_snapshot()
			game.show_main_menu()
			check(game.load_checkpoint_records() and game.finale.beat==3 and bytes_snapshot()==outcome_bytes,"Outcome reload preserves all seven checkpoint bytes")
			game.show_main_menu();choose(game,"Continue The Last Ledger")
			check_scene(game,"courtroom_outcome","WitnessCamera",1.0)
			courtroom=game.finale_stage
			choose(game,"Acknowledge the court outcome")
			check(game.finale.beat==4 and game.finale_stage==courtroom and game.office==court_world and game.wetland.location==court_location,"Acknowledged outcome retains courtroom composition and original world/location")
			check_scene(game,"courtroom_closing","CourtClosingCamera",1.0)
			await check_pinned_court_actions(game,["Close The Last Ledger"],"EndingReader")
			await capture(game,"courtroom-aftermath-100")
			var legacy_referral_bytes:=bytes_snapshot()
			game.show_main_menu()
			check(game.load_checkpoint_records() and game.finale.beat==4 and bytes_snapshot()==legacy_referral_bytes,"Prior version's equivalent official beat-four record reloads without rewriting")
			game.show_main_menu();choose(game,"Continue The Last Ledger")
			check(game.active_dialog=="THE LAST LEDGER / AFTERMATH" and game.visible_choices==["Close The Last Ledger"] and bytes_snapshot()==legacy_referral_bytes,"Filed legacy referral does not force courtroom replay")
			check_scene(game,"courtroom_closing","CourtClosingCamera",1.0)
			game.settings.text_scale=1.5;game.finale_flow.resume()
			check_scene(game,"courtroom_closing","CourtClosingCamera",1.5)
			await check_pinned_court_actions(game,["Close The Last Ledger"],"EndingReader")
			await capture(game,"courtroom-aftermath-150")
		else:
			choose(game,"Choose private reckoning")
			if not await read_without_commit(game,"THE LAST LEDGER / PERSONAL CHOICE"):quit(1);return
			var confirm_bytes:=bytes_snapshot()
			await physical_key(KEY_ESCAPE)
			check(bytes_snapshot()==confirm_bytes and game.finale.route.is_empty(),"Escape leaves private choice unresolved and preserves all records")
			game.finale_flow.resume()
			if not await read_without_commit(game,"THE LAST LEDGER / YOUR DECISION"):quit(1);return
			choose(game,"Choose private reckoning")
			await process_frame
			await physical_key(KEY_TAB,true)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Return to the decision","Reverse Tab deliberately selects safe return")
			await physical_key(KEY_ENTER)
			check(game.active_dialog=="THE LAST LEDGER / YOUR DECISION" and bytes_snapshot()==confirm_bytes and game.finale.route.is_empty(),"Return preserves exact decision records")
			choose(game,"Choose private reckoning")
			game.settings.text_scale=1.0
			await process_frame
			await physical_key(KEY_TAB)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Proceed with the private choice","Risky confirmation requires explicit Tab")
			# Capture the real saved scene entry pose immediately before activation;
			# the additional physical Tab frames must not create a stale snapshot.
			game.player.set_physics_process(true)
			var legacy_position: Vector3=game.player.position
			var legacy_world: Node3D=game.office
			var legacy_location: String=game.wetland.location
			# The focused Button normally activates on key release. Sample the
			# actual live pose on the activation edge, with no frame between
			# snapshot and event. Keep both diagnostics and exact restoration.
			var before_press:Vector3=legacy_position
			var confirm_key:=InputEventKey.new()
			confirm_key.physical_keycode=KEY_ENTER;confirm_key.keycode=KEY_ENTER;confirm_key.pressed=true
			Input.parse_input_event(confirm_key);Input.flush_buffered_events();await process_frame
			var activates_on_release:bool=not is_instance_valid(game.finale_stage)
			if activates_on_release:legacy_position=game.player.position
			var release:=confirm_key.duplicate() as InputEventKey;release.pressed=false
			Input.parse_input_event(release);Input.flush_buffered_events();await process_frame
			print("V18 native activation edge: before press ",before_press," / activation snapshot ",legacy_position," / frozen ",game.player.position," / release ",activates_on_release)
			check(game.player.position.is_equal_approx(legacy_position),"The activation edge freezes the exact pre-transition world pose")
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
			check_harbor_fade(game,"arrival")
			check_harbor_light_origin(game)
			check(game.visible_choices==["Board the boat"],"Arrival retains one original choice during fade")
			await create_timer(1.1).timeout
			check(game.canvas.get_node_or_null("HarborSceneFade")==null,"Arrival veil expires without affecting choices")
			await capture(game,"last-ledger-harbor-150")
			game.settings.text_scale=1.0;game.finale_flow.resume()
			check_scene(game,"harbor","HarborCamera",1.0)
			await capture(game,"last-ledger-harbor-100")
			game.settings.text_scale=1.5
			var harbor: Node3D=game.finale_stage
			var boarding_camera:=harbor.get_node("BoatCamera") as Camera3D
			var settled_pose:=boarding_camera.transform
			var hull_visual:=harbor.get_node("BoatSilhouette") as MeshInstance3D
			var settled_hull:=hull_visual.transform
			choose(game,"Board the boat")
			check_scene(game,"boat","BoatCamera",1.5)
			check(game.finale_stage==harbor,"Ordinary boarding switches camera in the single harbor instance")
			check(harbor.has_method("board_camera_pose") and harbor.get("board_motion_active")==true,"Boarding starts a real visible cinematic movement, not just an instant cut")
			check(boarding_camera.transform.origin.distance_to((harbor.get_node("HarborCamera") as Camera3D).transform.origin)<.05,"Boarding begins at the same visible quay composition")
			check(game.canvas.get_node_or_null("HarborSceneFade")==null,"Boarding glide remains visually exposed rather than hiding a cut")
			check_harbor_light_origin(game)
			check(game.visible_choices.size()==2,"Both reflection actions remain available immediately")
			var boarded_bytes:=bytes_snapshot()
			await create_timer(.65).timeout
			var mid_pose:=boarding_camera.transform
			check(mid_pose.origin.distance_to(settled_pose.origin)>.65 and mid_pose.origin.distance_to((harbor.get_node("HarborCamera") as Camera3D).transform.origin)>.30,"Rendered camera occupies a genuine intermediate pose")
			check(hull_visual.transform!=settled_hull,"The original static boat visual gently settles during the shot")
			await create_timer(.70).timeout
			check(boarding_camera.transform.origin.distance_to(mid_pose.origin)>.4,"Camera continues moving through the cinematic beat")
			await create_timer(1.1).timeout
			check(boarding_camera.transform.is_equal_approx(settled_pose) and hull_visual.transform.is_equal_approx(settled_hull) and harbor.get("board_motion_active")==false,"Cinematic settles exactly into authored boat view and original geometry")
			check(bytes_snapshot()==boarded_bytes,"Visual-only motion never writes or changes the boarded record")
			await capture(game,"last-ledger-boat-150")
			game.settings.text_scale=1.0;game.finale_flow.resume()
			check_scene(game,"boat","BoatCamera",1.0)
			if harbor.has_method("begin_boarding_shot"):
				harbor.begin_boarding_shot()
				game.finale_flow.resume()
				check(harbor.get("board_motion_active")==false and boarding_camera.transform.is_equal_approx(settled_pose) and bytes_snapshot()==boarded_bytes,"An explicit resume safely settles a skipped presentation without replay or save write")
			await capture(game,"last-ledger-boat-100")
			game.settings.text_scale=1.5
			if not await read_without_commit(game,"THE LAST LEDGER / REFLECTION"):quit(1);return
			await physical_key(KEY_TAB)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Accept responsibility for your choice","Reflection requires explicit Tab")
			await physical_key(KEY_ENTER)
			check_scene(game,"boat","BoatCamera",1.5)
			check(game.finale_stage==harbor and game.office==legacy_world and game.wetland.location==legacy_location,"Aftermath retains the original harbor stage, hidden legacy world and stored location")
			check_harbor_fade(game,"aftermath")
			check(game.visible_choices==["Close The Last Ledger"],"Aftermath CTA remains immediately available")
			await create_timer(1.1).timeout
			check(game.canvas.get_node_or_null("HarborSceneFade")==null,"Aftermath veil clears and leaves same boat camera")
			await capture(game,"last-ledger-aftermath-150")
			# A pre-existing v1 pending aftermath save must reconstruct the same
			# fixed camera, without another reflection or any implicit write.
			var aftermath_bytes:=bytes_snapshot()
			game.show_main_menu()
			check(not is_instance_valid(game.finale_stage) and root.get_camera_3d()==game.player.camera,"Explicit pending-aftermath title exit restores old world")
			check(game.load_checkpoint_records() and game.finale.beat==4 and bytes_snapshot()==aftermath_bytes,"Old pending private reflection save reloads exactly")
			game.show_main_menu()
			choose(game,"Continue The Last Ledger")
			check(game.active_dialog=="THE LAST LEDGER / AFTERMATH" and bytes_snapshot()==aftermath_bytes,"Pending private ending resumes aftermath, not reflection")
			check_scene(game,"boat","BoatCamera",1.5)
			check(game.canvas.get_node_or_null("HarborSceneFade")==null,"Resuming aftermath does not replay fade")
			await capture(game,"last-ledger-aftermath-reload-150")
		check(game.finale.beat==4 and not game.campaign_completed(),"Aftermath alone is not completion")
		choose(game,"Close The Last Ledger")
		check(game.campaign_completed() and game.finale.ending==route,"Confirmed fourth ending completes campaign")
		if route=="dark":
			check_scene(game,"boat","BoatCamera",1.5)
			await capture(game,"last-ledger-completion-150")
		if route=="official":
			check_scene(game,"courtroom_closing","CourtClosingCamera",1.5)
			await check_pinned_court_actions(game,["Review courtroom aftermath","Review Last Ledger notebook","Return to title"],"EndingReader")
			await capture(game,"courtroom-ending-150")
			var live_completed_bytes:=bytes_snapshot()
			var live_stage:Node3D=game.finale_stage
			choose(game,"Review courtroom aftermath")
			choose(game,"Continue to court outcome")
			choose(game,"Return to ending")
			check_scene(game,"courtroom_closing","CourtClosingCamera",1.5)
			check(game.finale_stage==live_stage and bytes_snapshot()==live_completed_bytes,"Live read-only review returns to same closing presentation without saving")
		else:
			await check_pinned_court_actions(game,["Review Last Ledger notebook","Return to title"],"EndingReader")
		check(bytes_snapshot(false)==old_bytes,"Fourth route preserves six preceding checkpoint files and controls")
		choose(game,"Return to title")
		check("INVESTIGATION COMPLETE" in game.visible_body and game.visible_choices[0]=="Revisit completed investigation" and game.visible_choices.has("Review ending"),"Final title names a completed four-case campaign")
		check(not is_instance_valid(game.finale_stage) and root.get_camera_3d()==game.player.camera and game.modal_scrim.color.a>=.99,"Completed title deliberately masks the restored legacy camera instead of showing an incidental wall")
		var complete_bytes:=bytes_snapshot()
		choose(game,"Review ending")
		check(game.active_dialog.begins_with("THE LAST LEDGER /") and not game.playing and not game.player.active and not is_instance_valid(game.finale_stage) and game.modal_scrim.color.a>=.99,"Final title review is read-only and uses the neutral backdrop without mounting a stage")
		await check_pinned_court_actions(game,["Review courtroom aftermath","Review Last Ledger notebook","Return to title"] if route=="official" else ["Review Last Ledger notebook","Return to title"],"EndingReader")
		if route=="official":
			check(game.visible_choices.has("Review courtroom aftermath"),"Completed official v1 save offers optional read-only courtroom review")
			choose(game,"Review courtroom aftermath")
			check_scene(game,"courtroom","CourtroomCamera",game.settings.text_scale)
			check(game.finale_flow.courtroom_review==1 and game.campaign_completed() and bytes_snapshot()==complete_bytes,"Read-only testimony preserves completed beat and every checkpoint byte")
			await check_pinned_court_actions(game,["Continue to court outcome","Return to ending"])
			game.close_panel()
			check(game.active_dialog=="THE LAST LEDGER / ON THE RECORD" and game.finale_flow.courtroom_review==0 and not is_instance_valid(game.finale_stage) and bytes_snapshot()==complete_bytes,"Closing courtroom review returns to completed ending, not gameplay or a save")
			choose(game,"Review courtroom aftermath")
			var review_stage: Node3D=game.finale_stage
			choose(game,"Continue to court outcome")
			check_scene(game,"courtroom_outcome","WitnessCamera",game.settings.text_scale)
			check(game.finale_stage==review_stage and game.finale_flow.courtroom_review==2 and game.finale.beat==5 and bytes_snapshot()==complete_bytes,"Read-only outcome reuses courtroom and does not write progress")
			await check_pinned_court_actions(game,["Return to ending"])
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

func phone_key(code:Key,shift:bool=false)->void:
	var event:=InputEventKey.new()
	event.keycode=code;event.physical_keycode=code;event.pressed=true;event.shift_pressed=shift
	Input.parse_input_event(event);Input.flush_buffered_events();await process_frame
	var release:=event.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events();await process_frame

func check_phone_transcript_actions(game:Node,expected:Array)->void:
	for i in range(4):await process_frame
	var reader:=game.modal_reader_scroll(game.modal) as ScrollContainer
	var footer:=game.modal.find_child("PhoneTranscriptReaderActions",true,false) as VBoxContainer
	check(is_instance_valid(reader) and is_instance_valid(footer),"Phone transcript has an independent scroll and visible action footer")
	if reader==null or footer==null:return
	var guidance:=footer.get_node_or_null("PhoneTranscriptReaderGuidance") as Label
	check(is_instance_valid(guidance) and "Page Down" in guidance.text,"Phone transcript visibly explains how to scroll the full message")
	var buttons:=footer.find_children("*","Button",true,false)
	check(buttons.size()==expected.size() and game.visible_choices==expected,"Exact existing phone actions and original order retained")
	if buttons.size()!=expected.size():return
	var reader_rect:=reader.get_global_rect()
	var panel_rect:Rect2=game.modal.get_global_rect()
	var button_rects:Array[Rect2]=[]
	for idx in buttons.size():
		var button:Button=buttons[idx]
		var bounds:=button.get_global_rect()
		button_rects.append(bounds)
		check(button.text==expected[idx] and not reader.is_ancestor_of(button) and panel_rect.grow(1).encloses(bounds) and root.get_visible_rect().grow(1).encloses(bounds) and bounds.position.y>=reader_rect.end.y-1,"Actual visible phone action within viewport: "+str(expected[idx]))
	check(reader.scroll_vertical==0 and root.gui_get_focus_owner()==buttons[0],"Full transcript opens at heading with visible primary focus")
	await phone_key(KEY_END)
	if reader.get_v_scroll_bar().max_value>reader.get_v_scroll_bar().page:check(reader.scroll_vertical>0,"End scrolls the phone transcript")
	for idx in buttons.size():check((buttons[idx] as Button).get_global_rect().is_equal_approx(button_rects[idx]),"Scrolling never moves a phone action")
	await phone_key(KEY_HOME)
	check(reader.scroll_vertical==0,"Home restores transcript heading")
	for idx in range(1,buttons.size()):
		await phone_key(KEY_TAB)
		check(root.gui_get_focus_owner()==buttons[idx],"Physical Tab reaches original phone action: "+str(expected[idx]))
	for idx in range(buttons.size()-2,-1,-1):
		await phone_key(KEY_TAB,true)
		check(root.gui_get_focus_owner()==buttons[idx],"Physical Shift+Tab returns through original phone action: "+str(expected[idx]))
