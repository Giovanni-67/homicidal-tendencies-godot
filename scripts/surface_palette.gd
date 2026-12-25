extends RefCounted
# Shared, small textures. World projection keeps grain scale stable on batches.
static var cache: Dictionary = {}
static func surface(kind: String, tint: Color = Color.WHITE) -> Material:
	var key := kind+str(tint)
	if cache.has(key):return cache[key]
	if kind=="terrazzo":
		var floor_mat:=ShaderMaterial.new()
		floor_mat.shader=load("res://assets/materials/polish/floor.gdshader")
		floor_mat.set_shader_parameter("aggregate",load("res://assets/materials/Terrazzo018_2K-JPG_Color.jpg"))
		floor_mat.set_shader_parameter("tint",tint)
		cache[key]=floor_mat
		return floor_mat
	var mat := StandardMaterial3D.new()
	var path := "res://assets/materials/polish/"+kind+".png"
	mat.albedo_texture=load(path)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.albedo_color=tint
	mat.uv1_triplanar=true
	mat.uv1_world_triplanar=true
	mat.uv1_scale=Vector3.ONE*(.5 if kind=="oak" else 3.0)
	# Painted enamel takes a soft practical-light highlight while woven fabric
	# and acoustic ceiling tiles remain matte. Retain the established oak finish.
	match kind:
		"oak":mat.roughness=.56
		"enamel":mat.roughness=.67
		"linen":mat.roughness=.92
		"ceiling":mat.roughness=.94
		_:mat.roughness=.86
	cache[key]=mat
	return mat
