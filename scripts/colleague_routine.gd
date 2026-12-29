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
var routine_phase := 0.0
var attention_time := 0.0
func configure(id: String, visual: Node3D, owner_node: Node, points: Array, phase: float) -> void:
	identity=id;actor=visual;manager=owner_node;stations=points;elapsed=phase
	routine_phase=phase
	mode=stations[0][1]
	name="Colleague_"+id
	collision_layer=10;collision_mask=13
	set_meta("interaction",id);set_meta("label","Talk to "+actor.profile(id).name)
	# Only ordinary conversational NPCs may use forgiving, visible aim assistance.
	add_to_group("metro_talk_target")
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
func request_station(index: int) -> bool:
	# Commit station intent only after a valid route has been accepted.
	# A busy corridor must not turn someone toward a desk they never reached.
	if index<0 or index>=stations.size():return false
	if not request(stations[index][0],"Walking"):return false
	station=index
	return true

func work_break() -> bool:
	# A brief, staggered glance up from ordinary desk work. The existing
	# station dwell time remains untouched; this is presentation only.
	return mode=="Working" and elapsed>2.0 and fmod(elapsed+routine_phase,9.2)>7.9

func stationary_activity() -> String:
	if mode=="Reviewing documents":return "Review"
	if mode=="Coworker exchange":return manager.exchange_activity(self)
	if mode=="Working" and not work_break():return "Work"
	return "Idle"

func attention_activity(conversation: bool) -> String:
	# Looking up from a document isn't putting it away. Even in a conversation
	# the reader keeps their hands on the page; the visual handles the glance
	# separately from the work animation. Other colleagues only use Talk for
	# an actual exchange, not merely because a player stood nearby.
	if mode=="Reviewing documents":return "Review"
	if conversation:return "Talk"
	if mode=="Coworker exchange":return stationary_activity()
	return "Idle"

func stationary_facing(delta: float) -> void:
	if mode=="Coworker exchange":
		var partner: Node3D=manager.exchange_partner(self)
		if is_instance_valid(partner):
			face(partner.global_position,delta)
			return
	var target: Vector3=stations[station][2]
	if work_break():
		# Keep feet planted while the colleague glances up, then resumes work.
		var local_direction := target-global_position
		target=global_position+local_direction.rotated(Vector3.UP,sin(routine_phase)*.22)
	face(target,delta)

func _physics_process(delta: float) -> void:
	clock+=delta
	if not manager.ready_for_work:return
	if not manager.enabled:
		# A modal stops routes, not everyone else's work posture. The actual
		# speaker turns toward Dexter while stationary coworkers keep their task.
		if manager.speaker==identity:
			actor.set_attention_target(manager.player)
			actor.set_activity(attention_activity(true));face(manager.player.global_position,delta)
		else:
			actor.set_attention_target(null)
			actor.set_activity("Idle" if mode in ["Walking","Yielding"] else stationary_activity())
		attention_time=0.0
		velocity=Vector3.ZERO;return
	decision_elapsed+=delta;elapsed+=delta
	var distance=global_position.distance_to(manager.player.global_position)
	attention_time=minf(.45,attention_time+delta) if distance<2.6 else maxf(0.0,attention_time-delta*2.0)
	if decision_elapsed>=.2:
		decision_elapsed=0
		if distance<1.05 and clock-replanned_at>1.5:
			var refuge=manager.yield_point(self)
			if refuge!=Vector3.INF:request(refuge,"Yielding")
		elif distance<2.6 and mode!="Yielding":held_until=clock+1.5
		elif clock>held_until and mode not in ["Walking","Yielding"] and elapsed>(24 if mode=="Coworker exchange" else 10+station*2):
			if not request_station((station+1)%stations.size()):elapsed=8;recoveries+=1
	if distance<2.6 and mode!="Yielding":
		# Keep the same safe physical stop for passing players, but avoid
		# turning and gesticulating at everyone who briefly walks by.
		if attention_time>=.45:
			actor.set_attention_target(manager.player)
			face(manager.player.global_position,delta);actor.set_activity(attention_activity(false))
		else:
			actor.set_attention_target(null)
			actor.set_activity("Idle" if mode=="Walking" else stationary_activity())
		velocity=Vector3.ZERO;return
	actor.set_attention_target(null)
	if mode in ["Walking","Yielding"]:
		while waypoint<path.size() and Vector2(global_position.x-path[waypoint].x,global_position.z-path[waypoint].z).length()<.16:waypoint+=1
		if waypoint>=path.size():
			mode="Waiting" if mode=="Yielding" else stations[station][1];elapsed=0
			actor.set_activity(stationary_activity())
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
		stationary_facing(delta)
		actor.set_activity(stationary_activity())
	last_position=global_position
