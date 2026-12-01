extends Node3D
var office: Node3D
var location := "metro"
var cast_review: Node3D
var state = preload("res://scripts/case_state.gd").new()
var settings = preload("res://scripts/game_settings.gd").new()
var player: CharacterBody3D
var canvas: CanvasLayer
var modal: PanelContainer
var prompt: Label
var status: Label
var toast: Label
var crosshair: Label
var pending_binding := ""
var playing := false
var stalled := 0.0
var search_distance := 0.0
var failed_interactions := 0
var hint_tier := 0
var document_id := "file"
var page := 0
var browser_elapsed := 0.0
var active_dialog := ""
var visible_choices: Array=[]
var visible_body := ""
var toast_seconds := 0.0
var save_warning := ""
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
var routines: Node
var relationships=preload("res://scripts/relationship_state.gd").new()
var reactions: RefCounted
var harry: Node3D
var offer_elapsed := 0.0
var forensics=preload("res://scripts/forensic_state.gd").new()
var forensic_screen: Control
var forensic_context:=false
var forensic_warning:=""
func _ready() -> void:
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
	status = label_at(Vector2(28,24),Vector2(650,72),18)
	prompt = label_at(Vector2(430,700),Vector2(580,70),24)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair = label_at(Vector2(710,440),Vector2(20,20),18)
	crosshair.text = "+"
	toast = label_at(Vector2(28,800),Vector2(1050,70),20)
	state.load_from("user://case.json")
	wetland.load_from()
	social.load_from()
	story.load_from()
	relationships.load_from()
	forensics.load_from()
	reactions=preload("res://scripts/reactive_conversations.gd").new(self,relationships)
	reconcile_forensic_consequences()
	story_flow=preload("res://scripts/story_flow.gd").new(self,story)
	story_flow.stage_meeting()
	setup_routines()
	setup_detection()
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
func setup_routines() -> void:
	if location!="metro":return
	routines=preload("res://scripts/metro_routines.gd").new();add_child(routines)
	routines.ambient_line.connect(notify)
	routines.initialize(office,player)
func conversation_panel(id: String, title: String, body: String, choices: Array) -> void:
	if is_instance_valid(routines):routines.face_speaker(id)
	var extended=choices.duplicate()
	if id in ["batista","debra","masuka","doakes"] and state.stage==5 and not forensics.findings.is_empty():extended.append(action("Discuss the R3 laboratory addendum",forensic_conversation.bind(id)))
	if id in relationships.IDS:extended.append(action("Talk about how work is going",reactions.discuss.bind(id)))
	show_panel(title,body+reactions.summary(id),extended)
func action(label: String, fn: Callable) -> Dictionary:
	return {"label":label,"call":fn}
func show_panel(title: String, body: String, choices: Array, document: bool = false) -> void:
	if is_instance_valid(harry) and not title.begins_with("HARRY"):harry.dismiss()
	visible_choices=choices.map(func(c): return c.label)
	visible_body=body
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	modal = PanelContainer.new()
	modal.position = Vector2(340,100)
	modal.custom_minimum_size = Vector2(760,0)
	modal.size = Vector2(760,700)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e6dfc9") if document else Color("172d30")
	style.border_color = Color("a78d58")
	style.set_border_width_all(2)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	modal.add_theme_stylebox_override("panel",style)
	canvas.add_child(modal)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	modal.add_child(scroll)
	scroll.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size",int(30*settings.text_scale))
	heading.add_theme_color_override("font_color",Color("263330") if document else Color("e7e0ca"))
	column.add_child(heading)
	var text := Label.new()
	text.text = body
	text.custom_minimum_size.x = 700
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size",int(20*settings.text_scale))
	text.add_theme_color_override("font_color",Color("263330") if document else Color("e7e0ca"))
	column.add_child(text)
	for choice in choices:
		var button := Button.new()
		button.text = choice.label
		button.custom_minimum_size.y = 45
		button.add_theme_font_size_override("font_size",int(20*settings.text_scale))
		button.pressed.connect(choice.call)
		column.add_child(button)
	if column.get_child_count()>2: column.get_child(2).grab_focus()
	sync_browser(title)
	fit_panel.call_deferred(modal,column)
func fit_panel(target: PanelContainer, column: VBoxContainer) -> void:
	await get_tree().process_frame
	if not is_instance_valid(target) or target != modal: return
	target.size.y = clampf(column.get_combined_minimum_size().y+52,180,700)
	target.position.y = (900-target.size.y)*0.5
