extends "res://scripts/room_kit.gd"
var guard: CharacterBody3D
var navigation=preload("res://scripts/navigation_grid.gd").new()
var file_visual: MeshInstance3D
var initialized := false
func _ready() -> void:
	name="ArchiveExercise"
	lighting()
	box(Vector3(0,-.12,0),Vector3(18,.2,16),cream,true)
	for x in [-9,9]:box(Vector3(x,1.65,0),Vector3(.18,3.3,16),wall_finish(),true)
	for z in [-8,8]:box(Vector3(0,1.65,z),Vector3(18,3.3,.18),wall_finish(),true)
	ceiling(Vector2(18,16))
	# Existing desks, cabinets and printed signage; no imported art is added.
	desk(Vector3(0,0,-5.8),"DECOY RECORD / EXERCISE")
	desk(Vector3(-6,0,6.5),"INTAKE / RETURN RECORD")
	file_visual=box(Vector3(-.6,.83,-5.7),Vector3(.4,.045,.3),wood)
	interact("exercise_file","Secure the sealed decoy record",Vector3(-.6,.9,-5.7),Vector3(.45,.15,.35))
	interact("exercise_exit","Return record / leave exercise",Vector3(-6,1.0,6.3),Vector3(.6,.3,.4))
	storage(Vector3(0,0,-1.7),Vector3(7,1.55,.65),"CENTRAL RECORDS")
	storage(Vector3(-4.9,0,-2.9),Vector3(.85,2.1,7.2),"SEALED ARCHIVE")
	storage(Vector3(-6.325,0,.2),Vector3(2.0,1.8,.7),"WEST COVER")
	storage(Vector3(6,0,.2),Vector3(2.6,1.3,.7),"EAST LOW COVER")
	storage(Vector3(5.5,0,-3.4),Vector3(2.2,1.3,.7),"TRANSFER FILES")
	box(Vector3(0,.003,1),Vector3(17,.012,.12),material(Color("b49e62")))
	sign_text("RESTRICTED ARCHIVE / OBSERVATION EXERCISE",Vector3(0,2.3,-7.85),28)
	sign_text("WEST: TALL COVER     EAST: LOW COVER / CROUCH",Vector3(0,2.25,7.85),20,PI)
func storage(pos: Vector3, size: Vector3, title: String) -> void:
	var cabinet := box(pos+Vector3(0,size.y/2,0),size,teal,true)
	cabinet.name=title.to_pascal_case()
	var doors := maxi(1,int(size.x/.9))
	for index in range(doors):
		var x: float=pos.x-size.x/2+(index+.5)*size.x/doors
		box(Vector3(x,pos.y+size.y*.55,pos.z+size.z/2+.01),Vector3(.025,size.y*.7,.018),dark)
		box(Vector3(x+.1,pos.y+size.y*.55,pos.z+size.z/2+.03),Vector3(.035,.16,.03),dark)
	sign_text(title,pos+Vector3(0,size.y*.8,size.z/2+.04),12)
func initialize(player: CharacterBody3D, record: RefCounted) -> void:
	await get_tree().physics_frame;await get_tree().physics_frame
	if not is_inside_tree():return
	navigation.build(get_world_3d().direct_space_state,Rect2(-8.4,-7.4,16.8,14.8))
	guard=preload("res://scripts/guard.gd").new()
	add_child(guard)
	guard.position=Vector3(4,.05,-3.5);guard.rotation.y=PI
	guard.target=player;guard.navigation=navigation;guard.restricted_z=1
	guard.route=PackedVector3Array([Vector3(4,0,-.5),Vector3(-4,0,-.5),Vector3(-4,0,-3.5),Vector3(4,0,-3.5)])
	guard.sensor.until_sample=.075
	file_visual.visible=not record.exercise_carried
	initialized=true
