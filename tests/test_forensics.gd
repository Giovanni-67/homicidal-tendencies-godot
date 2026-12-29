extends SceneTree
const State=preload("res://scripts/forensic_state.gd")
var failures:=0
func check(ok: bool, why: String) -> void:
	if not ok:push_error(why);failures+=1
func reader_text(node: Node) -> String:
	var text: String = node.text if node is Label else ""
	for child in node.get_children():text+="\n"+reader_text(child)
	return text
func press_physical_key(code:Key)->void:
	var key:=InputEventKey.new();key.physical_keycode=code;key.keycode=code;key.pressed=true
	Input.parse_input_event(key);Input.flush_buffered_events();await process_frame
	key=key.duplicate();key.pressed=false
	Input.parse_input_event(key);Input.flush_buffered_events();await process_frame
func _initialize() -> void:call_deferred("verify")
func case_fingerprint(s: RefCounted) -> Array:
	return [s.stage,s.trust,s.accused,s.corrected,s.evidence.duplicate(),s.comparisons.duplicate(),s.notes.duplicate()]
func verify() -> void:
	var s=State.new()
	check(not s.load_from("user://absent-lab-test.json") and s.findings.is_empty(),"Legacy save without addendum remains fresh")
	check(not s.slide("r3",40,.64,0) and not s.slide("r3",400,.1,0),"Low resolution and blurred fields cannot yield a finding")
	check(not s.slide("r3",400,.64,2),"A mismatched visual observation is not recorded as fact")
	check(not s.inspect(90,2.5) and not s.inspect(0,1),"Edge-on and distant labels cannot be transcribed")
	check(not s.report("survey") and not s.compare("morphology"),"Documents alone cannot produce laboratory deductions")
	for order in [["photos","obverse","r3_slide","reverse","control_slide"],["control_slide","reverse","photos","r3_slide","obverse"]]:
		s=State.new()
		for id in order:
			var ok: bool
			if id=="r3_slide":ok=s.slide("r3",400,.64,0)
			elif id=="control_slide":ok=s.slide("control",400,.32,1)
			elif id=="obverse":ok=s.inspect(0,2)
			elif id=="reverse":ok=s.inspect(180,2)
			else:ok=s.add(id)
			check(ok,"Finding obtainable in either order: "+id)
		check(not s.add("photos"),"Repeated examination does not duplicate evidence")
		check(s.report("blood") and not s.report("blood"),"Unsupported conclusion is recoverable and penalized only once")
		check(s.compare("provenance") and s.compare("morphology"),"Both evidence chains can be compared independently")
		check(s.report("survey") and s.corrected,"Documented correction is always available after an unsupported draft")
		check(not s.report("survey"),"Filed report cannot be submitted repeatedly")
		check(s.save_to("user://forensic-test.json"),"Native checkpoint writes")
		var loaded=State.new();check(loaded.load_from("user://forensic-test.json") and loaded.record()==s.record(),"Exact findings, comparisons and consequences survive reload")
		var invalid=s.record().duplicate(true);invalid.findings=["photos"];check(not loaded.restore(invalid) and loaded.record()==s.record(),"Invalid partial checkpoint cannot erase valid progress")
		invalid=s.record().duplicate(true);invalid.corrected=false;check(not loaded.restore(invalid),"Contradictory correction flag rejected")
	var social=load("res://scripts/social_state.gd").new()
	check(social.forensic_result("returned") and social.scrutiny==.5,"Unsupported lab claim increases professional scrutiny")
	check(not social.forensic_result("returned") and social.scrutiny==.5,"Reload reconciliation is idempotent")
	check(social.forensic_result("corrected") and social.scrutiny==0,"Correction repairs scrutiny without an irreversible dead end")
	var legacy_social: Dictionary=social.record();legacy_social.erase("forensic_events")
	var file:=FileAccess.open("user://forensic-social-legacy-test.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy_social));file.close()
	var old_social=load("res://scripts/social_state.gd").new()
	check(old_social.load_from("user://forensic-social-legacy-test.json") and old_social.forensic_events.is_empty(),"Social saves from before this milestone load without migration")
	var game=load("res://scripts/metro.gd").new();root.add_child(game)
	await process_frame;await physics_frame
	var preserved=[case_fingerprint(game.state),game.story.record().duplicate(true),game.wetland.record().duplicate(true)]
	var initial_stage: int=game.state.stage
	var initial_scale: float=game.settings.text_scale
	# The documented pre-report mode is reference calibration only. Opening
	# any physical workstation route must not reveal retained R3 evidence.
	game.state.stage=0
	game.open_forensics("scope");await process_frame
	var locked=game.forensic_screen
	check(locked.slide_id=="control" and locked.widgets.slides.is_item_disabled(0),"Pre-report microscope offers reference calibration only")
	locked.switch_slide("r3")
	check(locked.slide_id=="control","Programmatic slide selection cannot bypass calibration-only mode")
	check(locked.widgets.object.disabled and locked.widgets.photos.disabled and locked.widgets.report.disabled and locked.widgets.harry.disabled,"Pre-report R3 navigation and hint controls remain unavailable")
	locked.select("object");await process_frame
	check(locked.viewport==null and not locked.widgets.has("record_label") and not ("C9 FIELD DUPLICATE" in reader_text(locked.content)),"Direct packet route must not render retained label or active controls before the report")
	locked.select("photos");await process_frame
	check(locked.photo_views.is_empty() and not locked.widgets.has("record_photos"),"Direct photo route must not load withheld case images before the report")
	locked.select("report");await process_frame
	check(not locked.widgets.has("submit_blood") and not locked.widgets.has("submit_survey") and not locked.widgets.has("compare_provenance"),"Locked report must not expose answer choices or comparison actions")
	# A previously inconsistent checkpoint or direct callback must not allow
	# a hidden decision even if all optional findings happened to be present.
	var protected_record=State.new()
	for id in State.FACTS:protected_record.add(id)
	var protected_before: Dictionary=protected_record.record().duplicate(true)
	locked.record=protected_record
	locked.compare("morphology");locked.compare("provenance");locked.submit("survey");locked.submit("blood")
	check(protected_record.record()==protected_before,"Pre-report callbacks cannot record comparisons or report decisions even with all findings present")
	locked.record=game.forensics
	locked.select("records");await process_frame
	var register := reader_text(locked.content)
	check(not ("C9" in register) and not ("Q442" in register) and not ("sediment" in register.to_lower()) and locked.widgets.has("original_lab") and locked.widgets.has("lab_notes"),"Pre-report register hides withheld identifiers while preserving physical laboratory reader and notebook")
	game.close_forensics(false)
	var saved_findings: Array = game.forensics.findings.duplicate()
	if not ("control_slide" in game.forensics.findings):game.forensics.add("control_slide")
	game.show_notebook()
	check("LABORATORY CALIBRATION" in game.visible_body and not ("LABORATORY ADDENDUM / R3" in game.visible_body) and not ("R3 laboratory comparisons" in game.visible_choices),"Earned calibration remains visible without activating the withheld addendum")
	game.forensics.findings.assign(saved_findings)
	game.close_panel(false)
	game.state.stage=5
	game.open_forensics("scope");await process_frame
	check(not game.player.active and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Workbench releases movement and mouse capture")
	check(game.forensic_screen.widgets.has("focus") and game.forensic_screen.widgets.has("magnification"),"Microscope has actual focus and power controls")
	check(not game.forensic_screen.widgets.object.disabled and not game.forensic_screen.widgets.photos.disabled and not game.forensic_screen.widgets.report.disabled and not game.forensic_screen.widgets.harry.disabled and not game.forensic_screen.widgets.slides.is_item_disabled(0),"Filing the original report unlocks all existing addendum interactions")
	var screen=game.forensic_screen
	# Opening or focusing the scope is not an observation. The answer must be
	# intentionally selected; its feedback belongs beside the controls.
	var original_forensics: RefCounted=game.forensics
	game.forensics=State.new();screen.record=game.forensics
	check(screen.observation<0 and screen.widgets.observation.get_item_text(0).begins_with("Choose") and screen.widgets.observation.is_item_disabled(0),"No answer is preselected when the optical bench opens")
	check(screen.widgets.record_slide.disabled,"Recording is unavailable until an explicit observation is chosen")
	check(screen.message.get_parent()==screen.widgets.record_slide.get_parent(),"Optical result feedback belongs beside the record action")
	check(screen.widgets.scope_resolution.text.begins_with("LOW POWER"),"Optical power feedback is readable next to the focus adjustment")
	var magnification: OptionButton=screen.widgets.magnification
	var response: OptionButton=screen.widgets.observation
	magnification.select(2);magnification.item_selected.emit(2)
	screen.widgets.focus.value=12
	check(screen.widgets.scope_resolution.text.contains("Adjust fine focus"),"400x without sufficient focus remains unresolved")
	screen.widgets.focus.value=64
	check(screen.widgets.scope_resolution.text.ends_with("Field resolved."),"Readout uses the same resolution gate as the actual optical finding")
	screen.record_slide()
	check(game.forensics.findings.is_empty(),"Even clearly resolved optics cannot grant a finding without an explicit answer")
	check(screen.message.text.contains("Choose"),"Missing choice is explained beside the record action")
	screen.widgets.focus.grab_focus()
	await press_physical_key(KEY_TAB)
	check(response.has_focus(),"Physical Tab moves from fine focus to the unanswered observation")
	await press_physical_key(KEY_ENTER)
	check(response.get_popup().visible and screen.observation<0 and response.get_popup().get_focused_item()==1,"Opening the answer menu highlights its first option but does not select it")
	await press_physical_key(KEY_DOWN);await press_physical_key(KEY_DOWN);await press_physical_key(KEY_ENTER)
	check(response.selected==3 and screen.observation==2,"Physical arrows and Enter deliberately select the third optical description")
	check(not screen.widgets.record_slide.disabled and response.get_node(response.focus_next)==screen.widgets.record_slide,"Explicit selection enables record and updates keyboard traversal")
	screen.widgets.record_slide.pressed.emit()
	check(game.forensics.findings.is_empty() and screen.message.text.contains("does not match"),"A deliberate incorrect answer is rejected with local feedback")
	response.select(1);response.item_selected.emit(1)
	screen.widgets.focus.value=15
	screen.widgets.record_slide.pressed.emit()
	check(game.forensics.findings.is_empty() and screen.message.text.contains("lacks fine detail"),"A correct answer at misaligned focus remains insufficient")
	screen.widgets.focus.value=64
	check(game.forensics.findings.is_empty(),"Adjusting focus cannot record automatically")
	screen.widgets.record_slide.pressed.emit()
	check(game.forensics.findings==["r3_slide"] and screen.message.text.begins_with("RECORDED"),"Only the deliberate supported observation records evidence")
	var earned_record: Dictionary=game.forensics.record().duplicate(true)
	screen.widgets.record_slide.pressed.emit()
	check(game.forensics.record()==earned_record and screen.message.text.contains("already"),"Repeated recording cannot duplicate an observation")
	screen.switch_slide("control");screen.widgets.focus.value=32
	check(response.selected==0 and screen.observation<0 and screen.widgets.record_slide.disabled and response.get_node(response.focus_next)==screen.widgets.close,"Slide switch resets the selected answer and skips disabled Record in keyboard order")
	screen.record_slide()
	check(game.forensics.record()==earned_record,"Changing to the reference slide cannot silently record an answer")
	response.select(2);response.item_selected.emit(2);screen.widgets.record_slide.pressed.emit()
	check(game.forensics.findings==["r3_slide","control_slide"],"Both slides still accept their intentionally chosen supported descriptions")
	var loaded_optics=State.new()
	check(loaded_optics.load_from("user://forensics.json") and loaded_optics.record()==game.forensics.record(),"Existing version-1 checkpoint persists deliberate observations exactly")
	screen.switch_slide("r3")
	check(screen.observation<0 and response.selected==0 and screen.message.text.contains("already"),"Revisiting earned slide clears the selection, preserves the finding")
	game.forensics=original_forensics;screen.record=game.forensics
	magnification.select(0);magnification.item_selected.emit(0);screen.widgets.focus.value=15
	screen.switch_slide("r3");screen.widgets.focus.value=61
	screen.switch_slide("control");screen.widgets.focus.value=24
	screen.switch_slide("r3")
	check(is_equal_approx(screen.focus_value,.61) and is_equal_approx(screen.widgets.focus.value,61.0),"Each slide retains its independent focus")
	check(screen.widgets.focus_readout.text.contains("61%"),"Focus value has a readable indicator")
	screen.switch_slide("control")
	check(is_equal_approx(screen.focus_value,.24),"Switching back restores the reference adjustment")
	check(screen.widgets.record_slide.has_theme_stylebox_override("focus"),"Workstation buttons have an explicit keyboard focus indicator")
	var slider: Control=screen.widgets.focus
	slider.grab_focus()
	check(slider.get_node(slider.focus_next)==screen.widgets.observation and slider.get_node(slider.focus_previous)==screen.widgets.magnification,"Keyboard traversal visits slider controls in displayed order")
	check(screen.widgets.focus_readout.get_theme_color("font_color")==Color("82470e"),"Focused adjustment also highlights its numeric readout")
	game.settings.text_scale=1.5
	screen.select("scope");await process_frame;await process_frame
	check(not screen.uses_stacked_layout(1280,1.5) and screen.uses_stacked_layout(1024,1.5),"Desktop enlarged view keeps specimen and controls together; narrower view stacks")
	check(screen.split_rows[0].vertical==screen.uses_stacked_layout(screen.get_viewport_rect().size.x,1.5) and screen.widgets.record_slide.get_theme_font_size("font_size")>=25,"Enlarged controls use the viewport-aware layout and text size")
	# Real layout regression: wrapped HBox actions used to become a 16px-wide
	# column of letters, pushing the workbench and footer below the viewport.
	# Exercise every tab at a 1280x800 logical viewport, rather than testing
	# the layout policy alone. The normal project scales its 1440x900 canvas.
	var original_logical_size:=root.content_scale_size
	root.content_scale_size=Vector2i(1280,800)
	await process_frame
	for page in ["scope","object","photos","records","report"]:
		screen.select(page)
		await process_frame
		await process_frame
		var visible_rect: Rect2=screen.get_viewport_rect()
		var close_rect: Rect2=screen.widgets.close.get_global_rect()
		check(visible_rect.size==Vector2(1280,800),"Compact layout regression actually uses 1280x800 logical viewport")
		check(visible_rect.encloses(screen.get_global_rect()) and visible_rect.encloses(screen.message.get_global_rect()),"Whole workbench and status remain in viewport at 150%: "+page)
		check(close_rect.size.x>200 and close_rect.size.y<100 and visible_rect.encloses(close_rect),"Close action retains a readable width and stays visible: "+page)
		for nav_id in ["scope","object","photos","records","report","harry"]:
			check(visible_rect.encloses(screen.widgets[nav_id].get_global_rect()),"Navigation stays visible: "+nav_id)
		if page=="scope":
			var record_rect: Rect2=screen.widgets.record_slide.get_global_rect()
			var result_rect: Rect2=screen.message.get_global_rect()
			var focus_rect: Rect2=screen.widgets.focus.get_global_rect()
			var resolution_rect: Rect2=screen.widgets.scope_resolution.get_global_rect()
			check(visible_rect.encloses(record_rect) and visible_rect.encloses(resolution_rect) and result_rect.position.x==record_rect.position.x and result_rect.position.y-record_rect.end.y<20,"At 150% result stays immediately under Record inside viewport")
			check(resolution_rect.position.x==focus_rect.position.x and resolution_rect.position.y-focus_rect.end.y<20 and screen.widgets.scope_resolution.get_theme_font_size("font_size")>=30,"At 150% readable resolution stays beside the focus control")
		if page=="photos":
			var toggle_rect: Rect2=screen.widgets.photo_detail.get_global_rect()
			check(toggle_rect.size.x>200 and toggle_rect.size.y<100,"Photo toolbar action cannot collapse into a tall narrow column")
		if page=="records":
			var scroll: ScrollContainer=screen.content.get_parent()
			screen.widgets.lab_notes.grab_focus()
			await process_frame
			await process_frame
			check(scroll.get_global_rect().encloses(screen.widgets.lab_notes.get_global_rect()),"Keyboard focus scrolls the last records action into view at 150%")
	root.content_scale_size=original_logical_size
	await process_frame
	game.settings.text_scale=initial_scale
	game.forensic_screen.select("object");await process_frame
	var view=game.forensic_screen.viewport
	check(view!=null and view.own_world_3d and game.forensic_screen.evidence_root!=null,"Evidence is an isolated rotatable 3D view")
	game.forensic_screen.select("records");await process_frame
	check(game.forensic_screen.viewport==null,"Leaving evidence examination disposes its continuous 3D viewport")
	check(not is_instance_valid(view),"Inspection viewport is actually freed after changing tabs")
	game.forensic_screen.select("photos");await process_frame
	check(game.forensic_screen.widgets.has("photo_detail"),"Photographs support a real detail view")
	var detail: Control=screen.widgets.photo_detail
	var field: TextureRect=screen.photo_views.field
	var reference: TextureRect=screen.photo_views.reference
	check(screen.widgets.record_photos.disabled and detail.get_node(detail.focus_next)==screen.widgets.close,"Keyboard traversal skips an unavailable photograph-record action and wraps")
	check(screen.photo_mode_text.text.begins_with("FULL VIEWS") and field.texture.resource_path.ends_with("/field.svg") and reference.texture.resource_path.ends_with("/reference.svg"),"Both original photographs share an explicit full-view mode")
	game.state.stage=5
	detail.grab_focus()
	screen.widgets.photo_detail.pressed.emit()
	await process_frame
	check(screen.photo_zoom and screen.widgets.photo_detail==detail and detail.has_focus(),"Enlarging photographs preserves the toggle and its actual keyboard focus")
	check(screen.photo_views.field==field and screen.photo_views.reference==reference,"Enlarging both photographs updates the existing image nodes in place")
	check(screen.photo_mode_text.text.begins_with("DETAIL VIEWS") and field.texture.resource_path.ends_with("/field_detail.svg") and reference.texture.resource_path.ends_with("/reference_detail.svg"),"Both photographs change to their paired detail assets")
	check(not screen.widgets.record_photos.disabled and detail.get_node(detail.focus_next)==screen.widgets.record_photos,"Detail mode updates keyboard traversal to include the now-available action")
	screen.widgets.photo_detail.pressed.emit()
	await process_frame
	check(not screen.photo_zoom and screen.widgets.record_photos.disabled and detail.get_node(detail.focus_next)==screen.widgets.close and detail.has_focus(),"Returning to full views updates action availability without losing focus")
	var findings_before: Array=game.forensics.findings.duplicate()
	screen.record_photos()
	check(game.forensics.findings==findings_before and screen.message.text.begins_with("Enlarge both"),"Recording without detail mode explains the unavailable action without altering evidence")
	game.forensic_warning="storage write failed";game.forensic_screen.select("report");await process_frame
	check(game.forensic_screen.message.text.contains("SESSION ONLY") and game.forensic_screen.widgets.has("retry_save"),"Storage failure is not presented as a durably filed report and offers retry")
	game.state.stage=initial_stage;game.forensic_screen.select("records");await process_frame
	check(game.forensic_screen.message.text.contains("SESSION ONLY") and game.forensic_screen.widgets.has("retry_save"),"A failed calibration checkpoint can be retried from the pre-report register without unlocking the report")
	game.forensic_warning=""
	game.close_forensics(false);await process_frame
	check(game.forensic_screen==null,"Closing workbench cleans up the inspection scene")
	check(preserved==[case_fingerprint(game.state),game.story.record(),game.wetland.record()],"Lab UI does not rewrite existing cases or endings")
	var old_stage: int=game.state.stage
	game.state.stage=0;game.forensics.add("control_slide")
	game.conversation_panel("masuka","CALIBRATION","Reference examined",[])
	check(not game.visible_choices.has("Discuss the R3 laboratory addendum"),"Calibration does not divert a new player's original case conversation")
	game.state.stage=old_stage;game.close_panel(false)
	game.queue_free()
	await process_frame
	await process_frame
	# The audio thread must release the final switch and button decoders before quit.
	await create_timer(.25).timeout
	print("INTERACTIVE FORENSICS, NONLINEAR FINDINGS, CORRECTION AND SAVE REGRESSION: "+("PASS" if failures==0 else "FAIL"))
	quit(1 if failures else 0)
