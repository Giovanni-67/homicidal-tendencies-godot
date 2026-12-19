extends PanelContainer
var host: Node
var record: RefCounted
var tab:="scope"
var widgets: Dictionary={}
var content: VBoxContainer
var message: Label
var scope: Control
var slide_id:="r3"
var power:=40
var focus_value:=.15
var observation:=0
var yaw_value:=0.0
var tilt_value:=0.0
var zoom_value:=1.0
var photo_zoom:=false
var evidence_root: Node3D
var evidence_camera: Camera3D
var object_caption: Label
var viewport: SubViewport
func initialize(game: Node, saved: RefCounted, page: String) -> void:
	host=game;record=saved;tab=page
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A desktop-style workbench, separate from the dialogue/document reader.
	add_theme_color_override("font_color",Color("182c38"))
	var style:=StyleBoxFlat.new();style.bg_color=Color("d8d5cc");style.set_content_margin_all(24)
	add_theme_stylebox_override("panel",style)
	add_theme_font_size_override("font_size",int(19*host.settings.text_scale))
	build()
func label(text: String, parent: Node, size_px: int=20) -> Label:
	var node:=Label.new();node.text=text;node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_color_override("font_color",Color("182c38"));node.add_theme_font_size_override("font_size",int(size_px*host.settings.text_scale))
	parent.add_child(node);return node
func button(id: String, text: String, parent: Node, callback: Callable, enabled: bool=true) -> Button:
	var node:=Button.new();node.text=text;node.custom_minimum_size=Vector2(0,42);node.disabled=not enabled
	var face:=StyleBoxFlat.new();face.bg_color=Color("c5c4bc");face.border_color=Color("f3f0e6");face.set_border_width_all(2);face.set_content_margin_all(8)
	node.add_theme_stylebox_override("normal",face)
	var hover:=face.duplicate();hover.bg_color=Color("e6e3d8");node.add_theme_stylebox_override("hover",hover)
	var selected:=face.duplicate();selected.bg_color=Color("304d63");node.add_theme_stylebox_override("pressed",selected)
	node.add_theme_color_override("font_color",Color("182c38"));node.add_theme_color_override("font_hover_color",Color("182c38"));node.add_theme_color_override("font_pressed_color",Color.WHITE)
	node.add_theme_color_override("font_focus_color",Color("182c38"));node.add_theme_color_override("font_disabled_color",Color("54554d"));node.add_theme_stylebox_override("disabled",face)
	if id==tab:node.add_theme_stylebox_override("normal",selected);node.add_theme_color_override("font_color",Color.WHITE);node.add_theme_color_override("font_focus_color",Color.WHITE)
	node.pressed.connect(func(): host.audio.cue("scope" if tab=="scope" else "computer"); callback.call());parent.add_child(node);widgets[id]=node;return node
func slider(id: String, caption: String, parent: Node, low: float, high: float, value: float, callback: Callable) -> HSlider:
	label(caption,parent,18)
	var node:=HSlider.new();node.min_value=low;node.max_value=high;node.step=1
	node.value=value;node.custom_minimum_size=Vector2(300,34);node.value_changed.connect(func(value): host.audio.cue("scope"); callback.call(value))
	parent.add_child(node);widgets[id]=node;return node
func build() -> void:
	widgets.clear()
	for child in get_children():remove_child(child);child.queue_free()
	viewport=null;evidence_root=null;evidence_camera=null;object_caption=null
	var shell:=VBoxContainer.new();shell.add_theme_constant_override("separation",14);add_child(shell)
	var bar:=HBoxContainer.new();shell.add_child(bar)
	var title:=label("MIAMI METRO  |  TRACE LABORATORY",bar,26);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button("close","Close workstation [Esc]",bar,host.close_forensics)
	label("R3 / retained residue addendum     •     Local workstation record     •     Fictional forensic exercises",shell,17)
	var row:=HBoxContainer.new();row.size_flags_vertical=Control.SIZE_EXPAND_FILL;row.add_theme_constant_override("separation",24);shell.add_child(row)
	var nav:=VBoxContainer.new();nav.custom_minimum_size.x=220;row.add_child(nav)
	for entry in [["scope","Microscope"],["object","Examine packet"],["photos","Compare photographs"],["records","Case records"],["report","Comparisons / report"]]:
		button(entry[0],entry[1],nav,select.bind(entry[0]))
	button("harry","Ask Dad about R3",nav,ask_dad)
	var scroll:=ScrollContainer.new();scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",12);scroll.add_child(content)
	message=label("",shell,18);message.custom_minimum_size.y=58
	if tab=="scope":microscope()
	elif tab=="object":object_view()
	elif tab=="photos":photographs()
	elif tab=="records":records_view()
	else:report_view()
	widgets.close.grab_focus()
