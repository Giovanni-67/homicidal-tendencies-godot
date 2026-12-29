extends SceneTree

const Lines = preload("res://scripts/voice_lines.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures+=1
		push_error(message)

func _initialize() -> void:call_deferred("verify")

# Put the actual loaded cast and first-person camera in a deterministic
# conversation fixture. The production code must not move the player or
# alter its stored view; physical browser navigation is tested separately.
func face_fixture(game: Node, actor: Node3D, yaw: float, pitch: float) -> void:
	game.player.global_position=actor.global_position+Vector3(0,.1,2.2)
	game.player.yaw=yaw;game.player.pitch=pitch
	game.player.rotation.y=yaw
	game.player.pivot.position=Vector3(0,1.62,0)
	game.player.pivot.rotation=Vector3(pitch,0,0)
	game.player.camera.position=Vector3.ZERO
	game.player.camera.quaternion=Quaternion.IDENTITY
	game.player.camera.force_update_transform()

func physical_rita_view(game:Node,pos:Vector3,yaw:float,pitch:float)->void:
	game.player.global_position=pos;game.player.yaw=yaw;game.player.pitch=pitch
	game.player.rotation.y=yaw;game.player.pivot.position=Vector3(0,1.62,0);game.player.pivot.rotation=Vector3(pitch,0,0)
	game.player.camera.position=Vector3.ZERO;game.player.camera.quaternion=Quaternion.IDENTITY
	game.player.camera.force_update_transform()
	for i in range(4):await physics_frame

func physical_inspect(game:Node)->void:
	var key:Key=game.settings.bindings.interact
	var event:=InputEventKey.new();event.physical_keycode=key;event.keycode=key;event.pressed=true
	Input.parse_input_event(event);Input.flush_buffered_events()
	await process_frame
	var released:=event.duplicate() as InputEventKey;released.pressed=false
	Input.parse_input_event(released);Input.flush_buffered_events()

func rita_alignment(actor:Node3D,player:Node3D)->float:
	var delta:=player.global_position-actor.global_position
	var toward:=Vector2(delta.x,delta.z).normalized()
	var forward:=Vector2(actor.global_basis.z.x,actor.global_basis.z.z).normalized()
	return forward.dot(toward)

func rita_foot(actor:Node3D,side:String)->float:
	return actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids[side+"Foot"]).origin).y

func rita_records(game:Node)->String:
	return JSON.stringify([game.state.stage,game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record(),game.social.record(),game.relationships.record(),game.forensics.record()])

func rita_saved_bytes()->Dictionary:
	var snapshot:Dictionary={}
	for name:String in ["case.json","wetland.json","social.json","story.json","relationships.json","forensics.json","finale.json","calibration.json","someone-knows.json","after-hours.json"]:
		var path:="user://"+name
		snapshot[path]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
	return snapshot

func rita_sweep_bound(actor:Node3D)->Vector2:
	# Existing native skinned vertex evaluator returns true actor-local
	# geometry bounds. The AABB corners conservatively bound radial sweep,
	# even when the root changes yaw. No runtime vertex work required.
	var radius:=0.0;var bottom:=INF
	for visual:MeshInstance3D in actor.root_model.find_children("*","MeshInstance3D",true,false):
		if not visual.visible:continue
		var relative:=actor.global_transform.affine_inverse()*visual.global_transform
		var box:AABB=actor.skin_bounds(visual) if visual.skin!=null else relative*visual.get_aabb()
		for x:float in [box.position.x,box.end.x]:
			for z:float in [box.position.z,box.end.z]:radius=maxf(radius,Vector2(x,z).length())
		bottom=minf(bottom,box.position.y)
	return Vector2(radius,bottom)

