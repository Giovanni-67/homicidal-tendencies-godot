extends Node3D
## Lightweight scenic primitives for fixed-camera fictional chapter transitions.
## No gameplay state, interaction targets, character replicas, or physics.

func tone(color: Color, roughness: float = .85) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=roughness
	return mat

func surface(id: String, size: Vector3, at: Vector3, mat: Material, yaw: float = 0.0) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=id
	var mesh:=BoxMesh.new()
	mesh.size=size
	part.mesh=mesh
	part.material_override=mat
	part.position=at
	part.rotation.y=yaw
	add_child(part)
	return part

func shape(id: String, mesh: PrimitiveMesh, at: Vector3, mat: Material, size_scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=id
	part.mesh=mesh
	part.material_override=mat
	part.position=at
	part.scale=size_scale
	add_child(part)
	return part

func luminaire(id: String, at: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp:=OmniLight3D.new()
	lamp.name=id
	lamp.position=at
	lamp.light_color=tint
	lamp.light_energy=energy
	lamp.omni_range=reach
	lamp.shadow_enabled=false
	add_child(lamp)
	return lamp

func view(id: String, at: Vector3, subject: Vector3, background_color: Color, ambient_color: Color) -> Camera3D:
	var camera:=Camera3D.new()
	camera.name=id
	camera.fov=52.0
	camera.position=at
	camera.near=.08
	camera.far=80
	var atmosphere:=Environment.new()
	atmosphere.background_mode=Environment.BG_COLOR
	atmosphere.background_color=background_color
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color=ambient_color
	atmosphere.ambient_light_energy=.52
	camera.environment=atmosphere
	add_child(camera)
	camera.look_at(subject)
	return camera