func select(page: String) -> void:
	tab=page;build();host.sync_browser("FORENSICS / "+tab.to_upper())
func eligible() -> bool:return host.state.stage==5
func microscope() -> void:
	label("OPTICAL BENCH / RETAINED SLIDES",content,24)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",20);content.add_child(row)
	scope=preload("res://scripts/forensic_image.gd").new();scope.custom_minimum_size=Vector2(520,365);row.add_child(scope)
	var controls:=VBoxContainer.new();controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(controls)
	var slides:=OptionButton.new();slides.add_item("R3 • retained residue");slides.add_item("T-19 • packing reference")
	slides.selected=0 if slide_id=="r3" else 1
	slides.set_item_disabled(0,not eligible());slides.item_selected.connect(func(i):slide_id="r3" if i==0 else "control";update_scope())
	controls.add_child(slides);widgets.slides=slides
	if not eligible():slide_id="control";slides.selected=1
	var mag:=OptionButton.new()
	for value in [40,100,400]:mag.add_item(str(value)+"x",value)
	mag.selected=[40,100,400].find(power);mag.item_selected.connect(func(i):power=mag.get_item_id(i);update_scope())
	controls.add_child(mag);widgets.magnification=mag
	slider("focus","Fine focus",controls,0,100,focus_value*100,func(v):focus_value=v/100;update_scope())
	var observations:=OptionButton.new()
	for text in ["Angular grains / grooved fibres","Grooved blue fibres only","Uniform round red cells"]:observations.add_item(text)
	observations.selected=observation;observations.item_selected.connect(func(i):observation=i)
	controls.add_child(observations);widgets.observation=observations
	button("record_slide","Record optical observation",controls,record_slide)
	label("Observe edges and internal markings. Focus each slide independently; magnification alone cannot make a blurred field legible.",content)
	if not eligible():message.text="R3 is retained for follow-up after the Missing Sample report. The reference slide is available for calibration now."
	update_scope()
func update_scope() -> void:
	scope.sample=slide_id;scope.magnification=power;scope.focus=focus_value;scope.queue_redraw()
func record_slide() -> void:
	if slide_id=="r3" and not eligible():return
	var changed: bool=record.slide(slide_id,power,focus_value,observation)
	if changed:save("Optical observation recorded in the notebook.")
	elif slide_id+"_slide" in record.findings:message.text="This slide's observation is already recorded."
	else:message.text="The field does not yet support that observation. Check resolution, focus and the visible structures."