func verify_rita_facing(game:Node,rita:Node3D,home_yaw:float)->void:
	# Rear approach regression fixture at a walkable pose:
	# player -1.5533,.0008,-1.4267 yaw2.22 pitch-.52; no state injection.
	var rear:=Vector3(-1.5533287525,.000823317,-1.4266626835)
	await physical_rita_view(game,rear,2.22,-.52)
	var body:StaticBody3D
	for node in game.office.get_children():
		if node is StaticBody3D and node.get_meta("interaction","")=="rita":body=node;break
	check(is_instance_valid(body),"Rita retains original real interaction collider")
	if not is_instance_valid(body):return
	var origin:=rita.global_position
	var body_transform:=body.global_transform
	var shape:=body.get_child(0).shape as BoxShape3D
	var size:=shape.size
	var foot_y:=[rita_foot(rita,"Left"),rita_foot(rita,"Right")]
	var records:=rita_records(game)
	var durable:=rita_saved_bytes()
	var initial_bound:=rita_sweep_bound(rita)
	var player_pose:Transform3D=game.player.global_transform
	var aim:Vector2=Vector2(game.player.yaw,game.player.pitch)
	var query:=PhysicsShapeQueryParameters3D.new();var cap:=CapsuleShape3D.new();cap.radius=.28;cap.height=1.7
	query.shape=cap;query.transform.origin=rear+Vector3(0,.875,0);query.collision_mask=1
	check(game.get_world_3d().direct_space_state.intersect_shape(query).is_empty() and game.player.focus_hit().get("id","")=="rita","Exact rear player position remains physically clear and real E target")
	await physical_inspect(game)
	check(game.panel_listener==rita and game.active_dialog.to_lower().contains("rita"),"Real physical E opens Rita conversation without changing route")
	await create_timer(.95).timeout
	var aligned:=rita_alignment(rita,game.player)
	print("RITA ACTUAL REAR FACING DOT ",aligned)
	check(aligned>.96,"Actual rear conversation turns Rita's body toward the physical player rather than showing only her back")
	check(rita.global_position.is_equal_approx(origin) and body.global_transform.is_equal_approx(body_transform) and shape.size==size and game.player.global_transform.is_equal_approx(player_pose) and Vector2(game.player.yaw,game.player.pitch).is_equal_approx(aim),"Facing changes only visual body yaw; player and real collider unchanged")
	check(absf(rita_foot(rita,"Left")-foot_y[0])<.005 and absf(rita_foot(rita,"Right")-foot_y[1])<.005,"In-place facing preserves actual foot floor heights")
	var faced_bound:=rita_sweep_bound(rita)
	print("RITA ACTUAL VISUAL SWEEP BOUNDS ",initial_bound," / ",faced_bound)
	check(initial_bound.x<.44 and faced_bound.x<.44 and absf(faced_bound.y-initial_bound.y)<.005,"Actual posed mesh bounds fit the conservative turn clearance and soles remain grounded")
	# Real replay, then silence: attention and body orientation persist.
	game.replay_panel_dialogue(game.modal)
	game.audio.cancel_voice()
	await create_timer(.15).timeout
	check(rita_alignment(rita,game.player)>.96 and rita.attention_target==game.player,"Replay and silent reading keep Rita facing the listener")
	check(rita_records(game)==records and rita_saved_bytes()==durable,"Facing, opening and replay never write gameplay records or change saved bytes")
	game.close_panel(false)
	# Interrupt returning-to-rest with a new valid conversation at genuine
	# normal front eye position. Ensure stale previous tween cannot win.
	await create_timer(.12).timeout
	await physical_rita_view(game,Vector3(-3.265914,.0008,1.051389),-.48,-.21)
	check(game.player.focus_hit().get("id","")=="rita","Second approachable angle still uses physical Rita interaction")
	await physical_inspect(game)
	await create_timer(.95).timeout
	check(rita_alignment(rita,game.player)>.96,"Rapid reopened front conversation cancels stale returning yaw")
	game.close_panel(false)
	await create_timer(1.20).timeout
	check(absf(wrapf(rita.rotation.y-home_yaw,-PI,PI))<.01 and rita.attention_target==null,"After ending conversation Rita restores authored resting orientation and releases attention")
	check(rita.global_position.is_equal_approx(origin) and body.global_transform.is_equal_approx(body_transform) and shape.size==size and rita_records(game)==records and rita_saved_bytes()==durable,"Closing/reopening leaves scene collision and earned records byte-equivalent")
	# These are intentionally non-interactable native guard fixtures.
	# Calling the presentation API alone must never turn a remote or
	# overlapping listener into a real scene interaction.
	await physical_rita_view(game,origin+Vector3(0,.1,-3.8),PI,-.15)
	game.office.begin_rita_dialogue_facing(rita,game.player)
	await create_timer(.1).timeout
	check(not game.office.rita_dialogue_active and absf(wrapf(rita.rotation.y-home_yaw,-PI,PI))<.01,"Remote scripted call cannot start visual facing")
	await physical_rita_view(game,origin+Vector3(.30,.1,0),PI,-.15)
	game.office.begin_rita_dialogue_facing(rita,game.player)
	await create_timer(.1).timeout
	check(not game.office.rita_dialogue_active and absf(wrapf(rita.rotation.y-home_yaw,-PI,PI))<.01,"Unsafe overlapping position cannot start a visual pivot")