func close_panel(resume_game: bool = true) -> void:
	if is_instance_valid(harry):harry.dismiss()
	if is_instance_valid(routines):routines.speaker=""
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	modal = null
	pending_binding = ""
	visible_choices=[]
	visible_body=""
	sync_browser("")
	if playing and resume_game:
		player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func show_main_menu() -> void:
	show_panel("HOMICIDAL TENDENCIES", "THE MISSING SAMPLE / MIAMI METRO\n\nA case on your desk. A missing blood sample. Someone needs the facts.\n\nFoundation preview: environment reconstruction and cast likeness remain in development.",[
		action("Continue case" if state.stage > 0 else "Begin case",start_case),action("Settings and controls",show_settings),action("About this preview",show_about),action("Inspect the Miami Metro cast",show_cast_lineup),action("Start a fresh investigation",confirm_restart),action("Archive stealth exercise",exercise_brief)])
func show_cast_lineup() -> void:
	close_panel(false)
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	canvas.visible = false
	cast_review = load("res://scripts/cast_lineup.gd").new()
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
	playing = true
	if wetland.location=="swamp" and wetland.lead_ready(state) and location!="swamp":change_location("swamp")
	if location=="archive":change_location("metro")
	if wetland.location=="apartment" and location!="apartment":change_location("apartment")
	close_panel()
	notify("Click the game if mouse capture is blocked. Esc releases the mouse. J opens your notebook.")
func show_about() -> void:
	show_panel("ABOUT THE PREVIEW","Original fan-game investigation. Reused source art has license records in the repository. Ten authored stylized cast interpretations share a CC0 human asset family. Facial likenesses remain approximate, and Metro is not an exact set reconstruction.\n\nWASD move / mouse look / E interact / C crouch / Z,X peek / V camera / J notebook / H hints / Esc pause",[action("Back",show_main_menu),action("Asset credits and licenses",show_asset_credits)])
func show_asset_credits() -> void:
	show_panel("ASSET CREDITS", "Office Phone by dook - CC BY 3.0\nhttps://poly.pizza/m/YxfMuchpUF\n\nKeyboard by Alex Safayan - CC BY 3.0\nhttps://poly.pizza/m/fOy2zvPJAj-\nLicense: https://creativecommons.org/licenses/by/3.0/\nPlacement, scale and orientation changed; source model files unchanged.\n\nCC0 props: Monitor and Computer Mouse by CreativeTrio; Office Chair by Quaternius. Poly Haven: Industrial Microscope by Lukas Walzer; Vintage Microscope by Luis Jose Fernandez Rodriguez; Metal Stool 01 by Ulan Cabanilla.\n\nCast: MakeHuman/MPFB core human assets (CC0), selected converted data via HumanForge. Original character shapes, styling and animation; no actor scans. Complete source links, licenses and hashes are recorded in the repository.",[action("Back",show_about),action("Open full source and license record",OS.shell_open.bind("https://github.com/Giovanni-67/homicidal-tendencies-godot/blob/main/assets/CREDITS.md"))])
func show_settings() -> void:
	show_panel("SETTINGS", "Progress and controls stay on this browser/device.\nText: %d%% / Sensitivity: %.1f / Harry hints: %s\nAmbient volume: %d%%\n%s" % [settings.text_scale*100,settings.sensitivity,"On" if settings.hints_enabled else "Off",settings.ambient_volume*100,settings.load_warning],[action("Change keybindings",show_bindings),action("Text size: cycle 100-150%",cycle_text),action("Mouse sensitivity: cycle",cycle_sensitivity),action("Toggle Harry hints",toggle_hints),action("Ambient volume: cycle mute / 25 / 50 / 75 / 100%",cycle_volume),action("Back",show_pause if playing else show_main_menu)])
func cycle_volume() -> void:
	settings.ambient_volume=0 if settings.ambient_volume>=1 else minf(1,ceilf(settings.ambient_volume*4+.01)/4)
	save_settings();show_settings()
func save_settings() -> void:
	if not settings.save(): settings.load_warning = "Settings applied this session; local storage write failed."
func cycle_text() -> void:
	settings.text_scale = 1.0 if settings.text_scale > 1.4 else settings.text_scale+0.1
	save_settings()
	show_settings()
func cycle_sensitivity() -> void:
	settings.sensitivity = 0.5 if settings.sensitivity >= 2 else settings.sensitivity+0.5
	save_settings()
	show_settings()
func toggle_hints() -> void:
	settings.hints_enabled = not settings.hints_enabled
	save_settings()
	show_settings()
