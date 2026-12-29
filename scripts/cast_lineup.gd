extends Node3D
signal closed
signal view_changed(title: String)
var actors: Array[Node3D] = []
var records: Array = []
var camera: Camera3D
var heading: Label
var supporting_heading: Label
var group_buttons: Array[Button] = []
var character_buttons: Array[Button] = []
var key_light: OmniLight3D
var fill_light: OmniLight3D
var rim_light: OmniLight3D
var portrait_button: Button
var selected_index := -1
var portrait_angle := 0
# Set by the title-menu controller before the gallery enters the tree.
var text_scale := 1.0
const PORTRAIT_ANGLES: Array[float]=[0.0,.52,1.22]
const PORTRAIT_LABELS: Array[String]=["Front","Three-quarter","Side"]
func _ready() -> void:
 records=JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
 var floor_material:=StandardMaterial3D.new()
 floor_material.albedo_color=Color("39444a")
 floor_material.roughness=.95
 var backdrop:=StandardMaterial3D.new()
 backdrop.albedo_color=Color("202d34")
 backdrop.roughness=.96
 # A continuous neutral studio backdrop keeps the surrounding precinct out of
 # frame even when viewing a portrait from the side.
 for specification in [[Vector3(0,-.09,0),Vector3(12,.15,8),floor_material],[Vector3(0,2,-2),Vector3(12,4,.15),backdrop],[Vector3(-5.95,2,1),Vector3(.15,4,6.2),backdrop],[Vector3(5.95,2,1),Vector3(.15,4,6.2),backdrop]]:
  var mesh:=MeshInstance3D.new()
  var shape:=BoxMesh.new()
  shape.size=specification[1]
  mesh.mesh=shape
  mesh.material_override=specification[2]
  mesh.position=specification[0]
  add_child(mesh)
 for i in records.size():
  var actor=load("res://scripts/cast.gd").new()
  add_child(actor)
  var group_start:=0 if records[i].cast_group=="primary" else 5
  var count:=5
  actor.position.x=(i-group_start-(count-1)*.5)*1.06
  actor.setup_identity(records[i].id)
  actors.append(actor)
 # Restrained key, fill and edge light reveal the original skin/fabric maps,
 # hair silhouette and material finish without a new texture or mesh pass.
 key_light=OmniLight3D.new()
 key_light.light_color=Color("ffead7")
 key_light.light_energy=1.28
 key_light.omni_range=12
 add_child(key_light)
 fill_light=OmniLight3D.new()
 fill_light.light_color=Color("c6dfff")
 fill_light.light_energy=.55
 fill_light.omni_range=10
 add_child(fill_light)
 rim_light=OmniLight3D.new()
 rim_light.light_color=Color("e3eef1")
 rim_light.light_energy=.76
 rim_light.omni_range=9
 add_child(rim_light)
 camera=Camera3D.new()
 add_child(camera)
 camera.make_current()
 var layer:=CanvasLayer.new()
 add_child(layer)
 var expansion:=clampf((text_scale-1.0)*2.0,0.0,1.0)
 var footer_y:=686.0-54.0*expansion
 var tabs_height:=44.0+16.0*expansion
 var names_height:=44.0+32.0*expansion
 # A quiet cast-selection rail keeps the character silhouette distinct from the UI.
 var footer:=ColorRect.new()
 footer.position=Vector2(0,footer_y)
 footer.size=Vector2(1440,900-footer_y)
 footer.color=Color(.028,.046,.052,.91)
 footer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(footer)
 var rule:=ColorRect.new()
 rule.position=Vector2(38,footer_y+4)
 rule.size=Vector2(1298,1)
 rule.color=Color(.65,.57,.40,.65)
 rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(rule)
 heading=Label.new()
 heading.position=Vector2(36,32)
 heading.size=Vector2(1050-100*expansion,44+24*expansion)
 heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 heading.add_theme_font_size_override("font_size",roundi(30*text_scale))
 heading.add_theme_color_override("font_color",Color("f4f2e6"))
 heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(heading)
 supporting_heading=Label.new()
 supporting_heading.position=Vector2(38,78+22*expansion)
 supporting_heading.size=Vector2(1050-100*expansion,52+20*expansion)
 if expansion>0.0:supporting_heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 supporting_heading.add_theme_font_size_override("font_size",roundi(18*text_scale))
 supporting_heading.add_theme_color_override("font_color",Color("cfdbdb"))
 supporting_heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(supporting_heading)
 var controls:=VBoxContainer.new()
 controls.position=Vector2(38,footer_y+18)
 controls.add_theme_constant_override("separation",8)
 layer.add_child(controls)
 var tabs:=HBoxContainer.new()
 tabs.add_theme_constant_override("separation",12)
 controls.add_child(tabs)
 group_buttons.append(add_button(tabs,"Primary cast",select.bind(-1),250,true,tabs_height))
 group_buttons.append(add_button(tabs,"Supporting cast",select.bind(-2),250,true,tabs_height))
 add_button(tabs,"Back",func():closed.emit(),160,false,tabs_height)
 var names:=GridContainer.new()
 names.columns=5
 names.add_theme_constant_override("h_separation",12)
 names.add_theme_constant_override("v_separation",8)
 controls.add_child(names)
 for i in records.size(): character_buttons.append(add_button(names,records[i].name,select.bind(i),250,true,names_height))
 # Appended after the name grid to preserve established keyboard navigation.
 portrait_button=Button.new()
 portrait_button.position=Vector2(1100-50*expansion,36)
 portrait_button.size=Vector2(284+50*expansion,48+34*expansion)
 if expansion>0.0:portrait_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 portrait_button.add_theme_font_size_override("font_size",roundi(20*text_scale))
 style_button(portrait_button)
 portrait_button.pressed.connect(cycle_portrait_angle)
 layer.add_child(portrait_button)
 # Keep the selection rail centered without modifying camera or portraits.
 get_viewport().size_changed.connect(layout_gallery.bind(layer,footer))
 layout_gallery(layer,footer)
 tabs.get_child(0).grab_focus()
 select(-1)
