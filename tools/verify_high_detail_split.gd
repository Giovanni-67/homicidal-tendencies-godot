extends SceneTree
## Offline namespace and integrity check against a real base export and
## the separately generated optional PCK. Uses no browser or user save.
const Loader=preload("res://scripts/high_detail_pack.gd")
func _initialize() -> void:call_deferred("verify")
# Check the actual standalone exported PCK table, not the source tree. The
# resource mount alone cannot tell whether an art-source GLB or its imported
# form was already in the base download. Godot 4.7.2 import artifacts use the
# MD5 of the canonical source URI in their filenames; identical Low basenames
# are intentionally allowed, only the exact optional source URIs are rejected.
func base_source_exclusion(path: String) -> int:
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return -1
	var length:=f.get_length()
	if length<132 or f.get_32()!=0x43504447 or f.get_32()!=4:f.close();return -1
	f.get_32();f.get_32();f.get_32()
	if f.get_32()!=2:f.close();return -1
	var file_base:=f.get_64()
	var directory:=f.get_64()
	if file_base<40 or directory<file_base or directory>length-4:f.close();return -1
	f.seek(directory)
	var count:=f.get_32()
	if count<1 or count>100000:f.close();return -1
	var import_names: Array[String]=[]
	for scope in Loader.SCOPES:
		for id in Loader.ids_for(scope):
			var source: String="res://art-source/high_detail/"+scope+"/"+id+".glb"
			import_names.append(id+".glb-"+source.md5_text())
	for _i in range(count):
		if f.get_position()+4>length:f.close();return -1
		var size:=f.get_32()
		if size<1 or size>65536 or size%4!=0 or f.get_position()+size+36>length:f.close();return -1
		var raw:=f.get_buffer(size)
		var stop:=raw.find(0)
		if stop<0:stop=raw.size()
		var name:=raw.slice(0,stop).get_string_from_utf8()
		if name.begins_with("art-source/") or name.begins_with("assets/high_detail/"):
			push_error("Raw base already contains optional art/source path: "+name)
			f.close();return -1
		for prefix in import_names:
			if prefix in name:
				push_error("Raw base already contains imported optional GLB: "+name)
				f.close();return -1
		f.seek(f.get_position()+36)
	var exact:=f.get_position()==length
	f.close()
	return count if exact else -1


func verify() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size() not in [2,3]:
		push_error("Usage: --script tools/verify_high_detail_split.gd -- <base-pck> <optional-dir> [scene-scope]")
		quit(2)
		return
	var scope:=args[2] if args.size()==3 else "wetland"
	if not Loader.SCOPES.has(scope):quit(2);return
	var base_path:=args[0]
	var directory:=args[1]
	var base_entries:=base_source_exclusion(base_path)
	if base_entries<0:push_error("Cannot establish optional source exclusion from actual base PCK table.");quit(1);return
	if not ProjectSettings.load_resource_pack(base_path,false):
		push_error("Base PCK could not be mounted.")
		quit(1)
		return
	var paths: Array[String]=Loader.expected_paths(scope)
	var every_path: Array[String]=[]
	for key in Loader.SCOPES:every_path.append_array(Loader.expected_paths(key))
	for path in every_path:
		if FileAccess.file_exists(path):
			push_error("Base PCK already contains optional namespace: "+path)
			quit(1)
			return
	var optional_path:=directory.path_join(Loader.pack_name(scope))
	var authority_path:=directory.path_join(Loader.authority_name(scope))
	var authority: Variant=JSON.parse_string(FileAccess.get_file_as_string(authority_path))
	var loader:=Loader.new(scope)
	root.add_child(loader)
	if not loader.install_verified_file(optional_path,authority):
		push_error("Optional pack rejected: "+loader.error)
		quit(1)
		return
	for path in every_path:
		if FileAccess.file_exists(path)!=(path in paths):
			push_error("Missing independently mounted optional resource: "+path)
			quit(1)
			return
	var base:=FileAccess.open(base_path,FileAccess.READ)
	var optional:=FileAccess.open(optional_path,FileAccess.READ)
	print("BASE PCK: ",base.get_length()," B / ",FileAccess.get_sha256(base_path)," / ",base_entries," actual entries; optional source, import and mounted namespace absent")
	print("OPTIONAL PCK: ",optional.get_length()," B / ",FileAccess.get_sha256(optional_path)," / ",paths.size()," validated files, ",loader.decode_count," mesh decodes")
	base.close();optional.close()
	quit(0)
