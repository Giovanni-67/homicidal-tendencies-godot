extends RefCounted
var graph := AStar3D.new()
var spacing := .4 # Represents the archive's 0.9m aisles with capsule clearance.
var path_requests := 0
func build(space: PhysicsDirectSpaceState3D, bounds: Rect2, clearance_radius: float = .31) -> void:
	graph.clear()
	var cells := {}
	var capsule := CapsuleShape3D.new()
	capsule.radius=clearance_radius;capsule.height=1.75
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=capsule;query.collision_mask=1;query.margin=.025
	for x in range(int(bounds.size.x/spacing)+1):
		for z in range(int(bounds.size.y/spacing)+1):
			var point := Vector3(bounds.position.x+x*spacing,0,bounds.position.y+z*spacing)
			query.transform=Transform3D(Basis.IDENTITY,point+Vector3(0,.93,0))
			query.motion=Vector3.ZERO
			if not space.intersect_shape(query,1).is_empty():continue
			var id := graph.get_available_point_id()
			graph.add_point(id,point)
			cells[Vector2i(x,z)]=id
	for cell in cells:
		for direction in [Vector2i(1,0),Vector2i(0,1)]:
			var adjacent: Vector2i=cell+direction
			if not cells.has(adjacent):continue
			var origin := graph.get_point_position(cells[cell])
			query.transform=Transform3D(Basis.IDENTITY,origin+Vector3(0,.93,0))
			query.motion=graph.get_point_position(cells[adjacent])-origin
			# Clear endpoints alone do not establish a safe edge across a thin wall.
			if space.cast_motion(query)[0]>.999:graph.connect_points(cells[cell],cells[adjacent])
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	path_requests+=1
	if graph.get_point_count()==0:return PackedVector3Array()
	return graph.get_point_path(graph.get_closest_point(from),graph.get_closest_point(to))
