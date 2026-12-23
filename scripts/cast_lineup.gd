extends Node3D
signal closed
signal view_changed(title: String)
var actors: Array[Node3D] = []
var records: Array = []
var camera: Camera3D
var heading: Label
func _ready() -> void:
 records=JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
 var matte:=StandardMaterial3D.new()
 matte.albedo_color=Color("687574")
 for specification in [[Vector3(0,-.09,0),Vector3(12,.15,8)],[Vector3(0,2,-2),Vector3(12,4,.15)]]:
  var mesh:=MeshInstance3D.new()
  var shape:=BoxMesh.new()
  shape.size=specification[1]
  mesh.mesh=shape
  mesh.material_override=matte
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
 var key:=OmniLight3D.new()
 key.position=Vector3(-2,3.4,3)
 key.light_energy=1.4
 key.omni_range=12
 add_child(key)
 var fill:=OmniLight3D.new()
 fill.position=Vector3(3,2.4,2)
 fill.light_energy=.75
 fill.omni_range=10
 add_child(fill)
 camera=Camera3D.new()
 add_child(camera)
 camera.make_current()
 var layer:=CanvasLayer.new()
 add_child(layer)
 heading=Label.new()
 heading.position=Vector2(36,28)
 heading.size=Vector2(1360,100)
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
 tabs.get_child(0).grab_focus()
 select(-1)
func add_button(parent: Container, text: String, callback: Callable, width: float) -> void:
 var button:=Button.new()
 button.text=text
 button.custom_minimum_size=Vector2(width,44)
 button.add_theme_font_size_override("font_size",20)
 button.pressed.connect(callback)
 parent.add_child(button)
func select(index: int) -> void:
 var group: String="primary" if index==-1 else "supporting" if index==-2 else records[index].cast_group
 for i in actors.size():
  var shown: bool=records[i].cast_group==group if index<0 else i==index
  actors[i].visible=shown
  # Hidden lineup actors have no visible animation work to do.
  actors[i].set_process(shown)
 if index<0:
  camera.position=Vector3(0,1.12,6.2)
  camera.fov=35
  camera.look_at(global_position+Vector3(0,1.02,0))
  heading.text=("PRIMARY CAST" if index==-1 else "SUPPORTING CAST")+" / Select a name for a closer look."
  view_changed.emit("CAST LINEUP / ALL" if index==-1 else "CAST LINEUP / SUPPORTING")
 else:
  var x:=actors[index].position.x
  var y: float=records[index].height-.18
  camera.position=Vector3(x,y+.01,1.05)
  camera.fov=28
  camera.look_at(global_position+Vector3(x,y,0))
  heading.text=records[index].name.to_upper()+" / "+records[index].role+"\nStylized character interpretation; likeness remains in development."
  view_changed.emit("CAST LINEUP / "+records[index].id.to_upper())
func _unhandled_input(event: InputEvent) -> void:
 if event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled()
  closed.emit()