func check_reader(game: Node, actor: Node3D, expected_side: String, label: String) -> void:
	var head: Vector2=game.projected_dialogue_head(actor)
	var plate: Rect2=game.modal.get_rect()
	check(game.dialogue_reader_actor==actor and game.dialogue_reader_side==expected_side,label+" chooses the side opposite the actual actor")
	check(plate.position.x>=32 and plate.end.x<=1440 and plate.position.y>=0 and plate.end.y<=900,label+" reader stays within design canvas")
	check(head.x>=0 and head.x<=1440 and head.y>=0 and head.y<=900,label+" head is actually framed")
	check(not plate.intersects(Rect2(head-Vector2(65,90),Vector2(130,180))),label+" clears the face region, not just the head center")
	check(game.modal_scrim.color.a<.4,label+" actor is not obscured by the ordinary dark scrim")
	var scroll: ScrollContainer=game.modal_reader_scroll(game.modal)
	check(is_instance_valid(scroll) and "full conversation text" in scroll.accessibility_description,label+" full accessible transcript remains in its original reader")

func reader_key_now(code:int,reverse:=false)->void:
	var ev:=InputEventKey.new();ev.physical_keycode=code;ev.keycode=code;ev.pressed=true;ev.shift_pressed=reverse
	Input.parse_input_event(ev);Input.flush_buffered_events()
	var release:=ev.duplicate() as InputEventKey;release.pressed=false
	Input.parse_input_event(release);Input.flush_buffered_events()
func verify_opening_input(game:Node)->void:
	var prior_size:=root.content_scale_size
	var prior_scale:float=game.settings.text_scale
	var prior_beat:int=game.story.beat
	var durable:=rita_saved_bytes()
	root.content_scale_size=Vector2i(700,700);game.settings.text_scale=1.5
	# Real long private interview transcript at the first layout frame;
	# the prior V19 fit reset actual End 645, wheel 175, and Tab 505 to zero.
	game.story.beat=1
	for method:String in ["end","wheel","tab"]:
		game.story_flow.encounter();await process_frame
		var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
		check(game.active_dialog=="INTERVIEW / TWO ACCOUNTS" and reader.scroll_vertical==0 and reader.get_v_scroll_bar().max_value-reader.get_v_scroll_bar().page>1,"Fresh authored interview starts at its heading with actual overflow")
		match method:
			"end":reader_key_now(KEY_END)
			"tab":reader_key_now(KEY_TAB)
			"wheel":
				var point:=reader.get_global_rect().get_center()
				var motion:=InputEventMouseMotion.new();motion.position=point;motion.global_position=point
				root.push_input(motion,true)
				var wheel:=InputEventMouseButton.new();wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.factor=3.0;wheel.pressed=true;wheel.position=point;wheel.global_position=point
				root.push_input(wheel,true)
		var chosen:=reader.scroll_vertical
		var focus:=root.gui_get_focus_owner()
		check(chosen>0,"Early physical "+method+" scroll/focus action actually moves reader before fit")
		for i in range(8):await process_frame
		print("V20 EARLY ",method," before fit ",chosen," / settled ",reader.scroll_vertical)
		if method=="tab":
			check(focus is Button and focus.text=="Accuse Quinn of silencing her permanently" and root.gui_get_focus_owner()==focus and reader.get_global_rect().intersects(focus.get_global_rect()),"Early deliberate Tab keeps the same real focus and action visible after layout")
		else:check(reader.scroll_vertical==chosen,"First fit preserves user's exact early scroll position")
		reader_key_now(KEY_HOME);await process_frame
		check(reader.scroll_vertical==0,"Explicit Home remains stable after the opening layout")
	game.story.beat=2;game.story_flow.encounter()
	for i in range(6):await process_frame
	var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	check(reader.scroll_vertical==0 and root.gui_get_focus_owner()==reader,"New consequential dialogue restarts at heading with neutral focus")
	var frame:=reader.get_parent() as PanelContainer
	var focus_ring:=frame.get_theme_stylebox("panel") as StyleBoxFlat if is_instance_valid(frame) else null
	check(is_instance_valid(frame) and frame.name=="DialogueReaderFocusFrame" and not frame.clip_contents and not reader.draw_focus_border and frame.mouse_filter==Control.MOUSE_FILTER_IGNORE and frame.focus_mode==Control.FOCUS_NONE and is_instance_valid(focus_ring) and focus_ring.border_width_left>=3 and not focus_ring.draw_center,"Reader outline is rendered by a dedicated non-interactive parent, outside the clipping scroll")
	reader_key_now(KEY_ENTER);await process_frame
	check(game.active_dialog=="INTERVIEW / YOUR DECISION" and game.story.outcome.is_empty() and rita_saved_bytes()==durable,"Enter without an explicit target and prior reading do not alter any saved record")
	check(is_instance_valid(frame) and is_instance_valid(focus_ring) and focus_ring.border_color==Color("ffe3a0") and frame.get_global_rect().encloses(reader.get_global_rect().grow(4)) and game.modal.get_global_rect().encloses(frame.get_global_rect()),"Dark authored reader has four complete padded gold edges, not clipped or overlapping content")
	reader_key_now(KEY_TAB);await process_frame
	var choice:=root.gui_get_focus_owner()
	check(choice is Button and choice.text==game.visible_choices[0] and not reader.has_focus() and is_instance_valid(focus_ring) and focus_ring.border_color.a==0,"Actual authored first Tab hands focus from reader to original choice")
	reader_key_now(KEY_TAB,true);await process_frame
	check(reader.has_focus() and not choice.has_focus() and is_instance_valid(focus_ring) and focus_ring.border_color==Color("ffe3a0") and game.story.outcome.is_empty() and rita_saved_bytes()==durable,"Actual reverse Tab restores reader focus alone with no durable state mutation")
	game.story.beat=prior_beat;game.close_panel(false);root.content_scale_size=prior_size;game.settings.text_scale=prior_scale

