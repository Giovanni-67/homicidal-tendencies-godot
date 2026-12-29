extends SceneTree
## Build only dependency-free prepacked visual scenes and a manifest. Base export never needs
## to import these artist sources; this pack has no replacement scenes/scripts.
const Loader=preload("res://scripts/high_detail_pack.gd")

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size() not in [2,3]:
		push_error("Usage: --script tools/build_high_detail_pack.gd -- <source-directory> <output-directory> [scene-scope]")
		quit(2)
		return
	quit(build(args[0],args[1],args[2] if args.size()==3 else "wetland"))

func inspect_glb(bytes: PackedByteArray) -> bool:
	if bytes.size()<20 or bytes.decode_u32(0)!=0x46546c67 or bytes.decode_u32(4)!=2 or bytes.decode_u32(8)!=bytes.size():return false
	var json_size:=bytes.decode_u32(12)
	if bytes.decode_u32(16)!=0x4e4f534a or json_size<=0 or 20+json_size>bytes.size():return false
	var data: Variant=JSON.parse_string(bytes.slice(20,20+json_size).get_string_from_utf8())
	if not data is Dictionary:return false
	# Raw runtime import requires an embedded, self-contained GLB. No
	# external URLs/files, code, downloaded scripts or texture dependencies.
	for group in ["buffers","images"]:
		for item in data.get(group,[]):
			if not item is Dictionary:return false
			if item.has("uri") and not String(item.uri).begins_with("data:"):return false
	return true

func build(source_dir: String, output_dir: String, scope: String) -> int:
	if not Loader.SCOPES.has(scope):push_error("Unknown optional scene scope.");return 1
	if not DirAccess.dir_exists_absolute(source_dir) or DirAccess.make_dir_recursive_absolute(output_dir)!=OK:
		push_error("Invalid optional pack source/output directory.")
		return 1
	var prepared_dir:=output_dir.path_join(".high-detail-build-"+scope)
	if DirAccess.make_dir_recursive_absolute(prepared_dir)!=OK:return 1
	var model_paths: Dictionary={}
	var entries: Dictionary={}
	var total:=0
	var source_total:=0
	for id in Loader.ids_for(scope):
		var file: String=source_dir.path_join(id+".glb")
		if not FileAccess.file_exists(file):push_error("Missing optional GLB: "+id);return 1
		var bytes:=FileAccess.get_file_as_bytes(file)
		source_total+=bytes.size()
		if source_total>Loader.MAX_PACK_BYTES-65536 or not inspect_glb(bytes):
			push_error("Optional GLB is not a bounded embedded model: "+id)
			return 1
		# Resolve/import the artist GLB during the offline build, not in the
		# browser's single-threaded gameplay loop. Bundle all mesh/material/
		# texture resources in one compressed, dependency-free PackedScene.
		var document:=GLTFDocument.new()
		var state:=GLTFState.new()
		if document.append_from_buffer(bytes,"",state)!=OK:push_error("Cannot import optional model "+id);return 1
		var node:=document.generate_scene(state)
		if not is_instance_valid(node):return 1
		var packed:=PackedScene.new()
		if packed.pack(node)!=OK:node.free();return 1
		node.free()
		if not Loader.is_visual_only(packed):push_error("Optional GLB contains non-visual nodes: "+id);return 1
		var prepared: String=prepared_dir.path_join(id+".scn")
		if ResourceSaver.save(packed,prepared,ResourceSaver.FLAG_BUNDLE_RESOURCES|ResourceSaver.FLAG_COMPRESS)!=OK:return 1
		if not ResourceLoader.get_dependencies(prepared).is_empty():
			push_error("Optional PackedScene has external dependencies: "+id)
			return 1
		var payload:=FileAccess.get_file_as_bytes(prepared)
		total+=payload.size()
		if total>Loader.MAX_PACK_BYTES-65536:push_error("Prepared detail exceeds optional budget.");return 1
		var target: String=Loader.model_path(scope,id)
		model_paths[target]=prepared
		entries[id]={"path":target,"size":payload.size(),"sha256":Loader.hash_bytes(payload)}
	var source_manifest:=prepared_dir.path_join("manifest.json")
	var manifest:=FileAccess.open(source_manifest,FileAccess.WRITE)
	if manifest==null:return 1
	manifest.store_string(JSON.stringify({"schema":1,"assets":entries}))
	manifest.close()
	var path:=output_dir.path_join(Loader.pack_name(scope))
	var packer:=PCKPacker.new()
	if packer.pck_start(path)!=OK:return 1
	for target in model_paths:
		if packer.add_file(target,model_paths[target])!=OK:return 1
	if packer.add_file(Loader.manifest_path(scope),source_manifest)!=OK or packer.flush()!=OK:return 1
	var pack:=FileAccess.open(path,FileAccess.READ)
	if pack==null:return 1
	var size:=pack.get_length()
	pack.close()
	if size>Loader.MAX_PACK_BYTES:
		push_error("Optional PCK exceeds 12 MiB.")
		return 1
	if not Loader.exact_pack_paths(path,scope):push_error("Optional PCK namespace is invalid.");return 1
	var authority:={"schema":1,"name":Loader.pack_name(scope),"size":size,"sha256":FileAccess.get_sha256(path)}
	var output:=FileAccess.open(output_dir.path_join(Loader.authority_name(scope)),FileAccess.WRITE)
	if output==null:return 1
	output.store_string(JSON.stringify(authority))
	output.close()
	# Only remove exact temporary files generated above; never recurse or
	# remove arbitrary contents from the requested output directory.
	for prepared in model_paths.values():DirAccess.remove_absolute(prepared)
	DirAccess.remove_absolute(source_manifest)
	DirAccess.remove_absolute(prepared_dir)
	print("Optional High pack: ",size," bytes / ",authority.sha256," / offline-prepared scenes from ",source_total," source bytes.")
	return 0
