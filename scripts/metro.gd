extends Node3D
const Lines = preload("res://scripts/voice_lines.gd")
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const ComparisonProgress = preload("res://scripts/comparison_progress.gd")
const HintGuidance = preload("res://scripts/hint_guidance.gd")
var office: Node3D
var location := "metro"
var cast_review: Node3D
var state = preload("res://scripts/case_state.gd").new()
var settings = preload("res://scripts/game_settings.gd").new()
var player: CharacterBody3D
var canvas: CanvasLayer
var modal: PanelContainer
var modal_scrim: ColorRect
var prompt: Label
var status: Label
var toast: Label
var crosshair: Label
var pending_binding := ""
var bindings_page := 0
var webkit_compatibility_mode := false
var browser_engine_family := "native"
var browser_startup_msaa := -1
var browser_project_msaa := -1
var playing := false
var stalled := 0.0
var search_distance := 0.0
var failed_interactions := 0
var hint_tier := 0
var hint_progress_key := ""
var document_id := "file"
var document_review_source := ""
var page := 0
var browser_elapsed := 0.0
var active_dialog := ""
var modal_speech_skip_reserved := false
var visible_choices: Array=[]
var visible_body := ""
var toast_seconds := 0.0
var save_warning := ""
var reset_save_failures: Array[String]=[]
var checkpoint_read_failures: Array[String]=[]
var social=preload("res://scripts/social_state.gd").new()
var observer: Node
var detection_panel: PanelContainer
var detection_text: Label
var detection_detail: Label
var detection_bar: ProgressBar
var social_save_elapsed := 0.0
var social_warning := ""
var question_announced := false
var transitioning := false
var wetland=preload("res://scripts/wetland_state.gd").new()
var browser_canvas: JavaScriptObject
var story=preload("res://scripts/story_state.gd").new()
var story_flow: RefCounted
var finale=preload("res://scripts/finale_state.gd").new()
var finale_flow: RefCounted
var finale_mode := false
var finale_review_from_title := false
var finale_stage: Node3D
var finale_scene_kind := ""
var finale_saved_controls: Dictionary={}
var routines: Node
var relationships=preload("res://scripts/relationship_state.gd").new()
var reactions: RefCounted
var harry: Node3D
var offer_elapsed := 0.0
var forensics=preload("res://scripts/forensic_state.gd").new()
var calibration=preload("res://scripts/calibration_state.gd").new()
var calibration_flow:RefCounted
var calibration_context:=false
var calibration_read_warning:=""
var calibration_save_warning:=""
var calibration_dirty:=false
var forensic_screen: Control
var forensic_context:=false
var forensic_hint_anchor:=Vector3.ZERO
var forensic_warning:=""
var audio: Node
var voice_subtitle: Label
# Safari/WebKit can reject automatic pointer lock after a panel callback;
# its WebGL multisample resolve also reports same-image blits. Do not
# change the existing native or Chromium render and input behavior.
static func uses_webkit_compatibility(user_agent:String) -> bool:
	var ua:=user_agent.to_lower()
	if not "applewebkit/" in ua:return false
	for chromium_token in ["chrome/","chromium/","crios/","edg/","opr/"]:
		if chromium_token in ua:return false
	return true

# Identify only engine families, not a device fingerprint. CriOS isn't
# proof of Chromium rendering, so it does not opt into the MSAA restore.
static func browser_family(user_agent:String) -> String:
	var ua:=user_agent.to_lower()
	if uses_webkit_compatibility(ua):return "webkit"
	if "crios/" in ua:return "unknown"
	for token in ["chrome/","chromium/","edg/","opr/"]:
		if token in ua:return "chromium"
	if "gecko/" in ua and "firefox/" in ua:return "gecko"
	return "unknown"

func configure_browser_compatibility() -> void:
	if not OS.has_feature("web"):return
	# The project feature override starts Web at 0x before any scene or
	# multisample buffer exists. Only restore 4x for known desktop engines.
	browser_startup_msaa=int(get_viewport().msaa_3d)
	browser_project_msaa=int(ProjectSettings.get_setting_with_override("rendering/anti_aliasing/quality/msaa_3d"))
	var ua=JavaScriptBridge.eval("navigator.userAgent")
	browser_engine_family=browser_family(ua) if ua is String else "unknown"
	webkit_compatibility_mode=browser_engine_family=="webkit"
	if browser_engine_family in ["chromium","gecko"]:
		get_viewport().msaa_3d=Viewport.MSAA_4X
	else:
		get_viewport().msaa_3d=Viewport.MSAA_DISABLED

func _ready() -> void:
	configure_browser_compatibility()
	audio = preload("res://scripts/audio_director.gd").new(); add_child(audio); audio.initialize(self,settings); audio.set_room(location)
	office = preload("res://scripts/office.gd").new()
	office.name="Office"
	add_child(office)
	player = preload("res://scripts/player.gd").new()
	player.settings = settings
	add_child(player)
	player.position = Vector3(-8.5,0.1,5.5)
	player.pitch = -0.32
	canvas = CanvasLayer.new()
	add_child(canvas)
	# Shared contrast treatment keeps HUD readable against bright windows and dark rooms.
	status = label_at(Vector2(28,24),Vector2(650,72),18)
	status.add_theme_stylebox_override("normal",hud_backing())
	prompt = label_at(Vector2(430,700),Vector2(580,70),24)
	prompt.add_theme_stylebox_override("normal",hud_backing())
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.hide()
	crosshair = label_at(Vector2(710,440),Vector2(20,20),18)
	crosshair.text = "+"
	toast = label_at(Vector2(28,800),Vector2(1050,70),20)
	toast.add_theme_stylebox_override("normal",hud_backing())
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.hide()
	voice_subtitle = label_at(Vector2(135,811),Vector2(1170,78),24)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(.025,.063,.07,.91)
	backing.set_corner_radius_all(6)
	backing.content_margin_left = 12
	backing.content_margin_right = 12
	voice_subtitle.add_theme_stylebox_override("normal",backing)
	voice_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	voice_subtitle.z_index = 4
	voice_subtitle.hide()
	voice_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if load_checkpoint_records():
		reconcile_forensic_consequences()
		story_flow.stage_meeting()
	setup_routines()
	setup_detection()
	apply_hud_text_size()
	setup_observer()
	apply_profiling_flags()
	show_main_menu()
func apply_profiling_flags() -> void:
	# Explicit launch arguments for local diagnostic exports; no mission mutation.
	var args := OS.get_cmdline_user_args()
	for light in office.find_children("*","Light3D",true,false):
		if "--diagnostic-no-shadows" in args:light.shadow_enabled=false
		if "--diagnostic-no-lights" in args:light.visible=false
	for animation in office.find_children("*","AnimationPlayer",true,false):
		if "--diagnostic-no-animation" in args:animation.pause()
	if "--diagnostic-no-animation" in args:
		for actor in office.find_children("*","Node3D",true,false):
			if actor.get_script()==preload("res://scripts/cast.gd"):actor.set_process(false)
	if "--diagnostic-no-cast" in args:
		for actor in get_tree().get_nodes_in_group("miami_metro_cast"):actor.visible=false
func label_at(pos: Vector2, size: Vector2, font_size: int) -> Label:
	var node := Label.new()
	node.position = pos
	node.size = size
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",Color("f4f2e6"))
	node.add_theme_color_override("font_shadow_color",Color.BLACK)
	node.add_theme_constant_override("shadow_offset_x",2)
	node.add_theme_constant_override("shadow_offset_y",2)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(node)
	return node
func hud_backing() -> StyleBoxFlat:
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(.025,.063,.07,.82)
	backing.border_color = Color(.56,.53,.38,.65)
	backing.set_border_width_all(1)
	backing.set_corner_radius_all(6)
	backing.content_margin_left = 12
	backing.content_margin_right = 12
	backing.content_margin_top = 8
	backing.content_margin_bottom = 8
	return backing
func apply_hud_text_size() -> void:
	# Keep the reticle stable; the readable HUD scales with the menus.
	for entry in [[status,18],[prompt,24],[toast,20],[voice_subtitle,24],[detection_text,20],[detection_detail,16]]:
		var label: Label = entry[0]
		label.add_theme_font_size_override("font_size", roundi(int(entry[1]) * settings.text_scale))
	layout_hud_label(status,870,260)
	layout_hud_label(prompt,800,200)
	position_toast()
	voice_subtitle.size = Vector2(1170,112)
	voice_subtitle.position.y = 780
	position_hud_overlays()