func show_bindings(message: String = "Select a control, then press a key. Esc cancels. Conflicting keys are rejected.", second_page: bool = false) -> void:
	var choices: Array = []
	var names := {"forward":"Move forward","back":"Move backward","left":"Move left","right":"Move right","interact":"Inspect / interact","crouch":"Crouch","peek_left":"Peek left","peek_right":"Peek right","camera":"First / third person","notebook":"Notebook","hint":"Ask Dad"}
	var keys: Array = settings.bindings.keys()
	var start := 6 if second_page else 0
	for i in range(start,mini(start+6,keys.size())):
		var binding: String = keys[i]
		choices.append(action(names[binding]+": "+settings.key_label(binding),capture_binding.bind(binding)))
	choices.append(action("Previous controls" if second_page else "More controls",show_bindings.bind(message,not second_page)))
	choices.append(action("Reset controls",reset_bindings))
	choices.append(action("Back",show_settings))
	show_panel("KEYBINDINGS",message,choices)
	modal.position.y = 20
func capture_binding(binding: String) -> void:
	pending_binding = binding
	show_panel("PRESS A KEY", "Changing: "+binding+"\nEsc cancels. Duplicate bindings and system shortcuts are unavailable.",[])
func reset_bindings() -> void:
	show_bindings("Defaults saved." if settings.reset_defaults() else "Defaults applied; saving failed.")
func show_pause() -> void:
	var choices=[action("Resume",close_panel),action("Settings",show_settings),action("Notebook",show_notebook),action("Main menu",show_main_menu)]
	if location=="archive":choices.append(action("Return to Miami Metro",change_location.bind("metro")))
	show_panel("PAUSED", "Your investigation and exercise records remain on this device.\n"+social_warning,choices)
func show_notebook() -> void:
	if location=="swamp":show_wetland_notebook();return
	var text := "CONFIRMED RECORDS / ATTRIBUTED STATEMENTS\n"
	text += "No evidence recorded." if state.notes.is_empty() else "\n\n".join(state.notes)
	text += "\n\nCONTRADICTIONS / INTERPRETATIONS\n"
	if "identifiers" in state.comparisons: text += "Same seal and time, different sample numbers and destinations. A typing error is possible; intentional relabelling is another hypothesis.\n"
	if "custody" in state.comparisons: text += "Analysis identifies the contents; transport records a sealed arrival. Neither alone proves intent.\n"
	if "access" in state.comparisons: text += "The access event also fits an assigned repair escort. No witness links Voss to Q442.\n"
	if state.comparisons.is_empty(): text += "No comparisons recorded. Review records before proposing a conclusion.\n"
	text += "\nAn allegation is sent to Batista; an unsupported claim can damage trust.\n"
	text += "\nBatista trust: "+("intact" if state.trust==2 else "repairing" if state.trust==1 else "damaged - correction required")
	if state.accused: text += "\nYour diversion allegation: "+("corrected on record" if state.corrected else "unsubstantiated; review access evidence and correct it with Batista")
	if state.stage==5: text += "\nCASE CLOSED / "+("Correction filed before resolution." if state.corrected else "Evidence reviewed before escalation.")
	var choices: Array=[]
	for pair in [["identifiers","Compare dispatch and intake"],["custody","Compare analysis and transport"],["access","Compare access, duty and witness"]]:
		choices.append(action(pair[1],record_comparison.bind(pair[0])))
	if state.stage<4:
		choices.append(action("Hypothesis: clerical error and authorized rerouting",conclude.bind("deduce_transfer")))
		choices.append(action("File allegation: Voss deliberately diverted the sample",conclude.bind("deduce_voss")))
	if not wetland.evidence.is_empty():choices.append(action("Mile Nine field follow-up",show_wetland_notebook))
	if story_flow.available():choices.append(action("The Second Signature",story_flow.notebook))
	if not forensics.findings.is_empty():
		text+="\n\nLABORATORY ADDENDUM / R3\n"+"\n".join(forensics.findings.map(func(id):return forensics.FACTS[id]))
		text+="\nInterpretations: "+("\n".join(forensics.comparisons.map(func(id):return forensics.CONNECTIONS[id])) if not forensics.comparisons.is_empty() else "not yet connected")
		text+="\nReport: "+("SESSION ONLY / storage write failed" if not forensic_warning.is_empty() else "corrected and filed" if forensics.corrected else "filed with limits" if forensics.submitted else "returned for review" if forensics.rejected else "not submitted")
		choices.append(action("R3 laboratory comparisons",open_forensics.bind("report")))
	choices.append(action("Close notebook",close_panel))
	show_panel("CASE NOTEBOOK",text+"\n\n"+save_warning,choices,true)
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
		show_panel("ALLEGATION RECORDED","Batista: You put a colleague's name on an allegation without linking him to the package. I need the access log checked against the duty sheet and Doakes's account. Then correct this on record. I cannot accept a final report until you do.",[action("Review notebook",show_notebook)])
	else: show_panel("SUPPORTED FINDING","The linked records support a clerical error and authorized rerouting. Take your finding to Batista. Any outstanding allegation still requires a correction.",[action("Review notebook",show_notebook)])
