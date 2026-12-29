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

func press_physical_key(code: Key, reverse:=false) -> void:
	var event:=input_key(code)
	event.keycode=code
	event.shift_pressed=reverse
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	var release:=event.duplicate() as InputEventKey
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await process_frame
func choose(game: Node, label: String) -> void:
	for button in game.modal.find_children("*","Button",true,false):
		if button.text == label:
			button.pressed.emit()
			return
	check(false,"Expected visible action: "+label)
func verify_v17_reader(game:Node) -> void:
	var previous_size:=root.content_scale_size
	var previous_scale:float=game.settings.text_scale
	for dimensions:Vector2i in [Vector2i(1440,900),Vector2i(700,900)]:
		root.content_scale_size=dimensions
		for scale:float in [1.0,1.5]:
			game.settings.text_scale=scale
			var activated:=[0]
			var choice:Dictionary=game.action("Dismiss her concern",func():activated[0]+=1)
			var body:="Read this encounter before choosing. The player can continue reading without committing a response. ".repeat(30)
			game.show_panel("A CASE AFTER HOURS / DEBRA ARRIVES",body,[choice,game.action("Acknowledge and invite review",func():activated[0]+=1),game.action("Leave exercise",func():pass)],true)
			for i in range(5):await process_frame
			var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
			var footer:=game.modal.find_child("DialogueReaderActions",true,false) as Control
			var guide:=game.modal.find_child("DialogueReaderGuidance",true,false) as Label
			check(root.gui_get_focus_owner()==reader,"V17 decision has neutral reader focus at "+str(dimensions)+" / "+str(scale))
			var frame:=reader.get_parent() as PanelContainer
			var neutral_style:=frame.get_theme_stylebox("panel") as StyleBoxFlat if is_instance_valid(frame) else null
			check(is_instance_valid(frame) and frame.name=="DialogueReaderFocusFrame" and not frame.clip_contents and not reader.draw_focus_border and frame.mouse_filter==Control.MOUSE_FILTER_IGNORE and frame.focus_mode==Control.FOCUS_NONE and is_instance_valid(neutral_style) and not neutral_style.draw_center,"Neutral reading focus uses a non-interactive unclipped parent rather than a clipped scroll border")
			check(is_instance_valid(frame) and is_instance_valid(neutral_style) and neutral_style.border_color==Color("243e38") and neutral_style.border_width_left==3 and neutral_style.border_width_right==3 and neutral_style.border_width_top==3 and neutral_style.border_width_bottom==3 and frame.get_global_rect().encloses(reader.get_global_rect().grow(4)) and game.modal.get_global_rect().encloses(frame.get_global_rect()) and frame.get_global_rect().end.y<=footer.get_global_rect().position.y+1,"Light reader has four complete dark edges with padding and no overlap of content or footer")
			await press_physical_key(KEY_ENTER)
			check(activated[0]==0,"Unselected Enter cannot activate a consequential dialogue choice")
			check(is_instance_valid(guide) and "Page Up" in guide.text and "Tab" in guide.text,"Visible dialogue reader provides actionable scroll and explicit-selection guidance")
			check(root.get_visible_rect().grow(1).encloses(game.modal.get_global_rect()) and reader.get_global_rect().end.y<=footer.get_global_rect().position.y+1,"Dialogue reader/footer stays inside narrow canvas")
			check(reader.get_child(0).size.x<=reader.size.x+1 and reader.get_v_scroll_bar().get_minimum_size().x>=16,"Dialogue content fits and uses a visible scrollbar")
			await press_physical_key(KEY_PAGEDOWN)
			check(reader.scroll_vertical>0 and activated[0]==0,"Page Down reads without selecting")
			await press_physical_key(KEY_HOME)
			check(reader.scroll_vertical==0,"Home returns to the heading")
			await press_physical_key(KEY_TAB)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text==choice.label and not reader.has_focus() and is_instance_valid(neutral_style) and neutral_style.border_color.a==0,"First explicit Tab reaches original primary and clears neutral reader focus")
			await press_physical_key(KEY_TAB,true)
			check(reader.has_focus() and root.gui_get_focus_owner()==reader and activated[0]==0 and is_instance_valid(neutral_style) and neutral_style.border_color==Color("243e38"),"Reverse Tab restores only neutral reader focus, without activation")
			await press_physical_key(KEY_TAB)
			check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text==choice.label and not reader.has_focus(),"Re-entering action order focuses exactly one original response")
			await press_physical_key(KEY_ENTER)
			check(activated[0]==1,"Selected choice still activates exactly once")
			game.show_panel("A CASE AFTER HOURS / NOTEBOOK","Recorded facts",[],true,[game.notebook_section("CONFIRMED RECORDS",[game.notebook_row("Full fact stays available.", "SOURCE ALPHA"),game.notebook_row("Second fact stays available.","SOURCE BETA")])],"",[game.action("Close notebook",func():pass)])
			for i in range(5):await process_frame
			var source_labels:Array[Node]=game.modal.find_children("NotebookSourceLabel","Label",true,false)
			var body_labels:Array[Node]=game.modal.find_children("NotebookFactLabel","Label",true,false)
			check(source_labels.size()==2 and body_labels.size()==2,"Notebook separates source labels and full facts for scanability")
			check("Full fact stays available." in game.visible_body or game.visible_body=="Recorded facts","No notebook evidence is hidden by presentation")
			check(root.get_visible_rect().grow(1).encloses(game.modal.get_global_rect()),"Notebook fits narrow enlarged reader")
			game.close_panel(false)
	root.content_scale_size=previous_size
	game.settings.text_scale=previous_scale
	game.show_panel("A CASE AFTER HOURS / AFTER THE BELL","Completed exercise.",[game.action("Leave exercise",func():pass)],true)
	for i in range(4):await process_frame
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Leave exercise","Safe single exit preserves keyboard default")
	game.close_panel(false)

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

# The Settings row is visible and explanatory but disabled when High is
# unavailable. Disabled classifications are deterministic fixture data,
# not claims about a reviewer's actual renderer.
func verify_inline_high_feedback(game:Node,expected:String) -> void:
	var found:Array=game.modal.find_children("SettingsHighFeedback","Label",true,false)
	var high:Button=game.modal.find_child("SettingsHighChoice",true,false) as Button
	check(found.size()==1 and is_instance_valid(high),"One noninteractive High status accompanies the displayed High setting")
	if found.size()!=1 or not is_instance_valid(high):return
	var label:Label=found[0]
	var focus:=root.gui_get_focus_owner()
	var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	check(expected in label.text and label.focus_mode==Control.FOCUS_NONE and label.mouse_filter==Control.MOUSE_FILTER_IGNORE and expected in label.accessibility_description and expected in high.accessibility_description,"Specific High status is adjacent and readable by assistive technology")
	check(high.disabled==(not game.supports_high_detail()),"High row disabled exactly when real eligibility refuses it")
	if high.disabled:
		check(high.focus_mode==Control.FOCUS_NONE and not high.has_focus() and "unavailable" in high.text.to_lower() and "unavailable" in high.accessibility_name.to_lower(),"Unavailable High visibly disabled and removed from focus order")
	else:check(high.focus_mode!=Control.FOCUS_NONE and focus==high,"Eligible High still has the actual requested focus")
	if focus is Button and is_instance_valid(reader):
		var view:=reader.get_global_rect()
		var b:=high.get_global_rect()
		var feedback:=label.get_global_rect()
		check(b.position.y>=view.position.y-1 and b.end.y<=view.end.y+1 and feedback.position.y>=view.position.y-1 and feedback.end.y<=view.end.y+1 and feedback.position.y>=b.end.y-1 and feedback.position.y-b.end.y<=8,"High row AND full explanation simultaneously visible at 150 percent")
	var actual_actions: Array=[]
	for button in game.modal.find_children("*","Button",true,false):
		if not button.disabled:actual_actions.append(button.text)
	check(actual_actions==game.visible_choices,"Read-only High status adds no action and disabled row is excluded from actionable choices")