func layout_hud_label(label: Label, max_width: float, min_width: float) -> void:
	# Fit the contrast panel to text, rather than masking unused areas of the scene.
	# Only reflow on text or scale changes, not on every rendered frame.
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var lines := label.text.split("\n")
	var widest := 0.0
	for line in lines:
		widest = maxf(widest,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var style := label.get_theme_stylebox("normal")
	var horizontal_padding := style.get_minimum_size().x
	var width := clampf(ceilf(widest+horizontal_padding)+4,min_width,max_width)
	# Disabling wrap when every authored line fits avoids a stale minimum height
	# computed at the previous (often much narrower) label width.
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if widest+horizontal_padding+2 <= width else TextServer.AUTOWRAP_WORD_SMART
	label.size.x = width
	label.size.y = 0
	# A wrapped label can invalidate its minimum size deferred after a width
	# change. Reapply the shrink after that notification, only for this text.
	finish_hud_layout.call_deferred(label,label.text,font_size,width)
func finish_hud_layout(label: Label, text: String, font_size: int, width: float) -> void:
	if not is_instance_valid(label) or label.text!=text or label.get_theme_font_size("font_size")!=font_size: return
	label.size = Vector2(width,0)
	position_hud_overlays()
func position_toast() -> void:
	layout_hud_label(toast,1050,260)
	position_hud_overlays()
func position_hud_overlays() -> void:
	# Bottom overlays share the same layout budget. Reserve actual rendered
	# heights (including enlarged or wrapped text), not fixed assumed rows.
	var gap := 12.0
	var prompt_bottom := 766.0
	if voice_subtitle.visible:
		toast.position.y = status.position.y+status.size.y+gap
		prompt_bottom = minf(prompt_bottom,voice_subtitle.position.y-gap)
	else:
		toast.position.y = 864-toast.size.y
		if toast.visible: prompt_bottom = minf(prompt_bottom,toast.position.y-gap)
	prompt.position = Vector2((1440-prompt.size.x)*.5,prompt_bottom-prompt.size.y)

func modal_action_style(fill: Color, edge: Color, focus_ring := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(3 if focus_ring else 1)
	box.set_corner_radius_all(5)
	box.draw_center = not focus_ring
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

func setup_routines() -> void:
	if location!="metro":return
	routines=preload("res://scripts/metro_routines.gd").new();add_child(routines)
	routines.ambient_line.connect(audio.exchange)
	routines.initialize(office,player)
func conversation_panel(id: String, title: String, body: String, choices: Array) -> void:
	# A new physical task supersedes the optional lab hint.
	if forensic_context:hint_tier=0
	forensic_context=false
	if is_instance_valid(routines):routines.face_speaker(id)
	var extended=choices.duplicate()
	if id in ["batista","debra","masuka","doakes"] and state.stage==5 and not forensics.findings.is_empty():extended.append(action("Discuss the R3 laboratory addendum",forensic_conversation.bind(id)))
	if id in relationships.IDS:extended.append(action("Talk about how work is going",reactions.discuss.bind(id)))
	show_panel(title,body+reactions.summary(id),extended)
func action(label: String, fn: Callable) -> Dictionary:
	return {"label":label,"call":fn}
func notebook_row(text: String, source: String = "") -> Dictionary:
	return {"source":source,"text":text}
func notebook_section(title: String, rows: Array) -> Dictionary:
	return {"title":title,"rows":rows}
func notebook_label(text: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size",roundi(font_size*settings.text_scale))
	label.add_theme_color_override("font_color",ink)
	label.add_theme_constant_override("line_spacing",3)
	return label
func notebook_content(sections: Array) -> VBoxContainer:
	# Sections and their labels stay in one reader so keyboard action order,
	# focus treatment and document scrolling are identical to ordinary panels.
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",12)
	content.add_child(notebook_label("HOME: notes / END: review actions",14,Color("5e665b")))
	for section in sections:
		var card := PanelContainer.new()
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("f3eddc")
		paper.border_color = Color("b5a67e")
		paper.border_width_left = 3
		paper.border_width_bottom = 1
		paper.set_corner_radius_all(4)
		paper.content_margin_left = 14
		paper.content_margin_right = 14
		paper.content_margin_top = 10
		paper.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel",paper)
		content.add_child(card)
		var entries := VBoxContainer.new()
		entries.add_theme_constant_override("separation",7)
		card.add_child(entries)
		var header := notebook_label(section.title,16,Color("4d5c53"))
		var underline := StyleBoxFlat.new()
		underline.bg_color = Color.TRANSPARENT
		underline.border_color = Color("c7bfaa")
		underline.border_width_bottom = 1
		underline.content_margin_bottom = 6
		header.add_theme_stylebox_override("normal",underline)
		entries.add_child(header)
		for row in section.rows:
			var entry := VBoxContainer.new()
			entry.add_theme_constant_override("separation",3)
			entries.add_child(entry)
			if not row.source.is_empty():
				entry.add_child(notebook_label(row.source,14,Color("655d43")))
			entry.add_child(notebook_label(row.text,19,Color("263330")))
	return content
func show_notebook_panel(title: String, sections: Array, choices: Array) -> void:
	# Keep the browser's read-only accessible transcript synchronized with the
	# same recorded data rather than inventing hidden evidence or duplicate prose.
	var blocks: Array[String] = []
	for section in sections:
		var lines: Array[String] = [section.title]
		for row in section.rows:
			if not row.source.is_empty(): lines.append(row.source)
			lines.append(row.text)
		blocks.append("\n".join(lines))
	show_panel(title,"\n\n".join(blocks),choices,true,sections)
func show_panel(title: String, body: String, choices: Array, document: bool = false, notebook_sections: Array = []) -> void:
	modal_speech_skip_reserved = false
	audio.cancel_voice()
	if title!="HOMICIDAL TENDENCIES": audio.cue("folder" if document else "menu")
	if is_instance_valid(harry) and not title.begins_with("HARRY"):harry.dismiss()
	var recorded: bool = not document and audio.has_panel_recording(body)
	visible_body=body
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	if not is_instance_valid(modal_scrim):
		modal_scrim = ColorRect.new()
		modal_scrim.color = Color(.015,.025,.03,.55)
		modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		modal_scrim.z_index = 1
		canvas.add_child(modal_scrim)
		modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title_menu := title=="HOMICIDAL TENDENCIES"
	var scenic_reader := is_instance_valid(finale_stage)
	# Offset the title card so the department remains a real backdrop, not a blocked screenshot.
	modal_scrim.color = Color(.015,.025,.03,.60 if title_menu else .28 if scenic_reader else .55)
	modal = PanelContainer.new()
	modal.z_index = 2
	modal.position = Vector2(72,100) if title_menu else Vector2(32,100) if scenic_reader else Vector2(340,100)
	var panel_width := 640.0 if title_menu else 540.0 if scenic_reader else 760.0
	modal.custom_minimum_size = Vector2(panel_width,0)
	modal.size = Vector2(panel_width,700)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e6dfc9") if document else Color("132729") if title_menu else Color("172d30")
	style.border_color = Color("a78d58")
	style.set_border_width_all(1 if title_menu else 2)
	if title_menu: style.border_width_left = 4
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0,0,0,.45)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0,4)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	modal.add_theme_stylebox_override("panel",style)
	canvas.add_child(modal)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",10 if title_menu else 14)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.accessibility_name = title
	scroll.accessibility_description = "Use Tab to move between actions. Page Up, Page Down, Home and End scroll the reader."
	modal.add_child(scroll)
	scroll.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size",int((38 if title_menu else 30)*settings.text_scale))
	heading.add_theme_color_override("font_color",Color("263330") if document else Color("ead4a0") if title_menu else Color("e7e0ca"))
	if title_menu or document:
		var rule := StyleBoxFlat.new()
		rule.bg_color = Color.TRANSPARENT
		rule.border_color = Color("a78d58")
		rule.border_width_bottom = 1
		rule.content_margin_bottom = 9
		heading.add_theme_stylebox_override("normal",rule)
	column.add_child(heading)
	if notebook_sections.is_empty():
		var text := Label.new()
		text.text = body
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override("font_size",int((18 if title_menu else 20)*settings.text_scale))
		text.add_theme_color_override("font_color",Color("263330") if document else Color("ccd4cd") if title_menu else Color("e7e0ca"))
		text.add_theme_constant_override("line_spacing",4 if title_menu or document else 3)
		column.add_child(text)
	else:
		column.add_child(notebook_content(notebook_sections))
	var normal := modal_action_style(Color("203a3c"),Color("637674"))
	var hover := modal_action_style(Color("2f4d4c"),Color("c6ac75"))
	var pressed := modal_action_style(Color("122d2e"),Color("e0c687"))
	var focus := modal_action_style(Color.TRANSPARENT,Color("ffe3a0"),true)
	var panel_choices := choices.duplicate()
	if recorded:
		# Append after every original action: preserve ordering, initial focus
		# and decision callbacks. Replay belongs only to this specific modal.
		panel_choices.append(action("Replay recorded dialogue", replay_panel_dialogue.bind(modal)))
	visible_choices=panel_choices.map(func(c): return c.label)
	for choice in panel_choices:
		var button := Button.new()
		var primary := title_menu and column.get_child_count()==2
		button.add_theme_stylebox_override("normal",modal_action_style(Color("c6ab75"),Color("e3cb96")) if primary else normal)
		button.add_theme_stylebox_override("hover",modal_action_style(Color("e0c58d"),Color("ffe3a0")) if primary else hover)
		button.add_theme_stylebox_override("pressed",modal_action_style(Color("b49a68"),Color("ffe3a0")) if primary else pressed)
		button.add_theme_stylebox_override("focus",focus)
		button.add_theme_color_override("font_color",Color("172729") if primary else Color("f5f0df"))
		if primary:
			for variant in ["font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
				button.add_theme_color_override(variant,Color("172729"))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.text = choice.label
		button.custom_minimum_size.y = 52 if primary else 40 if title_menu else 45
		button.add_theme_font_size_override("font_size",int((18 if title_menu and not primary else 20)*settings.text_scale))
		button.pressed.connect(func(): choice.call.call(); audio.cue("menu"))
		column.add_child(button)
	if column.get_child_count()>2: column.get_child(2).grab_focus()
	sync_browser(title)
	fit_panel.call_deferred(modal,column,document or title not in ["SETTINGS","AUDIO SETTINGS","KEYBINDINGS"])
	if not document:
		audio.speak_panel(body)
		# Reserve the documented skip key for this recorded conversation,
		# even after a clip completes or the player has already skipped it.
		modal_speech_skip_reserved = recorded
func replay_panel_dialogue(owner: PanelContainer) -> void:
	# No redraw, decision callback, save or state mutation; keep the current
	# focus and reuse the original authored queue, captions and speaker.
	if not is_instance_valid(owner) or owner!=modal or not modal_speech_skip_reserved:return
	audio.speak_panel(visible_body)

func fit_panel(target: PanelContainer, column: VBoxContainer, begin_at_heading := false) -> void:
	await get_tree().process_frame
	if not is_instance_valid(target) or target != modal: return
	target.size.y = clampf(column.get_combined_minimum_size().y+52,180,700)
	target.position.y = (900-target.size.y)*0.5
	if begin_at_heading:
		# Start at the text, not the actions below it. Tab still reveals focus.
		var scroll: ScrollContainer = target.get_child(0)
		scroll.scroll_vertical = 0
func scroll_modal_reader(event: InputEventKey) -> bool:
	if not is_instance_valid(modal) or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	# Preserve built-in slider navigation in the audio settings.
	if get_viewport().gui_get_focus_owner() is Range: return false
	var scroll: ScrollContainer = modal.get_child(0)
	var bar := scroll.get_v_scroll_bar()
	var bottom := maxf(0.0,bar.max_value-bar.page)
	if bottom <= 0.0: return false
	var target := float(scroll.scroll_vertical)
	match event.physical_keycode:
		KEY_PAGEUP: target -= bar.page*.85
		KEY_PAGEDOWN: target += bar.page*.85
		KEY_HOME: target = 0.0
		KEY_END: target = bottom
		_: return false
	scroll.scroll_vertical = roundi(clampf(target,0.0,bottom))
	return true
func close_panel(resume_game: bool = true) -> void:
	calibration_context=false
	# Fixed-camera chapters and title-only review cannot resume legacy
	# movement by closing a modal. Resume the authored checkpoint or title.
	if resume_game and finale_flow.courtroom_review>0:finale_flow.end_courtroom_review();return
	if resume_game and finale_review_from_title:show_main_menu();return
	if resume_game and is_instance_valid(finale_stage):finale_flow.resume();return
	modal_speech_skip_reserved = false
	audio.cancel_voice()
	audio.cue("close")
	if is_instance_valid(harry):harry.dismiss()
	if is_instance_valid(routines):routines.speaker=""
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	modal = null
	if is_instance_valid(modal_scrim):
		canvas.remove_child(modal_scrim)
		modal_scrim.queue_free()
	modal_scrim = null
	pending_binding = ""
	visible_choices=[]
	visible_body=""
	sync_browser("")
	if playing and resume_game:
		player.active = true
		# WebKit must be allowed to resume without automatic pointer capture.
		# A real click in the gameplay canvas remains the explicit retry.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if webkit_compatibility_mode else Input.MOUSE_MODE_CAPTURED
func chapter_three_completed() -> bool:
	# A valid story record alone does not prove all other records loaded.
	return checkpoint_read_failures.is_empty() and story.available(state,wetland) and story.ended

func campaign_completed() -> bool:
	return chapter_three_completed() and finale.beat==5 and finale.ending==finale.route and not finale.ending.is_empty()

func finale_ending_title() -> String:
	return "ON THE RECORD" if finale.ending=="official" else "A PRIVATE RECKONING"

func campaign_title_body() -> String:
	var opening := "THE MISSING SAMPLE / MIAMI METRO\n\nA case on your desk. A missing blood sample. Someone needs the facts."
	if not checkpoint_read_failures.is_empty():
		opening = "INVESTIGATION CHECKPOINT UNAVAILABLE\n\nYour existing records must be loaded before progress can be displayed."
	elif campaign_completed():
		opening = "INVESTIGATION COMPLETE\n\nThe Missing Sample: filed\nMile Nine: filed\nThe Second Signature: "+story_flow.ending_title()+"\nThe Last Ledger: "+finale_ending_title()
		if not reset_save_failures.is_empty():opening+="\nSAVE NOT CONFIRMED - current session only."
		opening+="\n\nRevisit the completed investigation or review either ending. Starting fresh requires confirmation."
	elif chapter_three_completed():
		opening = "CHAPTER THREE COMPLETE\n\nThe Missing Sample: filed\nMile Nine: filed\nThe Second Signature: "+story_flow.ending_title()+"\nThe Last Ledger: "+("in progress" if finale.started else "available")
		if not reset_save_failures.is_empty():opening+="\nSAVE NOT CONFIRMED - current session only."
		opening+="\n\nContinue to the separate final chapter or revisit your earlier records."
	elif story.available(state,wetland):
		opening = "THE SECOND SIGNATURE / FOLLOW-UP\n\nThe Missing Sample and Mile Nine are filed. The current investigation remains open."
	elif state.stage==5:
		opening = "MILE NINE / FIELD FOLLOW-UP\n\nThe Missing Sample is filed. The field follow-up remains open."
	return opening+"\n\nHeadphones recommended. Space skips speech. Adjust the mix in Settings."

func review_second_signature_ending() -> void:
	if not chapter_three_completed():show_main_menu();return
	playing=false
	story_flow.show_completed_ending(true)

func review_completed_ending() -> void:
	if not campaign_completed():show_main_menu();return
	playing=false
	finale_mode=false
	finale_review_from_title=true
	finale_flow.completion()

func start_finale() -> void:
	if not chapter_three_completed() or campaign_completed() or transitioning:show_main_menu();return
	finale_flow.courtroom_review=0
	leave_finale_scene()
	finale_mode=true
	finale_review_from_title=false
	playing=true
	# Resume the old world only for the evidence-gathering stage; cinematic
	# checkpoints own their own camera and never write wetland.location.
	if finale.route.is_empty():
		var destination: String=wetland.location
		if destination=="swamp" and not wetland.lead_ready(state):destination="metro"
		if location!=destination:await change_location(destination)
	finale_flow.open_reference()

func finale_scene_for_checkpoint() -> String:
	if not chapter_three_completed():return ""
	# A completed official ending may inspect the courtroom again without
	# changing the persisted beat, route, location or earlier records.
	if finale_flow.courtroom_review>0:
		if finale_flow.courtroom_review not in [1,2] or not (finale_mode or finale_review_from_title) or not campaign_completed() or finale.route!="official":return ""
		return "courtroom" if finale_flow.courtroom_review==1 else "courtroom_outcome"
	if not finale_mode:return ""
	if finale.route=="official":
		if finale.beat==2:return "courtroom"
		if finale.beat==3:return "courtroom_outcome"
	elif finale.route=="dark":
		if finale.beat==1:return "dark_room"
		if finale.beat==3:return "boat" if finale.harbor_boarded else "harbor"
	return ""

func enter_finale_scene(kind: String) -> void:
	if kind.is_empty() or kind!=finale_scene_for_checkpoint():return
	# Scenic stages are intentionally separate from the four legacy
	# locations. Keep a single scene and retain the old world/player state.
	var same_harbor := kind in ["harbor","boat"] and finale_scene_kind in ["harbor","boat"]
	var same_courtroom := kind in ["courtroom","courtroom_outcome"] and finale_scene_kind in ["courtroom","courtroom_outcome"]
	if not is_instance_valid(finale_stage):
		finale_saved_controls={"player_physics":player.is_physics_processing(),"player_visible":player.visible,"office_visible":office.visible,"office_process":office.process_mode}
		player.active=false
		player.set_physics_process(false)
		player.hide()
		office.hide()
		office.process_mode=Node.PROCESS_MODE_DISABLED
		if is_instance_valid(observer):observer.enabled=false
		if is_instance_valid(routines):routines.enabled=false
	elif finale_scene_kind!=kind and not (same_harbor or same_courtroom):
		remove_child(finale_stage)
		finale_stage.queue_free()
		finale_stage=null
	if not is_instance_valid(finale_stage):
		match kind:
			"dark_room":finale_stage=preload("res://scripts/finale_scene.gd").new()
			"courtroom","courtroom_outcome":finale_stage=preload("res://scripts/courtroom_scene.gd").new()
			_:finale_stage=preload("res://scripts/harbor_epilogue_scene.gd").new()
		finale_stage.name="LastLedgerStage"
		# Scene cameras aim at their local-origin subject during _ready. Move
		# the entire built tableau together, after those camera poses exist.
		add_child(finale_stage)
		finale_stage.position=Vector3(0,0,200)
	finale_scene_kind=kind
	player.active=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var camera_name: String={"dark_room":"FinaleCamera","harbor":"HarborCamera","boat":"BoatCamera","courtroom":"CourtroomCamera","courtroom_outcome":"WitnessCamera"}[kind]
	finale_stage.get_node(camera_name).make_current()

func leave_finale_scene() -> void:
	if not is_instance_valid(finale_stage):return
	remove_child(finale_stage)
	finale_stage.queue_free()
	finale_stage=null
	finale_scene_kind=""
	if is_instance_valid(office):
		office.visible=finale_saved_controls.get("office_visible",true)
		office.process_mode=finale_saved_controls.get("office_process",Node.PROCESS_MODE_INHERIT)
	if is_instance_valid(player):
		player.visible=finale_saved_controls.get("player_visible",true)
		player.set_physics_process(finale_saved_controls.get("player_physics",true))
		player.active=false
		player.camera.make_current()
	finale_saved_controls.clear()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func show_main_menu() -> void:
	calibration_context=false
	playing = false
	finale_mode=false
	finale_review_from_title=false
	finale_flow.courtroom_review=0
	leave_finale_scene()
	var choices=[action("Settings and controls",show_settings),action("About this preview",show_about),action("Inspect the Miami Metro cast",show_cast_lineup),action("Start a fresh investigation",confirm_restart)]
	if checkpoint_read_failures.is_empty():
		if campaign_completed():
			choices.push_front(action("Review Second Signature ending",review_second_signature_ending))
			choices.push_front(action("Review ending",review_completed_ending))
			choices.push_front(action("Revisit completed investigation",start_case))
		elif chapter_three_completed():
			choices.push_front(action("Review Second Signature ending",review_second_signature_ending))
			choices.push_front(action("Revisit prior investigation",start_case))
			choices.push_front(action("Continue The Last Ledger" if finale.started else "Begin The Last Ledger",start_finale))
		else:choices.push_front(action("Continue case" if state.stage > 0 else "Begin case",start_case))
		choices.append(action("Archive stealth exercise",exercise_brief))
		if not reset_save_failures.is_empty():choices.append(action("Retry saving current investigation",retry_case_snapshot))
	else:
		choices.push_front(action("Retry loading investigation",retry_loading_checkpoint))
	choices.append(action("How to investigate",show_investigation_guide))
	show_panel("HOMICIDAL TENDENCIES", campaign_title_body()+checkpoint_read_notice()+reset_storage_notice(),choices)
func show_cast_lineup() -> void:
	close_panel(false)
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	canvas.visible = false
	cast_review = load("res://scripts/cast_lineup.gd").new()
	cast_review.text_scale=settings.text_scale
	cast_review.position = Vector3(0,0,40)
	cast_review.view_changed.connect(sync_browser)
	cast_review.closed.connect(close_cast_lineup)
	add_child(cast_review)
	sync_browser("CAST LINEUP / ALL")
func close_cast_lineup() -> void:
	cast_review.queue_free()
	cast_review = null
	player.camera.make_current()
	canvas.visible = true
	show_main_menu()
func start_case() -> void:
	if not checkpoint_read_failures.is_empty():show_main_menu();return
	finale_mode=false
	finale_review_from_title=false
	finale_flow.courtroom_review=0
	leave_finale_scene()
	playing = true
	if wetland.location=="swamp" and wetland.lead_ready(state) and location!="swamp":change_location("swamp")
	if location=="archive":change_location("metro")
	if wetland.location=="apartment" and location!="apartment":change_location("apartment")
	close_panel()
	if state.stage == 0 and location == "metro":
		notify("Start with the file on the desk in front of you. [%s] Inspect / [%s] Notebook." % [settings.key_label("interact"),settings.key_label("notebook")])
	else:
		notify("Click the game for mouse look, or use %s. [%s] Notebook / Esc Pause." % [keyboard_look_keys(),settings.key_label("notebook")])
func show_about() -> void:
	show_panel("ABOUT THE PREVIEW","Original fan-game investigation. Reused source art has license records in the repository. Ten stylized characters share a CC0 human asset family. Dialogue uses original scripts and stock Kokoro voices. Space skips speech. Facial likenesses remain approximate, and Metro is not an exact set reconstruction.\n\n%s" % controls_summary(),[action("Back",show_main_menu),action("Asset credits and licenses",show_asset_credits)])
func controls_summary() -> String:
	return "%s/%s/%s/%s move / mouse or %s look / %s inspect / %s crouch / %s,%s peek / %s camera / %s notebook / %s hints / Esc pause\nIn readers: Page Up / Page Down / Home / End scroll." % [settings.key_label("forward"),settings.key_label("left"),settings.key_label("back"),settings.key_label("right"),keyboard_look_keys(),settings.key_label("interact"),settings.key_label("crouch"),settings.key_label("peek_left"),settings.key_label("peek_right"),settings.key_label("camera"),settings.key_label("notebook"),settings.key_label("hint")]
func investigation_guide_text() -> String:
	var movement := "/".join([settings.key_label("forward"),settings.key_label("left"),settings.key_label("back"),settings.key_label("right")])
	var hint_control := "[%s] Ask Dad for optional guidance." % settings.key_label("hint") if settings.hints_enabled else "Harry's optional guidance is off; enable it in Settings if you want it."
	var sections := [
		"GET YOUR BEARINGS\n%s move. Click the game for mouse look, or use %s. [%s] changes camera." % [movement,keyboard_look_keys(),settings.key_label("camera")],
		"BUILD YOUR RECORD\nAim at a desk, item or colleague until the interaction prompt appears. [%s] inspects or talks. Read each page and use the final record action to keep the evidence. In conversation, choose a relevant question or statement when offered." % settings.key_label("interact"),
		"COMPARE BEFORE DECIDING\n[%s] opens the notebook. It separates records from interpretations. Compare the collected sources, propose a finding, and follow the case objective to file it. An unsupported claim is not the end: examine the missing sources and use the correction options when available." % settings.key_label("notebook"),
		"WHEN YOU NEED DIRECTION\nFollow the current objective at the top of the screen. Pause's Location directory describes visible landmarks. "+hint_control+" Use marked exits and travel briefings to move between locations when the investigation permits.",
		"FIELD AND READER CONTROLS\n[%s] crouch / [%s], [%s] peek. Esc pauses or returns to the previous menu; Tab moves between actions and Enter selects. Page Up / Page Down / Home / End scroll readers. Space skips speech. The Replay recorded dialogue action repeats recorded lines without advancing a choice." % [settings.key_label("crouch"),settings.key_label("peek_left"),settings.key_label("peek_right")],
		"KEEP YOUR PROGRESS\nSettings and investigation records stay on this browser or device. Read any storage warnings. Continue the existing case from the title; starting fresh replaces its records only after confirmation."
	]
	return "\n\n".join(sections)
func show_investigation_guide() -> void:
	# An optional, silent reader; it never advances the investigation.
	show_panel("HOW TO INVESTIGATE",investigation_guide_text(),[action("Back to pause" if playing else "Back to title",show_pause if playing else show_main_menu)],true)

func keyboard_look_keys() -> String:
	return "/".join([settings.key_label("look_left"),settings.key_label("look_right"),settings.key_label("look_up"),settings.key_label("look_down")])
func show_asset_credits() -> void:
	show_panel("ASSET CREDITS", "Office Phone by dook - CC BY 3.0\nhttps://poly.pizza/m/YxfMuchpUF\n\nKeyboard by Alex Safayan - CC BY 3.0\nhttps://poly.pizza/m/fOy2zvPJAj-\nLicense: https://creativecommons.org/licenses/by/3.0/\nPlacement, scale and orientation changed; source model files unchanged.\n\nCC0 props: Monitor and Computer Mouse by CreativeTrio; Office Chair by Quaternius. Poly Haven: Industrial Microscope by Lukas Walzer; Vintage Microscope by Luis Jose Fernandez Rodriguez; Metal Stool 01 by Ulan Cabanilla.\n\nCast: MakeHuman/MPFB core human assets (CC0), selected converted data via HumanForge. Original character shapes, styling and animation; no actor scans.\n\nSound effects by Kenney (CC0). Original music and room sounds. Stock Kokoro voices with original dialogue. Source and license records in the repository.",[action("Back",show_about),action("Open full source and license record",OS.shell_open.bind("https://github.com/Giovanni-67/homicidal-tendencies-godot/blob/main/assets/CREDITS.md"))])
func show_settings() -> void:
	# Changing a setting rebuilds this screen; don't move the keyboard away.
	var previous_focus := ""
	if active_dialog == "SETTINGS":
		var current := get_viewport().gui_get_focus_owner()
		if current is Button: previous_focus = current.text
	show_panel("SETTINGS", "Progress and controls stay on this browser/device.\nText: %d%% / Sensitivity: %.1f / Harry hints: %s\nVertical mouse look: %s / Ambient volume: %d%%\n%s" % [settings.text_scale*100,settings.sensitivity,"On" if settings.hints_enabled else "Off","Inverted" if settings.invert_mouse_y else "Normal",settings.ambient_volume*100,settings.load_warning],[action("Change keybindings",show_bindings),action("Text size: cycle 100-150%",cycle_text),action("Mouse sensitivity: cycle",cycle_sensitivity),action("Invert vertical mouse look",toggle_mouse_inversion),action("Toggle Harry hints",toggle_hints),action("Audio: master / dialogue / music / environment / effects",show_audio_settings),action("Ambient volume: cycle mute / 25 / 50 / 75 / 100%",cycle_volume),action("Back",show_pause if playing else show_main_menu)])
	if not previous_focus.is_empty():
		for control in modal.find_children("*","Button",true,false):
			if control.text == previous_focus:
				control.grab_focus()
				break
func show_audio_settings() -> void:
	show_panel("AUDIO SETTINGS", "Set Dialogue to zero for subtitles only. Press Space to skip speech during a conversation. Levels are saved on this device.", [action("Back",show_settings)])
	var column: VBoxContainer = modal.get_child(0).get_child(0)
	for entry in [["Master","master_volume"],["Dialogue","dialogue_volume"],["Music","music_volume"],["Environment","ambient_volume"],["Sound effects","sfx_volume"]]:
		var caption := Label.new(); caption.text = "%s: %d%%" % [entry[0],settings.get(entry[1])*100]; column.add_child(caption)
		caption.add_theme_font_size_override("font_size",roundi(20*settings.text_scale))
		var slider := HSlider.new(); slider.min_value=0; slider.max_value=100; slider.step=5; slider.value=settings.get(entry[1])*100; slider.custom_minimum_size=Vector2(500,36)
		slider.accessibility_name=entry[0]+" volume"
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		column.add_child(slider)
		slider.value_changed.connect(func(value): settings.set(entry[1],value/100.0); caption.text="%s: %d%%" % [entry[0],value]; save_settings())
	fit_panel.call_deferred(modal,column)
func cycle_volume() -> void:
	settings.ambient_volume=0 if settings.ambient_volume>=1 else minf(1,ceilf(settings.ambient_volume*4+.01)/4)
	save_settings();show_settings()
func save_settings() -> void:
	audio.apply_settings()
	if not settings.save(): settings.load_warning = "Settings applied this session; local storage write failed."
# Integer ticks prevent 1.4000000000000004 from skipping 150 percent.
static func next_text_scale(current: float) -> float:
	var tick:=clampi(roundi(current*10),10,15)
	return 1.0 if tick==15 else float(tick+1)/10.0

func cycle_text() -> void:
	settings.text_scale = next_text_scale(settings.text_scale)
	apply_hud_text_size()
	save_settings()
	show_settings()
func cycle_sensitivity() -> void:
	settings.sensitivity = 0.5 if settings.sensitivity >= 2 else settings.sensitivity+0.5
	save_settings()
	show_settings()
func toggle_mouse_inversion() -> void:
	settings.invert_mouse_y = not settings.invert_mouse_y
	save_settings()
	show_settings()
func toggle_hints() -> void:
	settings.hints_enabled = not settings.hints_enabled
	save_settings()
	show_settings()
func binding_name(binding: String) -> String:
	var names := {"forward":"Move forward","back":"Move backward","left":"Move left","right":"Move right","interact":"Inspect / interact","crouch":"Crouch","peek_left":"Peek left","peek_right":"Peek right","camera":"First / third person","notebook":"Notebook","hint":"Ask Dad","look_left":"Turn left","look_right":"Turn right","look_up":"Look up","look_down":"Look down"}
	return names.get(binding,binding)
func show_bindings(message: String = "Select a control, then press a key. Esc cancels. Assigned keys can be swapped after confirmation.", page_index: int = 0) -> void:
	var choices: Array = []
	bindings_page = clampi(page_index,0,2)
	var pages := [["forward","back","left","right","interact","crouch"],["peek_left","peek_right","camera","notebook","hint"],["look_left","look_right","look_up","look_down"]]
	for binding in pages[bindings_page]:
		choices.append(action(binding_name(binding)+": "+settings.key_label(binding),capture_binding.bind(binding)))
	if bindings_page < pages.size()-1:choices.append(action("More controls",show_bindings.bind(message,bindings_page+1)))
	if bindings_page > 0:choices.append(action("Previous controls",show_bindings.bind(message,bindings_page-1)))
	choices.append(action("Reset controls",reset_bindings))
	choices.append(action("Back",show_settings))
	show_panel("KEYBINDINGS",message,choices)
	modal.position.y = 20
func capture_binding(binding: String) -> void:
	pending_binding = binding
	show_panel("PRESS A KEY", "Changing: "+binding_name(binding)+"\nEsc cancels. An assigned key can be swapped after confirmation. System shortcuts are unavailable.",[])
func choose_binding(target: String, key: int) -> void:
	var other: String = settings.binding_owner(key)
	if not other.is_empty() and other!=target:
		var current_key: String = settings.key_label(target)
		var selected_key: String = settings.key_label(other)
		show_panel("SWAP CONTROLS?", "%s already uses %s. Confirm both changes:\n%s: %s to %s\n%s: %s to %s" % [binding_name(other),selected_key,binding_name(target),current_key,selected_key,binding_name(other),selected_key,current_key],[action("Cancel",show_bindings.bind("Change cancelled.",bindings_page)),action("Swap keys",confirm_binding_swap.bind(target,key,other,bindings_page))])
	else:
		show_bindings("Control saved on this device." if settings.rebind(target,key) else "Key is reserved or could not be saved.",bindings_page)
func confirm_binding_swap(target: String, key: int, other: String, page_index: int) -> void:
	var saved: bool = settings.binding_owner(key)==other and settings.swap_binding(target,key)
	show_bindings("Both controls saved on this device." if saved else "Controls could not be swapped; previous controls kept.",page_index)
func reset_bindings() -> void:
	show_bindings("Defaults saved." if settings.reset_defaults() else "Defaults applied; saving failed.",bindings_page)
func show_pause() -> void:
	if is_instance_valid(finale_stage):
		if finale_flow.courtroom_review>0:finale_flow.resume();return
		var scenic_choices=[action("Resume",finale_flow.resume),action("Settings",show_settings),action("Main menu",show_main_menu)]
		if not reset_save_failures.is_empty():scenic_choices.append(action("Retry saving current investigation",retry_case_snapshot))
		show_panel("PAUSED","The Last Ledger remains at the current cinematic checkpoint."+reset_storage_notice(),scenic_choices)
		return
	var choices=[action("Resume",close_panel),action("Settings",show_settings),action("Notebook",show_notebook),action("Main menu",show_main_menu)]
	if finale_mode and not finale.route.is_empty() and not campaign_completed():choices.append(action("Continue The Last Ledger",finale_flow.resume))
	if location=="archive":choices.append(action("Return to Miami Metro",change_location.bind("metro")))
	if not reset_save_failures.is_empty():choices.append(action("Retry saving current investigation",retry_case_snapshot))
	choices.append(action("Location directory",show_location_directory))
	choices.append(action("How to investigate",show_investigation_guide))
	show_panel("PAUSED", ("Your investigation and exercise records remain on this device." if reset_save_failures.is_empty() and social_warning.is_empty() else "Local checkpoint warning:")+reset_storage_notice()+"\n"+social_warning,choices)
# Orientation describes public, physically authored landmarks, never current
# objectives, evidence positions, patrol behavior or any investigation findings.
func location_directory_text(area: String) -> String:
	match area:
		"metro":
			return "MIAMI METRO / HOMICIDE\n\nRECEPTION\nThe wood-fronted counter borders the open bullpen.\n\nBULLPEN\nCentral workstations and dark desk dividers. Follow the glass fronts to the signed rooms.\n\nFORENSICS / RECORDS\nBlue cabinets and silver stools behind the lab's glass divider.\n\nCOMMAND OFFICES\nMATTHEWS / COMMAND, LUNDY / FEDERAL REVIEW and CASE COORDINATION line the outer office wall.\n\nINTERVIEW / 01\nThe enclosed room beside reception, through the marked door.\n\nTRAVEL\nEXIT / APARTMENT and FIELD TRAVEL placards sit along the wall near reception. Access remains subject to the investigation."
		"apartment":
			return "DEXTER'S APARTMENT\n\nENTRY\nThe door near the writing desk returns to Miami Metro.\n\nLIVING AREA\nThe white open shelf divider, seating and shuttered windows form the lounge.\n\nDINING / KITCHEN\nThe round dining table sits near the open kitchen.\n\nBEDROOM\nThe bedroom is beyond the interior partition, reached through the open connection."
		"swamp":
			return "MILE NINE\n\nBOARDWALK\nThe raised planks and rails mark the service landing.\n\nWEST PATH OPEN / EAST BANK CLOSED\nThe directional signs mark the site's access boundaries.\n\nRETURN / MIAMI METRO\nThe return marker is at the service landing behind the arrival point."
		"archive":
			return "ARCHIVE EXERCISE\n\nPUBLIC INTAKE\nThe intake desk is in the public area by the entrance.\n\nRESTRICTED ARCHIVE\nThe painted floor boundary separates the controlled area. Follow the exercise briefing.\n\nRETURN\nUse the intake or Return to Miami Metro from Pause."
		_:
			return "No directory is available for this location."
func show_location_directory() -> void:
	# Use the existing document reader (large text, keyboard scroll and focus),
	# with a single way back to Pause. Reading cannot travel or record evidence.
	show_panel("LOCATION DIRECTORY",location_directory_text(location),[action("Back to pause",show_pause)],true)
func show_notebook() -> void:
	if finale_mode and finale.started and chapter_three_completed():finale_flow.notebook();return
	if forensic_context:hint_tier=0
	forensic_context=false
	audio.cue("folder")
	if location=="swamp":show_wetland_notebook();return
	var sections: Array = []
	var overview: Array = [notebook_row("%d recorded / %d comparisons" % [state.evidence.size(),state.comparisons.size()],"CASE CLOSED" if state.stage==5 else "INVESTIGATION RECORD")]
	overview.append(notebook_row("Batista trust: "+("intact" if state.trust==2 else "repairing" if state.trust==1 else "damaged - correction required")))
	if state.accused: overview.append(notebook_row("Your diversion allegation: "+("corrected on record" if state.corrected else "unsubstantiated; review access evidence and correct it with Batista")))
	if state.stage==5: overview.append(notebook_row("CASE CLOSED / "+("Correction filed before resolution." if state.corrected else "Evidence reviewed before escalation.")))
	sections.append(notebook_section("CASE STATUS",overview))
	var records: Array = []
	for id in state.evidence:
		if state.definition.documents.has(id):
			var document: Dictionary = state.definition.documents[id]
			records.append(notebook_row(document.fact,document.title+" / "+document.date))
		elif state.definition.statements.has(id):
			records.append(notebook_row(state.definition.statements[id].fact,id.to_upper()+" / ATTRIBUTED STATEMENT"))
	if records.is_empty(): records.append(notebook_row("No evidence recorded."))
	sections.append(notebook_section("CONFIRMED RECORDS / ATTRIBUTED STATEMENTS",records))
	var comparison_actions = [["identifiers","Compare dispatch and intake"],["custody","Compare analysis and transport"],["access","Compare access, duty and witness"]]
	var readiness: Array = []
	for pair in comparison_actions:
		readiness.append(notebook_row(ComparisonProgress.description(pair[1],state.comparison_progress(pair[0]))))
	sections.append(notebook_section("COMPARISON READINESS",readiness))
	var interpretations: Array = []
	if "identifiers" in state.comparisons: interpretations.append(notebook_row("Same seal and time, different sample numbers and destinations. A typing error is possible; intentional relabelling is another hypothesis.","DISPATCH AND INTAKE"))
	if "custody" in state.comparisons: interpretations.append(notebook_row("Analysis identifies the contents; transport records a sealed arrival. Neither alone proves intent.","ANALYSIS AND TRANSPORT"))
	if "access" in state.comparisons: interpretations.append(notebook_row("The access event also fits an assigned repair escort. No witness links Voss to Q442.","ACCESS, DUTY AND WITNESS"))
	if interpretations.is_empty(): interpretations.append(notebook_row("No comparisons recorded. Review records before proposing a conclusion."))
	interpretations.append(notebook_row("An allegation is sent to Batista; an unsupported claim can damage trust."))
	sections.append(notebook_section("CONTRADICTIONS / INTERPRETATIONS",interpretations))
	var choices: Array=[]
	for pair in comparison_actions:
		choices.append(action(pair[1],record_comparison.bind(pair[0])))
	if state.stage<4:
		choices.append(action("Hypothesis: clerical error and authorized rerouting",conclude.bind("deduce_transfer")))
		choices.append(action("File allegation: Voss deliberately diverted the sample",conclude.bind("deduce_voss")))
	if not wetland.evidence.is_empty():choices.append(action("Mile Nine field follow-up",show_wetland_notebook))
	if story_flow.available():choices.append(action("The Second Signature",story_flow.notebook))
	if state.stage<5 and "control_slide" in forensics.findings:
		var calibration: Array = [notebook_row(forensics.FACTS["control_slide"],"RECORDED REFERENCE OBSERVATION")]
		if not forensic_warning.is_empty():calibration.append(notebook_row("SESSION ONLY / storage write failed"))
		sections.append(notebook_section("LABORATORY CALIBRATION",calibration))
	elif state.stage==5 and not forensics.findings.is_empty():
		var lab: Array = []
		for id in forensics.findings: lab.append(notebook_row(forensics.FACTS[id],"RECORDED OBSERVATION"))
		lab.append(notebook_row("Interpretations: "+("\n".join(forensics.comparisons.map(func(id):return forensics.CONNECTIONS[id])) if not forensics.comparisons.is_empty() else "not yet connected")))
		lab.append(notebook_row("Report: "+("SESSION ONLY / storage write failed" if not forensic_warning.is_empty() else "corrected and filed" if forensics.corrected else "filed with limits" if forensics.submitted else "returned for review" if forensics.rejected else "not submitted")))
		sections.append(notebook_section("LABORATORY ADDENDUM / R3",lab))
		choices.append(action("R3 laboratory comparisons",open_forensics.bind("report")))
	if state.stage==5 and not calibration.evidence.is_empty():
		var review_rows:Array=[]
		for source in calibration.evidence:review_rows.append(notebook_row(calibration.SOURCES[source].fact,"RECORDED ARCHIVE ROW"))
		if calibration.filed:review_rows.append(notebook_row(calibration.FINDING,"OPTIONAL REVIEW FILED"))
		else:review_rows.append(notebook_row("Return to the Metro laboratory computer to continue the optional archive review."))
		if not calibration_save_warning.is_empty():review_rows.append(notebook_row(calibration_save_warning))
		sections.append(notebook_section("OPTIONAL CALIBRATION REVIEW",review_rows))
	if not reset_save_failures.is_empty(): sections.append(notebook_section("LOCAL RECORD", [notebook_row(reset_storage_notice().strip_edges())]))
	elif not save_warning.is_empty(): sections.append(notebook_section("LOCAL RECORD", [notebook_row(save_warning)]))
	if not recorded_document_ids("case").is_empty():choices.append(action("Review recorded documents",show_recorded_documents.bind("case")))
	choices.append(action("Close notebook",close_panel))
	show_notebook_panel("CASE NOTEBOOK",sections,choices)
func record_comparison(id: String) -> void:
	if state.compare(id):
		persist_case()
		show_notebook()
	else: show_panel("COMPARISON", "This comparison is already recorded, or the required records/statements have not been collected. Find the original evidence; the notebook cannot supply missing facts.",[action("Review notebook",show_notebook)],true)
func conclude(choice: String) -> void:
	if not state.advance(choice):
		show_panel("HYPOTHESIS NEEDS EVIDENCE","Connect the dispatch/intake and analysis/transport records, and obtain a witness statement before resolving the case. A diversion allegation needs an access entry and another clue. Repeating an allegation adds no new evidence.",[action("Review notebook",show_notebook)])
		return
	persist_case()
	if choice=="deduce_voss":social.tick(0,false,true);persist_social()
	if choice=="deduce_voss":
		show_panel("ALLEGATION RECORDED",Lines.text("batista_allegation"),[action("Review notebook",show_notebook)])
	else: show_panel("SUPPORTED FINDING","The linked records support a clerical error and authorized rerouting. Take your finding to Batista. Any outstanding allegation still requires a correction.",[action("Review notebook",show_notebook)])
func recorded_document_ids(source: String) -> Array[String]:
	var record: RefCounted
	match source:
		"case": record=state
		"field": record=wetland
		"story": record=story
		_: return []
	var ids: Array[String]=[]
	for id in record.evidence:
		if record.definition.documents.has(id):ids.append(id)
	return ids
func show_recorded_documents(source: String) -> void:
	var title: String
	var record: RefCounted
	var return_to_notebook: Callable
	match source:
		"case":
			title="RECORDED CASE DOCUMENTS";record=state;return_to_notebook=show_notebook
		"field":
			title="RECORDED FIELD DOCUMENTS";record=wetland;return_to_notebook=show_wetland_notebook
		"story":
			title="RECORDED STORY DOCUMENTS";record=story;return_to_notebook=story_flow.notebook
		_: return
	document_review_source=""
	var choices: Array=[]
	var entries: Array[String]=["Read-only copies of records already collected. Review the original pages without recording evidence again."]
	for id in recorded_document_ids(source):
		var doc: Dictionary=record.definition.documents[id]
		entries.append("%s / %s / %d page%s" % [doc.title,doc.date,doc.pages.size(),"" if doc.pages.size()==1 else "s"])
		choices.append(action("Review "+doc.title,review_recorded_document.bind(source,id)))
	choices.append(action("Return to notebook",return_to_notebook))
	show_panel(title,"\n\n".join(entries),choices,true)
func review_recorded_document(source: String, id: String) -> void:
	# A notebook review must never disclose or collect a record not yet earned.
	if not id in recorded_document_ids(source):return
	document_review_source=source
	document_id=id
	page=0
	show_document()
func open_document(id: String) -> void:
	document_review_source=""
	document_id=id
	page=0
	show_document()
func show_document() -> void:
	var doc: Dictionary=document_definition()
	var choices: Array=[]
	if page>0: choices.append(action("Previous page",document_page.bind(-1)))
	if page<doc.pages.size()-1: choices.append(action("Next page",document_page.bind(1)))
	if document_review_source.is_empty():choices.append(action("Record document and close",finish_document))
	else:choices.append(action("Back to recorded documents",show_recorded_documents.bind(document_review_source)))
	var body: String = doc.date+"\n"+doc.department+"\n\n"+doc.pages[page]
	if not document_review_source.is_empty():body="RECORDED COPY / REVIEW ONLY\n\n"+body
	if story.definition.documents.has(document_id): body = story_flow.with_save_warning(body)
	show_panel(doc.title+" / PAGE %d OF %d" % [page+1,doc.pages.size()],body,choices,true)
func document_page(direction: int) -> void:
	var doc: Dictionary=document_definition()
	audio.cue("page")
	page=clampi(page+direction,0,doc.pages.size()-1)
	show_document()
func finish_document() -> void:
	if not document_review_source.is_empty():
		show_recorded_documents(document_review_source)
		return
	# Recording requires examining every page, rather than acquiring unseen facts.
	var doc: Dictionary=document_definition()
	if page<doc.pages.size()-1:
		page+=1
		show_document()
		return
	var discovered := false
	if story.definition.documents.has(document_id):
		discovered = story_flow.available() and story.collect(document_id)
		if discovered: story_flow.save()
	elif wetland.definition.documents.has(document_id):
		discovered = wetland.collect(document_id)
		if discovered: persist_wetland()
	else:
		discovered = state.collect(document_id)
		if discovered: evidence_changed()
	close_panel()
	# Existing evidence lists double as the one-shot narration history.
	var thought := "dexter_find_"+document_id
	if discovered and Lines.entries.has(thought):
		audio.speak("dexter",Lines.text(thought))
func document_definition() -> Dictionary:
	if story.definition.documents.has(document_id):return story.definition.documents[document_id]
	return wetland.definition.documents[document_id] if wetland.definition.documents.has(document_id) else state.definition.documents[document_id]
func evidence_changed() -> void:
	stalled=0;search_distance=0;hint_tier=0;failed_interactions=0
	for id in state.evidence:social.credit_work(id)
	persist_social()
	persist_case()
func witness(id: String) -> void:
	if state.collect(id): evidence_changed()
	show_panel("STATEMENT RECORDED",state.definition.statements[id].text,[action("End conversation",close_panel)])
func talk(id: String) -> void:
	var names={"batista":"ANGEL BATISTA","debra":"DEBRA MORGAN","masuka":"VINCE MASUKA","doakes":"JAMES DOAKES"}
	var text: String = Lines.text("debra_hello") if id=="debra" else Lines.text("doakes_hello")
	var choices: Array=[]
	if id=="batista":
		text=Lines.text("batista_hello")
		if state.accused and not state.corrected:
			text=Lines.text("batista_pending")
			if state.can_correct(): choices.append(action("Correct the unsupported allegation",correct_allegation))
		if state.stage==4 and (not state.accused or state.corrected): choices.append(action("Submit the supported finding",submit_report))
		if state.stage==5: text=Lines.text("batista_filed")+"\nTHE MISSING SAMPLE - COMPLETE."
		if wetland.finding and not wetland.completed and location=="metro":choices.append(action("Submit Mile Nine follow-up finding",submit_wetland))
		if wetland.completed:text+="\nMile Nine follow-up filed. The original custody correction stands; the empty survey cooler was a separate lead."
	elif id in ["debra","doakes"]:
		choices.append(action("Ask what you personally observed",witness.bind(id)))
		if id=="doakes" and (social.question_pending or social.suspicion>=20):
			choices.append(action("Discuss Doakes's concerns",discuss_doakes))
			text=Lines.text("doakes_corner")
		if id=="doakes" and state.has("access"): text=Lines.text("doakes_log")
		if id=="debra" and state.has("transfer"): text=Lines.text("debra_cart")
	elif id=="masuka":
		text=Lines.text("masuka_hello")
		if state.has("sample") and state.has("file"): text=Lines.text("masuka_seal")
		if state.has("lab"): text+="\n"+Lines.text("masuka_lab")
	if state.has("access"): choices.append(action("Question the corridor access",access_question.bind(id)))
	if state.has("lab") and state.has("transfer"): choices.append(action("Question the intact seal and route",custody_question.bind(id)))
	choices.append(action("End conversation",close_panel))
	conversation_panel(id,names[id],text,choices)
func access_question(id: String) -> void:
	show_panel("CORRIDOR ACCESS", Lines.text(id+"_access") if id!="doakes" else state.definition.statements.doakes.text,[action("Back to conversation",talk.bind(id))])
func custody_question(id: String) -> void:
	show_panel("CUSTODY QUESTION", Lines.text(id+"_route"),[action("Back to conversation",talk.bind(id))])
func correct_allegation() -> void:
	if state.advance("correct_accusation"): persist_case()
	if state.corrected:social.credit_work("correction");persist_social()
	talk("batista")
func submit_report() -> void:
	if state.advance("report"): persist_case()
	talk("batista")
func confirm_restart() -> void:
	var message="Start a fresh investigation? This replaces this browser's case progress; controls remain saved."
	if not checkpoint_read_failures.is_empty():message="Existing checkpoint data could not be loaded. Starting fresh will replace the existing investigation records on this device, even if some cannot currently be read. Controls remain saved. Choose Keep current case to leave all records untouched."
	show_panel("REOPEN THE CASE?",message,[action("Keep current case",show_main_menu),action("Start fresh case",restart_case)])

# Load into fresh in-memory records on each attempt so a transient retry
# cannot combine two different reads. No ordinary gameplay is allowed until
# every existing record is readable or the player confirms starting fresh.
func load_checkpoint_records(prefix: String="user://") -> bool:
	reset_case_records()
	checkpoint_read_failures.clear()
	for entry in [["case",state,state.WEB_CASE_KEY,true],["wetland",wetland,wetland.KEY,false],["social",social,social.WEB_KEY,true],["story",story,story.KEY,false],["relationships",relationships,relationships.KEY,false],["forensics",forensics,forensics.KEY,false],["finale",finale,finale.KEY,false]]:
		var path: String=prefix+entry[0]+".json"
		var presence:=CheckpointIO.record_presence(path,entry[2] if prefix=="user://" else "",entry[3])
		if presence=="missing":continue
		if presence=="unavailable":checkpoint_read_failures.append(entry[0]+" (unavailable)")
		elif presence=="unreadable" or not entry[1].load_from(path):checkpoint_read_failures.append(entry[0]+" (unreadable)")
	if checkpoint_read_failures.is_empty() and finale.started and not (story.available(state,wetland) and story.ended):
		checkpoint_read_failures.append("finale (prior investigation incomplete)")
	load_calibration_review(prefix)
	return checkpoint_read_failures.is_empty()
func checkpoint_read_notice() -> String:
	if checkpoint_read_failures.is_empty():return ""
	return "\n\nSTORAGE READ WARNING: Existing checkpoint could not be loaded: "+", ".join(checkpoint_read_failures)+". No investigation records have been replaced. Retry loading, or explicitly confirm starting fresh to replace them."
func retry_loading_checkpoint() -> void:
	if load_checkpoint_records():
		reconcile_forensic_consequences()
		story_flow.stage_meeting()
	show_main_menu()
# Only the explicit fresh-case confirmation calls this. Recreate every case
# progress record together before saving any of them; preferences are separate.
func reset_case_records() -> void:
	leave_finale_scene()
	finale_mode=false;finale_review_from_title=false
	state=preload("res://scripts/case_state.gd").new()
	wetland=preload("res://scripts/wetland_state.gd").new()
	story=preload("res://scripts/story_state.gd").new()
	story_flow=preload("res://scripts/story_flow.gd").new(self,story)
	finale=preload("res://scripts/finale_state.gd").new()
	finale_flow=preload("res://scripts/finale_flow.gd").new(self,finale)
	relationships=preload("res://scripts/relationship_state.gd").new()
	reactions=preload("res://scripts/reactive_conversations.gd").new(self,relationships)
	forensics=preload("res://scripts/forensic_state.gd").new()
	calibration=preload("res://scripts/calibration_state.gd").new()
	calibration_flow=preload("res://scripts/calibration_flow.gd").new(self,calibration)
	calibration_context=false;calibration_dirty=false;calibration_read_warning="";calibration_save_warning=""
	social=preload("res://scripts/social_state.gd").new()
	forensic_context=false;forensic_hint_anchor=Vector3.ZERO
	question_announced=false;social_save_elapsed=0;offer_elapsed=0
	stalled=0;search_distance=0;hint_tier=0;failed_interactions=0
	if is_instance_valid(observer):
		observer.case_state=state;observer.record=social
		# Keep the observer aligned with the existing player's action serial.
		if is_instance_valid(player):observer.previous_serial=player.suspicious_actions
func confirmed_fresh_records() -> void:
	checkpoint_read_failures.clear()
	reset_case_records()
	calibration_dirty=true
func restart_case() -> void:
	confirmed_fresh_records()
	story_flow.stage_meeting()
	if location!="metro":await change_location("metro")
	player.position=Vector3(-8.5,.1,5.5);player.velocity=Vector3.ZERO;player.yaw=0;player.pitch=-.32
	player.set_crouched(false)
	write_case_snapshot()
	show_main_menu()

# Write all independent existing records, preserving each prior durable file
# on failure. Do not let a later success mask an incomplete multi-record reset.
# The explicit retry writes current in-memory progress; it never resets it.
func write_case_snapshot(prefix: String="user://") -> bool:
	if not checkpoint_read_failures.is_empty():return false
	var failures: Array[String]=[]
	# As in ordinary lab saves, apply the existing consequences only once
	# the lab report is durable. The dependent records are then saved below,
	# so recovery has the same result before and after a reload.
	if forensics.save_to(prefix+"forensics.json"):reconcile_forensic_consequences(false)
	else:failures.append("forensics")
	for entry in [["case",state],["wetland",wetland],["social",social],["story",story],["relationships",relationships],["finale",finale]]:
		if not entry[1].save_to(prefix+entry[0]+".json"):failures.append(entry[0])
	if calibration_dirty and not persist_calibration(prefix):failures.append("calibration")
	reset_save_failures=failures
	save_warning="Progress is session-only; storage write failed." if "case" in failures else ""
	social_warning="Suspicion/exercise changes are session-only; storage write failed." if "social" in failures else ""
	forensic_warning="Laboratory findings are session-only; storage write failed." if "forensics" in failures else ""
	story_flow.save_warning="Story decisions are session-only; storage write failed." if "story" in failures else ""
	finale_flow.save_warning="The Last Ledger progress is session-only; storage write failed." if "finale" in failures else ""
	return failures.is_empty()
func reset_storage_notice() -> String:
	if reset_save_failures.is_empty():return ""
	return "\n\nSTORAGE WARNING: Could not save: "+", ".join(reset_save_failures)+". This investigation may be only partly saved; older progress may return after reload. Retry saving from Pause or the main menu before closing."
func record_storage_result(record_name: String, ok: bool) -> void:
	# A later individual write does not prove that the entire checkpoint is coherent.
	if not ok and record_name not in reset_save_failures:reset_save_failures.append(record_name)
func retry_case_snapshot() -> void:
	write_case_snapshot()
	if playing:show_pause()
	else:show_main_menu()
func interact(id: String) -> void:
	if is_instance_valid(finale_stage) or not checkpoint_read_failures.is_empty():return
	# These are the existing physical colliders, only in explicit Last Ledger
	# play mode. Prior investigations remain accessible in legacy revisit mode.
	if finale_mode and finale.started and chapter_three_completed():
		var source := ""
		if location=="metro" and id=="batista":source="referral"
		elif location=="metro" and id=="lab":source="ledger"
		elif location=="apartment" and id=="home_phone":source="account"
		if not source.is_empty() and finale_flow.offer_source(source):return
	if id in ["lab_microscope","trace_packet","lab_computer"]:
		open_forensics({"lab_microscope":"scope","trace_packet":"object","lab_computer":"records"}[id],id=="lab_computer");return
	# A new physical task supersedes the optional lab hint.
	if forensic_context:hint_tier=0
	forensic_context=false
	if is_instance_valid(routines):routines.face_speaker(id)
	if id in ["batista","debra","masuka","doakes","quinn","rita"] and story_flow.conversation(id):return
	if "callback" in story.evidence:
		if id=="lab":story_flow.laboratory();return
		if id=="home_phone":story_flow.telephone();return
		if id=="home_notes":story_flow.personal_notes();return
	if wetland.definition.documents.has(id):open_document(id);return
	match id:
		"wetland_travel":travel_brief()
		"wetland_escort":show_panel("QUINN / SURVEY ACCESS",Lines.text("quinn_trail"),[action("Request supervised access",request_wetland_escort),action("Return to the trail",close_panel)])
		"wetland_return":show_panel("LEAVE MILE NINE","Return to Miami Metro? Your field observations and custody finding stay recorded. The bank remains available for another visit.",[action("Return to Miami Metro",change_location.bind("metro")),action("Stay at the scene",close_panel)])
		"exercise_file":exercise_file()
		"exercise_exit":exercise_exit()
		"debra", "doakes", "batista", "masuka": talk(id)
		"matthews": show_panel("THOMAS MATTHEWS",Lines.text("matthews_review"),[action("End conversation",close_panel)])
		"quinn": show_panel("JOEY QUINN",Lines.text("quinn_hello"),[action("End conversation",close_panel)])
		"lundy": show_panel("FRANK LUNDY",Lines.text("lundy_review"),[action("End conversation",close_panel)])
		"rita": show_panel("RITA",Lines.text("rita_home")+"\n\n"+Lines.text("dexter_rita"),[action("End conversation",close_panel)])
		"interview_door":
			if office.toggle_interview(): audio.cue("doorClose_1" if is_zero_approx(office.get_node("InterviewDoor").rotation.y) else "door")
			else: notify("Step clear of the door swing before opening or closing it.")
		"go_home": show_panel("LEAVE MIAMI METRO", "Return to Dexter's apartment? Case progress and controls stay on this device.",[action("Go home",change_location.bind("apartment")),action("Stay at Metro",close_panel)])
		"return_metro": change_location("metro")
		"home_notes": show_notebook()
		"home_phone": show_panel("TELEPHONE", "No new messages. The missing-sample investigation is recorded in your notebook.",[action("Put down receiver",close_panel)])
		"file", "sample", "lab", "transfer", "access", "duty": open_document(id)
func progress(event: String) -> bool:
	if not state.advance(event):
		failed_interactions += 1
		return false
	stalled = 0.0
	search_distance = 0.0
	hint_tier = 0
	failed_interactions = 0
	persist_case()
	return true
func persist_case() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=state.save_to("user://case.json")
	record_storage_result("case",ok)
	save_warning = "" if ok else "Progress is session-only; storage write failed."
# Optional R3 guidance belongs to the current work session, not the rest
# of a player's investigation after they close the workstation.
func forensic_hint_active() -> bool:
	return location=="metro" and state.stage==5 and forensic_context and not forensics.submitted and is_instance_valid(player) and forensic_hint_anchor.distance_squared_to(player.position)<=9.0

func current_hint_topic() -> String:
	if forensic_hint_active():return "forensics"
	if location=="swamp":return "swamp"
	if location=="archive":return "archive"
	if story.available(state,wetland):return "story"
	if state.stage==5 and not wetland.completed:return "field"
	return "case"

func next_hint_panel() -> Dictionary:
	var topic := current_hint_topic()
	var key := HintGuidance.progress_key(self, topic)
	# Asking repeatedly within one task reveals more, but actual progress
	# or a different context starts a new hint sequence.
	if key != hint_progress_key:
		hint_tier=0
		hint_progress_key=key
	var panel := HintGuidance.content(self, topic, hint_tier)
	if topic!="archive":hint_tier=mini(hint_tier+1,2)
	return panel

func show_hint() -> void:
	if not settings.hints_enabled: notify("Harry hints are disabled in Settings.");return
	if finale_mode and finale.started and chapter_three_completed():finale_flow.resume();return
	if is_instance_valid(harry):remove_child(harry);harry.queue_free()
	harry=preload("res://scripts/harry_memory.gd").new();add_child(harry)
	if not harry.appear(player):remove_child(harry);harry.queue_free();harry=null;notify("Step into a clear space for Harry to appear. His guidance is still available.")
	var panel := next_hint_panel()
	show_panel(panel.title,panel.body,[action("Thanks, Dad",close_panel)])
func notify(message: String) -> void:
	toast.text = message
	position_toast()
	toast.visible = not message.is_empty() and not is_instance_valid(modal)
	toast_seconds = 6.0
func _input(event: InputEvent) -> void:
	if transitioning:return
	if is_instance_valid(forensic_screen):
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:
			close_forensics();get_viewport().set_input_as_handled()
		return
	if is_instance_valid(cast_review):
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			close_cast_lineup()
			get_viewport().set_input_as_handled()
		return
	# A recorded modal owns both halves of the skip key, including held
	# key repeats, so the GUI cannot interpret an extra Space as acceptance.
	if event is InputEventKey and event.physical_keycode==KEY_SPACE and is_instance_valid(modal) and modal_speech_skip_reserved:
		if event.pressed and not event.echo and audio.voice.playing:audio.cancel_voice()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE and audio.voice.playing and (is_instance_valid(modal) or KEY_SPACE not in settings.bindings.values()):
			audio.cancel_voice()
			get_viewport().set_input_as_handled()
			return
		if not pending_binding.is_empty():
			var key: int = event.physical_keycode
			var target := pending_binding
			pending_binding = ""
			if key == KEY_ESCAPE: show_bindings("Change cancelled.",bindings_page)
			elif event.ctrl_pressed or event.alt_pressed or event.meta_pressed: show_bindings("System shortcuts cannot be assigned.",bindings_page)
			else: choose_binding(target,key)
			get_viewport().set_input_as_handled()
			return
		if scroll_modal_reader(event):
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_ESCAPE:
			if finale_flow.courtroom_review>0:finale_flow.end_courtroom_review();get_viewport().set_input_as_handled();return
			if finale_review_from_title:show_main_menu();get_viewport().set_input_as_handled();return
			match active_dialog:
				"PAUSED": close_panel()
				"LOCATION DIRECTORY": show_pause()
				"AUDIO SETTINGS", "KEYBINDINGS": show_settings()
				"SWAP CONTROLS?": show_bindings("Change cancelled.",bindings_page)
				"HOW TO INVESTIGATE":
					if playing: show_pause()
					else: show_main_menu()
				"SETTINGS":
					if playing: show_pause()
					else: show_main_menu()
				"ASSET CREDITS": show_about()
				"EPILOGUE / ON THE RECORD", "EPILOGUE / A PRIVATE DEBT":
					if playing:show_pause()
					else:show_main_menu()
				"ABOUT THE PREVIEW", "REOPEN THE CASE?", "ARCHIVE STEALTH EXERCISE": show_main_menu()
				_:
					if playing: show_pause()
			get_viewport().set_input_as_handled()
func _unhandled_input(event: InputEvent) -> void:
	if transitioning or not playing or is_instance_valid(finale_stage) or is_instance_valid(modal) or is_instance_valid(cast_review) or is_instance_valid(forensic_screen): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and player.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("interact"):
		var hit: Dictionary = player.focus_hit()
		if not hit.is_empty(): interact(hit.id)
		else: failed_interactions += 1
	if event.is_action_pressed("notebook"): show_notebook()
	if event.is_action_pressed("hint"): show_hint()
# The notebook compares accounts; the physical apartment notes handle
# assessment and preparation. The callback introduces each valid source.
func story_objective() -> String:
	var home:=location=="apartment"
	if story.ended:return "Case complete. Free to revisit your records."
	if not story.outcome.is_empty():
		if "batista" not in story.reactions:return "Return to Miami Metro to speak to Batista." if home else "Speak to Batista about the interview."
		if "rita" not in story.reactions:return "Check in with Rita." if home else "Return home and check in with Rita."
		return "Open your personal notes to close the evening." if home else "Return home to review your personal notes."
	if not story.approach.is_empty():
		return "Return to Miami Metro for the arranged interview." if home else "Meet Quinn in the southeast interview room."
	if story.compared:
		if story.reviewed:return "Prepare for the interview in your personal notes." if home else "Return home to prepare for the interview in your personal notes."
		return "Review your interpretation in your personal notes." if home else "Return home to review your interpretation in your personal notes."
	if story.evidence.is_empty():return "Return to Miami Metro to check in with Batista." if home else "Check in with Batista about the follow-up."
	if story.evidence.size()==story.definition.documents.size():return "Compare the collected accounts in the story notebook."
	# Name the interaction targets, but not the contents or conclusions.
	if home:
		if "voicemail" not in story.evidence:return "Listen to the answering machine."
		return "Return to Miami Metro for the remaining accounts."
	if "trace_review" not in story.evidence:return "Review the retained record at the laboratory bench."
	if "quinn_account" not in story.evidence:return "Speak with Quinn about the callback."
	return "Return home to listen to the answering machine."

func original_case_objective(home: bool = false) -> String:
	# A premature trip home should not erase the active custody or field task.
	if state.stage==5:
		if wetland.finding and not wetland.completed:
			return "Return to Miami Metro to file the field follow-up with Batista." if home else "File the field follow-up with Batista."
		if wetland.lead_ready(state):
			return "Return to Miami Metro to review the Mile Nine travel briefing." if home else "Review the Mile Nine travel briefing."
		return "Return to Miami Metro to read the field-origin record on the laboratory bench." if home else "Read the field-origin record on the laboratory bench."
	if state.accused and not state.corrected:
		return "Return to Miami Metro to revisit the evidence for your correction." if home else "Revisit the record before closing the case."
	if state.stage==4:
		return "Return to Miami Metro to submit your supported finding." if home else "Submit your supported finding."
	if state.stage==3:
		return "Review your comparisons in the notebook, then return to Miami Metro." if home else "Review your comparisons in the notebook."
	if state.stage==0:
		return "Return to Miami Metro to begin with the case file." if home else "Begin with the case file."
	return "Return to Miami Metro to gather records and compare them in the notebook." if home else "Gather records and compare them in the notebook."

func mission_status() -> String:
	# Read the existing checkpoints; this display never changes the active
	# objective, reveals uncollected records or selects an interpretation.
	if finale_mode and finale.started and chapter_three_completed():
		var objective := "Review the current decision in the Last Ledger notebook." if finale.compared else "Record the three independent sources (%d / 3)." % finale.evidence.size()
		if not finale.route.is_empty():objective="Continue the Last Ledger decision from Pause or the notebook."
		if campaign_completed():objective="The Last Ledger is complete. Revisit your records or return to title."
		return location.to_upper()+" / THE LAST LEDGER\n"+objective+"\n[%s] Notebook / Esc Pause" % settings.key_label("notebook")
	var controls := "[%s] Notebook / Esc Pause%s" % [settings.key_label("notebook")," / [%s] Ask Dad" % settings.key_label("hint") if settings.hints_enabled and hint_available() else ""]
	var title := "MIAMI METRO / THE MISSING SAMPLE"
	var objective := ""
	if location=="archive":
		return "ARCHIVE EXERCISE / "+("RETURN RECORD TO INTAKE" if social.exercise_carried else "SECURE THE DECOY RECORD")+"\nSouth intake is public. Beyond the line, use cover. Esc pauses."
	if location=="swamp":
		title="MILE NINE / FIELD FOLLOW-UP"
		controls="[%s] Notebook%s / Esc Pause" % [settings.key_label("notebook")," / [%s] Harry" % settings.key_label("hint") if settings.hints_enabled else ""]
		if wetland.completed:objective="Follow-up filed. Return when ready."
		elif wetland.finding:objective="Return to Miami Metro to file the follow-up."
		elif wetland.compared:
			objective="Review the screening note before revising your finding." if wetland.premature and "screening" not in wetland.evidence else "Review your findings in the notebook."
		elif "cooler_tag" in wetland.evidence and "survey_log" in wetland.evidence:objective="Compare the collected records in the field notebook."
		else:objective="Review field records. West trail open; ask Quinn about bank access."
	elif location=="apartment":
		title="DEXTER'S APARTMENT"
		if story.available(state,wetland):objective=story_objective()
		else:objective=original_case_objective(true)
	elif story.available(state,wetland):
		title="MIAMI METRO / THE SECOND SIGNATURE"
		objective=story_objective()
	else:
		if state.stage==5:title="MIAMI METRO / THE MISSING SAMPLE FILED"
		objective=original_case_objective()
	if webkit_compatibility_mode:controls+="\nLook: "+keyboard_look_keys()+" / click game for mouse"
	return title+"\n"+objective+"\n"+controls

func _process(delta: float) -> void:
	if not is_instance_valid(player): return
	if playing and not is_instance_valid(modal) and not is_instance_valid(cast_review) and not is_instance_valid(forensic_screen):
		if forensic_context and not forensic_hint_active():
			forensic_context=false
			hint_tier=0
		stalled += delta
		search_distance += player.velocity.length()*delta
	var hit: Dictionary = player.focus_hit() if player.active else {}
	var next_prompt := "[%s] %s" % [settings.key_label("interact"),hit.label] if not hit.is_empty() else ""
	if prompt.text != next_prompt:
		prompt.text = next_prompt
		layout_hud_label(prompt,800,200)
		position_hud_overlays()
	prompt.visible = not hit.is_empty()
	crosshair.visible = player.active
	status.visible = player.active
	var next_status := mission_status()
	if status.text != next_status:
		status.text = next_status
		layout_hud_label(status,870,260)
		if not voice_subtitle.text.is_empty(): position_toast()
	if not is_instance_valid(finale_stage) and location=="swamp" and office.initialized:office.update_audio(delta,player.active,1.0)
	audio.tick(delta,player.active,player.velocity.length()>.3,player.crouched,(location in ["archive","swamp"] and office.initialized and office.guard.awareness>10) or active_dialog.begins_with("INTERVIEW /"))
	if voice_subtitle.text != audio.voice_caption:
		voice_subtitle.text = audio.voice_caption
		position_toast()
	voice_subtitle.visible=not audio.voice_caption.is_empty()
	browser_elapsed += delta
	if browser_elapsed >= 0.1:
		browser_elapsed = 0.0
		sync_browser(active_dialog)
	# A readable document should not compete with the previous gameplay tip.
	# Pause its remaining display time while reading, so warnings are not lost.
	var reader_open := is_instance_valid(modal) or is_instance_valid(forensic_screen)
	if not reader_open: toast_seconds -= delta
	if toast_seconds <= 0: toast.text = ""
	toast.visible = not reader_open and not toast.text.is_empty()
	position_hud_overlays()

func sync_browser(dialog: String) -> void:
	active_dialog = dialog
	if not OS.has_feature("web"): return
	# Read-only browser metadata makes canvas state identifiable to assistive
	# tooling and integration tests without exposing state-changing commands.
	var snapshot := JSON.stringify({"stage":state.stage,"choices":visible_choices,"body":visible_body,"dialog":dialog,"interact":settings.key_label("interact"),"position":[player.position.x,player.position.y,player.position.z],"yaw":player.yaw,"pitch":player.pitch,"location":location,"evidence":state.evidence,"comparisons":state.comparisons,"trust":state.trust,"accused":state.accused,"corrected":state.corrected,"fps":Performance.get_monitor(Performance.TIME_FPS)})
	var identified: Dictionary = JSON.parse_string(snapshot)
	identified["camera_position"]=[player.camera.global_position.x,player.camera.global_position.y,player.camera.global_position.z]
	identified["crouched"]=player.crouched
	identified["third_person"]=player.third_person
	identified["avatar_visible"]=player.cast.visible
	identified["lean"]=player.lean
	identified["social"]=social.record()
	identified["wetland"]=wetland.record()
	identified["story"]=story.record()
	identified["finale"]=finale.record()
	identified["finale_scene"]=finale_scene_kind
	identified["finale_mode"]=finale_mode
	identified["finale_camera"]=str(get_viewport().get_camera_3d().name) if is_instance_valid(finale_stage) and is_instance_valid(get_viewport().get_camera_3d()) else ""
	identified["relationships"]=relationships.record()
	identified["routines"]=routines.snapshot() if is_instance_valid(routines) else {}
	identified["harry"]={"visible":is_instance_valid(harry) and not harry.dismissing,"opacity":harry.opacity if is_instance_valid(harry) else 0,"position":[harry.global_position.x,harry.global_position.y,harry.global_position.z] if is_instance_valid(harry) else []}
	identified["live_nodes"]=get_tree().get_node_count()
	identified["last_blocker"]=player.get_meta("last_blocker","")
	identified["player_active"]=player.active
	identified["browser_compatibility"]={"engine_family":browser_engine_family,"webkit_mode":webkit_compatibility_mode,"startup_msaa":browser_startup_msaa,"project_msaa":browser_project_msaa,"viewport_msaa":int(get_viewport().msaa_3d)}
	identified["forensics"]=forensics.record()
	identified["audio"]=audio.diagnostics()
	identified["workstation"]=forensic_screen.snapshot() if is_instance_valid(forensic_screen) else {}
	identified["performance"]={"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"objects":Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),"process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000,"physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000,"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}
	identified["doakes_visible"]=observer.sensor.can_see if is_instance_valid(observer) else false
	if location in ["archive","swamp"] and office.initialized:
		var guard=office.guard
		identified["guard"]={"position":[guard.position.x,guard.position.y,guard.position.z],"yaw":guard.rotation.y,"mode":guard.mode,"awareness":guard.awareness,"visible":guard.sensor.can_see,"last_known":[guard.sensor.last_known_position.x,guard.sensor.last_known_position.y,guard.sensor.last_known_position.z],"rays":guard.sensor.ray_count,"paths":office.navigation.path_requests,"path_failures":guard.failures_to_path}
	snapshot=JSON.stringify(identified)
	# Reuse the DOM interface instead of compiling a new eval script every 100ms.
	if browser_canvas==null:browser_canvas=JavaScriptBridge.get_interface("document").getElementById("canvas")
	browser_canvas.setAttribute("data-game-state",snapshot)
	browser_canvas.setAttribute("aria-label","Homicidal Tendencies: "+dialog)

func hint_available() -> bool:
	return stalled >= 60 and (search_distance > 8 or failed_interactions >= 2)

func change_location(destination: String) -> void:
	if is_instance_valid(finale_stage):return
	if destination not in ["metro","apartment","archive","swamp"]: return
	if destination=="swamp" and not wetland.lead_ready(state):return
	if transitioning:return
	transitioning=true;player.active=false
	forensic_context=false
	hint_tier=0
	if is_instance_valid(harry):remove_child(harry);harry.queue_free();harry=null
	if is_instance_valid(routines):remove_child(routines);routines.queue_free();routines=null
	audio.cue("door")
	close_panel(false)
	notify("Travelling to Mile Nine..." if destination=="swamp" else "Returning to "+destination.capitalize()+"...")
	if is_instance_valid(observer):remove_child(observer);observer.queue_free();observer=null
	remove_child(office)
	office.queue_free()
	location = destination
	audio.set_room(location)
	var scene_path="res://scripts/wetland.gd" if destination=="swamp" else "res://scripts/archive_exercise.gd" if destination=="archive" else "res://scripts/apartment.gd" if destination=="apartment" else "res://scripts/office.gd"
	office = load(scene_path).new()
	office.name="ArchiveExercise" if destination=="archive" else "Office" if destination=="metro" else "Apartment"
	add_child(office)
	player.position = Vector3(-6,.1,4.8) if destination=="archive" else Vector3(-5.5,.1,5.4) if destination == "apartment" else Vector3(3.6,.1,9.5)
	if destination=="swamp":player.position=Vector3(0,.2,12)
	player.velocity = Vector3.ZERO
	player.yaw = 0
	player.pitch = -.15
	player.set_crouched(false)
	if destination in ["archive","swamp"]:
		await office.initialize(player,social)
		if is_instance_valid(office) and location=="archive":office.guard.caught.connect(exercise_caught)
		if is_instance_valid(office) and location=="swamp":office.guard.caught.connect(wetland_caught)
	else:
		story_flow.stage_meeting()
		setup_routines()
		setup_observer()
	if destination!="archive":wetland.location=destination;persist_wetland()
	transitioning=false
	close_panel()

func setup_observer() -> void:
	if location!="metro":return
	for actor in get_tree().get_nodes_in_group("miami_metro_cast"):
		if office.is_ancestor_of(actor) and actor.get_meta("cast_id","")=="doakes":
			observer=preload("res://scripts/doakes_observer.gd").new()
			observer.target=player;observer.actor=actor;observer.record=social;observer.case_state=state
			observer.previous_serial=player.suspicious_actions
			observer.changed.connect(persist_social)
			add_child(observer)
			break
func setup_detection() -> void:
	detection_panel=PanelContainer.new();detection_panel.position=Vector2(985,22);detection_panel.custom_minimum_size=Vector2(425,100)
	var style := StyleBoxFlat.new();style.bg_color=Color("172d30");style.content_margin_left=16;style.content_margin_right=16;style.content_margin_top=12;style.content_margin_bottom=12
	detection_panel.add_theme_stylebox_override("panel",style);detection_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(detection_panel)
	var column := VBoxContainer.new();detection_panel.add_child(column)
	detection_text=Label.new();detection_text.add_theme_font_size_override("font_size",20);column.add_child(detection_text)
	detection_bar=ProgressBar.new();detection_bar.custom_minimum_size=Vector2(385,12);detection_bar.show_percentage=false;column.add_child(detection_bar)
	detection_detail=Label.new();detection_detail.add_theme_font_size_override("font_size",16);detection_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(detection_detail)
	detection_panel.visible=false
func _physics_process(delta: float) -> void:
	if not checkpoint_read_failures.is_empty() or is_instance_valid(finale_stage):return
	# A persisted narrative decision establishes scrutiny without replaying one-off penalties.
	if story.rash:social.scrutiny=maxf(social.scrutiny,.5)
	if story.outcome=="leverage":
		social.scrutiny=maxf(social.scrutiny,1.0 if story.repaired else 2.0)
		if location=="metro":social.suspicion=maxf(social.suspicion,10.0 if story.repaired else 30.0)
	if player==null:return
	var active: bool=playing and player.active and not is_instance_valid(modal) and not is_instance_valid(cast_review)
	if is_instance_valid(routines):
		routines.enabled=active
		offer_elapsed+=delta if active else 0
		if offer_elapsed>=12 and routines.ready_for_work:
			offer_elapsed=0;reactions.offer_nearby()
	if is_instance_valid(observer):observer.enabled=active
	if location=="archive" and office.initialized:
		office.guard.enabled=active and not social.exercise_caught
		if active and office.guard.awareness>.05 and not social.exercise_seen:
			social.exercise_seen=true;social.dirty=true;persist_social()
	if location=="swamp" and office.initialized:
		office.guard.enabled=active
		if wetland.escorted and not office.guard.authorized:
			office.guard.authorized=true;office.guard.awareness=0;office.guard.change_mode("Returning")
		if active and office.guard.awareness>.05 and not wetland.seen:wetland.seen=true;persist_wetland()
	if active and social.question_pending and not question_announced and location=="metro":
		question_announced=true;notify("Doakes wants an explanation. Speak with him; the case remains available.")
	if not social.question_pending:question_announced=false
	social_save_elapsed+=delta
	if social_save_elapsed>5:
		social_save_elapsed=0
		if social.dirty:persist_social()
	update_detection(active)
func update_detection(active: bool) -> void:
	detection_panel.visible=false
	if not active:return
	if location in ["archive","swamp"] and office.initialized:
		var guard=office.guard
		if guard.awareness<=.05 and guard.mode in ["Patrolling","Observing"]:return
		detection_panel.visible=true;detection_bar.value=guard.awareness
		detection_text.text="OBSERVER / %s / %d%%" % [guard.mode.to_upper(),roundi(guard.awareness)]
		detection_detail.text="In view - reach cover before 100%." if guard.sensor.can_see else "Out of view - observer checks the last seen area."
		if location=="swamp":detection_text.text="QUINN / %s / %d%%" % [guard.mode.to_upper(),roundi(guard.awareness)]
		if location=="archive" and guard.sensor.can_see and player.position.z>=1 and guard.mode not in ["Alerted","Pursuing"]:detection_detail.text="Public intake - suspicion eases while the observer finishes checking."
	elif location=="metro" and (social.question_pending or (social.suspicion>1 and is_instance_valid(observer) and observer.sensor.can_see)):
		detection_panel.visible=true;detection_bar.value=social.suspicion
		detection_text.text="DOAKES / %s / %d%%" % ["QUESTIONING" if social.question_pending else "SUSPICIOUS",roundi(social.suspicion)]
		detection_detail.text="Scrutiny %.1f / 5. Explain your work or return to legitimate tasks." % social.scrutiny
func persist_social() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=social.save_to()
	record_storage_result("social",ok)
	social_warning="" if ok else "Suspicion/exercise changes are session-only; storage write failed."
	if not social_warning.is_empty():notify(social_warning)
func open_forensics(page: String="records", physical_computer:bool=false) -> void:
	audio.cancel_voice(); audio.cue("computer" if page=="records" else "scope")
	close_panel(false);close_forensics(false)
	calibration_context=physical_computer and calibration_available()
	forensic_context=location=="metro" and state.stage==5 and not forensics.submitted
	forensic_hint_anchor=player.position
	hint_tier=0
	player.active=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	forensic_screen=preload("res://scripts/forensic_workspace.gd").new()
	canvas.add_child(forensic_screen);forensic_screen.initialize(self,forensics,page)
	sync_browser("FORENSICS / "+page.to_upper())
func close_forensics(resume_game: bool=true) -> void:
	if is_instance_valid(forensic_screen):canvas.remove_child(forensic_screen);forensic_screen.queue_free()
	forensic_screen=null
	if resume_game:close_panel()
# The optional archive record is independent. Its unreadable data never
# blocks the existing campaign, and is not overwritten by a generic retry.
func calibration_available()->bool:
	return playing and location=="metro" and state.stage==5 and not finale_mode and checkpoint_read_failures.is_empty()
func open_calibration_review()->void:
	if not calibration_available() or not calibration_context:return
	close_forensics(false)
	forensic_context=false
	calibration_flow.overview()
func load_calibration_review(prefix:String="user://") -> void:
	var path:=prefix+"calibration.json"
	var candidate=preload("res://scripts/calibration_state.gd").new()
	var presence:=CheckpointIO.record_presence(path,candidate.KEY if prefix=="user://" else "",false)
	if presence!="missing" and (presence!="present" or not candidate.load_from(path)):
		calibration_read_warning="OPTIONAL RECORD WARNING: The calibration review could not be loaded. Existing campaign records are unaffected. Retry loading before editing this review."
		return
	calibration=candidate;calibration_flow.state=calibration
	calibration_read_warning="";calibration_save_warning="";calibration_dirty=false
func persist_calibration(prefix:String="user://") -> bool:
	if not calibration_read_warning.is_empty():return false
	var ok:bool=calibration.save_to(prefix+"calibration.json")
	calibration_dirty=not ok
	calibration_save_warning="" if ok else "OPTIONAL RECORD WARNING: The review is session-only. Retry saving before closing."
	return ok

func persist_forensics() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=forensics.save_to()
	record_storage_result("forensics",ok)
	forensic_warning="" if ok else "Laboratory findings are session-only; storage write failed."
	if not forensic_warning.is_empty():notify(forensic_warning);return
	reconcile_forensic_consequences()
func reconcile_forensic_consequences(persist_records: bool=true) -> void:
	var changed:=false
	for event in ["returned","corrected"]:
		if (event=="returned" and not forensics.rejected) or (event=="corrected" and not forensics.corrected):continue
		for id in ["batista","masuka"]:
			changed=relationships.respond(id+":forensic_"+event,event=="corrected") or changed
		if social.forensic_result(event) and persist_records:persist_social()
	if changed and persist_records:reactions.persist()
func forensic_conversation(id: String) -> void:
	var text: String
	if forensics.corrected:text=Lines.text(id+"_lab_corrected")
	elif forensics.rejected:text=Lines.text(id+"_lab_rejected")
	elif forensics.submitted:text=Lines.text(id+"_lab_submitted")
	else:text={"masuka":Lines.text("masuka_pending_lab"),"batista":Lines.text("batista_pending_lab"),"debra":Lines.text("debra_pending_lab"),"doakes":Lines.text("doakes_pending_lab")}[id]

	show_panel(id.to_upper()+" / R3 ADDENDUM",text,[action("Review laboratory comparisons",open_forensics.bind("report")),action("End conversation",close_panel)])
func discuss_doakes() -> void:
	social.question_pending=true
	var choices=[action("Brush off Doakes's question",answer_doakes.bind(false))]
	if not state.evidence.is_empty():choices.push_front(action("Explain the recorded case work",answer_doakes.bind(true)))
	choices.append(action("Return to conversation",talk.bind("doakes")))
	show_panel("DOAKES / PROFESSIONAL SCRUTINY",Lines.text("doakes_scrutiny")+"\n\nA documented explanation can calm the conversation. It does not erase an outstanding allegation or Batista's report requirements.",choices)
func answer_doakes(explain_work: bool) -> void:
	if explain_work and state.evidence.is_empty():return
	social.answer(explain_work);persist_social()
	show_panel("DOAKES / RESPONSE",Lines.text("doakes_satisfied") if explain_work else Lines.text("doakes_unsatisfied"),[action("End conversation",close_panel)])
func exercise_brief() -> void:
	if not checkpoint_read_failures.is_empty():show_main_menu();return
	var text="OPTIONAL ARCHIVE OBSERVATION EXERCISE\n\nSecure the sealed decoy record at the north desk, then return it to intake in the south. Quinn is acting as the observer. South of the marked line is the public intake area. Beyond it, stay out of his sight: west cabinets give tall cover; east counters require timing and crouching. Watch his facing, break line of sight and use the existing peek/camera controls.\n\nAt 100% he alerts and follows his last sighting. If he reaches you, the exercise halts and you can retry. This does not change Missing Sample evidence or Batista trust. Patrols restart on entry; your record and any secured file remain saved."
	if social.exercise_carried:text+="\n\nSaved objective: the decoy record is already secured. Return it to intake."
	if social.exercise_completed:text+="\n\nPrevious completion recorded / "+("unobserved" if social.exercise_unobserved else "observed")
	var fresh: bool=social.exercise_caught or (social.exercise_completed and not social.exercise_carried)
	show_panel("ARCHIVE STEALTH EXERCISE",text,[action("Retry exercise" if social.exercise_caught else "Enter exercise",enter_exercise.bind(fresh)),action("Back",show_main_menu)])
func enter_exercise(retry: bool=false) -> void:
	if retry:
		social.exercise_carried=false;social.exercise_seen=false;social.exercise_caught=false;social.dirty=true;persist_social()
	playing=true
	change_location("archive")
func exercise_caught() -> void:
	if social.exercise_caught:return
	social.exercise_caught=true;social.exercise_carried=false;social.exercise_seen=true;social.exercise_catches+=1;social.dirty=true;persist_social()
	show_panel("EXERCISE HALTED",Lines.text("quinn_training")+"\n\nYour Missing Sample investigation is unchanged.",[action("Retry exercise",enter_exercise.bind(true)),action("Return to Miami Metro",change_location.bind("metro"))])
func exercise_file() -> void:
	if social.exercise_carried:
		show_panel("RECORD SECURED","Return the sealed decoy record to intake at the south desk.",[action("Continue",close_panel)])
	else:show_panel("SEALED DECOY RECORD","The exercise record is here. Secure it and return to intake; the observer is still on patrol when you close this reader.",[action("Secure the decoy record",secure_exercise_file),action("Leave it",close_panel)])
func secure_exercise_file() -> void:
	social.exercise_carried=true;social.dirty=true;persist_social();office.file_visual.visible=false;close_panel()
func exercise_exit() -> void:
	if not social.exercise_carried:
		show_panel("ARCHIVE INTAKE","The decoy record remains at the north archive desk. You can continue the exercise or leave at any time.",[action("Continue exercise",close_panel),action("Return to Miami Metro",change_location.bind("metro"))]);return
	social.exercise_carried=false;social.exercise_completed=true;social.exercise_unobserved=social.exercise_unobserved or not social.exercise_seen;social.dirty=true;persist_social()
	show_panel("EXERCISE COMPLETE","Intake logged the sealed decoy record.\n\n"+("Unobserved approach: no visual suspicion was recorded." if not social.exercise_seen else "Completed after observation. Try the other cover route for an unobserved result.")+"\n\nYour investigation and controls are unchanged.",[action("Try another approach",enter_exercise.bind(true)),action("Return to Miami Metro",change_location.bind("metro"))])

func persist_wetland() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=wetland.save_to()
	record_storage_result("wetland",ok)
	if not ok:notify("Field notes are session-only; storage write failed.")
func travel_brief() -> void:
	if not wetland.lead_ready(state):
		show_panel("FIELD TRAVEL / LEAD REQUIRED","Read the field-origin supplement on the west laboratory bench, together with the custody request and independent analysis. Establish why Mile Nine relates to B-17 before taking the trip.",[action("Stay at Metro",close_panel)]);return
	show_panel("MILE NINE / FOLLOW-UP","The field supplement links B-17's collection site to an unverified empty cooler marked R3. Check the container against the survey record; this does not overturn the custody correction at Metro.\n\nA short trip takes you to the open western trail. Quinn holds the unstable eastern bank. Use cover if you enter it unobserved; if challenged, request an escort. You can return from the service boardwalk at any time.\n\nProgress saves at travel and discoveries. Reloading resumes at the safe access point, with records intact.",[action("Travel to Mile Nine",change_location.bind("swamp")),action("Stay at Metro",close_panel)])
func show_wetland_notebook() -> void:
	var sections: Array = []
	var overview: Array = [notebook_row("%d recorded" % wetland.evidence.size(),"FOLLOW-UP FILED" if wetland.completed else "FIELD RECORD")]
	overview.append(notebook_row("Bank approach: "+("supervised inspection" if wetland.escorted else "observed" if wetland.seen else "unobserved so far")))
	if wetland.completed: overview.append(notebook_row("MILE NINE FOLLOW-UP FILED. Original Missing Sample outcome preserved."))
	sections.append(notebook_section("FIELD STATUS",overview))
	var records: Array = []
	for id in wetland.evidence:
		var document: Dictionary = wetland.definition.documents[id]
		records.append(notebook_row(document.fact,document.title+" / "+document.date))
	if records.is_empty(): records.append(notebook_row("No field evidence recorded."))
	sections.append(notebook_section("CONFIRMED RECORDS / FIELD FOLLOW-UP",records))
	var comparison_label := "Compare cooler tag and survey log"
	sections.append(notebook_section("COMPARISON READINESS",[notebook_row(ComparisonProgress.description(comparison_label,wetland.comparison_progress()))]))
	var interpretations: Array = []
	if wetland.compared: interpretations.append(notebook_row("The protected R3/C9 tag and independent retrieval log identify the same container before the Q442 dispatch. Consider whether this supports a dumped sample or an unrelated survey container.","RECORDED COMPARISON"))
	else: interpretations.append(notebook_row("The empty cooler is an unresolved lead. Match independent identifiers and dates before deciding."))
	if wetland.premature: interpretations.append(notebook_row("Earlier dumping claim corrected after additional verification." if wetland.finding else "Your early dumping claim needs correction: obtain the screening note before revising the finding. Quinn will require verification of any further claim."))
	if wetland.finding: interpretations.append(notebook_row("Supported interpretation recorded: the survey cooler does not establish removal of Q442. Return to Batista for the follow-up report."))
	sections.append(notebook_section("INTERPRETATIONS / NOT AUTOMATIC FACTS",interpretations))
	var choices=[action(comparison_label,compare_wetland),action("Finding: unrelated survey container",conclude_wetland),action("Claim: Q442 was dumped here",premature_wetland)]
	if not recorded_document_ids("field").is_empty():choices.append(action("Review recorded documents",show_recorded_documents.bind("field")))
	choices.append(action("Close notebook",close_panel))
	if location!="swamp":choices.append(action("Original Missing Sample notebook",show_notebook))
	if not reset_save_failures.is_empty():sections.append(notebook_section("LOCAL RECORD",[notebook_row(reset_storage_notice().strip_edges())]))
	show_notebook_panel("MILE NINE / NOTEBOOK",sections,choices)
func compare_wetland() -> void:
	if wetland.compare():persist_wetland();show_wetland_notebook()
	else:show_panel("COMPARISON NEEDS RECORDS","Examine the protected cooler tag and the survey retrieval log. Neither a track nor an empty container supplies both identifiers and dates.",[action("Back to field notebook",show_wetland_notebook)])
func conclude_wetland() -> void:
	if wetland.conclude():persist_wetland();show_wetland_notebook()
	else:show_panel("FINDING NEEDS SUPPORT","Compare the actual tag and independent survey log first. If you already made a dumping allegation, also examine the sealed screening packet to support its correction.",[action("Back to field notebook",show_wetland_notebook)])
func premature_wetland() -> void:
	if wetland.finding:show_wetland_notebook();return
	wetland.premature=true;persist_wetland()
	show_panel("UNSUPPORTED FIELD CLAIM",Lines.text("quinn_claim")+"\n\nYou can still investigate every clue and correct this finding.",[action("Review the field notebook",show_wetland_notebook)])
func wetland_caught() -> void:
	wetland.catches+=1;wetland.seen=true;wetland.escorted=true;persist_wetland()
	office.guard.enabled=false
	show_panel("QUINN / BANK CLOSURE",Lines.text("quinn_bank")+"\n\nThe survey log remains on the eastern field desk. No evidence is removed and your investigation stays available. You may also return to Metro and revisit later.",[action("Accept the supervised inspection",close_panel)])
func request_wetland_escort() -> void:
	wetland.escorted=true;persist_wetland();office.guard.enabled=false;close_panel()
func submit_wetland() -> void:
	if not wetland.finding or location!="metro":return
	wetland.completed=true;persist_wetland()
	show_panel("MILE NINE / FOLLOW-UP FILED",Lines.text("batista_field")+"\n\nMILE NINE FOLLOW-UP COMPLETE.\nThe original Missing Sample case and any trust correction remain unchanged.\n\n"+Lines.text("batista_field_callback"),[action("End conversation",close_panel)])