func object_view() -> void:
	label("EVIDENCE EXAMINATION / R3 RETAINED PACKET",content,24)
	var row:=HBoxContainer.new();content.add_child(row)
	var container:=SubViewportContainer.new();container.custom_minimum_size=Vector2(610,390);container.stretch=true
	container.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(container)
	viewport=SubViewport.new();viewport.size=Vector2i(610,390);viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;container.add_child(viewport)
	var scene:=Node3D.new();viewport.add_child(scene)
	var world:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("263b46")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color.WHITE;env.ambient_light_energy=.65;world.environment=env;scene.add_child(world)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-35,-30,0);light.light_energy=.8;scene.add_child(light)
	evidence_root=Node3D.new();scene.add_child(evidence_root)
	# Reuses the lab's cylindrical specimen-tube construction; no new asset pack.
	var tube:=MeshInstance3D.new();var mesh:=CylinderMesh.new();mesh.top_radius=.18;mesh.bottom_radius=.18;mesh.height=.95;tube.mesh=mesh
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("d6d0b9");mat.roughness=.5;tube.material_override=mat;evidence_root.add_child(tube)
	var cap:=MeshInstance3D.new();var cap_mesh:=CylinderMesh.new();cap_mesh.top_radius=.2;cap_mesh.bottom_radius=.2;cap_mesh.height=.13
	cap.mesh=cap_mesh;cap.position.y=.52;var blue:=StandardMaterial3D.new();blue.albedo_color=Color("376985");cap.material_override=blue;evidence_root.add_child(cap)
	for side in [0,1]:
		var tag:=Label3D.new();tag.text="R3 RESIDUE\nC9 FIELD DUPLICATE\nRETAINED" if side==0 else "T-19\nPACKING STOCK\nREFERENCE"
		tag.font_size=32;tag.pixel_size=.0011;tag.outline_size=0;tag.modulate=Color("142730");tag.shaded=false
		tag.position=Vector3(0,.08,.185 if side==0 else -.185);tag.rotation.y=0 if side==0 else PI;evidence_root.add_child(tag)
	evidence_camera=Camera3D.new();evidence_camera.fov=38;evidence_camera.current=true;scene.add_child(evidence_camera)
	var controls:=VBoxContainer.new();controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(controls)
	slider("yaw","Rotate specimen",controls,-180,180,yaw_value,func(v):yaw_value=v;update_object())
	slider("tilt","Tilt",controls,-35,35,tilt_value,func(v):tilt_value=v;update_object())
	slider("zoom","Examination zoom",controls,100,300,zoom_value*100,func(v):zoom_value=v/100;update_object())
	button("record_label","Transcribe visible label",controls,record_label,eligible())
	object_caption=label("",content)
	update_object()
func update_object() -> void:
	evidence_root.rotation_degrees=Vector3(tilt_value,yaw_value,0)
	evidence_camera.position=Vector3(0,.18,2.6/zoom_value);evidence_camera.look_at(Vector3(0,.1,0))
	if is_instance_valid(object_caption):
		var angle:=absf(wrapf(yaw_value,-180,180))
		object_caption.text="Visible label: R3 RESIDUE / C9 FIELD DUPLICATE / RETAINED" if zoom_value>=1.7 and angle<22 and absf(tilt_value)<=25 else "Visible label: T-19 / PACKING STOCK / REFERENCE" if zoom_value>=1.7 and angle>158 and absf(tilt_value)<=25 else "Turn and enlarge the specimen to read a label. Transcription records visible markings, not a conclusion about its contents."
func record_label() -> void:
	if not eligible():return
	if absf(tilt_value)>25:message.text="Level the specimen enough to read the label.";return
	if record.inspect(yaw_value,zoom_value):save("Visible label transcribed to the notebook.")
	else:message.text="Bring a label into a readable front-facing view. Previously transcribed labels stay recorded."
func photographs() -> void:
	label("PHOTOGRAPH COMPARISON / FICTIONAL CASE IMAGES",content,24)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",18);content.add_child(row)
	for name in ["field","reference"]:
		var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(column)
		label("FIELD TAG / TECHNICIAN" if name=="field" else "PACKING REFERENCE / LAB",column,18)
		var picture:=TextureRect.new();picture.texture=load("res://assets/forensics/"+name+".svg")
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size=Vector2(380,340);column.add_child(picture)
		if photo_zoom:picture.texture=load("res://assets/forensics/"+name+"_detail.svg")
	button("photo_detail","Show full views" if photo_zoom else "Enlarge the markings",content,func():photo_zoom=not photo_zoom;select("photos"))
	button("record_photos","Record common identifier and band pattern",content,record_photos,eligible() and photo_zoom)
	label("Authored fictional case photographs. Shared packaging markings are a comparison point; a photograph cannot identify the person who handled it.",content,18)
