extends Node
signal ambient_line(index: int)
var player: CharacterBody3D
var office: Node3D
var enabled := false
var ready_for_work := false
var speaker := ""
var navigation=preload("res://scripts/navigation_grid.gd").new()
var colleagues: Dictionary={}
var exchange_elapsed := 0.0
var exchanging := false
var exchanges := 0
var audio_director: Node
# The animated arm/hand envelope is wider than a torso collider. Keep
# ordinary Metro routes clear of furniture without enlarging player collision
# or changing the separate archive/field navigation clearance.
const WALK_CLEARANCE := .48
const STATIONS={
	"batista":[[Vector3(.3,0,-1.5),"Reviewing documents",Vector3(1.5,1,-1.1)],[Vector3(1.5,0,-2.6),"Working",Vector3(0,1,-4.3)],[Vector3(4.2,0,.3),"Coworker exchange",Vector3(5.2,1,.5)]],
	"debra":[[Vector3(6.5,0,1.2),"Reviewing documents",Vector3(8.4,1,3)],[Vector3(7.7,0,1.2),"Working",Vector3(9,1,3)],[Vector3(5.2,0,.5),"Coworker exchange",Vector3(4.2,1,.3)]],
	"doakes":[[Vector3(9,0,-1),"Working",Vector3(6,1,-1)],[Vector3(10.3,0,-2.2),"Reviewing documents",Vector3(9,1,-4.3)],[Vector3(8.2,0,.2),"Working",Vector3(4.5,1,0)]],
	"masuka":[[Vector3(-6,0,-4),"Reviewing documents",Vector3(-8,1,-6)],[Vector3(-9.6,0,-1.5),"Working",Vector3(-12,1,-2)],[Vector3(-9.4,0,1.4),"Working",Vector3(-12,1,1)]]}
func initialize(room: Node3D, target: CharacterBody3D) -> void:
	office=room;player=target
	audio_director=get_parent().get("audio")
	for id in STATIONS:
		var actor: Node3D
		for node in office.get_children():
			if node.get_meta("cast_id","")==id:actor=node
			if node is StaticBody3D and node.get_meta("interaction","")==id:office.remove_child(node);node.queue_free()
		if actor==null:continue
		var body=preload("res://scripts/colleague_routine.gd").new()
		var pose=actor.transform;office.remove_child(actor);office.add_child(body);body.transform=pose
		body.add_child(actor);actor.transform=Transform3D.IDENTITY
		body.configure(id,actor,self,STATIONS[id],float(colleagues.size())*2+5)
		colleagues[id]=body
	await get_tree().physics_frame
	await get_tree().physics_frame
	navigation.build(office.get_world_3d().direct_space_state,Rect2(-12,-10,24,20),WALK_CLEARANCE)
	ready_for_work=true
func movement_slot(body: Node) -> bool:
	var moving=0
	for other in colleagues.values():
		if other!=body and other.mode=="Walking":moving+=1
	return moving<2
func _process(delta: float) -> void:
	if not enabled or not ready_for_work:return
	exchange_elapsed+=delta
	if exchange_elapsed<.5:return
	exchange_elapsed=0
	var a=colleagues.get("batista");var b=colleagues.get("debra")
	# One colleague waits at the shared work point; invite the other at their
	# next free intent boundary instead of trying to synchronize full schedules.
	if a!=null and b!=null:
		for pair in [[a,b],[b,a]]:
			if pair[0].mode=="Coworker exchange" and pair[1].mode not in ["Walking","Yielding","Coworker exchange"] and pair[1].global_position.distance_to(player.global_position)>3:
				pair[1].request_station(2)
	var together=a!=null and b!=null and a.mode=="Coworker exchange" and b.mode=="Coworker exchange" and a.global_position.distance_to(b.global_position)<2
	if together and not exchanging:
		exchanges+=1
		ambient_line.emit(exchanges-1)
	exchanging=together
func exchange_partner(body: Node3D) -> Node3D:
	if body.mode!="Coworker exchange":return null
	var other: Node3D
	if body.identity=="batista":other=colleagues.get("debra")
	elif body.identity=="debra":other=colleagues.get("batista")
	if not is_instance_valid(other) or other.mode!="Coworker exchange":return null
	return other if other.global_position.distance_to(body.global_position)<2.0 else null

func exchange_activity(body: Node3D) -> String:
	# Wait naturally until the coworker arrives. Once the recorded exchange
	# plays, only the audible speaker uses the conversation animation.
	if not is_instance_valid(exchange_partner(body)):return "Idle"
	if is_instance_valid(audio_director) and is_instance_valid(audio_director.chatter) and audio_director.chatter.playing:
		if audio_director.caption_speaker.to_lower()==body.identity:return "Talk"
	return "Idle"

func actor_for(id: String) -> Node3D:return colleagues[id].actor if colleagues.has(id) else null
func face_speaker(id: String,quiet_attention: bool=false) -> void:
	speaker=id if colleagues.has(id) else ""
	if colleagues.has(id):
		colleagues[id].held_until=colleagues[id].clock+3
		if quiet_attention:colleagues[id].actor.cue_quiet_attention()
func yield_point(body: CharacterBody3D) -> Vector3:
	var best=Vector3.INF;var best_score=-INF
	for offset in [Vector3(1.2,0,0),Vector3(-1.2,0,0),Vector3(0,0,1.2),Vector3(0,0,-1.2),Vector3(2,0,0),Vector3(-2,0,0),Vector3(0,0,2),Vector3(0,0,-2)]:
		var point=body.global_position+offset;point.y=0
		var distance=point.distance_to(player.global_position)
		if distance<1.3:continue
		var occupied=false
		for other in colleagues.values():
			if other!=body and other.global_position.distance_to(point)<.8:occupied=true;break
		if occupied:continue
		var route=navigation.path(body.global_position,point)
		if route.is_empty() or route[-1].distance_to(point)>.35 or route.size()>18:continue
		var score=distance-offset.length()*.3
		if score>best_score:best=route[-1];best_score=score
	return best
func snapshot() -> Dictionary:
	var result={"ready":ready_for_work,"paths":navigation.path_requests,"exchanges":exchanges,"actors":{}}
	for id in colleagues:
		var body=colleagues[id]
		result.actors[id]={"position":[body.global_position.x,body.global_position.y,body.global_position.z],"yaw":body.rotation.y,"mode":body.mode,"activity":body.actor.activity,"travelled":body.travelled,"recoveries":body.recoveries}
	return result