func open_document(id: String) -> void:
	document_id=id
	page=0
	show_document()
func show_document() -> void:
	var doc: Dictionary=document_definition()
	var choices: Array=[]
	if page>0: choices.append(action("Previous page",document_page.bind(-1)))
	if page<doc.pages.size()-1: choices.append(action("Next page",document_page.bind(1)))
	choices.append(action("Record document and close",finish_document))
	show_panel(doc.title+" / PAGE %d OF %d" % [page+1,doc.pages.size()],doc.date+"\n"+doc.department+"\n\n"+doc.pages[page],choices,true)
func document_page(direction: int) -> void:
	var doc: Dictionary=document_definition()
	page=clampi(page+direction,0,doc.pages.size()-1)
	show_document()
func finish_document() -> void:
	# Recording requires examining every page, rather than acquiring unseen facts.
	var doc: Dictionary=document_definition()
	if page<doc.pages.size()-1:
		page+=1
		show_document()
		return
	if story.definition.documents.has(document_id):
		if story_flow.available() and story.collect(document_id):story_flow.save()
	elif wetland.definition.documents.has(document_id):
		if wetland.collect(document_id):persist_wetland()
	else:
		if state.collect(document_id): evidence_changed()
	close_panel()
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
	var text="Ask about the evening transfer. Records and witnesses can be checked in any order."
	var choices: Array=[]
	if id=="batista":
		text="B-17 is absent from its expected shelf. Establish where the sealed package went before we escalate."
		if state.accused and not state.corrected:
			text="I need your allegation reviewed before I accept a final report. Check the access record, duty sheet and Doakes's observation."
			if state.can_correct(): choices.append(action("Correct the unsupported allegation",correct_allegation))
		if state.stage==4 and (not state.accused or state.corrected): choices.append(action("Submit the supported finding",submit_report))
		if state.stage==5: text="The sealed sample is located in Cold Storage 2. The custody correction is filed. THE MISSING SAMPLE - COMPLETE."
		if wetland.finding and not wetland.completed and location=="metro":choices.append(action("Submit Mile Nine follow-up finding",submit_wetland))
		if wetland.completed:text+="\nMile Nine follow-up filed. The original custody correction stands; the empty survey cooler was a separate lead."
	elif id in ["debra","doakes"]:
		choices.append(action("Ask what you personally observed",witness.bind(id)))
		if id=="doakes" and (social.question_pending or social.suspicion>=20):
			choices.append(action("Discuss Doakes's concerns",discuss_doakes))
			text="Morgan, the crouching and checking corners are drawing attention. Explain what you're working on."
		if id=="doakes" and state.has("access"): text="That corridor entry has your attention? Ask what I actually saw before treating a badge swipe as theft."
		if id=="debra" and state.has("transfer"): text="You found the cold-storage route. I saw the cart, but I could not read its label."
	elif id=="masuka":
		text="I typed the intake entry. The original dispatch is on Dexter's desk, my receipt is here, and independent analysis is on the west lab bench. Check my work."
		if state.has("sample") and state.has("file"): text="The seal numbers agree even though the sample identifiers do not. I was working from a handwritten copy; that is not proof of what happened to the contents."
		if state.has("lab"): text+=" The analysis was performed independently. Its report speaks to the contents, not my intention."
	if state.has("access"): choices.append(action("Question the corridor access",access_question.bind(id)))
	if state.has("lab") and state.has("transfer"): choices.append(action("Question the intact seal and route",custody_question.bind(id)))
	choices.append(action("End conversation",close_panel))
	conversation_panel(id,names[id],text,choices)
func access_question(id: String) -> void:
	show_panel("CORRIDOR ACCESS", "Doakes observed the escort; the facilities duty sheet can independently explain why the corridor was opened. A credential event is not a package movement." if id!="doakes" else state.definition.statements.doakes.text,[action("Back to conversation",talk.bind(id))])
func custody_question(id: String) -> void:
	show_panel("CUSTODY QUESTION", "An intact seal and matching analysis weigh against substitution. The transport docket gives a route. Link those facts yourself; do not let one person's opinion replace the documents.",[action("Back to conversation",talk.bind(id))])
func correct_allegation() -> void:
	if state.advance("correct_accusation"): persist_case()
	if state.corrected:social.credit_work("correction");persist_social()
	talk("batista")
func submit_report() -> void:
	if state.advance("report"): persist_case()
	talk("batista")
