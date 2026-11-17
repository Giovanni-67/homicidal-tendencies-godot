extends RefCounted
var sight_range := 13.0
var half_angle := 55.0
var can_see := false
var visibility := 0.0
var last_known_position := Vector3.ZERO
var has_last_position := false
var ray_count := 0
var until_sample := 0.0
func tick(delta: float, space: PhysicsDirectSpaceState3D, eye: Vector3, forward: Vector3, target: Node3D) -> void:
	until_sample-=delta
	if until_sample>0:return
	until_sample=.15
	sample(space,eye,forward,target)
func sample(space: PhysicsDirectSpaceState3D, eye: Vector3, forward: Vector3, target: Node3D) -> void:
	can_see=false;visibility=0
	var head: Vector3=target.view_origin()
	var offset := head-eye
	if offset.length_squared()>sight_range*sight_range:return
	var flat := Vector3(offset.x,0,offset.z)
	if flat.length_squared()>.001 and forward.normalized().dot(flat.normalized())<cos(deg_to_rad(half_angle)):return
	for endpoint in [head,target.global_position+Vector3(0,target.eye_height()*.65,0)]:
		var query := PhysicsRayQueryParameters3D.create(eye,endpoint,16)
		query.hit_from_inside=true
		ray_count+=1
		if space.intersect_ray(query).is_empty():visibility+=.5
	can_see=visibility>0
	if can_see:
		last_known_position=target.global_position
		has_last_position=true
