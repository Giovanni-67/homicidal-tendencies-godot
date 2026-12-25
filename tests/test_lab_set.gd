extends SceneTree

func _initialize() -> void:
	call_deferred("verify")

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func verify() -> void:
	var room = load("res://scripts/room_kit.gd").new()
	root.add_child(room)
	var finish: Material=room.material(Color("43555a"))
	# Test the two actual surface orientations, including separate upright pulls.
	room.lab_cabinet_pull(Vector3.ZERO,.29,Vector3.RIGHT,false,finish)
	room.lab_cabinet_pull(Vector3(1,1,1),.16,Vector3.BACK,true,finish)
	room.lab_task_strip(Vector3(3,1.774,1),1.45)
	room.lab_task_strip(Vector3(3,1.774,-1),1.45)
	var grips:=get_nodes_in_group("lab_pull_grip")
	var mounts:=get_nodes_in_group("lab_pull_mount")
	var housings:=get_nodes_in_group("lab_task_strip_housing")
	var lenses:=get_nodes_in_group("lab_task_strip_lens")
	if grips.size()!=2 or mounts.size()!=4 or housings.size()!=2 or lenses.size()!=2:
		fail("Each shallow pull and diffuser must retain its fitted assembly")
		return
	if grips[0].mesh.size!=Vector3(.018,.021,.29) or grips[1].mesh.size!=Vector3(.021,.16,.018):
		fail("West drawer and rear door pull should turn to follow their mounting surface")
		return
	if housings[0].material_override!=housings[1].material_override or lenses[0].material_override!=lenses[1].material_override:
		fail("Repeated task-strip finishes must share their material resources")
		return
	for i in range(2):
		if absf(housings[i].position.y+housings[i].mesh.size.y*.5-1.8)>.001 or lenses[i].position.y>=housings[i].position.y or lenses[i].cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			fail("Under-cabinet fixtures must sit flush to the cabinet bottom")
			return
	for visual in grips+mounts+housings+lenses:
		if visual.get_child_count()!=0:
			fail("Fitted finishes must not alter collision or interaction targets")
			return
	if not room.find_children("*","Light3D").is_empty():
		fail("Task-strip lens must not add expensive local lights")
		return
	room.batch_static_boxes()
	for visual in grips+mounts:
		if visual.visible:
			fail("Repeated handles should be batched in the static room pass")
			return
	print("FITTED LAB PULLS AND TASK STRIPS: PASS")
	quit(0)
