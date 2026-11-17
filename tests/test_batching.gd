extends SceneTree
func _initialize() -> void:call_deferred("verify")
func verify() -> void:
	var room=load("res://scripts/room_kit.gd").new();root.add_child(room)
	var originals: Array=[]
	for i in range(3):
		var mesh=room.box(Vector3(i*3,1,0),Vector3(1+i*.3,2,.4),room.dark,true)
		mesh.rotation.y=i*.15;originals.append(mesh)
	room.batch_static_boxes()
	var batch=room.get_node("StaticBoxBatch")
	if batch.multimesh.instance_count!=3:push_error("All three boxes must be instanced");quit(1);return
	for i in range(3):
		var original=originals[i]
		# The dummy headless renderer does not retain readable GPU transforms.
		# Verify physical behavior here; real WebGL screenshots verify rendering.
		if original.visible:push_error("Original must not render over its instance");quit(1);return
	await physics_frame;await physics_frame
	for i in range(3):
		var ray=PhysicsRayQueryParameters3D.create(Vector3(i*3,1,3),Vector3(i*3,1,-3),17)
		if room.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			push_error("Batching must retain solid and vision collisions");quit(1);return
	print("STATIC BOX BATCH COUNT AND COLLISIONS: PASS");quit(0)