func confirm_restart() -> void:
	show_panel("REOPEN THE CASE?","Start a fresh investigation? This replaces this browser's case progress; controls remain saved.",[action("Keep current case",show_main_menu),action("Start fresh case",restart_case)])
func restart_case() -> void:
	state=preload("res://scripts/case_state.gd").new()
	wetland=preload("res://scripts/wetland_state.gd").new();persist_wetland()
	story=preload("res://scripts/story_state.gd").new()
	story_flow=preload("res://scripts/story_flow.gd").new(self,story);story_flow.save()
	relationships=preload("res://scripts/relationship_state.gd").new()
	reactions=preload("res://scripts/reactive_conversations.gd").new(self,relationships);reactions.persist()
	forensics=preload("res://scripts/forensic_state.gd").new();forensic_context=false;persist_forensics()
	social.forensic_events.clear();persist_social()
	story_flow.stage_meeting()
	if location!="metro":await change_location("metro")
	player.position=Vector3(-8.5,.1,5.5);player.velocity=Vector3.ZERO;player.yaw=0;player.pitch=-.32
	player.set_crouched(false)
	if is_instance_valid(observer):observer.case_state=state
	persist_case()
	stalled=0;search_distance=0;hint_tier=0
	show_main_menu()
func interact(id: String) -> void:
	if id in ["lab_microscope","trace_packet","lab_computer"]:
		open_forensics({"lab_microscope":"scope","trace_packet":"object","lab_computer":"records"}[id]);return
	if is_instance_valid(routines):routines.face_speaker(id)
	if id in ["batista","debra","masuka","doakes","quinn","rita"] and story_flow.conversation(id):return
	if "callback" in story.evidence:
		if id=="lab":story_flow.laboratory();return
		if id=="home_phone":story_flow.telephone();return
		if id=="home_notes":story_flow.personal_notes();return
	if wetland.definition.documents.has(id):open_document(id);return
	match id:
		"wetland_travel":travel_brief()
		"wetland_escort":show_panel("QUINN / SURVEY ACCESS","The western trail is open. The eastern bank is unstable. You can inspect the log under supervision; stay on the established ground and leave survey property in place.",[action("Request supervised access",request_wetland_escort),action("Return to the trail",close_panel)])
		"wetland_return":show_panel("LEAVE MILE NINE","Return to Miami Metro? Your field observations and custody finding stay recorded. The bank remains available for another visit.",[action("Return to Miami Metro",change_location.bind("metro")),action("Stay at the scene",close_panel)])
		"exercise_file":exercise_file()
		"exercise_exit":exercise_exit()
		"debra", "doakes", "batista", "masuka": talk(id)
		"matthews": show_panel("THOMAS MATTHEWS","This department works on facts, Morgan. Lundy is overseeing the review. Keep the custody records clear and take your verified finding back to Batista.",[action("End conversation",close_panel)])
		"quinn": show_panel("JOEY QUINN","A missing sample, huh? Start with the transfer, then see what Masuka actually signed for. Paperwork has a way of making people nervous.",[action("End conversation",close_panel)])
		"lundy": show_panel("FRANK LUNDY","I'm overseeing this review. Separate what you can prove from what you suspect, Morgan. A discrepancy is a starting point, not a verdict.",[action("End conversation",close_panel)])
		"rita": show_panel("RITA","Long day? You can put the case down for a minute, Dexter. If something is still bothering you, your notebook is right there.",[action("End conversation",close_panel)])
		"interview_door":
			if not office.toggle_interview(): notify("Step clear of the door swing before opening or closing it.")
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
	save_warning = "" if state.save_to("user://case.json") else "Progress is session-only; storage write failed."
func show_hint() -> void:
	if not settings.hints_enabled: notify("Harry hints are disabled in Settings.");return
	if is_instance_valid(harry):remove_child(harry);harry.queue_free()
	harry=preload("res://scripts/harry_memory.gd").new();add_child(harry)
	if not harry.appear(player):remove_child(harry);harry.queue_free();harry=null;notify("Step into a clear space for Harry to appear. His guidance is still available.")
	if location=="metro" and state.stage==5 and forensic_context and not forensics.submitted:
		show_panel("HARRY / LABORATORY LIMITS",forensics.hint(hint_tier),[action("Thanks, Dad",close_panel)]);hint_tier=mini(2,hint_tier+1);return
	if story_flow.available() and location not in ["swamp","archive"]:
		show_panel("HARRY / THE SECOND SIGNATURE",story_flow.hint(hint_tier),[action("Thanks, Dad",close_panel)]);hint_tier=mini(2,hint_tier+1);return
	if location=="swamp":
		var hints=["Harry: Record what the cooler actually says. An empty container isn't a route for a sealed package.","Harry: The survey log is on the eastern platform. Observe Quinn and use the shrubs, or accept an escort if challenged.","Harry: Compare the protected tag with the independently dated retrieval entry. If you rushed an allegation, check the screening packet too."]
		show_panel("HARRY / MARSH REVIEW",hints[hint_tier],[action("Thanks, Dad",close_panel)]);hint_tier=mini(2,hint_tier+1);return
	if location=="archive":show_panel("HARRY / COVER","Use real cover and the observer's facing. If he loses sight, he searches the last seen area.",[action("Thanks, Dad",close_panel)]);return
	show_panel("HARRY MORGAN / MEMORY",state.hint(hint_tier),[action("Thanks, Dad",close_panel)])
	hint_tier = mini(hint_tier+1,2)
