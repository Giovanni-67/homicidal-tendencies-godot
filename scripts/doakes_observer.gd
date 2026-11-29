extends Node
signal changed
var target: CharacterBody3D
var actor: Node3D
var record: RefCounted
var case_state: RefCounted
var enabled := false
var sensor=preload("res://scripts/perception.gd").new()
var previous_serial := 0
var observation_time := 0.0
func _ready() -> void:
	sensor.sight_range=9;sensor.half_angle=70
func _physics_process(delta: float) -> void:
	if not enabled:return
	var noteworthy := false
	var pending_before: bool=record.question_pending
	var allegation_before: bool=record.allegation_noted
	observation_time+=delta
	if not actor.get_meta("routine_controlled",false):actor.rotation.y=-PI/2+sin(observation_time*.45)*.28
	sensor.tick(delta,actor.get_world_3d().direct_space_state,actor.global_position+Vector3(0,1.65,0),actor.global_basis.z,target)
	var unusual: bool=target.crouched or target.last_peek
	if target.suspicious_actions!=previous_serial:
		previous_serial=target.suspicious_actions
		if sensor.can_see:record.observe_action(previous_serial);noteworthy=true
	if sensor.can_see and unusual:
		record.suspicion=minf(100,record.suspicion+delta*(3+record.scrutiny*.5)*sensor.visibility)
		if record.suspicion>=45:record.question_pending=true
		record.dirty=true
	record.tick(delta,sensor.can_see and not unusual,case_state.accused and not case_state.corrected)
	if record.question_pending and sensor.can_see:
		var direction: Vector3=sensor.last_known_position-actor.global_position
		actor.global_rotation.y=atan2(direction.x,direction.z)
	if noteworthy or pending_before!=record.question_pending or allegation_before!=record.allegation_noted:changed.emit()
