extends Node3D
signal closed
signal view_changed(title: String)
var actors: Array[Node3D] = []
var records: Array = []
var camera: Camera3D
var heading: Label
var key_light: OmniLight3D
var fill_light: OmniLight3D
var rim_light: OmniLight3D
var portrait_button: Button
var selected_index := -1
var portrait_angle := 0
const PORTRAIT_ANGLES: Array[float]=[0.0,.52,1.22]
const PORTRAIT_LABELS: Array[String]=["Front","Three-quarter","Side"]
func _ready() -> void:
 records=JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
 var floor_material:=StandardMaterial3D.new()
 floor_material.albedo_color=Color("536169")
 floor_material.roughness=.95
 var backdrop:=StandardMaterial3D.new()
 backdrop.albedo_color=Color("34444b")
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
 key_light.light_energy=1.5
 key_light.omni_range=12
 add_child(key_light)
 fill_light=OmniLight3D.new()
 fill_light.light_color=Color("c6dfff")
 fill_light.light_energy=.72
 fill_light.omni_range=10
 add_child(fill_light)
 rim_light=OmniLight3D.new()
 rim_light.light_color=Color("e3eef1")
 rim_light.light_energy=.48
 rim_light.omni_range=9
 add_child(rim_light)
 camera=Camera3D.new()
 add_child(camera)
 camera.make_current()
 var layer:=CanvasLayer.new()
 add_child(layer)
 heading=Label.new()
 heading.position=Vector2(36,28)
 heading.size=Vector2(1050,100)
 heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 heading.add_theme_font_size_override("font_size",28)
 heading.add_theme_color_override("font_shadow_color",Color.BLACK)
 heading.add_theme_constant_override("shadow_offset_x",2)
 heading.add_theme_constant_override("shadow_offset_y",2)
 layer.add_child(heading)
 var controls:=VBoxContainer.new()
 controls.position=Vector2(38,704)
 controls.add_theme_constant_override("separation",8)
 layer.add_child(controls)
 var tabs:=HBoxContainer.new()
 tabs.add_theme_constant_override("separation",12)
 controls.add_child(tabs)
 add_button(tabs,"Primary cast",select.bind(-1),250)
 add_button(tabs,"Supporting cast",select.bind(-2),250)
 add_button(tabs,"Back",func():closed.emit(),160)
 var names:=GridContainer.new()
 names.columns=5
 names.add_theme_constant_override("h_separation",12)
 names.add_theme_constant_override("v_separation",8)
 controls.add_child(names)
 for i in records.size(): add_button(names,records[i].name,select.bind(i),250)
 # Appended after the name grid to preserve established keyboard navigation.
 portrait_button=Button.new()
 portrait_button.position=Vector2(1100,36)
 portrait_button.size=Vector2(284,48)
 portrait_button.add_theme_font_size_override("font_size",20)
 portrait_button.pressed.connect(cycle_portrait_angle)
 layer.add_child(portrait_button)
 tabs.get_child(0).grab_focus()
 select(-1)
func add_button(parent: Container, text: String, callback: Callable, width: float) -> void:
 var button:=Button.new()
 button.text=text
 button.custom_minimum_size=Vector2(width,44)
 button.add_theme_font_size_override("font_size",20)
 button.pressed.connect(callback)
 parent.add_child(button)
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
 for i in actors.size():
  var shown: bool=records[i].cast_group==group if index<0 else i==index
  actors[i].visible=shown
  # Hidden lineup actors have no visible animation work to do.
  actors[i].set_process(shown)
 if index<0:
  place_lights(0,false)
  camera.position=Vector3(0,1.12,6.2)
  camera.fov=35
  camera.look_at(global_position+Vector3(0,1.02,0))
  heading.text=("PRIMARY CAST" if index==-1 else "SUPPORTING CAST")+" / Select a name for a closer look."
  view_changed.emit("CAST LINEUP / ALL" if index==-1 else "CAST LINEUP / SUPPORTING")
 else:
  place_lights(actors[index].position.x,true)
  update_portrait_camera()
  heading.text=records[index].name.to_upper()+" / "+records[index].role+"\nStylized character interpretation; likeness remains in development."
  view_changed.emit("CAST LINEUP / "+records[index].id.to_upper())
func _unhandled_input(event: InputEvent) -> void:
 if event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled()
  closed.emit()
