extends PanelContainer
const OpticalRecord=preload("res://scripts/forensic_state.gd")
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
# Keep each optical slide's adjustment separate during a workstation session.
var slide_focus: Dictionary={"r3":.15,"control":.15}
var split_rows: Array[BoxContainer]=[]
var nav: BoxContainer
var body: BoxContainer
var observation:=-1
var scope_resolution: Label
var yaw_value:=0.0
var tilt_value:=0.0
var zoom_value:=1.0
var photo_zoom:=false
var photo_views: Dictionary={}
var photo_mode_text: Label
var photo_status_text: Label
var evidence_root: Node3D
var evidence_camera: Camera3D
var object_caption: Label
var viewport: SubViewport
func initialize(game: Node, saved: RefCounted, page: String) -> void:
	host=game;record=saved;tab=page
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A desktop-style workbench, separate from the dialogue/document reader.
	add_theme_color_override("font_color",Color("182c38"))
	var style:=StyleBoxFlat.new();style.bg_color=Color("d8d5cc");style.set_content_margin_all(18)
	add_theme_stylebox_override("panel",style)
	add_theme_font_size_override("font_size",int(19*host.settings.text_scale))
	resized.connect(adapt_layout)
	build()
func label(text: String, parent: Node, size_px: int=20) -> Label:
	var node:=Label.new();node.text=text;node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.add_theme_color_override("font_color",Color("182c38"));node.add_theme_font_size_override("font_size",int(size_px*host.settings.text_scale))
	parent.add_child(node);return node
func button(id: String, text: String, parent: Node, callback: Callable, enabled: bool=true) -> Button:
	var node:=Button.new();node.text=text;node.custom_minimum_size=Vector2(0,42);node.disabled=not enabled
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.focus_mode=Control.FOCUS_ALL
	style_button(node,id==tab)
	node.pressed.connect(func(): host.audio.cue("scope" if tab=="scope" else "computer"); callback.call());parent.add_child(node);widgets[id]=node;return node
func style_button(node: Button, active: bool=false) -> void:
	node.add_theme_font_size_override("font_size",roundi(17*host.settings.text_scale))
	var face:=StyleBoxFlat.new();face.bg_color=Color("c5c4bc");face.border_color=Color("f3f0e6");face.set_border_width_all(2);face.set_content_margin_all(8)
	node.add_theme_stylebox_override("normal",face)
	var hover:=face.duplicate();hover.bg_color=Color("e6e3d8");node.add_theme_stylebox_override("hover",hover)
	var selected:=face.duplicate();selected.bg_color=Color("304d63");node.add_theme_stylebox_override("pressed",selected)
	node.add_theme_color_override("font_color",Color("182c38"));node.add_theme_color_override("font_hover_color",Color("182c38"));node.add_theme_color_override("font_pressed_color",Color.WHITE)
	var focus_style:=StyleBoxFlat.new();focus_style.bg_color=Color.TRANSPARENT;focus_style.border_color=Color("985212");focus_style.set_border_width_all(3)
	node.add_theme_stylebox_override("focus",focus_style)
	var disabled:=face.duplicate();disabled.bg_color=Color("d4d2ca")
	node.add_theme_color_override("font_focus_color",Color("182c38"));node.add_theme_color_override("font_disabled_color",Color("626158"));node.add_theme_stylebox_override("disabled",disabled)
	if active:
		node.add_theme_stylebox_override("normal",selected);node.add_theme_stylebox_override("hover",selected)
		node.add_theme_color_override("font_color",Color.WHITE);node.add_theme_color_override("font_hover_color",Color.WHITE);node.add_theme_color_override("font_focus_color",Color.WHITE)