func notify(message: String) -> void:
	toast.text = message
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
	if event is InputEventKey and event.pressed and not event.echo:
		if not pending_binding.is_empty():
			var key: int = event.physical_keycode
			var target := pending_binding
			pending_binding = ""
			if key == KEY_ESCAPE: show_bindings("Change cancelled.")
			elif event.ctrl_pressed or event.alt_pressed or event.meta_pressed: show_bindings("System shortcuts cannot be assigned.")
			else: show_bindings("Control saved on this device." if settings.rebind(target,key) else "Key is used, reserved, or could not be saved.")
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_ESCAPE:
			if playing: show_pause()
			get_viewport().set_input_as_handled()
func _unhandled_input(event: InputEvent) -> void:
	if transitioning or not playing or is_instance_valid(modal) or is_instance_valid(cast_review) or is_instance_valid(forensic_screen): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("interact"):
		var hit: Dictionary = player.focus_hit()
		if not hit.is_empty(): interact(hit.id)
		else: failed_interactions += 1
	if event.is_action_pressed("notebook"): show_notebook()
	if event.is_action_pressed("hint"): show_hint()
func _process(delta: float) -> void:
	if not is_instance_valid(player): return
	if playing and not is_instance_valid(modal) and not is_instance_valid(cast_review) and not is_instance_valid(forensic_screen):
		stalled += delta
		search_distance += player.velocity.length()*delta
	var hit: Dictionary = player.focus_hit() if player.active else {}
	prompt.text = "[%s] %s" % [settings.key_label("interact"),hit.label] if not hit.is_empty() else ""
	crosshair.visible = player.active
	status.text = ("DEXTER'S APARTMENT" if location == "apartment" else "MIAMI METRO") + " / THE MISSING SAMPLE\n[%s] Notebook / Esc Pause%s" % [settings.key_label("notebook")," / [%s] Ask Dad" % settings.key_label("hint") if settings.hints_enabled and hint_available() else ""]
	if location=="archive":status.text="ARCHIVE EXERCISE / "+("RETURN RECORD TO INTAKE" if social.exercise_carried else "SECURE THE DECOY RECORD")+"\nSouth intake is public. Beyond the line, use cover. Esc pauses."
	if location=="swamp":status.text="MILE NINE / FIELD FOLLOW-UP\n[%s] Notebook / [%s] Harry / Esc Pause\nWest trail open. East survey bank closed." % [settings.key_label("notebook"),settings.key_label("hint")]
	if location=="swamp" and office.initialized:office.update_audio(delta,player.active,settings.ambient_volume)
	browser_elapsed += delta
	if browser_elapsed >= 0.1:
		browser_elapsed = 0.0
		sync_browser(active_dialog)
	toast_seconds -= delta
	if toast_seconds <= 0: toast.text = ""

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
	identified["relationships"]=relationships.record()
	identified["routines"]=routines.snapshot() if is_instance_valid(routines) else {}
	identified["harry"]={"visible":is_instance_valid(harry) and not harry.dismissing,"opacity":harry.opacity if is_instance_valid(harry) else 0,"position":[harry.global_position.x,harry.global_position.y,harry.global_position.z] if is_instance_valid(harry) else []}
	identified["live_nodes"]=get_tree().get_node_count()
	identified["last_blocker"]=player.get_meta("last_blocker","")
	identified["player_active"]=player.active
	identified["forensics"]=forensics.record()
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
	if destination not in ["metro","apartment","archive","swamp"]: return
	if destination=="swamp" and not wetland.lead_ready(state):return
	if transitioning:return
	transitioning=true;player.active=false
	if is_instance_valid(harry):remove_child(harry);harry.queue_free();harry=null
	if is_instance_valid(routines):remove_child(routines);routines.queue_free();routines=null
	close_panel(false)
	notify("Travelling to Mile Nine..." if destination=="swamp" else "Returning to "+destination.capitalize()+"...")
	if is_instance_valid(observer):remove_child(observer);observer.queue_free();observer=null
	remove_child(office)
	office.queue_free()
	location = destination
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
	social_warning="" if social.save_to() else "Suspicion/exercise changes are session-only; storage write failed."
	if not social_warning.is_empty():notify(social_warning)
