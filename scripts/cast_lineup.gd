extends Node3D
signal closed
signal view_changed(title: String)
var actors: Array[Node3D] = []
var records: Array = []
var camera: Camera3D
var heading: Label
func _ready() -> void:
	records = JSON.parse_string(FileAccess.get_file_as_string("res://data/cast.json"))
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color("687574")
	for specification in [[Vector3(0,-.09,0),Vector3(12,.15,8)],[Vector3(0,2,-2),Vector3(12,4,.15)]]:
		var mesh := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = specification[1]
		mesh.mesh = shape
		mesh.material_override = matte
		mesh.position = specification[0]
		add_child(mesh)
	for i in records.size():
		var actor = load("res://scripts/cast.gd").new()
		add_child(actor)
		actor.position.x = (i-2)*1.06
		actor.setup_identity(records[i].id)
		actors.append(actor)
	var key := OmniLight3D.new()
	key.position = Vector3(-2,3.4,3)
	key.light_energy = 1.4
	key.omni_range = 12
	add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(3,2.4,2)
	fill.light_energy = .75
	fill.omni_range = 10
	add_child(fill)
	camera = Camera3D.new()
	add_child(camera)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	heading = Label.new()
	heading.position = Vector2(36,28)
	heading.add_theme_font_size_override("font_size",28)
	heading.add_theme_color_override("font_shadow_color",Color.BLACK)
	heading.add_theme_constant_override("shadow_offset_x",2)
	heading.add_theme_constant_override("shadow_offset_y",2)
	layer.add_child(heading)
	var buttons := HBoxContainer.new()
	buttons.position = Vector2(70,812)
	buttons.add_theme_constant_override("separation",12)
	layer.add_child(buttons)
	for i in range(-1,records.size()+1):
		var button := Button.new()
		button.text = "Full lineup" if i == -1 else "Back" if i == records.size() else records[i].name
		button.custom_minimum_size = Vector2(150,52)
		button.add_theme_font_size_override("font_size",20)
		if i == records.size(): button.pressed.connect(func():closed.emit())
		else: button.pressed.connect(select.bind(i))
		buttons.add_child(button)
	buttons.get_child(0).grab_focus()
	select(-1)
func select(index: int) -> void:
	for i in actors.size(): actors[i].visible = index < 0 or i == index
	if index < 0:
		camera.position = Vector3(0,1.1,5.4)
		camera.fov = 35
		camera.look_at(global_position+Vector3(0,1.02,0))
		heading.text = "MIAMI METRO / CAST LINEUP\nSelect a character to inspect the face and styling."
		view_changed.emit("CAST LINEUP / ALL")
	else:
		var x := actors[index].position.x
		var y: float = records[index].height-.18
		camera.position = Vector3(x,y+.01,1.05)
		camera.fov = 28
		camera.look_at(global_position+Vector3(x,y,0))
		heading.text = records[index].name.to_upper()+" / "+records[index].role+"\nAuthored stylized interpretation; not an actor scan."
		view_changed.emit("CAST LINEUP / "+records[index].id.to_upper())
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
