extends Node3D
var actor: Node3D
var materials: Array=[]
var opacity := 0.0
var dismissing := false
var original_modes: Array=[]
func appear(player: CharacterBody3D) -> bool:
	var capsule=CapsuleShape3D.new();capsule.radius=.3;capsule.height=1.8
	var space=player.get_world_3d().direct_space_state
	var found=false
	for offset in [Vector2(1.35,1.7),Vector2(-1.35,1.7),Vector2(1.2,.9),Vector2(-1.2,.9),Vector2(0,2.0)]:
		var point=player.global_position+player.global_basis.x*offset.x-player.global_basis.z*offset.y
		var query=PhysicsShapeQueryParameters3D.new();query.shape=capsule;query.collision_mask=9;query.margin=.025
		query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.95)
		if not space.intersect_shape(query,1).is_empty():continue
		var sight=PhysicsRayQueryParameters3D.create(player.camera.global_position,point+Vector3.UP*1.45,1)
		if not space.intersect_ray(sight).is_empty():continue
		global_position=point;found=true;break
	if not found:return false
	rotation.y=atan2(player.global_position.x-global_position.x,player.global_position.z-global_position.z)
	actor=preload("res://scripts/cast.gd").new();add_child(actor);actor.setup_identity("harry")
	for mesh in actor.root_model.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in mesh.mesh.get_surface_count():
			var mat=mesh.get_active_material(surface).duplicate()
			original_modes.append(mat.transparency);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			var color=mat.albedo_color;color.a=0;mat.albedo_color=color
			mesh.set_surface_override_material(surface,mat);materials.append(mat)
	return true
func dismiss() -> void:dismissing=true;set_process(true)
func _process(delta: float) -> void:
	opacity=move_toward(opacity,0.0 if dismissing else 1.0,delta*4)
	for i in materials.size():
		var mat=materials[i];var color=mat.albedo_color;color.a=opacity;mat.albedo_color=color
		mat.transparency=original_modes[i] if opacity>=1 else BaseMaterial3D.TRANSPARENCY_ALPHA
	if dismissing and opacity<=0:queue_free()
	elif not dismissing and opacity>=1:set_process(false)