func reserve_action_width(node: Button, texts: Array[String]) -> void:
	# A wrapped button in an HBox otherwise advertises only its style margins
	# as minimum width, so an expanding sibling can squeeze it into a column
	# of individual letters and force the entire workbench off-screen.
	var font:=node.get_theme_font("font")
	var font_size:=node.get_theme_font_size("font_size")
	var width:=0.0
	for text in texts:
		width=maxf(width,font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var padding:=node.get_theme_stylebox("normal").get_minimum_size().x
	node.custom_minimum_size.x=ceilf(width+padding+4.0)

func option_style(node: OptionButton) -> void:
	style_button(node)
	node.focus_mode=Control.FOCUS_ALL
	node.custom_minimum_size.y=42
	node.fit_to_longest_item=false
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.get_popup().add_theme_font_size_override("font_size",roundi(17*host.settings.text_scale))
func slider(id: String, caption: String, parent: Node, low: float, high: float, value: float, callback: Callable) -> HSlider:
	var readout:=label("%s  /  %s" % [caption,format_readout(id,value)],parent,18)
	var node:=HSlider.new();node.min_value=low;node.max_value=high;node.step=1
	node.value=value;node.custom_minimum_size=Vector2(230,34)
	node.focus_mode=Control.FOCUS_ALL
	# Highlight the adjustment caption as well as the default slider thumb.
	node.focus_entered.connect(func():readout.add_theme_color_override("font_color",Color("82470e")))
	node.focus_exited.connect(func():readout.add_theme_color_override("font_color",Color("182c38")))
	node.tooltip_text="Use Left and Right arrow keys for fine adjustment."
	node.value_changed.connect(func(next):
		readout.text="%s  /  %s" % [caption,format_readout(id,next)]
		callback.call(next))
	# Cue only on release, not once per value during a drag.
	node.drag_ended.connect(func(changed):
		if changed:host.audio.cue("scope"))
	node.gui_input.connect(func(event):
		if event is InputEventKey and event.pressed and not event.echo and (event.is_action("ui_left") or event.is_action("ui_right")):
			host.audio.cue("scope"))
	parent.add_child(node);widgets[id]=node;widgets[id+"_readout"]=readout;return node
func format_readout(id: String, value: float) -> String:
	return "%d%s" % [roundi(value),"%" if id in ["focus","zoom"] else " deg"]
func adapt_layout() -> void:
	# Avoid off-screen controls at the largest text settings and narrow viewports.
	if not is_instance_valid(body) or not is_instance_valid(nav):return
	var available_width:=get_viewport_rect().size.x
	var compact:=available_width < 760
	body.vertical=compact
	nav.vertical=true
	for layout in split_rows:
		if is_instance_valid(layout):layout.vertical=uses_stacked_layout(available_width,host.settings.text_scale)
func uses_stacked_layout(available_width: float, text_scale: float) -> bool:
	# Reserve room for margins, navigation and the scrollbar, but keep the
	# examination field beside its controls on desktop even at 150% text.
	# Forcing a stack here causes the field to scroll out while focusing it.
	var usable_width:=available_width-54.0-(208.0 if available_width>=760 else 0.0)
	return usable_width<(900.0 if text_scale>=1.3 else 800.0)
func link_focus_order() -> void:
	var ordered: Array[Control]=[]
	for id in widgets:
		var node: Control=widgets[id]
		if node.focus_mode==Control.FOCUS_ALL and not (node is BaseButton and node.disabled):ordered.append(node)
	if ordered.is_empty():return
	for index in range(ordered.size()):
		var node:=ordered[index]
		var previous:=ordered[posmod(index-1,ordered.size())]
		var following:=ordered[(index+1)%ordered.size()]
		# Explicit relative links survive page rebuilds and skip unavailable actions.
		node.focus_previous=node.get_path_to(previous)
		node.focus_next=node.get_path_to(following)
		# Up/down are also predictable for directional navigation; slider left/right
		# remain untouched for fine adjustment and popup selection still owns focus.
		node.focus_neighbor_top=node.get_path_to(previous)
		node.focus_neighbor_bottom=node.get_path_to(following)
func split(parent: Node, separation: int=18) -> BoxContainer:
	var row:=BoxContainer.new();row.add_theme_constant_override("separation",separation);parent.add_child(row);split_rows.append(row)
	return row
func build() -> void:
	var focus_id: String=""
	var focused:=get_viewport().gui_get_focus_owner()
	for id in widgets:
		if widgets[id]==focused:focus_id=id;break
	widgets.clear();split_rows.clear();photo_views.clear()
	photo_mode_text=null;photo_status_text=null;scope_resolution=null
	for child in get_children():remove_child(child);child.queue_free()
	viewport=null;evidence_root=null;evidence_camera=null;object_caption=null
	var shell:=VBoxContainer.new();shell.add_theme_constant_override("separation",14);add_child(shell)
	var bar:=HBoxContainer.new();shell.add_child(bar)
	var title:=label("MIAMI METRO  |  TRACE LABORATORY",bar,26);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var close_button:=button("close","Close workstation [Esc]",bar,host.close_forensics)
	reserve_action_width(close_button,["Close workstation [Esc]"])
	label("R3 / retained residue addendum     •     Local workstation record     •     Fictional forensic exercises" if eligible() else "Reference calibration     •     Local workstation record     •     Fictional forensic exercises",shell,17)
	body=BoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",18);shell.add_child(body)
	nav=BoxContainer.new();nav.vertical=true;nav.custom_minimum_size.x=190;body.add_child(nav)
	for entry in [["scope","Microscope"],["object","Examine packet"],["photos","Compare photographs"],["records","Case records"],["report","Comparisons / report"]]:
		button(entry[0],entry[1],nav,select.bind(entry[0]),eligible() or entry[0] in ["scope","records"])
	button("harry","Ask Dad about R3",nav,ask_dad,eligible())
	var scroll:=ScrollContainer.new();scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	content=VBoxContainer.new();content.size_flags_horizontal=Control.SIZE_EXPAND_FILL;content.add_theme_constant_override("separation",12);scroll.add_child(content)
	if tab!="scope":
		message=label("",shell,18);message.custom_minimum_size.y=58
	if tab=="scope":microscope()
	elif not eligible() and tab!="records":retained_locked_view()
	elif tab=="object":object_view()
	elif tab=="photos":photographs()
	elif tab=="records":records_view()
	else:report_view()
	adapt_layout()
	link_focus_order()
	if not focus_id.is_empty() and widgets.has(focus_id) and widgets[focus_id].focus_mode!=Control.FOCUS_NONE and not (widgets[focus_id] is BaseButton and widgets[focus_id].disabled):
		widgets[focus_id].grab_focus()
	else:widgets.close.grab_focus()
func select(page: String) -> void:
	tab=page;build();host.sync_browser("FORENSICS / "+tab.to_upper())
func eligible() -> bool:return host.state.stage==5
func retained_locked_view() -> void:
	# Physical entry points can request a locked tab. Never instantiate its
	# labels, images, interpretation choices or 3D inspection scene early.
	label("RETAINED MATERIAL / ACCESS PENDING",content,24)
	label("This examination opens after the Missing Sample report. The reference slide is available for calibration.",content)
	message.text="Examination not yet available."
	pre_report_storage_notice()
func pre_report_storage_notice() -> void:
	if host.forensic_warning.is_empty():return
	message.text="SESSION ONLY / laboratory observations not durably saved. "+host.forensic_warning
	button("retry_save","Retry laboratory checkpoint",content,func():host.persist_forensics();select(tab))
func microscope() -> void:
	label("OPTICAL BENCH / RETAINED SLIDES" if eligible() else "OPTICAL BENCH / REFERENCE CALIBRATION",content,24)
	var row:=split(content,20)
	scope=preload("res://scripts/forensic_image.gd").new();scope.custom_minimum_size=Vector2(400,330);scope.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(scope)
	var controls:=VBoxContainer.new();controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(controls)
	var slides:=OptionButton.new();slides.add_item("R3 • retained residue" if eligible() else "Retained slide • available after report");slides.add_item("T-19 • packing reference")
	slides.selected=0 if slide_id=="r3" else 1
	slides.set_item_disabled(0,not eligible());slides.item_selected.connect(func(i):switch_slide("r3" if i==0 else "control"))
	option_style(slides);controls.add_child(slides);widgets.slides=slides
	if not eligible() and slide_id!="control":
		slide_id="control";focus_value=slide_focus[slide_id];slides.selected=1;observation=-1
	var mag:=OptionButton.new()
	for value in [40,100,400]:mag.add_item(str(value)+"x",value)
	mag.selected=[40,100,400].find(power);mag.item_selected.connect(func(i):power=mag.get_item_id(i);update_scope())
	option_style(mag);controls.add_child(mag);widgets.magnification=mag
	slider("focus","Fine focus",controls,0,100,focus_value*100,func(v):focus_value=v/100;slide_focus[slide_id]=focus_value;update_scope())
	scope_resolution=label("",controls,20)
	widgets.scope_resolution=scope_resolution
	var observations:=OptionButton.new()
	observations.add_item("Choose an observation...")
	observations.set_item_disabled(0,true)
	for text in ["Angular grains / grooved fibres","Grooved blue fibres only","Uniform round red cells"]:observations.add_item(text)
	observations.selected=observation+1
	observations.item_selected.connect(select_observation)
	option_style(observations);controls.add_child(observations);widgets.observation=observations
	button("record_slide","Record optical observation",controls,record_slide,observation>=0)
	message=label("",controls,19)
	message.custom_minimum_size.y=74
	widgets.scope_feedback=message
	label("Observe edges and internal markings. Focus each slide independently; magnification alone cannot make a blurred field legible.",content,18)
	if not eligible():label("Reference calibration only until the Missing Sample report is filed.",content,18)
	refresh_scope_feedback()
	pre_report_storage_notice()
	update_scope()
func switch_slide(next: String) -> void:
	if next not in ["r3","control"] or (next=="r3" and not eligible()) or next==slide_id:return
	slide_focus[slide_id]=focus_value;slide_id=next;focus_value=slide_focus[slide_id]
	observation=-1
	widgets.observation.select(0)
	widgets.record_slide.disabled=true
	link_focus_order()
	widgets.focus.set_value_no_signal(focus_value*100)
	widgets.focus_readout.text="Fine focus  /  "+format_readout("focus",focus_value*100)
	refresh_scope_feedback()
	update_scope()
func select_observation(index: int) -> void:
	if index<=0 or index>=widgets.observation.item_count:return
	observation=index-1
	widgets.record_slide.disabled=false
	link_focus_order()
	refresh_scope_feedback()
func set_scope_feedback(text: String) -> void:
	message.text=text
	if not host.checkpoint_read_failures.is_empty():
		message.text+="\nSESSION ONLY / Saved checkpoint is protected."
	elif not host.forensic_warning.is_empty():
		message.text+="\nSESSION ONLY / "+host.forensic_warning
func refresh_scope_feedback() -> void:
	if slide_id+"_slide" in record.findings:
		set_scope_feedback("RECORDED / This slide is already in your notebook.")
	elif observation<0:set_scope_feedback("Choose what you see before recording.")
	else:set_scope_feedback("Not yet recorded. Check the field, then record your choice.")
func update_scope() -> void:
	scope.sample=slide_id;scope.magnification=power;scope.focus=focus_value;scope.queue_redraw()
	if power!=400:scope_resolution.text="LOW POWER / Use 400x for fine detail."
	elif OpticalRecord.resolved_field(slide_id,power,focus_value):scope_resolution.text="FINE DETAIL / Field resolved."
	else:scope_resolution.text="FINE DETAIL / Adjust fine focus."
func record_slide() -> void:
	if slide_id=="r3" and not eligible():return
	if observation<0:
		set_scope_feedback("Choose what you see before recording.");return
	if slide_id+"_slide" in record.findings:
		refresh_scope_feedback();return
	if record.slide(slide_id,power,focus_value,observation):
		host.persist_forensics()
		set_scope_feedback("RECORDED / Observation added to your notebook.")
	elif not OpticalRecord.resolved_field(slide_id,power,focus_value):
		set_scope_feedback("NOT RECORDED / The field lacks fine detail. Check power and focus.")
	else:
		set_scope_feedback("NOT RECORDED / That description does not match the visible structures.")
func object_view() -> void:
	label("EVIDENCE EXAMINATION / R3 RETAINED PACKET",content,24)
	var row:=split(content)
	var container:=SubViewportContainer.new();container.custom_minimum_size=Vector2(450,350);container.size_flags_horizontal=Control.SIZE_EXPAND_FILL;container.stretch=true
	container.mouse_filter=Control.MOUSE_FILTER_IGNORE;row.add_child(container)
	viewport=SubViewport.new();viewport.size=Vector2i(610,390);viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE;container.add_child(viewport)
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
	var angle:=absf(wrapf(yaw_value,-180,180))
	var visible_id: String="obverse" if angle<22 else "reverse" if angle>158 else ""
	if zoom_value>=1.7 and not visible_id.is_empty() and visible_id in record.findings:
		message.text="This label is already in your notebook.";return
	if record.inspect(yaw_value,zoom_value):save("Visible label transcribed to the notebook.")
	else:message.text="Bring a label into a readable front-facing view. Previously transcribed labels stay recorded."
func photographs() -> void:
	label("PHOTOGRAPH COMPARISON / FICTIONAL CASE IMAGES",content,24)
	# Put the paired view control before the photographs, then keep the same
	# image/frame nodes when changing modes. A zoom must not jump to a rebuilt page.
	var toolbar:=BoxContainer.new();toolbar.add_theme_constant_override("separation",10);content.add_child(toolbar)
	split_rows.append(toolbar)
	photo_mode_text=label("",toolbar,18);photo_mode_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var detail_button:=button("photo_detail","",toolbar,toggle_photo_view)
	reserve_action_width(detail_button,["Enlarge the markings","Show full views"])
	var row:=split(content)
	for name in ["field","reference"]:
		var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(column)
		label("FIELD TAG / TECHNICIAN" if name=="field" else "PACKING REFERENCE / LAB",column,18)
		var frame:=PanelContainer.new()
		var matte:=StyleBoxFlat.new();matte.bg_color=Color("25353a");matte.border_color=Color("b3b6ae");matte.set_border_width_all(2);matte.set_content_margin_all(6)
		frame.add_theme_stylebox_override("panel",matte);column.add_child(frame)
		var picture:=TextureRect.new()
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size=Vector2(280,290);picture.mouse_filter=Control.MOUSE_FILTER_IGNORE;frame.add_child(picture)
		photo_views[name]=picture
	photo_status_text=label("",content,17)
	button("record_photos","Record common identifier and band pattern",content,record_photos,eligible() and photo_zoom)
	label("Authored fictional case photographs. Shared packaging markings are a comparison point; a photograph cannot identify the person who handled it.",content,18)
	refresh_photo_mode()
func toggle_photo_view() -> void:
	if not eligible() or photo_views.is_empty():return
	photo_zoom=not photo_zoom;refresh_photo_mode()
	host.sync_browser("FORENSICS / PHOTOS")
func refresh_photo_mode() -> void:
	for name in photo_views:
		photo_views[name].texture=load("res://assets/forensics/"+name+("_detail" if photo_zoom else "")+".svg")
	photo_mode_text.text="DETAIL VIEWS / both markings enlarged" if photo_zoom else "FULL VIEWS / both original photographs"
	widgets.photo_detail.text="Show full views" if photo_zoom else "Enlarge the markings"
	widgets.record_photos.disabled=not (eligible() and photo_zoom)
	link_focus_order()
	refresh_photo_status()
func refresh_photo_status() -> void:
	if "photos" in record.findings:
		photo_status_text.text="Comparison recorded in the notebook." if host.forensic_warning.is_empty() else "Comparison recorded this session; checkpoint not saved."
	elif not eligible():photo_status_text.text="Recording opens after the Missing Sample report."
	elif not photo_zoom:photo_status_text.text="Enlarge both photographs before recording a comparison."
	else:photo_status_text.text="Detail views are open; the comparison is not yet recorded."
func record_photos() -> void:
	if not eligible():message.text="Recording opens after the Missing Sample report.";return
	if not photo_zoom:message.text="Enlarge both photographs before recording a comparison.";return
	if record.add("photos"):save("C9 and the band pattern recorded. Interpretation remains open.")
	else:message.text="The photographic comparison is already recorded."
	refresh_photo_status()
func records_view() -> void:
	label("CASE REGISTER / READ-ONLY ORIGINALS",content,24)
	if not eligible():
		label("Original custody report: IN PROGRESS. Retained-material examinations are not yet available. Reference calibration remains available.",content)
		button("original_lab","Open original laboratory record",content,func():host.close_forensics(false);host.open_document("lab"))
		button("lab_notes","Open investigation notebook",content,func():host.close_forensics(false);host.show_notebook())
		pre_report_storage_notice()
		return
	label("Missing Sample evidence package (seal Q442) — custody report: "+("FILED" if host.state.stage==5 else "IN PROGRESS")+"\nMile Nine — "+("follow-up filed; R3 was an environmental duplicate" if host.wetland.completed else "field follow-up remains separate")+"\nSecond Signature — "+(host.story.outcome if not host.story.outcome.is_empty() else "no interview decision filed"),content)
	if host.calibration_available() and host.calibration_context:
		button("calibration_review","Optional calibration archive review",content,host.open_calibration_review)
	label("SAMPLE REGISTER\nR3: retained residue from the C9 field duplicate.\nT-19: independently retained packing-stock reference.\nMissing Sample evidence package (seal Q442): sealed case item; not relabelled by this addendum.\n\nThe technician's sediment screening was preliminary. Compare the retained optical fields and packaging records before submitting an addendum.",content)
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
	if not eligible():message.text="Examination not yet available.";return
	if record.compare(id):
		host.persist_forensics();select("report")
		if host.forensic_warning.is_empty():message.text="Comparison recorded. Choose what the combined evidence supports."
	else:message.text="That comparison is already recorded or lacks its observations. The notebook cannot invent an examination."
func submit(hypothesis: String) -> void:
	if not eligible():message.text="Examination not yet available.";return
	if not record.report(hypothesis):message.text="This report lacks its required examinations and comparisons, or has already been filed.";return
	host.persist_forensics();select("report")
func save(text: String) -> void:
	host.persist_forensics();message.text=text+("\n"+host.forensic_warning if not host.forensic_warning.is_empty() else "")
func ask_dad() -> void:
	if not eligible():return
	host.close_forensics(false);host.show_hint()
func snapshot() -> Dictionary:
	var controls: Dictionary={}
	for id in widgets:
		var node: Control=widgets[id]
		if not is_instance_valid(node):continue
		var rect:=node.get_global_rect()
		controls[id]={"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"enabled":not node.disabled if node is BaseButton else true}
	return {"tab":tab,"controls":controls,"message":message.text,"resolution":scope_resolution.text if is_instance_valid(scope_resolution) else "","observation":observation,"slide":slide_id,"magnification":power,"focus":focus_value,"yaw":yaw_value,"zoom":zoom_value}
