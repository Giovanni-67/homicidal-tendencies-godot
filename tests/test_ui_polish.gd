extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("verify")

func input_key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	return key
func escape_key() -> InputEventKey:
	return input_key(KEY_ESCAPE)

func press_physical_key(code: Key) -> void:
	var event:=input_key(code)
	event.keycode=code
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	var release:=event.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await process_frame
func choose(game: Node, label: String) -> void:
	var column: VBoxContainer = game.modal.get_child(0).get_child(0)
	for button in column.get_children():
		if button is Button and button.text == label:
			button.pressed.emit()
			return
	check(false,"Expected visible action: "+label)
func verify_location_directory(game: Node) -> void:
	# The verifier isolates user://. Seed actual checkpoint bytes before opening
	# the optional reader, so a mistaken navigation or write fails this check.
	check(game.write_case_snapshot(),"Directory test fixture saves all six investigation records")
	var paths:=["case.json","wetland.json","social.json","story.json","relationships.json","forensics.json","controls.cfg"]
	var before: Dictionary={}
	for file in paths:
		var path: String="user://"+file
		before[path]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
	var location_before: String=game.location
	var position_before: Vector3=game.player.position
	var office_before: Node3D=game.office
	var bindings_before: Dictionary=game.settings.bindings.duplicate(true)
	var case_before: String=JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.state.suspicion])
	var records_before: String=JSON.stringify([game.wetland.record(),game.social.record(),game.story.record(),game.relationships.record(),game.forensics.record()])
	var scale_before: float=game.settings.text_scale
	game.settings.text_scale=1.5
	game.playing=true
	game.show_pause()
	check("Location directory" in game.visible_choices,"Pause offers an optional location directory")
	check("How to investigate" in game.visible_choices,"Pause exposes the investigation guide without returning to title")
	if not ("Location directory" in game.visible_choices):
		game.settings.text_scale=scale_before
		game.playing=false
		return
	check(game.visible_choices.slice(0,4)==["Resume","Settings","Notebook","Main menu"],"Existing Pause actions keep their original order")
	for i in game.visible_choices.find("Location directory"):
		await press_physical_key(KEY_TAB)
	var focused:=root.gui_get_focus_owner()
	check(focused is Button and focused.text=="Location directory","Directory is reachable using the existing keyboard focus order")
	await press_physical_key(KEY_ENTER)
	for i in range(4):await process_frame
	check(game.active_dialog=="LOCATION DIRECTORY" and not game.player.active,"Directory opens a paused read-only reader")
	check(game.visible_choices==["Back to pause"],"No navigation, travel or collection actions in the directory")
	check(not game.audio.voice.playing and game.audio.voice_queue.is_empty(),"Directory contains no recorded dialogue")
	check("MIAMI METRO" in game.visible_body and "FORENSICS / RECORDS" in game.visible_body and "INTERVIEW / 01" in game.visible_body,"Current Metro orientation reflects visible signs")
	for secret in ["CHAIN OF CUSTODY","Sample B-17","SURVEY RETRIEVAL LOG","THE SECOND SIGNATURE","DEXTER'S APARTMENT","RESTRICTED ARCHIVE"]:
		check(not (secret in game.visible_body),"Directory has no hidden evidence or other locations: "+secret)
	for node_name in ["ReceptionIdentity","ForensicsLabel","OfficeLabel0","OfficeLabel4","OfficeLabel9","InterviewIdentity","ExitIdentity","FieldTravelIdentity"]:
		var sign: Node3D=game.office.get_node_or_null(node_name)
		check(sign!=null and String(sign.get_meta("title","")) in game.visible_body,"Metro directory matches authored landmark signage: "+node_name)
	var reader: ScrollContainer=game.modal.get_child(0)
	var column: VBoxContainer=reader.get_child(0)
	check(reader.scroll_vertical==0 and column.size.x<=reader.size.x+1.0,"Directory starts at the heading and fits at 150 percent")
	var text: Label=column.get_child(1)
	check(text.get_theme_font_size("font_size")==30,"Directory body respects 150 percent text size")
	if reader.get_v_scroll_bar().max_value>reader.get_v_scroll_bar().page:
		await press_physical_key(KEY_PAGEDOWN)
		check(reader.scroll_vertical>0,"Page Down scrolls the directory without selecting an action")
		await press_physical_key(KEY_HOME)
		check(reader.scroll_vertical==0,"Home restores the directory heading")
	await press_physical_key(KEY_ESCAPE)
	check(game.active_dialog=="PAUSED" and not game.player.active,"Escape returns to Pause, not active gameplay")
	check(game.location==location_before and game.office==office_before and game.player.position.is_equal_approx(position_before),"Opening and closing the directory never travels or moves the player")
	for i in game.visible_choices.find("Location directory"):
		await press_physical_key(KEY_TAB)
	await press_physical_key(KEY_ENTER)
	check(game.active_dialog=="LOCATION DIRECTORY","Directory can be reopened without a progression requirement")
	await press_physical_key(KEY_ENTER)
	check(game.active_dialog=="PAUSED" and not game.player.active,"The directory Back action also returns to Pause")
	await press_physical_key(KEY_ENTER)
	check(game.active_dialog.is_empty() and game.player.active,"Resume remains the default Pause action after directory review")
	game.show_pause()
	for path in before:
		var exists:=FileAccess.file_exists(path)
		check(before[path][0]==exists and before[path][1]==(FileAccess.get_file_as_bytes(path) if exists else PackedByteArray()),"Read-only directory preserves checkpoint bytes: "+path)
	check(game.settings.bindings==bindings_before,"Directory adds no binding")
	check(case_before==JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.state.suspicion]) and records_before==JSON.stringify([game.wetland.record(),game.social.record(),game.story.record(),game.relationships.record(),game.forensics.record()]),"Read-only directory preserves all in-memory investigation records")
	if game.has_method("location_directory_text"):
		for spec in [["apartment","DEXTER'S APARTMENT","KITCHEN","MIAMI METRO / HOMICIDE"],["swamp","MILE NINE","WEST PATH OPEN","FORENSICS / RECORDS"],["archive","ARCHIVE EXERCISE","PUBLIC INTAKE","WEST PATH OPEN"]]:
			var area_text: String=game.call("location_directory_text",spec[0])
			check(spec[1] in area_text and spec[2] in area_text and not (spec[3] in area_text),"Each directory only describes its current authored area: "+spec[0])
	else:check(false,"Directory has a current-area text source")
	game.settings.text_scale=scale_before
	game.playing=false

