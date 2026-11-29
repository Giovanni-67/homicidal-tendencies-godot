extends CharacterBody3D
var identity := ""
var actor: Node3D
var manager: Node
var stations: Array=[]
var station := 0
var mode := "Working"
var elapsed := 0.0
var decision_elapsed := 0.0
var path: PackedVector3Array=[]
var waypoint := 0
var goal := Vector3.ZERO
var travelled := 0.0
var recoveries := 0
var stalled := 0.0
var last_position := Vector3.ZERO
var replanned_at := -10.0
var clock := 0.0
var held_until := 0.0
func configure(id: String, visual: Node3D, owner_node: Node, points: Array, phase: float) -> void:
	identity=id;actor=visual;manager=owner_node;stations=points;elapsed=phase
	name="Colleague_"+id
	collision_layer=10;collision_mask=13
	set_meta("interaction",id);set_meta("label","Talk to "+actor.profile(id).name)
	var shape=CollisionShape3D.new();var capsule=CapsuleShape3D.new()
	capsule.radius=.26;capsule.height=1.7;shape.shape=capsule;shape.position.y=.85;add_child(shape)
	actor.set_meta("routine_controlled",true)
	actor.movement_interval=1.0/30.0
	last_position=position
func face(point: Vector3, delta: float) -> void:
	var direction=point-global_position;direction.y=0
	if direction.length_squared()>.01:rotation.y=lerp_angle(rotation.y,atan2(direction.x,direction.z),minf(1,delta*5))
	actor.rotation=Vector3.ZERO
func request(point: Vector3, next_mode: String) -> bool:
	if next_mode=="Walking" and not manager.movement_slot(self):return false
	var route=manager.navigation.path(global_position,point)
	if route.is_empty() or route[-1].distance_to(point)>.75:return false
	path=route;waypoint=0;goal=point;mode=next_mode;elapsed=0;stalled=0;replanned_at=clock
	return true
func _physics_process(delta: float) -> void:
	clock+=delta
	if not manager.ready_for_work:return
	if not manager.enabled:
		actor.set_activity("Talk" if manager.speaker==identity else "Idle")
		if manager.speaker==identity:face(manager.player.global_position,delta)
		velocity=Vector3.ZERO;return
	decision_elapsed+=delta;elapsed+=delta
	var distance=global_position.distance_to(manager.player.global_position)
	if decision_elapsed>=.2:
		decision_elapsed=0
		if distance<1.05 and clock-replanned_at>1.5:
			var refuge=manager.yield_point(self)
			if refuge!=Vector3.INF:request(refuge,"Yielding")
		elif distance<2.6 and mode!="Yielding":held_until=clock+1.5
		elif clock>held_until and mode not in ["Walking","Yielding"] and elapsed>(24 if mode=="Coworker exchange" else 10+station*2):
			station=(station+1)%stations.size()
			if not request(stations[station][0],"Walking"):elapsed=8;recoveries+=1
	if distance<2.6 and mode!="Yielding":
		face(manager.player.global_position,delta);actor.set_activity("Talk");velocity=Vector3.ZERO;return
	if mode in ["Walking","Yielding"]:
		while waypoint<path.size() and Vector2(global_position.x-path[waypoint].x,global_position.z-path[waypoint].z).length()<.16:waypoint+=1
		if waypoint>=path.size():
			mode="Waiting" if mode=="Yielding" else stations[station][1];elapsed=0
			actor.set_activity("Idle" if mode=="Waiting" else "Review" if mode=="Reviewing documents" else "Talk" if mode=="Coworker exchange" else "Work")
		else:
			var direction=path[waypoint]-global_position;direction.y=0
			face(global_position+direction,delta);direction=direction.normalized()
			velocity=direction*1.05;velocity.y=-1;move_and_slide();actor.set_activity("Walk")
			var moved=global_position.distance_to(last_position);travelled+=moved
			stalled=stalled+delta if moved<.001 else 0
			if stalled>1.5 and clock-replanned_at>=2:
				recoveries+=1
				var refuge=manager.yield_point(self)
				if refuge==Vector3.INF or not request(refuge,"Yielding"):mode="Waiting";elapsed=7;path.clear()
	else:
		velocity=Vector3.ZERO
		face(stations[station][2],delta)
		actor.set_activity("Review" if mode=="Reviewing documents" else "Talk" if mode=="Coworker exchange" else "Work" if mode=="Working" else "Idle")
	last_position=global_position