func open_forensics(page: String="records") -> void:
	close_panel(false);close_forensics(false)
	forensic_context=true;player.active=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	forensic_screen=preload("res://scripts/forensic_workspace.gd").new()
	canvas.add_child(forensic_screen);forensic_screen.initialize(self,forensics,page)
	sync_browser("FORENSICS / "+page.to_upper())
func close_forensics(resume_game: bool=true) -> void:
	if is_instance_valid(forensic_screen):canvas.remove_child(forensic_screen);forensic_screen.queue_free()
	forensic_screen=null
	if resume_game:close_panel()
func persist_forensics() -> void:
	forensic_warning="" if forensics.save_to() else "Laboratory findings are session-only; storage write failed."
	if not forensic_warning.is_empty():notify(forensic_warning);return
	reconcile_forensic_consequences()
func reconcile_forensic_consequences() -> void:
	var changed:=false
	for event in ["returned","corrected"]:
		if (event=="returned" and not forensics.rejected) or (event=="corrected" and not forensics.corrected):continue
		for id in ["batista","masuka"]:
			changed=relationships.respond(id+":forensic_"+event,event=="corrected") or changed
		if social.forensic_result(event):persist_social()
	if changed:reactions.persist()
func forensic_conversation(id: String) -> void:
	var text: String
	if forensics.corrected:text="The correction is filed beside the returned draft. Checking the reference and admitting the limit repairs trust; it doesn't erase the first report."
	elif forensics.rejected:text="Color alone did not establish blood or deliberate substitution. Re-examine the packing reference and connect the packet labels to the photographs. Submit a correction, not a stronger accusation."
	elif forensics.submitted:text="The R3 addendum supports sediment and packing trace consistent with the logged survey use. It cannot identify a handler or establish motive. The original custody and witness findings stand."
	else:text={"masuka":"The retained R3 residue is on the optical bench. I kept T-19 packing stock as an independent comparison. A reference is useful only if you actually examine it.","batista":"Put observations before interpretations. I will accept an addendum with limits; don't reopen a settled allegation on color alone.","debra":"The field photographs and labels came from different records. Match the markings before assuming they're the same case item.","doakes":"I can check a documented examination, Morgan. If you send another unsupported conclusion around this department, I notice."}[id]
	if id=="doakes" and forensics.rejected:text+=" Your unsupported lab draft increased my scrutiny." if not forensics.corrected else " Correcting the lab draft reduced immediate suspicion."
	show_panel(id.to_upper()+" / R3 ADDENDUM",text,[action("Review laboratory comparisons",open_forensics.bind("report")),action("End conversation",close_panel)])
func discuss_doakes() -> void:
	social.question_pending=true
	var choices=[action("Brush off Doakes's question",answer_doakes.bind(false))]
	if not state.evidence.is_empty():choices.push_front(action("Explain the recorded case work",answer_doakes.bind(true)))
	choices.append(action("Return to conversation",talk.bind("doakes")))
	show_panel("DOAKES / PROFESSIONAL SCRUTINY","You're drawing attention, Morgan. Give me facts, not a story.\n\nA documented explanation can calm the conversation. It does not erase an outstanding allegation or Batista's report requirements.",choices)
func answer_doakes(explain_work: bool) -> void:
	if explain_work and state.evidence.is_empty():return
	social.answer(explain_work);persist_social()
	show_panel("DOAKES / RESPONSE","Then keep your work in order. I'll be watching." if explain_work else "That's not an explanation. Next time, come prepared.",[action("End conversation",close_panel)])
func exercise_brief() -> void:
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
	show_panel("EXERCISE HALTED","Quinn: I saw you in the restricted archive and reached you. The decoy record is returned under supervision. This is an observation exercise, not an arrest. Review your cover and try a different approach.\n\nYour Missing Sample investigation is unchanged.",[action("Retry exercise",enter_exercise.bind(true)),action("Return to Miami Metro",change_location.bind("metro"))])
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
	if not wetland.save_to():notify("Field notes are session-only; storage write failed.")
