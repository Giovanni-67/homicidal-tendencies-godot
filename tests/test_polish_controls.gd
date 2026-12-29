extends SceneTree

# Use the real look and focus methods without loading art or a player's save.
class QuietPlayer extends "res://scripts/player.gd":
	func _ready() -> void:
		set_physics_process(false)
		camera = Camera3D.new()
		add_child(camera)

# Retain the actual player physics method while using lightweight graphics,
# so frame-driven look integration cannot regress behind a passing helper test.
class MotionStandIn extends Node3D:
	var moving := false
	func set_motion(walking: bool) -> void: moving=walking
	func set_crouch(_crouched: bool) -> void: pass

class PhysicsPlayer extends "res://scripts/player.gd":
	func _ready() -> void:
		pivot=Node3D.new()
		add_child(pivot)
		camera=Camera3D.new()
		pivot.add_child(camera)
		cast=MotionStandIn.new()
		add_child(cast)

class LookSettings extends RefCounted:
	var sensitivity := 1.0
	var invert_mouse_y := false

var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func expect(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1

func fixture(pos: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
	body.position = pos
	return body

func verify() -> void:
	var player := QuietPlayer.new()
	player.settings = LookSettings.new()
	root.add_child(player)

	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(100, -60)
	for content_scale in [0.5, 1.0, 2.0]:
		event.relative = event.screen_relative * content_scale
		player.yaw = 0.0
		player.pitch = 0.0
		player._apply_captured_look(event)
		expect(is_equal_approx(player.yaw, -0.2) and is_equal_approx(player.pitch, 0.12), "Window stretch changed captured look")
	player.settings.sensitivity = 2.0
	event.screen_relative = Vector2(100, 5000)
	player.yaw = 0.0
	player._apply_captured_look(event)
	expect(is_equal_approx(player.yaw, -0.4) and is_equal_approx(player.pitch, -1.2), "Sensitivity or pitch limit changed")

	# Inverted mouse look reverses the vertical axis only. Physical keyboard
	# look retains its named direction, even while mouse inversion is enabled.
	player.settings.invert_mouse_y=true
	player.settings.sensitivity=1.0
	event.screen_relative=Vector2(100,-60)
	player.yaw=0.0;player.pitch=0.0
	player._apply_captured_look(event)
	expect(is_equal_approx(player.yaw,-.2) and is_equal_approx(player.pitch,-.12),"Inverted vertical mouse look preserves horizontal direction")
	event.screen_relative=Vector2(0,5000)
	player._apply_captured_look(event)
	expect(is_equal_approx(player.pitch,1.2),"Inverted mouse pitch still respects limits")

	# Exercise the same polled action path used by physical keyboard
	# input, without pointer lock or UI-dependent synthesized motion.
	var controls=load("res://scripts/game_settings.gd").new("user://polish-look-test.cfg")
	controls.apply()
	player.settings.sensitivity=1.0
	player.yaw=0.0;player.pitch=0.0;player.active=true
	Input.action_press("look_left")
	Input.action_press("look_up")
	player._apply_keyboard_look(.25)
	expect(is_equal_approx(player.yaw,.45) and is_equal_approx(player.pitch,.45),"Unlocked look keys rotate yaw and pitch at a time-based rate")
	player.yaw=0.0;player.pitch=0.0
	for i in range(5):player._apply_keyboard_look(.05)
	expect(is_equal_approx(player.yaw,.45) and is_equal_approx(player.pitch,.45),"Keyboard look is independent of physics cadence")
	Input.action_press("look_right")
	player._apply_keyboard_look(.25)
	expect(is_equal_approx(player.yaw,.45) and is_equal_approx(player.pitch,.9),"Opposing yaw keys cancel")
	Input.action_release("look_left")
	player.active=false
	player._apply_keyboard_look(.25)
	expect(is_equal_approx(player.yaw,.45) and is_equal_approx(player.pitch,.9),"Inactive player must not turn while navigating a panel")
	player.active=true;player.settings.sensitivity=2.0
	player._apply_keyboard_look(.25)
	expect(is_equal_approx(player.yaw,-.45) and is_equal_approx(player.pitch,1.2),"Keyboard look shares sensitivity and pitch limit")
	Input.action_release("look_right")
	Input.action_release("look_up")
	player.active=false

	# Do not invoke the look helper. Deliver physical events through the
	# configured InputMap, then let the SceneTree drive _physics_process.
	var driving_player:=PhysicsPlayer.new()
	driving_player.settings=LookSettings.new()
	driving_player.active=true
	driving_player.position=Vector3(20,0,20)
	root.add_child(driving_player)
	driving_player.yaw=0.0;driving_player.pitch=0.0
	var look_event:=InputEventKey.new()
	look_event.physical_keycode=controls.bindings.look_right
	look_event.pressed=true
	Input.parse_input_event(look_event)
	Input.flush_buffered_events()
	var pitch_event:=InputEventKey.new()
	pitch_event.physical_keycode=controls.bindings.look_up
	pitch_event.pressed=true
	Input.parse_input_event(pitch_event)
	Input.flush_buffered_events()
	expect(Input.is_action_pressed("look_right") and Input.is_action_pressed("look_up"),"Physical bindings dispatch through InputMap")
	for frame in range(5):await physics_frame
	expect(driving_player.yaw<-.05 and is_equal_approx(driving_player.rotation.y,driving_player.yaw),"Held look key changes actual physics yaw and body rotation")
	expect(driving_player.pitch>.05 and is_equal_approx(driving_player.pivot.rotation.x,driving_player.pitch),"Held pitch key changes actual camera pivot")
	driving_player.active=false
	var fixed_yaw:=driving_player.yaw
	var fixed_pitch:=driving_player.pitch
	for frame in range(5):await physics_frame
	expect(is_equal_approx(fixed_yaw,driving_player.yaw) and is_equal_approx(fixed_pitch,driving_player.pitch),"Held physical key cannot rotate inactive modal player")
	look_event=InputEventKey.new()
	look_event.physical_keycode=controls.bindings.look_right
	look_event.pressed=false
	pitch_event=InputEventKey.new()
	pitch_event.physical_keycode=controls.bindings.look_up
	pitch_event.pressed=false
	Input.parse_input_event(pitch_event)
	Input.parse_input_event(look_event)
	Input.flush_buffered_events()
	driving_player.active=true
	for frame in range(3):await physics_frame
	expect(is_equal_approx(fixed_yaw,driving_player.yaw) and is_equal_approx(fixed_pitch,driving_player.pitch),"Releasing physical key clears look input")

	# A browser blur can send the real keyup to a launcher or input instead
	# of the canvas; do not rely on the engine receiving that release.
	var lost_key:=InputEventKey.new()
	lost_key.physical_keycode=controls.bindings.look_right
	lost_key.pressed=true
	Input.parse_input_event(lost_key)
	Input.flush_buffered_events()
	Input.action_press("forward")
	for frame in range(5):await physics_frame
	expect(Input.is_action_pressed("look_right") and Input.is_action_pressed("forward"),"Focus-loss fixture has held look and movement")
	driving_player.set_browser_input_focus(false)
	expect(not driving_player.gameplay_input_active() and not Input.is_action_pressed("look_right") and not Input.is_action_pressed("forward"),"Canvas blur gates gameplay and clears lost action releases")
	for frame in range(2):await physics_frame
	var blur_yaw:=driving_player.yaw
	var blur_pitch:=driving_player.pitch
	var blur_position:=Vector2(driving_player.position.x,driving_player.position.z)
	for frame in range(8):await physics_frame
	expect(is_equal_approx(blur_yaw,driving_player.yaw) and is_equal_approx(blur_pitch,driving_player.pitch) and blur_position.is_equal_approx(Vector2(driving_player.position.x,driving_player.position.z)),"No look or horizontal movement drifts while browser focus is elsewhere")
	driving_player.set_browser_input_focus(true)
	for frame in range(5):await physics_frame
	expect(driving_player.gameplay_input_active() and is_equal_approx(blur_yaw,driving_player.yaw) and blur_position.is_equal_approx(Vector2(driving_player.position.x,driving_player.position.z)),"Returning focus alone never resurrects a held key")
	Input.parse_input_event(lost_key)
	Input.flush_buffered_events()
	for frame in range(5):await physics_frame
	expect(driving_player.yaw<blur_yaw-.05,"A fresh press of the same physical key works after focus returns")
	var released:=lost_key.duplicate() as InputEventKey
	released.pressed=false
	Input.parse_input_event(released)
	Input.flush_buffered_events()
	driving_player.free()

	var clipboard := fixture(Vector3(0, 1.3, -1.8), Vector3(.35,.35,.1), 2)
	clipboard.set_meta("interaction", "clipboard")
	clipboard.set_meta("label", "Read clipboard")
	await physics_frame
	await physics_frame
	var rear := Vector3(.45, 1.87, 2.5)
	for use_rear in [false, true]:
		player.third_person = use_rear
		player.camera.position = rear if use_rear else Vector3(0,1.62,0)
		player.camera.look_at(clipboard.global_position)
		expect(player.focus_hit().get("id","") == "clipboard", "Same reachable clipboard must work from either camera")

	# The camera can see this clipboard, but the person's path to it is
	# blocked by a divider. The longer view ray must not bypass the check.
	var divider := fixture(Vector3(0,1.3,-.6),Vector3(.05,.3,.12),1)
	await physics_frame
	await physics_frame
	var visible_ray := PhysicsRayQueryParameters3D.create(player.camera.global_position, clipboard.global_position, 3)
	expect(player.get_world_3d().direct_space_state.intersect_ray(visible_ray).get("collider") == clipboard, "Fixture: camera should see the clipboard around the divider")
	expect(player.focus_hit().is_empty(), "Divider must block third-person interaction")
	divider.queue_free()
	# Still inside the extended camera ray, but outside the 3-D reach limit.
	clipboard.position.z = -2.9
	player.camera.look_at(clipboard.global_position)
	await physics_frame
	await physics_frame
	expect(player.focus_hit().is_empty(), "Third-person view must not extend physical reach")
	clipboard.queue_free()
	await physics_frame
	await physics_frame
	player.third_person=false
	player.camera.position=Vector3(0,1.62,0)
	var npc:=fixture(Vector3(0,0,-2.3),Vector3(.45,1.7,.45),2)
	(npc.get_child(0) as CollisionShape3D).position.y=.85
	npc.set_meta("interaction","debra");npc.set_meta("label","Talk to Debra Morgan");npc.add_to_group("metro_talk_target")
	await physics_frame;await physics_frame
	var aim:=Vector3(.5,1.12,-2.3)
	player.camera.look_at(aim)
	var direct:=PhysicsRayQueryParameters3D.create(player.camera.global_position,player.camera.global_position-player.camera.global_basis.z*3.0,3)
	expect(player.get_world_3d().direct_space_state.intersect_ray(direct).is_empty(),"Fixture: aim is a genuine near miss of the body collider")
	expect(player.focus_hit().get("id","")=="debra","Visible coworker near-miss is a real actionable prompt")
	var wall:=fixture(Vector3(0,1.1,-1.1),Vector3(.65,2.2,.2),1)
	await physics_frame;await physics_frame
	expect(player.focus_hit().is_empty(),"Aim assistance must not offer interactions through a wall")
	wall.queue_free();await physics_frame;await physics_frame
	npc.position.z=-3.3;player.camera.look_at(Vector3(.5,1.12,-3.3))
	await physics_frame;await physics_frame
	expect(player.focus_hit().is_empty(),"Assistance never extends physical reach")
	npc.position=Vector3(-.48,0,-2.3)
	var rival:=fixture(Vector3(.48,0,-2.3),Vector3(.45,1.7,.45),2)
	(rival.get_child(0) as CollisionShape3D).position.y=.85
	rival.set_meta("interaction","batista");rival.set_meta("label","Talk to Angel Batista");rival.add_to_group("metro_talk_target")
	await physics_frame;await physics_frame;player.camera.look_at(Vector3(0,1.12,-2.3))
	expect(player.focus_hit().is_empty(),"Equally aligned two-coworker ambiguity must not choose the wrong character")
	var precise:=fixture(Vector3(0,1.3,-1.6),Vector3(.35,.35,.1),2)
	precise.set_meta("interaction","clipboard");precise.set_meta("label","Read clipboard")
	await physics_frame;await physics_frame;player.camera.look_at(precise.global_position)
	expect(player.focus_hit().get("id","")=="clipboard","A precise document prompt wins over nearby NPC assistance")
	if not failures:
		print("POLISH CONTROLS: PASS")
	quit(1 if failures else 0)
