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
var page := 0
var browser_elapsed := 0.0
var active_dialog := ""
var toast_seconds := 0.0
var save_warning := ""
func _ready() -> void:
	office = preload("res://scripts/office.gd").new()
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
	show_main_menu()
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
func action(label: String, fn: Callable) -> Dictionary:
	return {"label":label,"call":fn}
func show_panel(title: String, body: String, choices: Array, document: bool = false) -> void:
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
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	modal = null
	pending_binding = ""
	sync_browser("")
	if playing and resume_game:
		player.active = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func show_main_menu() -> void:
	show_panel("HOMICIDAL TENDENCIES", "THE MISSING SAMPLE / MIAMI METRO\n\nA case on your desk. A missing blood sample. Someone needs the facts.\n\nFoundation preview: environment reconstruction and cast likeness remain in development.",[
		action("Continue case" if state.stage > 0 else "Begin case",start_case),action("Settings and controls",show_settings),action("About this preview",show_about),action("Inspect the Miami Metro cast",show_cast_lineup)])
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
	close_panel()
	notify("Click the game if mouse capture is blocked. Esc releases the mouse. J opens your notebook.")
func show_about() -> void:
	show_panel("ABOUT THE PREVIEW","Original fan-game investigation. Reused source art has license records in the repository. Nine authored stylized cast interpretations share a CC0 human asset family. Facial likenesses remain approximate, and Metro is not an exact set reconstruction.\n\nWASD move / mouse look / E interact / C crouch / Z,X peek / V camera / J notebook / H hints / Esc pause",[action("Back",show_main_menu),action("Asset credits and licenses",show_asset_credits)])
func show_asset_credits() -> void:
	show_panel("ASSET CREDITS", "Office Phone by dook - CC BY 3.0\nhttps://poly.pizza/m/YxfMuchpUF\n\nKeyboard by Alex Safayan - CC BY 3.0\nhttps://poly.pizza/m/fOy2zvPJAj-\nLicense: https://creativecommons.org/licenses/by/3.0/\nPlacement, scale and orientation changed; source model files unchanged.\n\nCC0 props: Monitor and Computer Mouse by CreativeTrio; Office Chair by Quaternius. Poly Haven: Industrial Microscope by Lukas Walzer; Vintage Microscope by Luis Jose Fernandez Rodriguez; Metal Stool 01 by Ulan Cabanilla.\n\nCast: MakeHuman/MPFB core human assets (CC0), selected converted data via HumanForge. Original character shapes, styling and animation; no actor scans. Complete source links, licenses and hashes are recorded in the repository.",[action("Back",show_about),action("Open full source and license record",OS.shell_open.bind("https://github.com/Giovanni-67/homicidal-tendencies-godot/blob/main/assets/CREDITS.md"))])
func show_settings() -> void:
	show_panel("SETTINGS", "Progress and controls stay on this browser/device.\nText: %d%% / Sensitivity: %.1f / Harry hints: %s\n%s" % [settings.text_scale*100,settings.sensitivity,"On" if settings.hints_enabled else "Off",settings.load_warning],[action("Change keybindings",show_bindings),action("Text size: cycle 100-150%",cycle_text),action("Mouse sensitivity: cycle",cycle_sensitivity),action("Toggle Harry hints",toggle_hints),action("Back",show_pause if playing else show_main_menu)])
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
	show_panel("PAUSED", "Your investigation remains on this device.",[action("Resume",close_panel),action("Settings",show_settings),action("Notebook",show_notebook),action("Main menu",show_main_menu)])
func show_notebook() -> void:
	var text := "No case notes yet. Look around your laboratory."
	if not state.notes.is_empty(): text = "\n\n".join(state.notes)
	if not save_warning.is_empty(): text += "\n\n"+save_warning
	var choices := [action("Close notebook",close_panel)]
	if state.stage == 3:
		choices.push_front(action("Deduce: a transfer transcription error",conclude.bind("deduce_transfer")))
		choices.insert(1,action("Accuse Voss of stealing the sample",conclude.bind("deduce_voss")))
	show_panel("CASE NOTEBOOK",text,choices,true)
func conclude(choice: String) -> void:
	if progress(choice): show_notebook()
	else:
		persist_case()
		show_panel("THE EVIDENCE DOESN'T SUPPORT THAT", "Harry: A name on a record isn't proof. Compare the sample numbers before you accuse anyone.\n\nPolice suspicion increased.",[action("Review notes",show_notebook)])
func show_document() -> void:
	var pages := ["MIAMI METRO POLICE DEPARTMENT\nCHAIN OF CUSTODY / CASE 26-117\n\nTo: Dexter Morgan, Blood Spatter Analysis\nFrom: Detective Angel Batista\n\nSample B-17 is missing from the evidence shelf. Compare the dispatch record with the laboratory receipt before I escalate this. Masuka processed the delivery.\n\nA. Batista", "DISPATCH RECORD / COPY\n\n21:10 - Sample B-17\nDestination: Evidence, shelf C\nTransfer authorized: A. Batista\n\nReceipt attached by laboratory staff. Verify the sample identifier and destination against the original."]
	show_panel("CASE 26-117 / PAGE %d OF 2" % (page+1),pages[page],[action("Previous page",document_page.bind(-1)),action("Next page",document_page.bind(1)),action("Record request and close",finish_document)],true)
func document_page(direction: int) -> void:
	page = clampi(page+direction,0,1)
	show_document()
func finish_document() -> void:
	progress("file")
	close_panel()