func verify() -> void:
	# Native verification owns an isolated save root, but even there restore
	# the exact preceding-suite files after the actual witness/location test.
	var before_files := {}
	for name in ["case.json","wetland.json","social.json","story.json","relationships.json","forensics.json","finale.json","calibration.json","someone-knows.json","after-hours.json","controls.cfg"]:
		var path: String = "user://"+name
		before_files[path]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
	var game=load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	for i in range(4):await physics_frame
	game.set_physics_process(false);game.player.set_physics_process(false)
	game.reset_case_records();game.checkpoint_read_failures.clear();game.start_case()
	game.routines.enabled=false
	var debra: Node3D=game.in_person_actor("debra")
	var masuka: Node3D=game.in_person_actor("masuka")
	check(is_instance_valid(debra) and is_instance_valid(masuka),"Actual Metro cast loaded")
	if not is_instance_valid(debra) or not is_instance_valid(masuka):quit(1);return
	face_fixture(game,debra,.28,-.05)
	var player_origin: Vector3=game.player.global_position
	var original_yaw: float=game.player.yaw
	var original_pitch: float=game.player.pitch
	game.talk("debra")
	for i in range(3):await process_frame
	check_reader(game,debra,"left","Debra on screen-right")
	check(game.player.global_position.is_equal_approx(player_origin) and is_equal_approx(game.player.yaw,original_yaw) and is_equal_approx(game.player.pitch,original_pitch),"Dialogue never changes saved gameplay look or position")
	check(game.visible_body.begins_with(Lines.text("debra_hello")) and "Ask what you personally observed" in game.visible_choices and "Replay recorded dialogue" in game.visible_choices,"Original transcript, choices and replay retained")
	check(game.audio.voice_caption.begins_with("Debra:") and not game.voice_subtitle.visible and game.dialogue_transcript_caption,"Full in-person transcript replaces only duplicate visual caption; timed audio caption stays available")
	game.witness("debra")
	for i in range(3):await process_frame
	check(game.active_dialog=="STATEMENT RECORDED" and game.state.has("debra"),"Actual witness callback records the original evidence")
	check_reader(game,debra,"left","Statement recorded retains Debra framing")
	check(game.visible_body==game.state.definition.statements.debra.text and "End conversation" in game.visible_choices and not game.voice_subtitle.visible,"Statement text and close/replay retained without duplicate overlay")
	game.close_panel(false)
	check(game.dialogue_reader_actor==null and game.dialogue_reader_side.is_empty() and not game.dialogue_transcript_caption,"Closing restores the ordinary presentation")
	# Other side, larger text, same authored dialogue/actions.
	game.settings.text_scale=1.5
	face_fixture(game,masuka,-.28,-.05)
	game.talk("masuka")
	for i in range(3):await process_frame
	check_reader(game,masuka,"right","Masuka on screen-left at 150 percent")
	check(game.visible_body.begins_with(Lines.text("masuka_hello")) and "End conversation" in game.visible_choices,"Full enlarged transcript and keyboard action retained")
	game.close_panel(false)
	# Poor aim-assist angle: rotate only the first-person child camera, then
	# restore its exact local quaternion. Player look, collision and position
	# remain untouched. This is not a teleport or permanent look adjustment.
	face_fixture(game,masuka,0.0,-.72)
	var camera_position: Vector3=game.player.camera.position
	var camera_basis: Quaternion=game.player.camera.quaternion
	var old_pitch: float=game.player.pitch
	var old_yaw: float=game.player.yaw
	var before: Vector2=game.projected_dialogue_head(masuka)
	game.talk("masuka")
	for i in range(3):await process_frame
	var after: Vector2=game.projected_dialogue_head(masuka)
	check(is_instance_valid(game.dialogue_camera) and camera_basis.angle_to(game.player.camera.quaternion)>.01 and camera_basis.angle_to(game.player.camera.quaternion)<=.281,"Only an out-of-frame first-person speaker receives a bounded camera rotation")
	check(after.y>before.y and game.player.camera.position.is_equal_approx(camera_position) and is_equal_approx(game.player.pitch,old_pitch) and is_equal_approx(game.player.yaw,old_yaw),"Camera reframing moves face toward the view without moving camera or player look")
	game.close_panel(false)
	check(game.player.camera.quaternion.is_equal_approx(camera_basis),"Exact child camera orientation restored when leaving the conversation")
	# A non-dialogue recording has no duplicate transcript suppression and
	# retains its separate visual caption, including nonmodal narration.
	game.show_panel("VOICE TEST",Lines.text("masuka_hello"),[game.action("Close",game.close_panel)])
	game.refresh_voice_subtitle()
	check(not game.dialogue_transcript_caption and game.voice_subtitle.visible,"Non-in-person recording retains its standalone visual caption")
	game.close_panel(false)
	await game.change_location("apartment")
	for i in range(2):await process_frame
	var rita: Node3D=game.in_person_actor("rita")
	check(is_instance_valid(rita),"Actual apartment cast loaded")
	if is_instance_valid(rita):
		var rita_home_yaw:float=rita.rotation.y
		face_fixture(game,rita,.28,-.05)
		game.interact("rita")
		for i in range(3):await process_frame
		check_reader(game,rita,"left","Rita apartment conversation")
		check(game.visible_body.begins_with(Lines.text("rita_home")) and "End conversation" in game.visible_choices and "Replay recorded dialogue" in game.visible_choices,"Rita's original two-speaker transcript and actions retained")
		check(game.panel_listener==rita and rita.attention_target==game.player,"Existing fixed-actor gaze remains active while reading")
		game.close_panel(false)
		check(game.panel_listener==null and rita.attention_target==null,"Conversation exit releases fixed attention")
		await verify_rita_facing(game,rita,rita_home_yaw)
	# Regression from the actual witnessed-route door-jamb capture. Stage
	# both existing actors via earned story actions and reproduce the exact
	# doorway view without moving the gameplay camera during the conversation.
	await game.change_location("metro")
	game.state.stage=5;game.wetland.completed=true
	for id in ["callback","trace_review","quinn_account","voicemail"]:game.story.collect(id)
	check(game.story.compare() and game.story.review(true) and game.story.prepare("witnessed"),"Witness scene uses valid earned story state")
	game.story_flow.stage_meeting()
	var quinn:Node3D=game.in_person_actor("quinn")
	var lundy:Node3D=game.in_person_actor("lundy")
	game.office.get_node("InterviewDoor").rotation.y=-PI*.5
	game.player.global_position=Vector3(11.5,.1,7.7)
	game.player.yaw=PI*.5;game.player.pitch=-.05
	game.player.rotation.y=game.player.yaw
	game.player.pivot.position=Vector3(0,1.62,0)
	game.player.pivot.rotation=Vector3(game.player.pitch,0,0)
	game.player.camera.position=Vector3.ZERO;game.player.camera.quaternion=Quaternion.IDENTITY
	for i in range(4):await physics_frame
	var interview_player:Transform3D=game.player.global_transform
	var original_camera:Transform3D=game.player.camera.transform
	var interview_story:Dictionary=game.story.record().duplicate(true)
	game.story_flow.encounter()
	for i in range(4):await process_frame
	var active_camera:=root.get_camera_3d()
	check(active_camera!=game.player.camera and active_camera.global_position.x>5.65 and active_camera.global_position.x<12.8 and active_camera.global_position.z>6.5 and active_camera.global_position.z<10.8,"Witnessed dialogue uses a safe inside-room presentation camera rather than the occluded doorway gameplay view")
	var q:Vector2=game.projected_dialogue_head(quinn)
	var l:Vector2=game.projected_dialogue_head(lundy)
	check(q.x>645 and q.x<1350 and l.x>645 and l.x<1350 and absf(q.x-l.x)>140,"Both witnessed actors have separately readable faces away from the dialogue panel")
	var plate:Rect2=game.modal.get_rect()
	check(not plate.intersects(Rect2(q-Vector2(50,70),Vector2(100,140))) and not plate.intersects(Rect2(l-Vector2(50,70),Vector2(100,140))),"Reader never overlays either witnessed face")
	var table_view:Vector2=active_camera.unproject_position(Vector3(9.38,.855,8.58))*Vector2(1440,900)/root.get_visible_rect().size
	check(table_view.x>plate.end.x+20 and table_view.x<1390 and table_view.y>80 and table_view.y<850,"Actual envelope remains in the visible composition")
	for actor:Node3D in [quinn,lundy]:
		var ray:=PhysicsRayQueryParameters3D.create(active_camera.global_position,actor.view_origin(),16)
		check(game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"Witnessed room camera has no opaque wall or door blocking "+str(actor.get_meta("cast_id","")))
	check(game.player.global_transform.is_equal_approx(interview_player) and game.player.camera.transform.is_equal_approx(original_camera) and game.story.record()==interview_story,"Framing leaves gameplay look, position and earned story state unchanged")
	game.story_flow.encounter_next()
	for i in range(4):await process_frame
	check(game.story.beat==1 and root.get_camera_3d()!=game.player.camera and "INTERVIEW / TWO ACCOUNTS"==game.active_dialog,"Subsequent witnessed reader beat retains the separate composition")
	game.close_panel(false)
	check(root.get_camera_3d()==game.player.camera and game.player.global_transform.is_equal_approx(interview_player) and game.player.camera.transform.is_equal_approx(original_camera),"Leaving the witnessed reader restores the exact original gameplay camera")
	game.story.approach=""
	check(game.story.prepare("private"),"Private branch fixture remains supported")
	game.story_flow.stage_meeting();game.story_flow.encounter()
	for i in range(3):await process_frame
	check(root.get_camera_3d()==game.player.camera,"Private interview retains its existing camera path")
	await verify_opening_input(game)
	game.close_panel(false)
	game.audio.cancel_voice()
	game.set_process(false)
	game.queue_free()
	for i in range(3):await process_frame
	await create_timer(.1).timeout
	for path in before_files:
		var previous: Array=before_files[path]
		if previous[0]:
			var restored := FileAccess.open(path,FileAccess.WRITE)
			check(restored!=null,"Restore prior native fixture "+path)
			if restored!=null:restored.store_buffer(previous[1]);restored.close()
		elif FileAccess.file_exists(path):check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"Remove only test-created native fixture "+path)
		check(FileAccess.file_exists(path)==previous[0] and (not previous[0] or FileAccess.get_file_as_bytes(path)==previous[1]),"No preceding test save alteration "+path)
	print("DIALOGUE PRESENTATION: ","PASS" if failures==0 else "FAIL", " / failures ",failures)
	quit(0 if failures==0 else 1)