func verify_high_refusal_and_toast(game:Node) -> void:
	var prior_family:String=game.browser_engine_family
	var prior_capability:String=game.browser_auto_budget.capability
	var prior_lock:bool=game.browser_auto_budget.locked
	var prior_playing:bool=game.playing
	var prior_scale:float=game.settings.text_scale
	var prior_records:String=JSON.stringify([game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record()])
	var prior_requests:int=game.high_pack_metrics().requests
	game.playing=false;game.refresh_high_scene();game.settings.text_scale=1.5
	var rejected=[
		["webkit","hardware",false,"webkit_compatibility","WebKit compatibility mode"],
		["unknown","hardware",false,"browser_unverified","browser's graphics mode could not be verified"],
		["chromium","software",false,"software_renderer","software rendering instead"],
		["chromium","unknown",false,"gpu_unverified","not provide enough GPU information"],
		["chromium","hardware",true,"performance_lock","did not stay responsive in this session"],
	]
	var Settings=preload("res://scripts/game_settings.gd")
	for spec in rejected:
		game.browser_engine_family=spec[0]
		game.browser_auto_budget.capability=spec[1]
		game.browser_auto_budget.locked=spec[2]
		game.high_notice="";game.settings.request_high_graphics(false);game.show_settings("Use High graphics")
		check(game.high_unavailable_reason()==spec[3] and not game.supports_high_detail(),"Specific High refusal classification: "+spec[3])
		check(spec[4] in game.visible_body and "only the current area's pack" in game.visible_body,"Settings explain the reason and scene-local downloads before a request: "+spec[3])
		for i in range(4):await process_frame
		check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Use Low graphics","Attempting to restore unavailable High focus restores real Low instead: "+spec[3])
		verify_inline_high_feedback(game,spec[4])
		await press_physical_key(KEY_TAB)
		for i in range(4):await process_frame
		check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Change keybindings","Actual Tab skips disabled High and reaches next Settings action: "+spec[3])
		verify_inline_high_feedback(game,spec[4])
		var reverse:=InputEventKey.new();reverse.keycode=KEY_TAB;reverse.physical_keycode=KEY_TAB;reverse.shift_pressed=true;reverse.pressed=true
		Input.parse_input_event(reverse);Input.flush_buffered_events();await process_frame
		var up:=reverse.duplicate() as InputEventKey;up.pressed=false;Input.parse_input_event(up);Input.flush_buffered_events()
		for i in range(4):await process_frame
		check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Use Low graphics","Actual reverse Tab also skips disabled High: "+spec[3])
		verify_inline_high_feedback(game,spec[4])
		check(game.settings.low_graphics and not game.settings.high_graphics_opt_in and spec[4] in game.visible_body,"Unavailable control keeps Low and precise reason: "+spec[3])
		# Preserve the defensive non-UI entry guard too: programmatic request
		# cannot opt an unverified device in, or restore disabled focus.
		game.choose_graphics(true)
		for i in range(4):await process_frame
		check(game.settings.low_graphics and not game.settings.high_graphics_opt_in and "Low retained and saved" in game.visible_body,"Direct refused request is still safe and persists Low: "+spec[3])
		check(game.high_pack_metrics().requests==prior_requests and game.high_pack_metrics().decodes==0,"Unavailable High neither requests nor decodes optional scenery: "+spec[3])
		verify_inline_high_feedback(game,spec[4])
		var persisted=Settings.new(game.settings.path)
		check(persisted.low_graphics and not persisted.high_graphics_opt_in,"Refused High persists Low for a later launch: "+spec[3])
		check(JSON.stringify([game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record()])==prior_records,"Graphics refusal has no gameplay side effect: "+spec[3])
	# Eligible hardware/Gecko and native paths still permit (not guarantee)
	# High and must not change any renderer or performance thresholds.
	for family in ["native","chromium","gecko"]:
		game.browser_engine_family=family;game.browser_auto_budget.capability="hardware";game.browser_auto_budget.locked=false
		check(game.supports_high_detail() and game.high_unavailable_reason().is_empty(),"Existing supported hardware path unchanged: "+family)
		game.show_settings("Use High graphics")
		for i in range(4):await process_frame
		var reenabled:=game.modal.find_child("SettingsHighChoice",true,false) as Button
		check(is_instance_valid(reenabled) and not reenabled.disabled and reenabled.focus_mode!=Control.FOCUS_NONE and reenabled.has_focus() and "Use High graphics" in game.visible_choices,"Eligible High is re-enabled and focusable when real classification permits: "+family)
	game.browser_engine_family="native"
	check(not game.apartment_preparation_expired(3999) and not game.apartment_preparation_expired(4000) and game.apartment_preparation_expired(4001),"Existing four-second Apartment prep threshold is unchanged, including exact boundary")
	var timeout_reason:String=game.high_preparation_failure_message("timeout")
	check("4-second limit" in timeout_reason and not "models were unavailable" in timeout_reason and "models were unavailable" in game.high_preparation_failure_message("unavailable"),"Timeout describes elapsed preparation rather than missing art")
	game.show_settings("Use High graphics");game.fallback_high(timeout_reason)
	for i in range(4):await process_frame
	check(game.settings.low_graphics and game.high_pack_metrics().requests==prior_requests and timeout_reason in game.visible_body,"Exact preparation timeout fallback is safe Low and does not request extra packs")
	verify_inline_high_feedback(game,"4-second limit")
	game.high_notice="";game.settings.request_high_graphics(true)
	game.notify(game.HIGH_READY_TOAST)
	game.show_settings("Use Low graphics")
	check(game.toast.text==game.HIGH_READY_TOAST,"Reproduce readiness text surviving an open settings reader")
	var low_button:Button
	for item in game.modal.find_children("*","Button",true,false):
		if item.text=="Use Low graphics":low_button=item;break
	if is_instance_valid(low_button):low_button.pressed.emit()
	else:check(false,"Low control available for toast regression")
	check(game.settings.low_graphics and game.toast.text.is_empty() and game.toast_seconds==0.0 and not game.toast.visible,"Explicit Low clears the previous High-ready toast rather than showing it after Resume")
	game.notify(game.HIGH_PREPARING_TOAST);game.choose_graphics(false)
	check(game.toast.text.is_empty() and not game.toast.visible,"Explicit Low clears outstanding High preparation notice")
	game.notify(game.HIGH_PREP_TIMEOUT_TOAST);game.choose_graphics(false)
	check(game.toast.text.is_empty() and not game.toast.visible,"Explicit Low clears the exact prior preparation-timeout message too")
	game.notify("A case record was filed.");game.choose_graphics(false)
	check(game.toast.text=="A case record was filed.","Graphics choice does not erase unrelated investigation notices")
	game.notify(game.HIGH_READY_TOAST);game.fallback_high("Test scoped graphics failure. Low restored.")
	check(game.toast.text.is_empty() and game.toast_seconds==0.0,"Automatic fallback also clears a stale High-ready notice")
	game.notify("");game.high_notice=""
	game.browser_engine_family=prior_family;game.browser_auto_budget.capability=prior_capability;game.browser_auto_budget.locked=prior_lock
	game.playing=prior_playing;game.settings.text_scale=prior_scale;game.refresh_high_scene();game.apply_graphics_setting()

