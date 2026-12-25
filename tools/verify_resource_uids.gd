extends SceneTree
# A stale imported scene can keep an obsolete texture UID even when its
# path exists. Validate both the UID registry and fallback path after import.
var failures:=0
var resources:=0
var uid_count:=0
func verify_tree(folder:String) -> void:
	var dir:=DirAccess.open(folder)
	if dir==null:
		push_error("Unable to scan resources: "+folder);failures+=1;return
	for sub in dir.get_directories():
		verify_tree(folder.path_join(sub))
	for file in dir.get_files():
		if file.get_extension() not in ["glb","gltf","tscn","tres","gd","gdshader"]:continue
		var path:=folder.path_join(file)
		resources+=1
		for dependency in ResourceLoader.get_dependencies(path):
			if not dependency.begins_with("uid://"):continue
			var parts:=dependency.split("::")
			var id:=ResourceUID.text_to_id(parts[0])
			var expected:=parts[parts.size()-1] if parts.size()>1 and parts[parts.size()-1].begins_with("res://") else ""
			uid_count+=1
			if not ResourceUID.has_id(id):
				push_error("Unresolved resource UID in "+path+": "+dependency);failures+=1;continue
			var resolved:=ResourceUID.get_id_path(id)
			if not ResourceLoader.exists(resolved) or (not expected.is_empty() and expected!=resolved):
				push_error("Mismatched resource UID in "+path+": "+dependency+" resolves to "+resolved);failures+=1
func _initialize() -> void:
	var expected:=OS.get_environment("DEXTER_VERIFY_USER_DATA_ROOT").replace("\\","/").simplify_path().trim_suffix("/")
	if not expected.is_empty():
		var actual:=ProjectSettings.globalize_path("user://").replace("\\","/").simplify_path().trim_suffix("/")
		if OS.has_feature("windows"):expected=expected.to_lower();actual=actual.to_lower()
		if not actual.begins_with(expected+"/"):
			push_error("Verification blocked: Godot did not honor the isolated native user-data root.")
			quit(1);return
		print("NATIVE SAVE ISOLATION: PASS")
	for folder in ["res://assets","res://scenes","res://scripts"]:verify_tree(folder)
	print("RESOURCE UID CHECK: ",resources," resources / ",uid_count," dependencies / ",failures," failures")
	quit(0 if resources>0 and uid_count>0 and failures==0 else 1)
