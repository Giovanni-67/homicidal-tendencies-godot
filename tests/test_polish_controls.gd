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
	if not failures:
		print("POLISH CONTROLS: PASS")
	quit(1 if failures else 0)