func verify_settings_back(game:Node) -> void:
	var prior_scale:float=game.settings.text_scale
	var prior_playing:bool=game.playing
	var prior_records:=JSON.stringify([game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record()])
	game.playing=false
	for scale in [1.0,1.5]:
		game.settings.text_scale=scale
		game.show_settings()
		for i in range(5):await process_frame
		var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
		var back:=game.modal.find_child("SettingsBackAction",true,false) as Button
		var hint:=game.modal.find_child("SettingsEscapeHint",true,false) as Label
		check(is_instance_valid(back) and is_instance_valid(hint) and hint.text=="Esc also goes back" and "Escape" in back.accessibility_description,"Settings has one visible Back with explicit Escape shortcut at "+str(scale))
		if not is_instance_valid(back) or not is_instance_valid(hint):continue
		var fixed:=back.get_global_rect()
		check(game.modal.get_global_rect().encloses(fixed) and root.get_visible_rect().encloses(fixed) and fixed.position.y>=reader.get_global_rect().end.y-1 and "(selected)" in game.visible_body and "Low is the default" in game.visible_body,"Back is outside scrolling settings list, fully visible; selected/default graphics distinguished")
		reader.scroll_vertical=0;await process_frame
		check(back.get_global_rect().is_equal_approx(fixed),"Back stays pinned while reading Settings heading")
		reader.scroll_vertical=roundi(reader.get_v_scroll_bar().max_value);await process_frame
		check(back.get_global_rect().is_equal_approx(fixed),"Back stays pinned when scrolling to bottom")
		var last:Button
		for item in reader.find_children("*","Button",true,false):
			if item.text=="Toggle HUD movement help":last=item;break
		if is_instance_valid(last):last.grab_focus()
		await press_physical_key(KEY_TAB)
		check(root.gui_get_focus_owner()==back,"Physical Tab reaches the single persistent Back after settings actions")
		await press_physical_key(KEY_ENTER)
		check(game.active_dialog=="HOMICIDAL TENDENCIES","Actual Back returns to title from title Settings")
		game.show_settings();await press_physical_key(KEY_ESCAPE)
		check(game.active_dialog=="HOMICIDAL TENDENCIES","Advertised physical Escape also returns to title")
		for submenu in ["AUDIO SETTINGS","KEYBINDINGS"]:
			if submenu=="AUDIO SETTINGS":game.show_audio_settings()
			else:game.show_bindings()
			for i in range(5):await process_frame
			var sub_back:=game.modal.find_child("SettingsBackAction",true,false) as Button
			check(is_instance_valid(sub_back) and root.get_visible_rect().encloses(sub_back.get_global_rect()),submenu+" has accessible persistent Back")
			await press_physical_key(KEY_ESCAPE)
			check(game.active_dialog=="SETTINGS",submenu+" Escape returns to Settings")
	game.playing=true;game.show_settings();await press_physical_key(KEY_ESCAPE)
	check(game.active_dialog=="PAUSED" and not game.player.active,"In-game Settings Escape returns to Pause, not unexpected movement")
	check(JSON.stringify([game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record()])==prior_records,"Settings navigation alone does not change case records")
	game.settings.text_scale=prior_scale;game.playing=prior_playing
	game.show_settings()

