extends RefCounted
## Tiny static set pieces: fuse a group of timber/metal members into one
## visible surface per finish rather than one node/draw per board or fastener.

static func place(stage: Node3D, id: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=id
	part.mesh=mesh
	part.material_override=material
	part.position=at
	stage.add_child(part)
	return part

static func boxes(parts: Array) -> ArrayMesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec in parts:
		var box:=BoxMesh.new()
		box.size=spec[0]
		surface.append_from(box,0,Transform3D(Basis.IDENTITY,spec[1]))
	return surface.commit()

# A loft follows a run of closed, convex cross sections; sloped faces have
# real normals, with flat edges and proper caps. No transparent glass pass.
static func loft(rings: Array) -> ArrayMesh:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center:=Vector3.ZERO
	for ring: Array in rings:
		for vertex: Vector3 in ring:
			center+=vertex
	center/=rings.size()*rings[0].size()
	var count: int=rings[0].size()
	for n in range(rings.size()-1):
		for i in count:
			var j: int=(i+1)%count
			face(mesh,rings[n][i],rings[n+1][i],rings[n+1][j],center)
			face(mesh,rings[n][i],rings[n+1][j],rings[n][j],center)
	for end: int in [0,rings.size()-1]:
		for i in range(1,count-1):
			face(mesh,rings[end][0],rings[end][i],rings[end][i+1],center)
	mesh.index()
	return mesh.commit()

static func face(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var normal: Vector3=(b-a).cross(c-a).normalized()
	if normal.is_zero_approx():return
	if normal.dot((a+b+c)/3.0-center)<0.0:
		normal=-normal
	else:
		var swap:=b
		b=c
		c=swap
	for point: Vector3 in [a,b,c]:
		mesh.set_normal(normal)
		mesh.add_vertex(point)
