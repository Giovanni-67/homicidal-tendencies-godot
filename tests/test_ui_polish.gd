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
	# Render temporary records without writing the player's durable case.
	var initial_case: RefCounted = game.state
	var initial_field: RefCounted = game.wetland
	var initial_lab: RefCounted = game.forensics
	game.state = preload("res://scripts/case_state.gd").new()
	game.wetland = preload("res://scripts/wetland_state.gd").new()
	game.forensics = preload("res://scripts/forensic_state.gd").new()
	game.state.collect("file")
	game.state.collect("debra")
	game.show_notebook()
	for i in range(5): await process_frame
	var notebook_column: VBoxContainer = game.modal.get_child(0).get_child(0)
	var notebook_body: VBoxContainer = notebook_column.get_child(1)
	check(notebook_body.get_child_count() == 4,"Notebook groups status, evidence and interpretations")
	check("CHAIN OF CUSTODY" in game.visible_body and "DEBRA / ATTRIBUTED STATEMENT" in game.visible_body,"Collected sources are clearly attributed")
	check(not ("INTAKE RECEIPT" in game.visible_body) and not ("Same seal and time" in game.visible_body),"Unrecorded sources and comparisons remain undisclosed")
	check(game.visible_choices.slice(0,3) == ["Compare dispatch and intake","Compare analysis and transport","Compare access, duty and witness"],"Notebook action order is unchanged")
	check(root.gui_get_focus_owner() == notebook_column.get_child(2),"First notebook action remains keyboard accessible")
	check(notebook_column.size.x <= game.modal.get_child(0).size.x+1.0 and game.modal.get_child(0).scroll_vertical==0,"Structured notebook opens at the heading and fits at 150 percent text")
	game.state.collect("sample")
	game.state.compare("identifiers")
	game.show_notebook()
	check("INTAKE RECEIPT" in game.visible_body and "DISPATCH AND INTAKE" in game.visible_body and "Same seal and time" in game.visible_body,"Recorded comparison and source become visible only after collection")
	game.wetland.collect("field_lead")
	game.show_wetland_notebook()
	check("FIELD ORIGIN SUPPLEMENT" in game.visible_body and not ("SURVEY RETRIEVAL LOG" in game.visible_body),"Field notebook shows only recorded source titles")
	check(game.visible_choices[0]=="Compare cooler tag and survey log" and game.visible_choices[3]=="Close notebook","Field notebook keeps original actions")
	game.state = initial_case
	game.wetland = initial_field
	game.forensics = initial_lab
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
	# Space is a documented speech skip, not an investigation decision.
	# Exercise actual GUI key events, not calls to the choice callback.
	var selected: Array[int]=[0]
	game.playing=true
	game.show_panel("RECORDED CONVERSATION",preload("res://scripts/voice_lines.gd").text("batista_hello"),[game.action("Continue conversation",func():selected[0]+=1)])
	for i in range(3):await process_frame
	check(game.audio.voice.playing,"Recorded conversation starts speech")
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
	await press_physical_key(KEY_ENTER)
	check(selected[0]==1,"Enter still activates the focused voiced-dialogue choice")
	game.show_panel("ORDINARY MENU","No speech in this menu.",[game.action("Continue",func():selected[0]+=1)])
	for i in range(3):await process_frame
	await press_physical_key(KEY_SPACE)
	check(selected[0]==2,"Space retains standard activation in unvoiced menus")
	game.audio.cancel_voice()
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	print("UI polish checks: ",failures," failures")
	quit(1 if failures else 0)