func verify() -> void:
	var game = load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	await process_frame
	# Exercise both queued audio-reader fit requests and an immediate panel
	# replacement. Force disposal before the deferred calls run so the old
	# typed Object argument bug is deterministic in the native error log.
	game.show_audio_settings()
	var retired_reader: PanelContainer=game.modal
	var retired_id:=retired_reader.get_instance_id()
	game.show_panel("ACTIVE READER","A short active reader.",[game.action("Continue",func():pass)])
	var live_reader: PanelContainer=game.modal
	var live_action: Button=live_reader.find_children("*","Button",true,false)[0]
	retired_reader.free()
	check(not is_instance_id_valid(retired_id),"Rapid layout fixture actually retires the deferred target")
	for i in range(5):await process_frame
	check(game.modal==live_reader and game.active_dialog=="ACTIVE READER" and live_reader.size.y<360.0,"Only the current reader is sized; retired requests cannot apply their height")
	check(root.gui_get_focus_owner()==live_action,"Current reader focus survives retired layout requests")
	# Deferred High settings focus uses the same safe instance-ID boundary.
	game.show_settings("Use Low graphics")
	var retired_settings:PanelContainer=game.modal
	var retired_settings_id:=retired_settings.get_instance_id()
	game.show_panel("CURRENT READER","Focus remains in the current reader.",[game.action("Continue",func():pass)])
	var current_settings_replacement:PanelContainer=game.modal
	var current_action:Button=current_settings_replacement.find_children("*","Button",true,false)[0]
	retired_settings.free()
	check(not is_instance_id_valid(retired_settings_id),"Rapid graphics layout fixture actually retires the prior settings panel")
	for i in range(5):await process_frame
	check(game.modal==current_settings_replacement and root.gui_get_focus_owner()==current_action,"Retired graphics focus requests cannot steal current reader focus")
	game.show_main_menu()
	for i in range(3):await process_frame
	game.settings.bindings["notebook"] = KEY_N
	game.settings.bindings["interact"] = KEY_F
	game.show_about()
	check("N notebook" in game.visible_body and "F inspect" in game.visible_body,"About uses current bindings")
	game._input(escape_key())
	check(game.active_dialog == "HOMICIDAL TENDENCIES","Esc returns from About before play")
	check("Arrow keys: look around" in game.visible_body and "Tab / Enter" in game.visible_body,"Title makes keyboard-only navigation discoverable")
	check("WASD: move" in game.visible_body and "[F] Inspect" in game.visible_body and "[N] Notebook" in game.visible_body,"Title always teaches movement/look and remapped essential action keys")
	game.settings.hud_movement_help=false
	check(not game.mission_status().is_empty() and not ("WASD: move" in game.mission_status()) and not ("[F] Interact" in game.mission_status()),"Compact objective avoids repeated control help")
	game.settings.hud_movement_help=true
	check("WASD: move" in game.mission_status() and "Arrow keys: look around" in game.mission_status() and "[N] Notebook" in game.mission_status(),"Explicit full renderer HUD still teaches all current controls")
	var original_forward=game.settings.bindings["forward"]
	game.settings.bindings["forward"]=KEY_I
	check("Move: I/" in game.mission_status() and not "WASD: move" in game.mission_status(),"Remapped movement is advertised rather than falsely telling players WASD")
	game.settings.bindings["forward"]=original_forward
	# The complete repeated control legend is optional. Measure the
	# actual runtime status label, including the largest supported text size.
	var hud_previous_scale: float=game.settings.text_scale
	var hud_previous_playing: bool=game.playing
	var hud_progress_before: String=JSON.stringify([game.state.evidence,game.state.stage,game.story.record(),game.knows.record(),game.after_hours.record()])
	game.playing=true
	for text_scale in [1.0,1.5]:
		game.settings.text_scale=text_scale;game.apply_hud_text_size()
		game.close_panel();await process_frame;await process_frame;await process_frame
		var shown_height: float=game.status.size.y
		var shown_body:String=game.status.text
		check("WASD: move" in shown_body and "Arrow keys: look around" in shown_body,"Explicit full HUD teaches movement and look")
		game.show_pause()
		check(game.visible_choices.slice(0,4)==["Resume","Settings","Notebook","Main menu"],"Dismissal does not reorder existing pause actions")
		var toggle:Button
		for button in game.modal.find_children("*","Button",true,false):
			if button.text=="Toggle HUD movement help":toggle=button;break
		check(is_instance_valid(toggle),"Pause directly exposes the reversible movement help toggle")
		if is_instance_valid(toggle):
			toggle.grab_focus();toggle.pressed.emit()
			check(not game.settings.hud_movement_help and "HUD movement help: Hidden" in game.visible_body and root.gui_get_focus_owner().text=="Toggle HUD movement help","Toggle persists hidden state and holds keyboard focus in Pause")
		game.close_panel();await process_frame;await process_frame;await process_frame
		var hidden_body:String=game.status.text
		print("Actual HUD help size ",text_scale," / shown ",shown_height," / hidden ",game.status.size.y)
		check(game.status.size.y<shown_height and not "WASD: move" in hidden_body and not "Arrow keys: look around" in hidden_body,"Actual HUD shrinks when optional movement legend is hidden at "+str(text_scale))
		check(not ("[N] Notebook" in hidden_body) and not ("[F] Interact" in hidden_body) and not ("Esc Pause" in hidden_body) and hidden_body.begins_with(shown_body.get_slice("\n",0)+"\n"+shown_body.get_slice("\n",1)),"Compact HUD keeps the current mission while removing repeated control boilerplate")
		check("N notebook" in game.controls_summary() and "F inspect" in game.controls_summary(),"Guide still exposes actual remapped keys in compact mode")
		game.show_settings()
		check("HUD movement help: Hidden" in game.visible_body and "Arrow keys: look around" in game.visible_body,"Complete Settings guide retains keyboard look disclosure even while HUD help is hidden")
		game.toggle_movement_help()
		check(game.settings.hud_movement_help and "HUD movement help: Shown" in game.visible_body,"Settings restores optional movement legend")
	check(JSON.stringify([game.state.evidence,game.state.stage,game.story.record(),game.knows.record(),game.after_hours.record()])==hud_progress_before,"Changing HUD help never advances any investigation")
	var hud_previous_state=game.state
	var hud_old_tip: bool=game.first_case_tip_shown
	game.state=load("res://scripts/case_state.gd").new();game.first_case_tip_shown=false
	game.show_first_case_tip()
	check("file on the desk" in game.toast.text and "[F] Inspect" in game.toast.text and not "WASD: move" in game.toast.text,"Initial real clue tip stays concise and uses actual interact key")
	game.notify("Current task update")
	game.show_first_case_tip()
	check(game.toast.text=="Current task update","Returning to the same session never overwrites task notices with repeated startup help")
	game.state=hud_previous_state;game.first_case_tip_shown=hud_old_tip;game.notify("")
	game.settings.text_scale=hud_previous_scale;game.apply_hud_text_size();game.save_settings();game.playing=hud_previous_playing;game.show_main_menu()
	game.set_panel_listener("quinn")
	var fixed_listener=game.panel_listener
	check(is_instance_valid(fixed_listener) and fixed_listener.attention_target==game.player,"Fixed in-person listener retains silent attention independently of recorded narration")
	game.set_panel_listener("debra")
	check(game.panel_listener==null and is_instance_valid(fixed_listener) and fixed_listener.attention_target==null,"Routines retain ownership of moving Debra and prior static attention is cleared")
	var title_column: VBoxContainer = game.modal_reader_scroll(game.modal).get_child(0)
	var primary: Button = title_column.get_child(2)
	var secondary: Button = title_column.get_child(3)
	check(game.modal_scrim.color.a==1.0,"Title screen uses a neutral opaque backdrop rather than misrepresenting the checkpoint's location")
	check(primary.get_theme_stylebox("normal").bg_color == secondary.get_theme_stylebox("normal").bg_color,"Title has no permanently selected primary fill")
	check(root.gui_get_focus_owner() == primary,"Title card preserves keyboard-first choice")
	await press_physical_key(KEY_TAB)
	check(root.gui_get_focus_owner()==secondary and not primary.has_focus(),"Exactly one title action retains keyboard focus after Tab")
	check(secondary.get_theme_stylebox("focus").border_width_left>=4,"Focused menu action has a strong visible outline")
	var original_title_size:=root.content_scale_size
	root.content_scale_size=Vector2i(1920,959)
	game.show_main_menu()
	for i in range(5):await process_frame
	var title_reader: ScrollContainer=game.modal_reader_scroll(game.modal)
	var title_footer:=game.modal.find_child("TitleReaderActions",true,false) as VBoxContainer
	check(is_instance_valid(title_footer) and title_footer.get_child_count()==1 and title_footer.get_child(0).text=="How to investigate","How to investigate remains pinned outside the title scroller")
	if is_instance_valid(title_footer):
		check(root.get_visible_rect().encloses(game.modal.get_global_rect()) and root.get_visible_rect().encloses(title_footer.get_child(0).get_global_rect()),"Full title and guide action are onscreen at 1920x959")
		check(title_reader.get_global_rect().end.y<=title_footer.get_global_rect().position.y+1,"Guide action is separate from clipped scrolling content")
	root.content_scale_size=original_title_size
	game.show_main_menu()

	game.show_settings()
	check("Arrow keys: look around" in game.visible_body and "remap in Change keybindings" in game.visible_body,"Settings explain the keyboard look and where to remap it")
	var settings_button: Button
	for item in game.modal.find_children("*","Button",true,false):
		if item.text.begins_with("Text size"):settings_button=item;break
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
	var low_button: Button
	var high_button: Button
	for item in game.modal.find_children("*","Button",true,false):
		if item.text=="Use Low graphics":low_button=item
		elif item.text=="Use High graphics":high_button=item
	check(is_instance_valid(low_button) and is_instance_valid(high_button) and "Graphics: Low" in game.visible_body and not "Graphics: Auto" in game.visible_body,"Settings expose only Low and explicit optional High")
	check(game.high_pack.status=="idle" and game.high_pack.request_count==0 and root.msaa_3d==Viewport.MSAA_DISABLED,"Fresh Low never requests a High pack")
	if is_instance_valid(low_button) and is_instance_valid(high_button):
		var profile=preload("res://scripts/graphics_profile.gd")
		var original_scale:=root.scaling_3d_scale
		var baseline_energy: Dictionary={}
		for lamp: Light3D in game.office.find_children("*","Light3D",true,false):baseline_energy[lamp.get_instance_id()]=lamp.light_energy
		profile.apply_stage_profile(game.office,"full")
		var authored_lights: Dictionary=profile.measure_shadow_state(game.office)
		game.apply_graphics_setting()
		var low_lights: Dictionary=profile.measure_shadow_state(game.office)
		check(root.scaling_3d_scale==original_scale and root.positional_shadow_atlas_size==2048 and "Menus and evidence stay sharp" in game.visible_body,"Low reduces shadow budget at native scene resolution")
		check(authored_lights.omni>0 and low_lights.omni==0 and low_lights.directional==authored_lights.directional and low_lights.directional_splits<=2,"Low retains sun shadows and drops expensive repeated local shadows")
		for lamp: Light3D in game.office.find_children("*","Light3D",true,false):check(lamp.light_energy==baseline_energy[lamp.get_instance_id()],"Graphics profile must keep brightness")
		var before_case:String=JSON.stringify(game.state.evidence)
		var saved_scale: float=game.settings.text_scale
		game.settings.text_scale=1.5
		game.show_settings()
		for item in game.modal.find_children("*","Button",true,false):
			if item.text=="Use High graphics":high_button=item;break
		# A title-menu preference is explicit consent, but no scene is
		# visible/active yet. It must not fetch any scene pack until entry.
		var playing_before: bool=game.playing
		game.playing=false
		game.refresh_high_scene()
		high_button.grab_focus();high_button.pressed.emit()
		check(game.settings.high_graphics_opt_in and not game.settings.low_graphics and game.high_pack_metrics().requests==0 and root.msaa_3d==Viewport.MSAA_DISABLED and "only the current area's pack downloads" in game.visible_body.to_lower(),"High selected at title does not request any scene pack")
		check(JSON.stringify(game.state.evidence)==before_case and not game.player.active,"Graphics request never advances investigation or resumes movement")
		for i in range(4):await process_frame
		var graphics_focus:=root.gui_get_focus_owner()
		check(graphics_focus is Button and graphics_focus.text=="Use High graphics","High opt-in preserves the actual requested option after layout")
		var reader: ScrollContainer=game.modal_reader_scroll(game.modal)
		if is_instance_valid(reader) and graphics_focus is Button:
			var view: Rect2=reader.get_global_rect()
			var area: Rect2=graphics_focus.get_global_rect()
			check(area.position.y>=view.position.y-1 and area.end.y<=view.end.y+1,"Focused graphics button stays visible at 150 percent")
		for item in game.modal.find_children("*","Button",true,false):
			if item.text=="Use Low graphics":low_button=item;break
		low_button.grab_focus();low_button.pressed.emit()
		for i in range(4):await process_frame
		var low_focus:=root.gui_get_focus_owner()
		check(low_focus is Button and low_focus.text=="Use Low graphics" and game.settings.low_graphics,"Explicit Low retains focus and never retries the pack")
		check(game.high_pack_metrics().requests==0 and game.high_pack_metrics().decodes==0,"Low selection does not fetch or decode an optional asset")
		game.playing=playing_before
		game.settings.text_scale=saved_scale
		game.show_settings("Use Low graphics")
		# A new indoor finale without a directional light keeps its single key
		# shadow and never unintentionally enables dormant fill shadows.
		var stage:=Node3D.new()
		root.add_child(stage)
		var key:=OmniLight3D.new();key.shadow_enabled=true;stage.add_child(key)
		var fill:=OmniLight3D.new();fill.shadow_enabled=false;stage.add_child(fill)
		profile.apply_stage(stage,true)
		check(key.shadow_enabled and not fill.shadow_enabled,"Single-source scenic shadows are preserved in Low")
		profile.apply_stage(stage,false)
		check(key.shadow_enabled and not fill.shadow_enabled,"Restore exact authored shadow states, including disabled")
		stage.free()

	var scrim: ColorRect = game.modal_scrim
	game.show_audio_settings()
	check(game.modal_scrim == scrim,"Menu-to-menu transitions reuse one backdrop")
	var audio_column: VBoxContainer = game.modal_reader_scroll(game.modal).get_child(0)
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
	check(game.keyboard_look_keys() in game.mission_status() and not ("Arrow keys: look around" in game.mission_status()),"Normal renderer HUD advertises remapped bindings, not default arrows")
	game.show_settings()
	check(game.keyboard_look_keys() in game.visible_body,"Settings also reflect the remapped look keys")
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
	check(game.browser_family("AppleWebKit/537.36 Chrome/136.0.0.0 Safari/537.36")=="chromium","Chromium family identified for adaptive shadows")
	check(game.browser_family("Gecko/20100101 Firefox/144.0")=="gecko","Desktop Firefox identified for adaptive shadows")
	check(game.browser_family("AppleWebKit/605.1.15 CriOS/136.0 Mobile/15E148 Safari/604.1")=="unknown","CriOS UA alone doesn't prove a Chromium renderer")
	check(game.browser_family("")=="unknown","Unknown engine is not opted into MSAA")
	for family in ["native","chromium","gecko","webkit","unknown"]:
		check(game.graphics_msaa(true,family)==Viewport.MSAA_DISABLED,"Low never enables multisampling: "+family)
		var auto_msaa:=Viewport.MSAA_4X if family=="native" else Viewport.MSAA_DISABLED
		check(game.graphics_msaa(false,family)==auto_msaa,"Auto preserves renderer safety: "+family)
	# Exercise the exact application path with simulated browser-family
	# classification: WebKit must retain its stable startup rendering.
	preload("res://scripts/graphics_profile.gd").apply_stage_profile(game.office,"full")
	root.positional_shadow_atlas_size=4096
	game.browser_engine_family="webkit"
	game.apply_graphics_setting()
	check(root.msaa_3d==Viewport.MSAA_DISABLED,"WebKit Low applies zero MSAA")
	game.settings.request_high_graphics(false);game.apply_graphics_setting()
	check(root.msaa_3d==Viewport.MSAA_DISABLED and is_equal_approx(root.scaling_3d_scale,1.0) and root.positional_shadow_atlas_size==4096 and preload("res://scripts/graphics_profile.gd").measure_shadow_state(game.office).omni==2,"WebKit Low retains original framebuffer, resolution, MSAA and shadows to avoid context loss")
	check("stable browser renderer" in game.graphics_setting_summary() and not game.supports_high_detail(),"WebKit explains stable Low and refuses unqualified High assets")
	var independent_evidence_viewport := SubViewport.new()
	root.add_child(independent_evidence_viewport)
	var independent_atlas:=independent_evidence_viewport.positional_shadow_atlas_size
	game.apply_graphics_setting()
	check(is_equal_approx(independent_evidence_viewport.scaling_3d_scale,1.0) and independent_evidence_viewport.positional_shadow_atlas_size==independent_atlas,"Low never changes the independent 3D evidence reader")
	independent_evidence_viewport.free()
	game.settings.request_high_graphics(false);game.apply_graphics_setting()
	check(root.msaa_3d==Viewport.MSAA_DISABLED and is_equal_approx(root.scaling_3d_scale,1.0),"WebKit compatibility remains at zero MSAA")
	await verify_high_refusal_and_toast(game)
	await verify_settings_back(game)
	game.browser_engine_family="native";game.apply_graphics_setting()
	# Fresh unknown/software renderers never allocate the expensive Auto
	# shadow profile. Hardware names permit only a real frame-time probe.
	var Profile=preload("res://scripts/graphics_profile.gd")
	check(Profile.renderer_capability("ANGLE (Google SwiftShader)")== "software" and Profile.renderer_capability("Mesa llvmpipe")== "software","Software renderers identified conservatively")
	check(Profile.renderer_capability("ANGLE (NVIDIA GeForce)")== "hardware" and Profile.renderer_capability("WebGL")== "unknown","Masked renderer is not assumed high quality")
	var budget=Profile.AutoBudget.new()
	budget.capability="hardware"
	check(budget.profile(false)=="low","Hardware Auto starts at safe Low")
	for i in range(300):budget.observe(80.0,true,false)
	check(budget.profile(false)=="low" and not budget.qualified,"Slow stable renderer never upgrades")
	for i in range(200):budget.observe(16.0,false,false)
	check(budget.profile(false)=="low","Paused and unfocused frames cannot qualify")
	for i in range(200):budget.observe(16.0,true,false)
	check(budget.profile(false)=="full" and budget.qualified,"Responsive real hardware gameplay can use authored shadows")
	for i in range(3):budget.observe(125.0,true,false)
	check(budget.profile(false)=="low" and budget.locked,"Three severe frames immediately lock Auto safely to Low")
	budget.request_changed()
	for i in range(300):budget.observe(12.0,true,false)
	check(budget.profile(false)=="low" and budget.locked,"Explicit toggle cannot clear session fallback; no repeated expensive retry")
	budget.capability="software";check(budget.profile(true)=="software" and budget.profile(false)=="software","Software Auto and Low keep safe renderer profile without changing requested setting")
	budget.capability="unknown";check(budget.profile(false)=="safe","Unknown capability receives one-split safe profile")
	var browser_test_viewport:=SubViewport.new()
	root.add_child(browser_test_viewport)
	browser_test_viewport.positional_shadow_atlas_size=4096
	Profile.apply_browser_viewport(browser_test_viewport,"software")
	var fixed_atlas:=browser_test_viewport.positional_shadow_atlas_size
	Profile.apply_browser_viewport(browser_test_viewport,"hardware")
	check(fixed_atlas==1024 and browser_test_viewport.positional_shadow_atlas_size==fixed_atlas,"Browser shadow atlas chosen once; toggling cannot reallocate it")
	browser_test_viewport.free()
	Profile.apply_stage_profile(game.office,"full")
	var baseline_shadow_state:Dictionary=Profile.measure_shadow_state(game.office)
	Profile.apply_stage_profile(game.office,"software")
	var software_lights:Dictionary=Profile.measure_shadow_state(game.office)
	check(software_lights.directional==0 and software_lights.omni==0 and software_lights.spot==0,"Software profile omits shadow passes, not geometry or lighting")
	Profile.apply_stage_profile(game.office,"safe")
	check(Profile.measure_shadow_state(game.office).directional_splits==1,"Unknown capability retains one directional shadow split")
	Profile.apply_stage_profile(game.office,"full")
	check(Profile.measure_shadow_state(game.office)==baseline_shadow_state,"Full quality restores exactly the authored shadows")

	game.apply_graphics_setting()
	check(not game.webkit_compatibility_mode and root.msaa_3d==Viewport.MSAA_DISABLED,"Native default Low retains safe MSAA and never enables the WebKit workaround")
	game.webkit_compatibility_mode=true
	game.playing=true
	game.close_panel()
	check(game.player.active and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"WebKit panel closure resumes keyboard movement without a pointer-lock attempt")
	check(game.keyboard_look_hint() in game.mission_status() and "click game for mouse" in game.mission_status(),"WebKit HUD retains keyboard look and click-to-capture help")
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
	var initial_finale:RefCounted=game.finale
	var initial_finale_flow:RefCounted=game.finale_flow
	var initial_playing:bool=game.playing
	game.finale=preload("res://scripts/finale_state.gd").new()
	game.finale_flow=preload("res://scripts/finale_flow.gd").new(game,game.finale)
	game.state = preload("res://scripts/case_state.gd").new()
	game.wetland = preload("res://scripts/wetland_state.gd").new()
	game.forensics = preload("res://scripts/forensic_state.gd").new()
	game.story = preload("res://scripts/story_state.gd").new()
	game.story_flow = preload("res://scripts/story_flow.gd").new(game,game.story)
	game.show_notebook()
	check(not ("Review recorded documents" in game.visible_choices),"No review action before original evidence is collected")
	check("Compare dispatch and intake / MISSING (0 of 2 records)" in game.visible_body and "Compare analysis and transport / MISSING (0 of 2 records)" in game.visible_body and "Compare access, duty and witness / MISSING (0 of 3 records)" in game.visible_body,"Fresh case comparison readiness identifies only missing counts")
	check(not game.state.advance("deduce_transfer"),"Displaying missing readiness cannot allow a premature finding")
	var fresh_notebook_text:String=game.visible_body+" "+str(game.visible_choices)
	for spoiler in ["Voss","clerical error","authorized rerouting","Mile Nine","The Second Signature","The Last Ledger","Case index"]:
		check(not spoiler in fresh_notebook_text,"Fresh notebook does not disclose "+spoiler)
	game.state.collect("file")
	game.show_notebook()
	check(not "Voss" in str(game.visible_choices) and not "clerical error" in str(game.visible_choices),"One recorded file cannot reveal a suspect or conclusion action")
	# A genuine old save format still uses the same read-only notebook policy.
	var live_case:RefCounted=game.state
	var legacy_path:="user://notebook-legacy-v1.json"
	var legacy_file:=FileAccess.open(legacy_path,FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({"version":1,"stage":1,"suspicion":0}));legacy_file.close()
	var original_legacy_bytes:=FileAccess.get_file_as_bytes(legacy_path)
	game.state=preload("res://scripts/case_state.gd").new()
	check(game.state.load_from(legacy_path),"Load the previous v1 checkpoint format")
	game.show_notebook()
	check(game.active_dialog=="CASE NOTEBOOK" and not "Voss" in str(game.visible_choices) and not "clerical error" in str(game.visible_choices),"Legacy one-record checkpoint remains spoiler-free")
	check(FileAccess.get_file_as_bytes(legacy_path)==original_legacy_bytes,"Notebook navigation does not rewrite legacy save bytes")
	legacy_file=FileAccess.open(legacy_path,FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({"version":1,"stage":5,"suspicion":0}));legacy_file.close()
	var completed_legacy_bytes:=FileAccess.get_file_as_bytes(legacy_path)
	game.state=preload("res://scripts/case_state.gd").new()
	check(game.state.load_from(legacy_path) and game.state.stage==5,"Load an old completed case checkpoint")
	game.show_notebook()
	check(game.active_dialog=="MILE NINE / NOTEBOOK","Old filed checkpoint selects next chapter without resetting the completed case")
	choose(game,"Case index");choose(game,"The Missing Sample")
	check(game.active_dialog=="CASE NOTEBOOK" and "CASE CLOSED" in game.visible_body,"Old completed case remains reachable from the case index")
	check(FileAccess.get_file_as_bytes(legacy_path)==completed_legacy_bytes,"Review does not migrate or overwrite old completed checkpoint bytes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_path))
	game.state=live_case
	game.state.collect("debra")
	game.show_notebook()
	for i in range(5): await process_frame
	var notebook_reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	var notebook_column: VBoxContainer = notebook_reader.get_child(0)
	var notebook_body: VBoxContainer = notebook_column.get_child(1)
	var notebook_footer_node:=game.modal.find_child("NotebookReaderActions",true,false) as HBoxContainer
	check(is_instance_valid(notebook_footer_node) and notebook_footer_node.get_child_count()==1 and notebook_footer_node.get_child(0).text=="Close notebook","Fresh notebook keeps its Close button visible without revealing future chapters")
	if is_instance_valid(notebook_footer_node):
		check(notebook_footer_node.get_global_rect().end.y<=game.modal.get_global_rect().end.y+1.0 and notebook_reader.get_global_rect().end.y<=notebook_footer_node.get_global_rect().position.y+1.0,"Notebook footer fits outside the scroll reader at enlarged text")
	check(notebook_body.get_child_count() == 4,"Notebook groups status, evidence, comparison readiness and interpretations without repeated inline navigation text")
	var notebook_status:=game.modal.find_child("NotebookReaderStatus",true,false) as Label
	check(is_instance_valid(notebook_status) and "Home" in notebook_status.text and "End" in notebook_status.text and "Tab" in notebook_status.text,"Reader hints remain visible independently of scroll position")
	if is_instance_valid(notebook_status):
		check("Compare dispatch and intake" in notebook_status.text,"Offscreen initial action has a visible, accurate keyboard focus readout")
		check(game.modal.get_global_rect().encloses(notebook_status.get_global_rect()),"Notebook keyboard hints and focused action fit at 150%")
	check(notebook_reader.get_v_scroll_bar().get_minimum_size().x>=16,"Notebook uses a readable wide scrollbar")
	check(notebook_column.get_child(2).get_theme_stylebox("focus").border_width_left>=4,"Notebook actions have conspicuous focused borders")
	await press_physical_key(KEY_END)
	if is_instance_valid(notebook_status):check("Compare dispatch and intake" in notebook_status.text,"Focused action and navigation hints remain visible at End")
	await press_physical_key(KEY_HOME)
	check("CHAIN OF CUSTODY" in game.visible_body and "DEBRA / ATTRIBUTED STATEMENT" in game.visible_body,"Collected sources are clearly attributed")
	check(not ("INTAKE RECEIPT" in game.visible_body) and not ("Same seal and time" in game.visible_body),"Unrecorded sources and comparisons remain undisclosed")
	check("Compare dispatch and intake / MISSING (1 of 2 records)" in game.visible_body,"One collected dispatch record reports partial readiness")
	check(game.visible_choices.slice(0,3) == ["Compare dispatch and intake","Compare analysis and transport","Compare access, duty and witness"],"Notebook action order is unchanged")
	check(root.gui_get_focus_owner() == notebook_column.get_child(2),"First notebook action remains keyboard accessible")
	check(notebook_column.size.x <= notebook_reader.size.x+1.0 and notebook_reader.scroll_vertical==0,"Structured notebook opens at the heading and fits at 150 percent text")
	await press_physical_key(KEY_TAB)
	check(root.gui_get_focus_owner()==notebook_column.get_child(3) and "Compare analysis and transport" in notebook_status.text,"Keyboard Tab updates the persistent focus readout to the actual next action")
	check(not notebook_column.get_child(2).has_focus(),"No stale notebook selection is visually highlighted")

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
	check(not "Hypothesis: clerical error and authorized rerouting" in game.visible_choices,"One comparison cannot reveal the final hypothesis")
	# Simulate the successful comparison presentation without writing the
	# transient in-memory fixture. The actual new comparison callback uses
	# this same focus-results option.
	game.show_case_notebook(true)
	for i in range(5):await process_frame
	var result_reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	check(result_reader.scroll_vertical>0,"Newly recorded interpretation scrolls into view rather than returning to the heading")
	var interpretation_card:PanelContainer
	for card in result_reader.find_children("*","PanelContainer",true,false):
		if card.get_meta("notebook_section","")=="CONTRADICTIONS / INTERPRETATIONS":interpretation_card=card;break
	check(is_instance_valid(interpretation_card) and interpretation_card.get_global_rect().position.y<result_reader.get_global_rect().end.y and interpretation_card.get_global_rect().end.y>result_reader.get_global_rect().position.y,"Recorded interpretation is actually visible inside its reader")
	game._input(input_key(KEY_HOME))
	check(result_reader.scroll_vertical==0,"Home still scrolls back to the notebook heading")

	game.state.collect("access")
	game.show_case_notebook()
	check("File allegation: Voss deliberately diverted the sample" in game.visible_choices and not "Hypothesis: clerical error and authorized rerouting" in game.visible_choices,"The named allegation appears only once the relevant access entry exists, independent of the supported conclusion")
	check(game.state.advance("deduce_voss"),"Original recoverable allegation remains available")
	game.show_case_notebook()
	check(not "File allegation: Voss deliberately diverted the sample" in game.visible_choices and game.state.trust==0,"Already filed allegations cannot be repeatedly offered")
	for id in ["lab","transfer","duty","doakes"]:game.state.collect(id)
	check(game.state.compare("custody") and game.state.compare("access") and game.state.can_correct(),"Retain the actual comparison-based correction route")
	game.show_case_notebook()
	check("Hypothesis: clerical error and authorized rerouting" in game.visible_choices,"Supported comparisons and witness unlock the original finding")
	check(game.state.advance("correct_accusation") and game.state.advance("deduce_transfer") and game.state.advance("report"),"Both supported finding and correction still complete the original case")
	game.show_notebook()
	check(game.active_dialog=="MILE NINE / NOTEBOOK" and "Case index" in game.visible_choices,"Filed legacy case opens the next active field notebook with direct archive access")
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / MISSING (0 of 2 records)" in game.visible_body,"Fresh field notebook shows missing readiness")
	game.wetland.collect("field_lead")
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / MISSING (0 of 2 records)" in game.visible_body,"Unrelated field record cannot falsely increase prerequisite count")
	check("FIELD ORIGIN SUPPLEMENT" in game.visible_body and not ("SURVEY RETRIEVAL LOG" in game.visible_body),"Field notebook shows only recorded source titles")
	check(game.visible_choices.slice(0,2)==["Compare cooler tag and survey log","Review recorded documents"] and game.visible_choices.slice(-2)==["Case index","Close notebook"],"Field review and index are available, but neither specific finding is offered before examining the actual cooler")
	check(not "Finding: unrelated survey container" in game.visible_choices and not "Claim: missing evidence package (seal Q442) was dumped here" in game.visible_choices,"Field-origin report alone cannot reveal either detailed hypothesis")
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
	check("Claim: missing evidence package (seal Q442) was dumped here" in game.visible_choices and not "Finding: unrelated survey container" in game.visible_choices,"The observed cooler allows the recoverable mistake but not the supported finding")
	game.wetland.collect("survey_log")
	var field_readiness_snapshot: String = JSON.stringify(game.wetland.record())
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / READY (2 of 2 records)" in game.visible_body and not ("RECORDED COMPARISON" in game.visible_body),"Complete field prerequisites are ready without showing unrecorded interpretation")
	check(JSON.stringify(game.wetland.record())==field_readiness_snapshot and not game.wetland.conclude(),"Displaying field readiness does not mark a comparison or finding")
	game.wetland.compare()
	game.show_wetland_notebook()
	check("Compare cooler tag and survey log / RECORDED (2 of 2 records)" in game.visible_body and "Finding: unrelated survey container" in game.visible_choices,"Explicit field comparison reveals the supported finding")
	check(game.wetland.conclude(),"Original field finding remains available")
	game.wetland.completed=true
	game.show_notebook()
	check(game.active_dialog=="THE SECOND SIGNATURE / NOTEBOOK","Active Chapter 3 opens directly after the field report")
	check("Compare signature, timings and accounts / MISSING (0 of 4 records)" in game.visible_body and not "Quinn" in game.visible_body and not "omitted name" in game.visible_body,"Unstarted callback notebook shows neutral readiness without narrative spoilers")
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
	# Old cases are reached directly and the original document index returns
	# to its own notebook, even while a later chapter is active.
	game.location="apartment";game.playing=true
	game.show_notebook()
	check(game.active_dialog=="THE SECOND SIGNATURE / NOTEBOOK","Apartment J defaults to the current story, not the closed original case")
	for i in range(4):await process_frame
	var story_reader:ScrollContainer=game.modal_reader_scroll(game.modal)
	var story_footer:=game.modal.find_child("NotebookReaderActions",true,false) as HBoxContainer
	check(is_instance_valid(story_footer) and story_footer.get_child_count()==2 and story_footer.get_child(0).text=="Case index" and story_footer.get_child(1).text=="Close notebook","Two visible footer actions expose history and close")
	if is_instance_valid(story_footer):
		check(story_footer.get_global_rect().end.y<=game.modal.get_global_rect().end.y+1.0 and story_reader.get_global_rect().end.y<=story_footer.get_global_rect().position.y+1.0,"150 percent story navigation does not overflow or hide below documents")
	var all_before: String=JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.wetland.record(),game.story.record(),game.finale.record()])
	var paths:=["case.json","wetland.json","story.json","finale.json","controls.cfg"]
	var durable_before:Dictionary={}
	for path in paths:
		var fpath:String="user://"+path
		durable_before[fpath]=FileAccess.get_file_as_bytes(fpath) if FileAccess.file_exists(fpath) else PackedByteArray()
	for i in range(game.visible_choices.find("Case index")):await press_physical_key(KEY_TAB)
	check(root.gui_get_focus_owner() is Button and root.gui_get_focus_owner().text=="Case index","Case index is physically keyboard reachable, not a hidden mouse-only action")
	await press_physical_key(KEY_ENTER)
	check(game.active_dialog=="CASE INDEX" and game.visible_choices==["The Second Signature","The Missing Sample","Mile Nine","Back to notebook"],"Index names only reached cases with the active chapter first")
	choose(game,"The Missing Sample")
	check(game.active_dialog=="CASE NOTEBOOK" and "CASE CLOSED" in game.visible_body,"Old case remains openable without changing active chapter")
	choose(game,"Review recorded documents");choose(game,"Review CHAIN OF CUSTODY")
	choose(game,"Back to recorded documents");choose(game,"Return to notebook")
	check(game.active_dialog=="CASE NOTEBOOK","Archive document returns to its own notebook, not current story")
	choose(game,"Case index");choose(game,"Mile Nine")
	check(game.active_dialog=="MILE NINE / NOTEBOOK" and "FOLLOW-UP FILED" in game.visible_body,"Earlier field records remain independently reachable")
	await press_physical_key(game.settings.bindings.notebook)
	check(game.active_dialog.is_empty() and game.player.active,"Remapped notebook key closes the open reader immediately")
	await press_physical_key(game.settings.bindings.notebook)
	check(game.active_dialog=="THE SECOND SIGNATURE / NOTEBOOK","Reopen by keyboard returns to the active story rather than the last archive")
	check(JSON.stringify([game.state.stage,game.state.evidence,game.state.comparisons,game.wetland.record(),game.story.record(),game.finale.record()])==all_before,"Browsing notebooks changes no case record")
	for path in durable_before:
		check(durable_before[path]==(FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()),"Notebook navigation leaves saved bytes unchanged: "+path)
	# Completing chapter three and beginning a new finale unlock its blank
	# notebook; earlier history remains available without revealing its names/facts prematurely.
	check(game.story.review(true) and game.story.prepare("witnessed") and game.story.advance() and game.story.advance() and game.story.decide("record") and game.story.react("batista") and game.story.react("rita") and game.story.finish(),"Valid finished story fixture")
	check(game.finale.start(true),"Begin the valid finale fixture")
	game.show_notebook()
	check(game.active_dialog=="THE LAST LEDGER / NOTEBOOK" and not "Mercer" in game.visible_body,"Begun finale takes priority without exposing unearned suspect")
	choose(game,"Case index")
	check(game.visible_choices==["The Last Ledger","The Missing Sample","Mile Nine","The Second Signature","Back to notebook"],"All and only reached cases appear in the late index")
	choose(game,"Back to notebook")
	check(game.active_dialog=="THE LAST LEDGER / NOTEBOOK","Back returns to the originating finale notebook")
	# Long earned title (chapter three finished, finale underway) must preserve
	# its actual checkpoint text and keyboard order at the reported wide size.
	var completed_title_progress:=JSON.stringify([game.state.stage,game.wetland.record(),game.story.record(),game.finale.record()])
	var title_size_before:=root.content_scale_size
	root.content_scale_size=Vector2i(1920,959)
	game.show_main_menu()
	for i in range(4):await process_frame
	var late_title_footer:=game.modal.find_child("TitleReaderActions",true,false) as VBoxContainer
	check("CHAPTER THREE COMPLETE" in game.visible_body and "The Last Ledger: in progress" in game.visible_body and game.modal_scrim.color.a==1.0,"Neutral title retains honest later-checkpoint context")
	check(is_instance_valid(late_title_footer) and root.get_visible_rect().encloses(late_title_footer.get_global_rect()),"Long title guide stays fully visible at 150% and 1920x959")
	check(JSON.stringify([game.state.stage,game.wetland.record(),game.story.record(),game.finale.record()])==completed_title_progress,"Title presentation never changes active or earned case progress")
	root.content_scale_size=title_size_before
	game.location="metro"
	game.playing=initial_playing
	game.finale=initial_finale
	game.finale_flow=initial_finale_flow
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
	await verify_v17_reader(game)
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	print("UI polish checks: ",failures," failures")
	quit(1 if failures else 0)
