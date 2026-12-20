extends SceneTree

# Use the real look and focus methods without loading art or a player's save.
class QuietPlayer extends "res://scripts/player.gd":
	func _ready() -> void:
		set_physics_process(false)
		camera = Camera3D.new()
		add_child(camera)

class LookSettings extends RefCounted:
	var sensitivity := 1.0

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