func layout_gallery(layer:CanvasLayer,footer:ColorRect)->void:
 var width:=get_viewport().get_visible_rect().size.x
 var offset:=(width-1440.0)*.5
 layer.offset.x=offset
 footer.position.x=-offset
 footer.size.x=width

func add_button(parent: Container, text: String, callback: Callable, width: float, selection: bool=false, height: float=44.0) -> Button:
 var button:=Button.new()
 button.text=text
 button.custom_minimum_size=Vector2(width,height)
 if text_scale>1.0:button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 button.add_theme_font_size_override("font_size",roundi(20*text_scale))
 button.toggle_mode=selection
 style_button(button)
 button.pressed.connect(callback)
 parent.add_child(button)
 return button
func button_finish(background: Color, border: Color, border_width: int=1) -> StyleBoxFlat:
 var style:=StyleBoxFlat.new()
 style.bg_color=background
 style.border_color=border
 style.set_border_width_all(border_width)
 style.set_corner_radius_all(4)
 style.content_margin_left=8
 style.content_margin_right=8
 return style
func style_button(button: Button) -> void:
 button.add_theme_stylebox_override("normal",button_finish(Color("26383c"),Color("3f5358")))
 button.add_theme_stylebox_override("hover",button_finish(Color("3a5357"),Color("91a5a4")))
 button.add_theme_stylebox_override("pressed",button_finish(Color("3e4846"),Color("b9a16e"),2))
 var focus:=button_finish(Color.TRANSPARENT,Color("f2e6be"),2)
 focus.draw_center=false
 button.add_theme_stylebox_override("focus",focus)
 button.add_theme_color_override("font_color",Color("e2e9e7"))
 button.add_theme_color_override("font_pressed_color",Color("fff1c9"))
func place_lights(center: float, portrait: bool) -> void:
 if portrait:
  key_light.position=Vector3(center-1.3,2.65,1.8)
  fill_light.position=Vector3(center+1.45,2.1,1.45)
  rim_light.position=Vector3(center+.75,2.45,-.75)
 else:
  key_light.position=Vector3(-2,3.4,3)
  fill_light.position=Vector3(3,2.4,2)
  rim_light.position=Vector3(.5,3.0,-1.1)
func update_portrait_camera() -> void:
 if selected_index<0:return
 var x:=actors[selected_index].position.x
 var y: float=records[selected_index].height-.25
 var angle:=PORTRAIT_ANGLES[portrait_angle]
 # Wider shoulders-to-hat framing, and real camera angles rather than
 # changing the character rig to rotate a pose.
 var offset:=Vector3(sin(angle)*1.44,.035,cos(angle)*1.44)
 camera.position=Vector3(x,y,0)+offset
 camera.fov=31
 camera.look_at(global_position+Vector3(x,y,0))
 portrait_button.text="View: "+PORTRAIT_LABELS[portrait_angle]+"  / Rotate"
func cycle_portrait_angle() -> void:
 if selected_index<0:return
 portrait_angle=(portrait_angle+1)%PORTRAIT_ANGLES.size()
 update_portrait_camera()
func select(index: int) -> void:
 selected_index=index
 portrait_angle=0
 portrait_button.visible=index>=0
 var group: String="primary" if index==-1 else "supporting" if index==-2 else records[index].cast_group
 group_buttons[0].set_pressed_no_signal(group=="primary")
 group_buttons[1].set_pressed_no_signal(group=="supporting")
 for i in character_buttons.size(): character_buttons[i].set_pressed_no_signal(i==index)
 for i in actors.size():
  var shown: bool=records[i].cast_group==group if index<0 else i==index
  actors[i].visible=shown
  # Hidden lineup actors have no visible animation work to do.
  actors[i].set_process(shown)
 if index<0:
  place_lights(0,false)
  camera.position=Vector3(0,1.12,6.2)
  camera.fov=35
  # At larger text sizes the bottom controls occupy more of the frame.
  # Lift the group composition within the available space without changing
  # individual portrait camera directions or the default-view framing.
  camera.look_at(global_position+Vector3(0,1.02-.27*clampf((text_scale-1.0)*2.0,0.0,1.0),0))
  heading.text="PRIMARY CAST" if index==-1 else "SUPPORTING CAST"
  supporting_heading.text="MIAMI METRO / CHARACTER GALLERY     Select a name to inspect."
  view_changed.emit("CAST LINEUP / ALL" if index==-1 else "CAST LINEUP / SUPPORTING")
 else:
  place_lights(actors[index].position.x,true)
  update_portrait_camera()
  heading.text=records[index].name.to_upper()
  supporting_heading.text=records[index].role+"      /      Stylized likeness in development"
  view_changed.emit("CAST LINEUP / "+records[index].id.to_upper())
func _unhandled_input(event: InputEvent) -> void:
 if event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled()
  closed.emit()
