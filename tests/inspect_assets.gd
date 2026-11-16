extends SceneTree
func _initialize() -> void:
	call_deferred("inspect")
func inspect() -> void:
	for path in ["res://assets/characters/Player.glb","res://assets/characters/Voss.glb","res://assets/props/chemistry_set/chemistry_set_1k.gltf"]:
		var n = load(path).instantiate()
		root.add_child(n)
		print("ASSET ",path," root ",n.transform)
		for m in n.find_children("*","MeshInstance3D",true,false):
			print("MESH ",m.name," aabb ",m.get_aabb()," transform ",m.global_transform," skin ",m.skin)
		for s in n.find_children("*","Skeleton3D",true,false):
			print("SKELETON ",s.global_transform," bone0 ",s.get_bone_global_pose(0))
		n.queue_free()
	quit()