func record_photos() -> void:
	if photo_zoom and eligible() and record.add("photos"):save("C9 and the band pattern recorded. Interpretation remains open.")
	else:message.text="The photographic comparison is already recorded."
func records_view() -> void:
	label("CASE REGISTER / READ-ONLY ORIGINALS",content,24)
	label("B-17 / Q442 — original custody report: "+("FILED" if host.state.stage==5 else "IN PROGRESS")+"\nMile Nine — "+("follow-up filed; R3 was an environmental duplicate" if host.wetland.completed else "field follow-up remains separate")+"\nSecond Signature — "+(host.story.outcome if not host.story.outcome.is_empty() else "no interview decision filed"),content)
	label("SAMPLE REGISTER\nR3: retained residue from the C9 field duplicate.\nT-19: independently retained packing-stock reference.\nQ442: sealed Missing Sample case item; not relabelled by this addendum.\n\nThe technician's sediment screening was preliminary. Compare the retained optical fields and packaging records before submitting an addendum.",content)
	button("original_lab","Open original laboratory record",content,func():host.close_forensics(false);host.open_document("lab"))
	button("lab_notes","Open investigation notebook",content,func():host.close_forensics(false);host.show_notebook())
func report_view() -> void:
	label("R3 / FINDINGS AND REPORT",content,24)
	label("OBSERVATIONS / RECORDED FACTS\n"+facts_text(),content)
	label("INTERPRETATIONS / YOUR COMPARISONS\n"+("No comparisons recorded." if record.comparisons.is_empty() else "\n".join(record.comparisons.map(func(id):return record.CONNECTIONS[id]))),content)
	button("compare_morphology","Compare R3 structures with T-19 reference",content,compare.bind("morphology"))
	button("compare_provenance","Connect packet labels and photographic markings",content,compare.bind("provenance"))
	button("submit_blood","Submit: red residue proves blood and deliberate substitution",content,submit.bind("blood"),not record.submitted and not record.rejected)
	button("submit_survey","Submit: sediment and packing trace; identity and motive unproven",content,submit.bind("survey"),not record.submitted)
	if not host.forensic_warning.is_empty():
		message.text="SESSION ONLY / report not durably saved. "+host.forensic_warning
		button("retry_save","Retry laboratory checkpoint",content,func():host.persist_forensics();select("report"))
	elif record.submitted:message.text="CORRECTED ADDENDUM FILED. The unsupported draft remains in the audit trail." if record.corrected else "SUPPORTED ADDENDUM FILED. The original cases and their outcomes remain unchanged."
	elif record.rejected:message.text="DRAFT RETURNED: Batista and Masuka require a documented re-examination. Correcting the addendum can repair professional trust."
func facts_text() -> String:
	var lines: Array[String]=[]
	for id in record.findings:lines.append(record.FACTS[id])
	return "No laboratory observations recorded." if lines.is_empty() else "\n".join(lines)
func compare(id: String) -> void:
	if record.compare(id):save("Comparison recorded. Choose what the combined evidence supports.");select("report")
	else:message.text="That comparison is already recorded or lacks its observations. The notebook cannot invent an examination."
func submit(hypothesis: String) -> void:
	if not record.report(hypothesis):message.text="This report lacks its required examinations and comparisons, or has already been filed.";return
	host.persist_forensics();select("report")
func save(text: String) -> void:
	host.persist_forensics();message.text=text+("\n"+host.forensic_warning if not host.forensic_warning.is_empty() else "")
func ask_dad() -> void:
	host.close_forensics(false);host.show_hint()
func snapshot() -> Dictionary:
	var controls: Dictionary={}
	for id in widgets:
		var node: Control=widgets[id]
		if not is_instance_valid(node):continue
		var rect:=node.get_global_rect()
		controls[id]={"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"enabled":not node.disabled if node is BaseButton else true}
	return {"tab":tab,"controls":controls,"message":message.text,"slide":slide_id,"magnification":power,"focus":focus_value,"yaw":yaw_value,"zoom":zoom_value}