func interact(id: String) -> void:
	match id:
		"debra": show_panel("DEBRA MORGAN","Batista needs the transfer checked, Dex. Read what the records actually say before you give him an answer.",[action("End conversation",close_panel)])
		"doakes": show_panel("JAMES DOAKES","No guesses, Morgan. If you have a discrepancy, bring the paperwork.",[action("End conversation",close_panel)])
		"matthews": show_panel("THOMAS MATTHEWS","This department works on facts, Morgan. Lundy is overseeing the review. Keep the custody records clear and take your verified finding back to Batista.",[action("End conversation",close_panel)])
		"quinn": show_panel("JOEY QUINN","A missing sample, huh? Start with the transfer, then see what Masuka actually signed for. Paperwork has a way of making people nervous.",[action("End conversation",close_panel)])
		"lundy": show_panel("FRANK LUNDY","I'm overseeing this review. Separate what you can prove from what you suspect, Morgan. A discrepancy is a starting point, not a verdict.",[action("End conversation",close_panel)])
		"rita": show_panel("RITA","Long day? You can put the case down for a minute, Dexter. If something is still bothering you, your notebook is right there.",[action("End conversation",close_panel)])
		"interview_door": office.toggle_interview()
		"go_home": show_panel("LEAVE MIAMI METRO", "Return to Dexter's apartment? Case progress and controls stay on this device.",[action("Go home",change_location.bind("apartment")),action("Stay at Metro",close_panel)])
		"return_metro": change_location("metro")
		"home_notes": show_notebook()
		"home_phone": show_panel("TELEPHONE", "No new messages. The missing-sample investigation is recorded in your notebook.",[action("Put down receiver",close_panel)])
		"file": page=0;show_document()
		"batista":
			var text := "Morning, Dex. Did you get the request I left on your desk?"
			if state.stage == 1:
				text = "The dispatch says B-17 went to Evidence. It isn't there. Masuka handled intake. Ask him for the receipt before you decide what happened."
				progress("batista")
			elif state.stage == 4:
				progress("report")
				text = "B-71 instead of B-17? I'll correct the transfer and get cold storage to locate it. Thanks for checking before we called this theft.\n\nTHE MISSING SAMPLE - COMPLETE\n\nFoundation investigation complete. Swamp travel and final cast art are not included."
			elif state.stage >= 5: text = "The correction is filed. You followed the evidence."
			show_panel("ANGEL BATISTA",text,[action("End conversation",close_panel)])
		"masuka": show_panel("VINCE MASUKA", "The receipt is on my desk. B-71, cold storage, 21:10. Compare it yourself. Don't just take my word for it.",[action("End conversation",close_panel)])
		"sample":
			progress("sample")
			show_panel("LABORATORY RECEIPT", "DISPATCH: B-17 to Evidence, shelf C, 21:10\nRECEIPT: B-71 to Cold storage, 21:10\n\nThe times and authorizing detective agree. The sample number's digits are reversed.\n\nWhat conclusion do the records support?",[action("Close",close_panel)],true)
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
	if not hint_available(): notify("Harry guidance becomes available after stalled progress.");return
	show_panel("HARRY MORGAN / MEMORY",state.hint(hint_tier),[action("Thanks, Dad",close_panel)])
	hint_tier = mini(hint_tier+1,2)
func notify(message: String) -> void:
	toast.text = message
	toast_seconds = 6.0
func _input(event: InputEvent) -> void:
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
	if not playing or is_instance_valid(modal) or is_instance_valid(cast_review): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("interact"):
		var hit: Dictionary = player.focus_hit()
		if not hit.is_empty(): interact(hit.id)
		else: failed_interactions += 1
	if event.is_action_pressed("notebook"): show_notebook()
	if event.is_action_pressed("hint"): show_hint()
func _process(delta: float) -> void:
	if not is_instance_valid(player): return
	if playing and not is_instance_valid(modal) and not is_instance_valid(cast_review):
		stalled += delta
		search_distance += player.velocity.length()*delta
	var hit: Dictionary = player.focus_hit() if player.active else {}
	prompt.text = "[%s] %s" % [settings.key_label("interact"),hit.label] if not hit.is_empty() else ""
	crosshair.visible = player.active
	status.text = ("DEXTER'S APARTMENT" if location == "apartment" else "MIAMI METRO") + " / THE MISSING SAMPLE\n[%s] Notebook / Esc Pause%s" % [settings.key_label("notebook")," / [%s] Ask Dad" % settings.key_label("hint") if settings.hints_enabled and hint_available() else ""]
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
	var snapshot := JSON.stringify({"stage":state.stage,"dialog":dialog,"interact":settings.key_label("interact"),"position":[player.position.x,player.position.y,player.position.z],"yaw":player.yaw,"pitch":player.pitch,"location":location,"fps":Performance.get_monitor(Performance.TIME_FPS)})
	JavaScriptBridge.eval("document.getElementById('canvas').setAttribute('data-game-state', " + JSON.stringify(snapshot) + "); document.getElementById('canvas').setAttribute('aria-label', " + JSON.stringify("Homicidal Tendencies: "+dialog) + ");",true)

func hint_available() -> bool:
	return stalled >= 60 and (search_distance > 8 or failed_interactions >= 2)

func change_location(destination: String) -> void:
	if destination not in ["metro","apartment"]: return
	remove_child(office)
	office.queue_free()
	location = destination
	office = load("res://scripts/apartment.gd" if destination == "apartment" else "res://scripts/office.gd").new()
	add_child(office)
	player.position = Vector3(-5.5,.1,5.4) if destination == "apartment" else Vector3(3.6,.1,9.5)
	player.velocity = Vector3.ZERO
	player.yaw = 0
	player.pitch = -.15
	close_panel()