func travel_brief() -> void:
	if not wetland.lead_ready(state):
		show_panel("FIELD TRAVEL / LEAD REQUIRED","Read the field-origin supplement on the west laboratory bench, together with the custody request and independent analysis. Establish why Mile Nine relates to B-17 before taking the trip.",[action("Stay at Metro",close_panel)]);return
	show_panel("MILE NINE / FOLLOW-UP","The field supplement links B-17's collection site to an unverified empty cooler marked R3. Check the container against the survey record; this does not overturn the custody correction at Metro.\n\nA short trip takes you to the open western trail. Quinn holds the unstable eastern bank. Use cover if you enter it unobserved; if challenged, request an escort. You can return from the service boardwalk at any time.\n\nProgress saves at travel and discoveries. Reloading resumes at the safe access point, with records intact.",[action("Travel to Mile Nine",change_location.bind("swamp")),action("Stay at Metro",close_panel)])
func show_wetland_notebook() -> void:
	var text="CONFIRMED RECORDS / FIELD FOLLOW-UP\n"
	for id in wetland.evidence:text+="\n"+wetland.definition.documents[id].fact+"\n"
	text+="\nINTERPRETATIONS / NOT AUTOMATIC FACTS\n"
	if wetland.compared:text+="The protected R3/C9 tag and independent retrieval log identify the same container before the Q442 dispatch. Consider whether this supports a dumped sample or an unrelated survey container.\n"
	else:text+="The empty cooler is an unresolved lead. Match independent identifiers and dates before deciding.\n"
	if wetland.premature:text+="Earlier dumping claim corrected after additional verification.\n" if wetland.finding else "Your early dumping claim needs correction: obtain the screening note before revising the finding. Quinn will require verification of any further claim.\n"
	if wetland.finding:text+="Supported interpretation recorded: the survey cooler does not establish removal of Q442. Return to Batista for the follow-up report.\n"
	if wetland.completed:text+="MILE NINE FOLLOW-UP FILED. Original Missing Sample outcome preserved.\n"
	text+="\nBank approach: "+("supervised inspection" if wetland.escorted else "observed" if wetland.seen else "unobserved so far")
	var choices=[action("Compare cooler tag and survey log",compare_wetland),action("Finding: unrelated survey container",conclude_wetland),action("Claim: Q442 was dumped here",premature_wetland),action("Close notebook",close_panel)]
	if location!="swamp":choices.append(action("Original Missing Sample notebook",show_notebook))
	show_panel("MILE NINE / NOTEBOOK",text,choices,true)
func compare_wetland() -> void:
	if wetland.compare():persist_wetland();show_wetland_notebook()
	else:show_panel("COMPARISON NEEDS RECORDS","Examine the protected cooler tag and the survey retrieval log. Neither a track nor an empty container supplies both identifiers and dates.",[action("Back to field notebook",show_wetland_notebook)])
func conclude_wetland() -> void:
	if wetland.conclude():persist_wetland();show_wetland_notebook()
	else:show_panel("FINDING NEEDS SUPPORT","Compare the actual tag and independent survey log first. If you already made a dumping allegation, also examine the sealed screening packet to support its correction.",[action("Back to field notebook",show_wetland_notebook)])
func premature_wetland() -> void:
	if wetland.finding:show_wetland_notebook();return
	wetland.premature=true;persist_wetland()
	show_panel("UNSUPPORTED FIELD CLAIM","Quinn: An empty cooler isn't a sealed package. I need the tag checked against the retrieval log and the technician's screening note before I accept a correction. Your Metro report remains on record.\n\nYou can still investigate every clue and correct this finding.",[action("Review the field notebook",show_wetland_notebook)])
func wetland_caught() -> void:
	wetland.catches+=1;wetland.seen=true;wetland.escorted=true;persist_wetland()
	office.guard.enabled=false
	show_panel("QUINN / BANK CLOSURE","Morgan, this bank is under an erosion closure. Stay with me while you check the log. You're not under arrest, but I'm recording the unauthorized entry.\n\nThe survey log remains on the eastern field desk. No evidence is removed and your investigation stays available. You may also return to Metro and revisit later.",[action("Accept the supervised inspection",close_panel)])
func request_wetland_escort() -> void:
	wetland.escorted=true;persist_wetland();office.guard.enabled=false;close_panel()
func submit_wetland() -> void:
	if not wetland.finding or location!="metro":return
	wetland.completed=true;persist_wetland()
	show_panel("MILE NINE / FOLLOW-UP FILED","Batista: The R3 tag and survey log identify an earlier environmental sample. This cooler does not establish a route for Q442; keep this comparison with the original custody review. We'll retain the field screening for confirmation. You checked the apparent contradiction rather than inventing a route.\n\nMILE NINE FOLLOW-UP COMPLETE.\nThe original Missing Sample case and any trust correction remain unchanged.\n\nBatista: There is a separate callback about a second signature. Speak to me when your custody report is also closed.",[action("End conversation",close_panel)])