func verify() -> void:
	var game = load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.settings.bindings["notebook"] = KEY_N
	game.settings.bindings["interact"] = KEY_F
	game.show_about()
	check("N notebook" in game.visible_body and "F inspect" in game.visible_body,"About uses current bindings")
	game._input(escape_key())
	check(game.active_dialog == "HOMICIDAL TENDENCIES","Esc returns from About before play")
	var title_column: VBoxContainer = game.modal.get_child(0).get_child(0)
	var primary: Button = title_column.get_child(2)
	var secondary: Button = title_column.get_child(3)
	check(game.modal.position.x < 200 and game.modal.size.x < 760,"Title composition leaves the environment visible")
	check(primary.get_theme_stylebox("normal").bg_color != secondary.get_theme_stylebox("normal").bg_color,"Primary case action stands out without changing choice order")
	check(root.gui_get_focus_owner() == primary,"Title card preserves keyboard-first choice")

	game.show_settings()
	var settings_button: Button = game.modal.get_child(0).get_child(0).get_child(3)
	settings_button.grab_focus()
	game.show_settings()
	var focused := root.gui_get_focus_owner()
	check(focused is Button and focused.text.begins_with("Text size"),"Settings redraw keeps the selected option")
	check(is_instance_valid(game.modal_scrim) and game.modal_scrim.z_index < game.modal.z_index,"Menus dim the scene behind the reader")
	var inversion_button: Button
	for item in game.modal.find_children("*","Button",true,false):
		if item.text=="Invert vertical mouse look": inversion_button=item;break
	check(is_instance_valid(inversion_button) and "Vertical mouse look: Normal" in game.visible_body,"Settings expose vertical mouse inversion with current state")
	if is_instance_valid(inversion_button):
		inversion_button.grab_focus()
		inversion_button.pressed.emit()
		check(game.settings.get("invert_mouse_y")==true and "Vertical mouse look: Inverted" in game.visible_body,"Settings button activates inversion and displays the new state")
		var inversion_focus:=root.gui_get_focus_owner()
		check(inversion_focus is Button and inversion_focus.text=="Invert vertical mouse look","Inversion toggle keeps keyboard focus")
		if inversion_focus is Button: inversion_focus.pressed.emit()
		check(game.settings.get("invert_mouse_y")==false,"Inversion toggle restores normal mouse look")
	var scrim: ColorRect = game.modal_scrim
	game.show_audio_settings()
	check(game.modal_scrim == scrim,"Menu-to-menu transitions reuse one backdrop")
	var audio_column: VBoxContainer = game.modal.get_child(0).get_child(0)
	for child in audio_column.get_children():
		if child is Label and child.text.begins_with("Master:"):
			check(child.get_theme_font_size("font_size") == roundi(20*game.settings.text_scale),"Audio level labels respect chosen text scale")
	game._input(escape_key())
	check(game.active_dialog == "SETTINGS","Esc returns from audio to settings")
	game.show_bindings("Second page",1)
	check("More controls" in game.visible_choices and "Previous controls" in game.visible_choices,"Original second page has access to both neighbors")
	game.capture_binding("notebook")
	game._input(escape_key())
	check(game.bindings_page==1 and "Previous controls" in game.visible_choices,"Cancelling a rebind keeps the second controls page")
	game.show_bindings("Look controls",2)
	check(game.visible_choices.size()==7 and "Previous controls" in game.visible_choices and not "More controls" in game.visible_choices,"Third page has four look actions, previous, reset and back")
	for name in ["Turn left","Turn right","Look up","Look down"]:
		check(game.visible_choices.any(func(label):return label.begins_with(name+":")),"Look control is exposed: "+name)
	game.capture_binding("look_right")
	game._input(escape_key())
	check(game.bindings_page==2 and "Previous controls" in game.visible_choices,"Cancelling a look rebind stays on its own page")
	var initial_key=game.settings.bindings["look_right"]
	game.settings.bindings["look_right"]=KEY_L
	check("L" in game.keyboard_look_keys() and game.keyboard_look_keys() in game.controls_summary(),"Help advertises current remapped look key, not hardcoded arrows")
	game.settings.bindings["look_right"]=initial_key

	# Occupied physical keys can be exchanged without a temporary spare key.
	game.show_bindings("Movement controls",0)
	var before_swap: Dictionary=game.settings.bindings.duplicate()
	game.capture_binding("forward")
	game._input(input_key(KEY_UP))
	check(game.active_dialog=="SWAP CONTROLS?" and "Move forward" in game.visible_body and "Look up" in game.visible_body,"Occupied look key offers a clear, deliberate movement-key swap")
	check(game.settings.bindings==before_swap,"Opening swap confirmation does not mutate controls")
	if game.active_dialog=="SWAP CONTROLS?":
		var safe_focus:=root.gui_get_focus_owner()
		check(safe_focus is Button and safe_focus.text=="Cancel","Cancel is the default swap confirmation focus")
		game._input(escape_key())
		check(game.active_dialog=="KEYBINDINGS" and game.bindings_page==0 and game.settings.bindings==before_swap,"Esc cancels swap on the current controls page")
		game.capture_binding("forward")
		game._input(input_key(KEY_UP))
		var cancel: Button
		for item in game.modal.find_children("*","Button",true,false):
			if item.text=="Cancel":cancel=item;break
		check(is_instance_valid(cancel),"Cancel action is available")
		if is_instance_valid(cancel):cancel.pressed.emit()
		check(game.active_dialog=="KEYBINDINGS" and game.settings.bindings==before_swap,"Cancel button keeps both controls")
		game.capture_binding("forward")
		game._input(input_key(KEY_UP))
		var confirm: Button
		for item in game.modal.find_children("*","Button",true,false):
			if item.text=="Swap keys":confirm=item;break
		check(is_instance_valid(confirm),"Confirm swap button is available")
		if is_instance_valid(confirm):
			confirm.pressed.emit()
			check(game.active_dialog=="KEYBINDINGS" and game.bindings_page==0,"Confirmed swap returns to the same controls page")
			check(game.settings.bindings.forward==KEY_UP and game.settings.bindings.look_up==KEY_W,"Confirmed swap exchanges both physical controls")
			check(game.settings._valid(game.settings.bindings),"Confirmed swap preserves unique keybindings")
	game.settings.bindings=before_swap
	game.settings.apply()
	check(game.settings.save(),"Restore original test controls after swap")

	# Classify on actual WebKit token, not Apple or Safari alone: Chromium UA
	# strings include both AppleWebKit and Safari too.
	check(game.uses_webkit_compatibility("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/26.6 Safari/605.1.15"),"Apple desktop WebKit gets the narrowly scoped fallback")
	for browser in ["Chrome/136.0.0.0","Chromium/136.0","CriOS/136.0","Edg/136.0","OPR/120.0"]:
		check(not game.uses_webkit_compatibility("Mozilla/5.0 AppleWebKit/537.36 "+browser+" Safari/537.36"),"Chromium-family UA retains current behavior: "+browser)
	check(not game.uses_webkit_compatibility("Mozilla/5.0 Gecko/20100101 Firefox/144.0"),"Non-WebKit browsers retain current behavior")
	check(game.browser_family("AppleWebKit/605.1.15 Version/26.6 Safari/605.1.15")=="webkit","Safari family stays at the Web startup setting")
	check(game.browser_family("AppleWebKit/537.36 Chrome/136.0.0.0 Safari/537.36")=="chromium","Chromium family restores 4x")
	check(game.browser_family("Gecko/20100101 Firefox/144.0")=="gecko","Desktop Firefox family restores 4x")
	check(game.browser_family("AppleWebKit/605.1.15 CriOS/136.0 Mobile/15E148 Safari/604.1")=="unknown","CriOS UA alone doesn't prove a Chromium renderer")
	check(game.browser_family("")=="unknown","Unknown engine is not opted into MSAA")
	check(not game.webkit_compatibility_mode and root.msaa_3d==Viewport.MSAA_4X,"Native test retains 4x MSAA and never enables the WebKit workaround")
	game.webkit_compatibility_mode=true
	game.playing=true
	game.close_panel()
	check(game.player.active and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"WebKit panel closure resumes keyboard movement without a pointer-lock attempt")
	check(game.keyboard_look_keys() in game.mission_status(),"Unlocked WebKit HUD advertises the actual look bindings")
	game.show_pause()
	check(not game.player.active,"A modal still disables gameplay input")
	game.playing=false
	game.webkit_compatibility_mode=false
	game.show_main_menu()

	game.settings.text_scale = 1.5
	game.apply_hud_text_size()
	check(game.status.get_theme_font_size("font_size") == 27 and game.prompt.get_theme_font_size("font_size") == 36 and game.voice_subtitle.get_theme_font_size("font_size") == 36,"Readable HUD and captions respect 150 percent text")
	game.prompt.text = "Short interaction"
	game.layout_hud_label(game.prompt,800,200)
	check(game.prompt.size.x < 600,"Short prompts do not cover unrelated portions of the scene")
	game.notify("Short notice")
	check(game.toast.size.x < 500,"Short notices use a compact contrast backing")
	# Freeze gameplay updates while testing a representative one-line prompt
	# and tutorial notice in both normal and larger text modes.
	game.set_process(false)
	for scale in [1.0,1.5]:
		game.settings.text_scale = scale
		game.prompt.text = "[E] Read chain-of-custody file"
		game.toast.text = "Start with the file on the desk in front of you. [E] Inspect / [J] Notebook."
		game.voice_subtitle.hide()
		game.toast.show()
		game.prompt.show()
		game.apply_hud_text_size()
		for i in range(3): await process_frame
		game.position_hud_overlays()
		check(game.prompt.size.y <= 60*scale and game.toast.size.y <= 65*scale,"Single-line HUD backing remains compact at each text scale")
		check(not game.prompt.get_rect().intersects(game.toast.get_rect()),"Prompt and toast never overlap")
		game.voice_subtitle.show()
		game.position_hud_overlays()
		check(not game.prompt.get_rect().intersects(game.voice_subtitle.get_rect()) and not game.toast.get_rect().intersects(game.voice_subtitle.get_rect()),"Speech captions retain a separate area")
	game.voice_subtitle.hide()
	game.set_process(true)
	var paragraph := "Reader layout check. This record is intentionally long.\n\n"
	game.show_panel("RECORD",paragraph.repeat(28),[game.action("Return to the notebook",game.show_notebook)],true)
	for i in range(5): await process_frame
	var scroll: ScrollContainer = game.modal.get_child(0)
	check(scroll.get_v_scroll_bar().max_value > scroll.size.y,"Test record actually overflows")
	check(scroll.scroll_vertical == 0,"Long record opens at its heading, not the last paragraph")
	check(scroll.get_child(0).size.x <= scroll.size.x + 1.0,"Enlarged document fits the visible width")
	game._input(input_key(KEY_PAGEDOWN))
	check(scroll.scroll_vertical > 0,"Page Down scrolls a long reader without activating its action")
	game._input(input_key(KEY_END))
	var bar := scroll.get_v_scroll_bar()
	check(absf(scroll.scroll_vertical-(bar.max_value-bar.page)) <= 1.0,"End reaches the bottom of the reader")
	game._input(input_key(KEY_PAGEUP))
	check(scroll.scroll_vertical < bar.max_value-bar.page,"Page Up moves back through the document")
	game._input(input_key(KEY_HOME))
	check(scroll.scroll_vertical == 0,"Home returns to the heading")
	check(game.active_dialog == "RECORD","Reading shortcuts leave the document open")
	await verify_location_directory(game)
	# Render temporary records without writing the player's durable case.
	var initial_case: RefCounted = game.state
	var initial_field: RefCounted = game.wetland
	var initial_lab: RefCounted = game.forensics
	var initial_story: RefCounted = game.story
	var initial_story_flow: RefCounted = game.story_flow
	game.state = preload("res://scripts/case_state.gd").new()
	game.wetland = preload("res://scripts/wetland_state.gd").new()
	game.forensics = preload("res://scripts/forensic_state.gd").new()
	game.story = preload("res://scripts/story_state.gd").new()
	game.story_flow = preload("res://scripts/story_flow.gd").new(game,game.story)
	game.show_notebook()
	check(not ("Review recorded documents" in game.visible_choices),"No review action before original evidence is collected")
	check("Compare dispatch and intake / MISSING (0 of 2 records)" in game.visible_body and "Compare analysis and transport / MISSING (0 of 2 records)" in game.visible_body and "Compare access, duty and witness / MISSING (0 of 3 records)" in game.visible_body,"Fresh case comparison readiness identifies only missing counts")
	check(not game.state.advance("deduce_transfer"),"Displaying missing readiness cannot allow a premature finding")
	game.state.collect("file")
	game.state.collect("debra")
	game.show_notebook()
	for i in range(5): await process_frame
	var notebook_column: VBoxContainer = game.modal.get_child(0).get_child(0)
	var notebook_body: VBoxContainer = notebook_column.get_child(1)
	check(notebook_body.get_child_count() == 5,"Notebook groups status, evidence, comparison readiness and interpretations")
	check("CHAIN OF CUSTODY" in game.visible_body and "DEBRA / ATTRIBUTED STATEMENT" in game.visible_body,"Collected sources are clearly attributed")
	check(not ("INTAKE RECEIPT" in game.visible_body) and not ("Same seal and time" in game.visible_body),"Unrecorded sources and comparisons remain undisclosed")
	check("Compare dispatch and intake / MISSING (1 of 2 records)" in game.visible_body,"One collected dispatch record reports partial readiness")
	check(game.visible_choices.slice(0,3) == ["Compare dispatch and intake","Compare analysis and transport","Compare access, duty and witness"],"Notebook action order is unchanged")
	check(root.gui_get_focus_owner() == notebook_column.get_child(2),"First notebook action remains keyboard accessible")
	check(notebook_column.size.x <= game.modal.get_child(0).size.x+1.0 and game.modal.get_child(0).scroll_vertical==0,"Structured notebook opens at the heading and fits at 150 percent text")
	# Original file pages should be reviewable from recorded evidence without
	# granting unrecorded documents or recording the same evidence again.
	check("Review recorded documents" in game.visible_choices,"Notebook exposes original collected documents for review")
	if "Review recorded documents" in game.visible_choices:
		var evidence_before: String = JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.state.suspicion])
		var field_before: String = JSON.stringify(game.wetland.record())
		var story_before: String = JSON.stringify(game.story.record())
		choose(game,"Review recorded documents")
		check(game.active_dialog=="RECORDED CASE DOCUMENTS","Document index opens for the original case")
		check("CHAIN OF CUSTODY" in game.visible_body and not ("INTAKE RECEIPT" in game.visible_body) and not ("DEBRA" in game.visible_body),"Only recorded original documents appear in the index")
		check(game.visible_choices == ["Review CHAIN OF CUSTODY","Return to notebook"],"An unrecorded document or attributed statement has no review action")
		choose(game,"Review CHAIN OF CUSTODY")
		check("PAGE 1 OF 2" in game.active_dialog and "Sample B-17" in game.visible_body,"Review opens the first original page")
		check(not ("Record document and close" in game.visible_choices),"Review is explicitly read-only")
		choose(game,"Next page")
		check("PAGE 2 OF 2" in game.active_dialog and "Dispatch carbon" in game.visible_body,"Review reaches the original second page")
		choose(game,"Previous page")
		check("PAGE 1 OF 2" in game.active_dialog,"Original pages can be revisited")
		choose(game,"Back to recorded documents")
		choose(game,"Return to notebook")
		game.review_recorded_document("case","sample")
		check(game.active_dialog=="CASE NOTEBOOK" and not ("INTAKE RECEIPT" in game.visible_body),"Direct review request cannot expose an uncollected original")
		check(game.active_dialog=="CASE NOTEBOOK","Review returns to the originating notebook")
		check(JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.state.suspicion])==evidence_before and JSON.stringify(game.wetland.record())==field_before and JSON.stringify(game.story.record())==story_before,"Review leaves all investigation records unchanged")
	game.open_document("sample")
	check("Record document and close" in game.visible_choices and not ("RECORDED COPY" in game.visible_body) and not game.state.has("sample"),"Physical document opening remains the only collection route")
	game.state.collect("sample")
	var case_readiness_snapshot: String = JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons])
	game.show_notebook()
	check("Compare dispatch and intake / READY (2 of 2 records)" in game.visible_body and not ("Same seal and time" in game.visible_body),"Complete prerequisites mark ready without unlocking the unrecorded interpretation")
	check(JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons])==case_readiness_snapshot and not game.state.advance("deduce_transfer"),"Viewing ready status does not advance the case")
	game.state.compare("identifiers")
	game.show_notebook()
	check("Compare dispatch and intake / RECORDED (2 of 2 records)" in game.visible_body,"Explicit comparison flips its readiness to recorded")
	check("INTAKE RECEIPT" in game.visible_body and "DISPATCH AND INTAKE" in game.visible_body and "Same seal and time" in game.visible_body,"Recorded comparison and source become visible only after collection")
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / MISSING (0 of 2 records)" in game.visible_body,"Fresh field notebook shows missing readiness")
	game.wetland.collect("field_lead")
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / MISSING (0 of 2 records)" in game.visible_body,"Unrelated field record cannot falsely increase prerequisite count")
	check("FIELD ORIGIN SUPPLEMENT" in game.visible_body and not ("SURVEY RETRIEVAL LOG" in game.visible_body),"Field notebook shows only recorded source titles")
	check(game.visible_choices.slice(0,5)==["Compare cooler tag and survey log","Finding: unrelated survey container","Claim: Q442 was dumped here","Review recorded documents","Close notebook"],"Field notebook preserves decision order and exposes review before closing")
	var field_snapshot: String = JSON.stringify(game.wetland.record())
	choose(game,"Review recorded documents")
	check(game.active_dialog=="RECORDED FIELD DOCUMENTS" and "FIELD ORIGIN SUPPLEMENT" in game.visible_body and not ("SURVEY RETRIEVAL LOG" in game.visible_body),"Field index is independently evidence-gated")
	choose(game,"Review FIELD ORIGIN SUPPLEMENT")
	check("RECORDED COPY / REVIEW ONLY" in game.visible_body,"Field record uses the same read-only reader")
	choose(game,"Back to recorded documents")
	choose(game,"Return to notebook")
	check(game.active_dialog=="MILE NINE / NOTEBOOK" and JSON.stringify(game.wetland.record())==field_snapshot,"Field review returns to field notebook without mutation")
	game.wetland.collect("cooler_tag")
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / MISSING (1 of 2 records)" in game.visible_body and not game.wetland.conclude(),"Partial field readiness cannot support a finding")
	game.wetland.collect("survey_log")
	var field_readiness_snapshot: String = JSON.stringify(game.wetland.record())
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / READY (2 of 2 records)" in game.visible_body and not ("RECORDED COMPARISON" in game.visible_body),"Complete field prerequisites are ready without showing unrecorded interpretation")
	check(JSON.stringify(game.wetland.record())==field_readiness_snapshot and not game.wetland.conclude(),"Displaying field readiness does not mark a comparison or finding")
	game.wetland.compare()
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / RECORDED (2 of 2 records)" in game.visible_body,"Explicit field comparison records its readiness")
	game.story_flow.notebook()
	check("Compare signature, timings and accounts / MISSING (0 of 4 records)" in game.visible_body,"Fresh story notebook shows missing readiness")
	game.story.collect("callback")
	game.story_flow.notebook()
	check("Compare signature, timings and accounts / MISSING (1 of 4 records)" in game.visible_body and not game.story.review(true),"Partial story readiness cannot support personal assessment")
	var story_snapshot: String = JSON.stringify(game.story.record())
	choose(game,"Review recorded documents")
	check(game.active_dialog=="RECORDED STORY DOCUMENTS" and game.visible_choices.size()==2,"Story index only lists the collected callback")
	var callback_title: String=game.story.definition.documents["callback"].title
	choose(game,"Review "+callback_title)
	check("RECORDED COPY / REVIEW ONLY" in game.visible_body,"Story record uses the same read-only reader")
	choose(game,"Back to recorded documents")
	choose(game,"Return to notebook")
	check(game.active_dialog=="THE SECOND SIGNATURE / NOTEBOOK" and JSON.stringify(game.story.record())==story_snapshot,"Story review returns to story notebook without mutation")
	for id in ["trace_review","voicemail","quinn_account"]:game.story.collect(id)
	var story_readiness_snapshot: String = JSON.stringify(game.story.record())
	game.story_flow.notebook()
	check("Compare signature, timings and accounts / READY (4 of 4 records)" in game.visible_body and not game.story.compared,"Complete story prerequisites are ready without recording their interpretation")
	check(JSON.stringify(game.story.record())==story_readiness_snapshot and not game.story.review(true),"Displaying story readiness does not change state or allow premature assessment")
	game.story.compare()
	game.story_flow.notebook()
	check("Compare signature, timings and accounts / RECORDED (4 of 4 records)" in game.visible_body,"Explicit story comparison records its readiness")
	game.state = initial_case
	game.wetland = initial_field
	game.forensics = initial_lab
	game.story = initial_story
	game.story_flow = initial_story_flow
	game.state.stage = 0
	game.start_case()
	check("[F] Inspect" in game.toast.text and "[N] Notebook" in game.toast.text,"First lead uses rebound keys")
	game._input(escape_key())
	check(game.active_dialog == "PAUSED","Esc pauses the investigation")
	game._input(escape_key())
	check(game.active_dialog.is_empty() and game.player.active,"Esc resumes from Pause")
	check(not is_instance_valid(game.modal_scrim),"Resuming removes the modal backdrop")
	game.show_pause()
	game.show_main_menu()
	check(not game.playing and not game.player.active,"Returning to the main menu ends the active gameplay session")
	game.show_settings()
	game._input(escape_key())
	check(game.active_dialog == "HOMICIDAL TENDENCIES","Settings return to title after leaving the paused case")
	check("How to investigate" in game.visible_choices,"Title exposes a first-time investigation guide")
	# The title and Pause share one spoiler-free, optional guide reader.
	# Capture durable and in-memory records so simply reading cannot alter play.
	var guide_files: Dictionary={}
	for name in ["case.json","wetland.json","social.json","story.json","relationships.json","forensics.json","controls.cfg"]:
		var path: String="user://"+name
		guide_files[path]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
	var guide_progress:=JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.wetland.record(),game.social.record(),game.story.record(),game.relationships.record(),game.forensics.record()])
	var guide_position: Vector3=game.player.position
	var guide_location: String=game.location
	var guide_scale: float=game.settings.text_scale
	var guide_hints: bool=game.settings.hints_enabled
	game.settings.text_scale=1.5
	game.settings.hints_enabled=false
	game.show_main_menu()
	check(game.visible_choices[0] in ["Begin case","Continue case"],"Guide does not displace the primary title action")
	for i in game.visible_choices.find("How to investigate"):
		await press_physical_key(KEY_TAB)
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="How to investigate","Title guide is reachable by keyboard")
	await press_physical_key(KEY_ENTER)
	for i in range(3):await process_frame
	check(game.active_dialog=="HOW TO INVESTIGATE" and game.visible_choices==["Back to title"] and not game.player.active and not game.playing,"Title guide is a read-only reader with a single return action")
	check("[%s] inspects" % game.settings.key_label("interact") in game.visible_body and "[%s] opens the notebook" % game.settings.key_label("notebook") in game.visible_body,"Guide follows remapped inspect and notebook controls")
	check("final record action" in game.visible_body and "Compare the collected sources" in game.visible_body and "correction options" in game.visible_body and "guidance is off" in game.visible_body,"Guide teaches collection, comparison, recovery and the current hint setting")
	for secret in ["Q442","R3","CHAIN OF CUSTODY","The Second Signature","Mile Nine","clerical error","Quinn"]:
		check(not (secret in game.visible_body),"First-time guide does not reveal case facts or later content: "+secret)
	var guide_reader: ScrollContainer=game.modal.get_child(0)
	var guide_column: VBoxContainer=guide_reader.get_child(0)
	check(guide_reader.scroll_vertical==0 and guide_column.size.x<=guide_reader.size.x+1.0 and guide_column.get_child(1).get_theme_font_size("font_size")==30,"Guide fits at 150 percent and starts at the heading")
	if guide_reader.get_v_scroll_bar().max_value>guide_reader.get_v_scroll_bar().page:
		await press_physical_key(KEY_PAGEDOWN)
		check(guide_reader.scroll_vertical>0,"Page Down scrolls guidance without selecting a choice")
		await press_physical_key(KEY_HOME)
		check(guide_reader.scroll_vertical==0,"Home returns the guide to its heading")
	await press_physical_key(KEY_ESCAPE)
	check(game.active_dialog=="HOMICIDAL TENDENCIES" and not game.playing,"Esc returns the title guide to title")
	choose(game,"How to investigate")
	choose(game,"Back to title")
	check(game.active_dialog=="HOMICIDAL TENDENCIES","Explicit title guide Back also returns to title")
	game.settings.hints_enabled=true
	game.playing=true
	game.show_pause()
	check(game.visible_choices.slice(0,4)==["Resume","Settings","Notebook","Main menu"],"Guide preserves original Pause action ordering")
	for i in game.visible_choices.find("How to investigate"):
		await press_physical_key(KEY_TAB)
	await press_physical_key(KEY_ENTER)
	check(game.active_dialog=="HOW TO INVESTIGATE" and game.visible_choices==["Back to pause"] and not game.player.active and game.audio.menu_paused(),"Pause guide stays paused and exposes only its return")
	check("[%s] Ask Dad" % game.settings.key_label("hint") in game.visible_body and not game.audio.voice.playing,"Enabled help is listed with current binding; guide never starts dialogue")
	await press_physical_key(KEY_ESCAPE)
	check(game.active_dialog=="PAUSED" and not game.player.active,"Esc returns the in-game guide to Pause")
	choose(game,"How to investigate")
	choose(game,"Back to pause")
	check(game.active_dialog=="PAUSED" and not game.player.active,"Explicit in-game Back also returns to Pause")
	check(game.location==guide_location and game.player.position.is_equal_approx(guide_position),"Reading help never moves the player or changes location")
	check(guide_progress==JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.state.accused,game.state.corrected,game.state.trust,game.wetland.record(),game.social.record(),game.story.record(),game.relationships.record(),game.forensics.record()]),"Reading guide never changes investigation records")
	for path in guide_files:
		check(guide_files[path]==[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()],"Guide never writes "+path)
	game.settings.text_scale=guide_scale
	game.settings.hints_enabled=guide_hints
	game.show_main_menu()
	# Space is a documented speech skip, not an investigation decision.
	# Exercise actual GUI key events, not calls to the choice callback.
	var selected: Array[int]=[0]
	game.playing=true
	game.show_panel("RECORDED CONVERSATION",preload("res://scripts/voice_lines.gd").text("batista_hello"),[game.action("Continue conversation",func():selected[0]+=1)])
	for i in range(3):await process_frame
	check(game.audio.voice.playing,"Recorded conversation starts speech")
	check(game.visible_choices.count("Replay recorded dialogue")==1,"Voiced conversation exposes one replay action")
	check(game.visible_choices==["Continue conversation","Replay recorded dialogue"],"Replay is appended without reordering existing choices")
	var recorded_modal: PanelContainer=game.modal
	var original_action: Button=game.modal.get_child(0).get_child(0).get_child(2)
	var replay_action: Button=game.modal.get_child(0).get_child(0).get_child(3)
	check(root.gui_get_focus_owner()==original_action,"Original decision retains initial keyboard focus")
	var original_dialogue: String=game.visible_body
	var progress_before:=JSON.stringify([game.state.stage, game.state.evidence, game.state.comparisons, game.state.trust, game.state.accused, game.state.corrected, game.story.record(), game.wetland.record(), game.forensics.record(), game.relationships.record()])
	var saved_before: Dictionary={}
	for path in ["user://case.json","user://story.json","user://wetland.json","user://forensics.json","user://relationships.json"]:
		saved_before[path]=FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
	await press_physical_key(KEY_SPACE)
	check(not game.audio.voice.playing and selected[0]==0,"First Space skips speech without choosing")
	await press_physical_key(KEY_SPACE)
	check(selected[0]==0,"Repeated Space after skip cannot accidentally choose a dialogue action")
	var held_repeat:=input_key(KEY_SPACE)
	held_repeat.keycode=KEY_SPACE
	held_repeat.echo=true
	Input.parse_input_event(held_repeat)
	Input.flush_buffered_events()
	await process_frame
	check(selected[0]==0,"Held Space repeat cannot choose recorded dialogue")
	var held_release:=held_repeat.duplicate() as InputEventKey
	held_release.pressed=false
	held_release.echo=false
	Input.parse_input_event(held_release)
	Input.flush_buffered_events()
	await process_frame
	await press_physical_key(KEY_TAB)
	check(root.gui_get_focus_owner()==replay_action,"Tab reaches replay without firing the original choice")
	await press_physical_key(KEY_ENTER)
	check(game.audio.voice.playing and game.audio.voice_id=="batista" and game.audio.voice_caption.begins_with("Batista: ") and selected[0]==0,"Replay after skip restores the recorded speaker and caption without selecting a choice")
	check(game.modal==recorded_modal and game.visible_body==original_dialogue and root.gui_get_focus_owner()==replay_action,"Replay does not rebuild the modal, change body, or shift focus")
	# Let the actual imported clip finish naturally rather than simulating a
	# finished callback; it must still be replayable after its caption clears.
	var deadline:=Time.get_ticks_msec()+15000
	while game.audio.voice.playing and Time.get_ticks_msec()<deadline:
		await create_timer(.05).timeout
	check(not game.audio.voice.playing and game.audio.voice_queue.is_empty() and game.audio.voice_caption.is_empty(),"Replayed recording naturally completes")
	await press_physical_key(KEY_SPACE)
	check(not game.audio.voice.playing and selected[0]==0,"Space after natural completion cannot activate the focused replay or decision")
	await press_physical_key(KEY_ENTER)
	check(game.audio.voice.playing and game.audio.voice_id=="batista" and selected[0]==0,"Enter replays the same recording after natural completion")
	await press_physical_key(KEY_SPACE)
	check(not game.audio.voice.playing and selected[0]==0,"Space skips replay without selecting any action")
	check(progress_before==JSON.stringify([game.state.stage, game.state.evidence, game.state.comparisons, game.state.trust, game.state.accused, game.state.corrected, game.story.record(), game.wetland.record(), game.forensics.record(), game.relationships.record()]),"Replaying does not alter any investigation or colleague-rapport records")
	for path in saved_before:
		check(saved_before[path]==(FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null),"Replay does not write "+path)
	original_action.grab_focus()
	await press_physical_key(KEY_ENTER)
	check(selected[0]==1,"Enter still activates the focused voiced-dialogue choice")
	game.show_panel("ORDINARY MENU","No speech in this menu.",[game.action("Continue",func():selected[0]+=1)])
	check(not ("Replay recorded dialogue" in game.visible_choices),"Unvoiced panel has no replay action")
	game.replay_panel_dialogue(recorded_modal)
	check(not game.audio.voice.playing,"A stale replay callback cannot affect a different modal")
	for i in range(3):await process_frame
	await press_physical_key(KEY_SPACE)
	check(selected[0]==2,"Space retains standard activation in unvoiced menus")
	var invalid_recording: String="Test fixture: missing imported recording"
	game.audio.manifest[invalid_recording]={"text":invalid_recording,"speaker":"batista","file":"not-a-real-clip.ogg"}
	game.show_panel("UNAVAILABLE RECORDING",invalid_recording,[game.action("Continue",func():pass)])
	check(not ("Replay recorded dialogue" in game.visible_choices) and not game.audio.voice.playing and not game.modal_speech_skip_reserved,"Invalid recording never creates a replay action or reserves Space")
	game.audio.manifest.erase(invalid_recording)
	game.show_panel("RECORDED DOCUMENT",original_dialogue,[game.action("Continue",func():pass)],true)
	check(not ("Replay recorded dialogue" in game.visible_choices) and not game.audio.voice.playing,"A document reader stays silent even when text equals a recorded paragraph")
	game.audio.cancel_voice()
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	print("UI polish checks: ",failures," failures")
	quit(1 if failures else 0)
