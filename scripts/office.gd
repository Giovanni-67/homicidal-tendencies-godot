extends Node3D
var cream := material(Color("c5c3ac"))
var teal := material(Color("54736d"))
var dark := material(Color("283736"))
var wood := material(Color("795b3f"))
var paper := material(Color("e2decb"))
var screen := material(Color("244d53"), true)
var actors: Array = []
func material(color: Color, emission: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.5
	return m
func box(pos: Vector3, size: Vector3, mat: Material, solid: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = mat
	mesh.position = pos
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.position = pos
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
	return mesh
func sign_text(text: String, pos: Vector3, size: int = 40, yaw: float = 0) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.006
	label.modulate = Color("eceddc")
	label.outline_size = 0
	label.shaded = true
	label.rotation.y = yaw
	add_child(label)
func interact(id: String, label: String, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 3 if id in ["batista", "masuka"] else 2
	body.set_meta("interaction", id)
	body.set_meta("label", label)
	var shape := CollisionShape3D.new()
	var cube := BoxShape3D.new()
	cube.size = size
	shape.shape = cube
	body.add_child(shape)
	add_child(body)
func imported(path: String, pos: Vector3, desired_width: float) -> Node3D:
	var model: Node3D = load(path).instantiate()
	add_child(model)
	var bounds := AABB()
	var first := true
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (model.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		if first: bounds = a; first = false
		else: bounds = bounds.merge(a)
	if bounds.size.x > 0.001:
		var factor := desired_width / bounds.size.x
		model.scale *= factor
		model.position = pos - Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	return model
func desk(pos: Vector3, owner: String) -> void:
	imported("res://assets/props/metal_office_desk/metal_office_desk_1k.gltf", pos, 1.8)
	var collision_proxy := box(pos + Vector3(0,0.47,0), Vector3(1.75,0.9,0.85), dark, true)
	collision_proxy.visible = false
	box(pos + Vector3(0,0.95,0), Vector3(1.9,0.08,1.0), wood)
	box(pos + Vector3(0,1.13,-0.22), Vector3(0.1,0.35,0.1), dark)
	box(pos + Vector3(0,1.39,-0.26), Vector3(0.68,0.43,0.07), dark)
	box(pos + Vector3(0,1.39,-0.217), Vector3(0.59,0.34,0.01), screen)
	box(pos + Vector3(0,1.01,0.08), Vector3(0.6,0.03,0.18), dark)
	for i in range(4):
		var file := box(pos + Vector3(-0.63 + i*0.025,1.01+i*0.012,0.0), Vector3(0.35,0.015,0.3), paper)
		file.rotation.y = i * 0.12
	box(pos + Vector3(0.55,1.06,0.22), Vector3(0.23,0.12,0.13), dark)
	sign_text(owner, pos+Vector3(0.55,1.18,0.35), 13)
	box(pos+Vector3(0,0.5,0.95),Vector3(0.48,0.1,0.48),dark)
	box(pos+Vector3(0,0.85,1.13),Vector3(0.48,0.6,0.08),dark)
func actor(id: String, title: String, pos: Vector3, asset: String) -> void:
	var model = load("res://scripts/cast.gd").new()
	add_child(model)
	model.position = pos
	model.setup("res://assets/characters/"+asset+".glb")
	interact(id, "Talk to "+title, pos+Vector3(0,0.95,0), Vector3(0.75,1.9,0.65))
func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("b1c7c4")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("d0ddd5")
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-35,0)
	sun.light_color = Color("f2dfb6")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	var floor_material := ShaderMaterial.new()
	floor_material.shader = load("res://assets/materials/vinyl.gdshader")
	box(Vector3(0,-0.12,0),Vector3(26,0.2,22),floor_material,true)
	for x in [-13,13]:
		box(Vector3(x,1.7,0),Vector3(0.2,3.4,22),cream,true)
		box(Vector3(x,0.6,0),Vector3(0.23,1.2,22),teal)
	for z in [-11,11]:
		box(Vector3(0,1.7,z),Vector3(26,3.4,0.2),cream,true)
		box(Vector3(0,0.6,z),Vector3(26,1.2,0.23),teal)
	# Lab and glass offices use real openings, not invisible collision walls.
	for z in [-7,4.7]: box(Vector3(-3.5,1.65,z),Vector3(0.13,3.3,7.0),dark,true)
	for z in [-9.5,-8.0,-6.5,-5.0,3.0,4.5,6,7.5]:
		box(Vector3(-3.4,1.8,z),Vector3(0.04,2.3,0.045),cream)
	box(Vector3(-3.5,3.1,0),Vector3(0.2,0.4,22),dark)
	for x in [-10,-5,0,5,10]:
		box(Vector3(x,3.35,0),Vector3(0.06,0.1,22),dark)
	for z in [-8,-4,0,4,8]:
		box(Vector3(0,3.35,z),Vector3(26,0.1,0.06),dark)
		for x in [-8,0,8]:
			box(Vector3(x,3.3,z),Vector3(1.6,0.06,0.55),material(Color("e5eadb"),true))
			var light := OmniLight3D.new()
			light.position = Vector3(x,2.9,z)
			light.light_color = Color("e3ead7")
			light.light_energy = 0.45
			light.omni_range = 5.0
			add_child(light)
	box(Vector3(0,3.55,0),Vector3(26,0.15,22),cream)
	for x in [-9,-6,0,3,6,9]:
		box(Vector3(x,1.6,-8.2),Vector3(0.08,3.2,0.08),dark,true)
	box(Vector3(4,2.8,-8.2),Vector3(17,0.08,0.12),dark)
	for x in [0,3,6,9]:
		box(Vector3(x+1.2,1.35,-8.2),Vector3(2.25,2.6,0.045),material(Color("8baba8")),true)
		for y in [1.1,1.45,1.8,2.15]:box(Vector3(x+1.2,y,-8.16),Vector3(2.2,0.025,0.04),cream)
	sign_text("MIAMI METRO
HOMICIDE DIVISION",Vector3(3,2.5,-10.8),65)
	sign_text("BLOOD SPATTER ANALYSIS",Vector3(-8,2.45,-10.8),32)
	for x in [0,4.5,9]:
		for z in [-4.3,3.0]:desk(Vector3(x,0,z),"BATISTA" if x==0 and z==-4.3 else "CASEWORK")
	desk(Vector3(-8,0,3.0),"DEXTER MORGAN")
	desk(Vector3(-8,0,-6),"VINCE MASUKA")
	# The physical case folder and receipt have compact hit targets.
	box(Vector3(-8.5,1.04,3.2),Vector3(0.47,0.045,0.35),material(Color("b79962")))
	interact("file","Read chain-of-custody file",Vector3(-8.5,1.09,3.2),Vector3(0.5,0.12,0.4))
	box(Vector3(-7.35,1.04,-5.8),Vector3(0.4,0.04,0.35),paper)
	interact("sample","Examine dispatch and lab receipt",Vector3(-7.35,1.1,-5.8),Vector3(0.5,0.2,0.4))
	actor("batista","Angel Batista",Vector3(1.3,0,-1.5),"Voss")
	actor("masuka","Vince Masuka",Vector3(-6,0,-4.0),"Lookout")
	# Shelving, paper trays, noticeboard and work surfaces provide office detail.
	for z in [-7,-4,-1,2,5]:
		box(Vector3(12,0.8,z),Vector3(0.8,1.6,1.25),teal,true)
		for y in [0.3,0.7,1.1,1.5]:
			box(Vector3(11.58,y,z),Vector3(0.04,0.03,1.1),dark)
			for j in range(6):box(Vector3(11.53,y+0.12,z-0.4+j*0.15),Vector3(0.15,0.2,0.11),material(Color(0.42+j*.02,0.36,0.23)))
	box(Vector3(6,1.7,10.85),Vector3(4.5,1.8,0.08),wood)
	for j in range(10):box(Vector3(4.3+j%5*0.8,1.3+j/5*0.65,10.79),Vector3(0.5,0.5,0.01),paper)
	for x in [-11.5,11.5]:
		box(Vector3(x,0.3,9),Vector3(0.5,0.6,0.5),wood)
		for j in range(7):
			var leaf := box(Vector3(x,0.8+j*.12,9),Vector3(.5,.035,.18),teal)
			leaf.rotation.y = j * 1.2
	# Imported small lab props; no additional downloads.
	imported("res://assets/props/chemistry_set/chemistry_set_1k.gltf",Vector3(-8,1.02,-6.0),0.65)
