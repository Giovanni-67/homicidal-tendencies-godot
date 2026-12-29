extends Node
## Optional visual-only pack. This node does not touch the network, mount a
## resource pack, or decode a mesh until the host explicitly requests High.
signal changed(status: String)

const PACK_NAME := "high-detail.pck"
const AUTHORITY_NAME := "high-detail.json"
const PREFIX := "res://assets/high_detail/"
const IDS := ["tree_palmDetailedTall","tree_oak_soft","plant_bushDetailed"]
# Explicit scene contracts, registered before any loading. Wetland retains its
# existing external filename/internal manifest for V7 compatibility; every
# other scene owns a distinct namespace and separate byte budget.
const SCOPES := {
	"wetland": IDS,
	"courtroom": ["judge_high", "gallery_observer_high", "counsel_attorney_high"],
	"metro": ["bookcaseOpen", "books", "lampRoundTable", "officePrinter", "officeNotepads"],
	"apartment": ["bookcaseOpen", "books", "lampRoundTable", "lampRoundFloor", "apartment_lounge_dressing"],
	"harbor": ["harbor_waterfront_facades"],
}
const MAX_PACK_BYTES := 12*1024*1024
const MAX_AUTHORITY_BYTES := 4096
const MAX_MANIFEST_BYTES := 4096
const CACHE_PATH := "user://high-detail-runtime.pck"

var scope: String

func _init(scene_scope: String = "wetland") -> void:
	scope=scene_scope if SCOPES.has(scene_scope) else ""

static func ids_for(scene_scope: String) -> Array:
	return SCOPES.get(scene_scope,[])

static func pack_name(scene_scope: String) -> String:
	return PACK_NAME if scene_scope=="wetland" else "high-detail-"+scene_scope+".pck"

static func authority_name(scene_scope: String) -> String:
	return AUTHORITY_NAME if scene_scope=="wetland" else "high-detail-"+scene_scope+".json"

static func manifest_path(scene_scope: String) -> String:
	return PREFIX+"manifest.json" if scene_scope=="wetland" else PREFIX+scene_scope+"/manifest.json"

static func model_path(scene_scope: String,id: String) -> String:
	return PREFIX+scene_scope+"/"+id+".scn"

static func expected_paths(scene_scope: String) -> Array[String]:
	if not SCOPES.has(scene_scope):return []
	var paths: Array[String]=[manifest_path(scene_scope)]
	for id in ids_for(scene_scope):paths.append(model_path(scene_scope,id))
	return paths

var status := "idle"
var error := ""
var request_count := 0
var decode_count := 0
var asset_load_ms := 0
var manifest: Dictionary={}
var request: HTTPRequest
var mounted := false
# An embedding native app can specify its packaged asset directory.
var native_directory := ""

static func valid_sha(value: Variant) -> bool:
	if not value is String or value.length()!=64:return false
	for c in value:
		if c not in "0123456789abcdef":return false
	return true

static func valid_size(value: Variant, maximum: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value==int(value) and value>0 and value<=maximum

static func valid_authority(value: Variant, scene_scope: String = "wetland") -> bool:
	return SCOPES.has(scene_scope) and value is Dictionary and value.size()==4 and value.get("schema")==1 and value.get("name")==pack_name(scene_scope) and valid_size(value.get("size"),MAX_PACK_BYTES) and valid_sha(value.get("sha256"))

static func hash_bytes(bytes: PackedByteArray) -> String:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish().hex_encode()

# The project pins Godot 4.7.2: inspect its own unencrypted v4 PCK table before
# mounting. Full-hash verification alone would permit an unexpected new path
# if the pack and authority were both wrong; load_resource_pack(false) only
# prevents replacement of existing paths, not introduction of arbitrary ones.
static func exact_pack_paths(path: String,scene_scope: String) -> bool:
	var allowed:=expected_paths(scene_scope)
	if allowed.is_empty():return false
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return false
	var length:=f.get_length()
	if length<132 or length>MAX_PACK_BYTES or f.get_32()!=0x43504447 or f.get_32()!=4:
		f.close();return false
	# Godot version triplet and PCK flags. Builder emits relative file offsets,
	# no encrypted/sparse pack; unexpected future formats fail closed.
	f.get_32();f.get_32();f.get_32()
	if f.get_32()!=2:f.close();return false
	var file_base:=f.get_64()
	var directory:=f.get_64()
	if file_base<40 or directory<file_base or directory>length-4:f.close();return false
	f.seek(directory)
	if f.get_32()!=allowed.size():f.close();return false
	var seen: Array[String]=[]
	var ranges: Array[Vector2i]=[]
	for _i in range(allowed.size()):
		if f.get_position()+4>length:f.close();return false
		var name_length:=f.get_32()
		if name_length<1 or name_length>256 or name_length%4!=0 or f.get_position()+name_length+36>length:f.close();return false
		var raw:=f.get_buffer(name_length)
		var stop:=raw.find(0)
		if stop>=0:
			for i in range(stop,raw.size()):
				if raw[i]!=0:f.close();return false
		else:stop=raw.size()
		var name: String="res://"+raw.slice(0,stop).get_string_from_utf8()
		if name not in allowed or name in seen:f.close();return false
		seen.append(name)
		var offset:=f.get_64()
		var count:=f.get_64()
		f.get_buffer(16) # PCK MD5; SHA256 already verified for whole file.
		if f.get_32()!=0 or count<1 or offset<0 or offset>directory-file_base or count>directory-file_base-offset:f.close();return false
		var interval:=Vector2i(offset,offset+count)
		for prior in ranges:
			if interval.x<prior.y and prior.x<interval.y:f.close();return false
		ranges.append(interval)
	var exact:=f.get_position()==length
	f.close()
	return exact

static func is_visual_only(packed: PackedScene) -> bool:
	if packed==null:return false
	var data:=packed.get_state()
	if data==null or data.get_node_count()<1:return false
	for i in range(data.get_node_count()):
		if String(data.get_node_type(i)) not in ["Node3D","MeshInstance3D","Skeleton3D","BoneAttachment3D"]:return false
		if data.get_node_instance(i)!=null:return false
		for j in range(data.get_node_property_count(i)):
			if data.get_node_property_name(i,j)==&"script" and data.get_node_property_value(i,j)!=null:return false
	return true

func fail(reason: String) -> bool:
	error=reason
	status="failed"
	manifest.clear()
	changed.emit(status)
	return false

func install_verified_file(path: String, authority: Variant) -> bool:
	if status=="ready":return true
	if mounted:return fail("Optional resources could not be validated. Restart to try again.")
	if not valid_authority(authority,scope):return fail("Optional graphics index is invalid.")
	var f:=FileAccess.open(path,FileAccess.READ)
	if f==null:return fail("Optional graphics pack is unavailable.")
	var bytes:=f.get_length()
	f.close()
	if bytes!=int(authority.size) or FileAccess.get_sha256(path)!=authority.sha256:
		return fail("Optional graphics pack failed its integrity check.")
	if not exact_pack_paths(path,scope):
		return fail("Optional graphics pack contains unexpected resources.")
	# Never permit this visual-only pack to replace existing base resources.
	if not ProjectSettings.load_resource_pack(path,false):return fail("Optional graphics pack could not be opened.")
	mounted=true
	var mf:=FileAccess.open(manifest_path(scope),FileAccess.READ)
	if mf==null:return fail("Optional graphics manifest is missing.")
	var size:=mf.get_length()
	if size>MAX_MANIFEST_BYTES:mf.close();return fail("Optional graphics manifest is too large.")
	var data: Variant=JSON.parse_string(mf.get_as_text())
	mf.close()
	if not data is Dictionary or data.size()!=2 or data.get("schema")!=1 or not data.get("assets") is Dictionary or data.assets.size()!=ids_for(scope).size():
		return fail("Optional graphics manifest is invalid.")
	for id in ids_for(scope):
		var entry: Variant=data.assets.get(id)
		var expected: String=model_path(scope,id)
		if not entry is Dictionary or entry.size()!=3 or entry.get("path")!=expected or not valid_size(entry.get("size"),MAX_PACK_BYTES) or not valid_sha(entry.get("sha256")):
			return fail("Optional graphics manifest contains an invalid model.")
		var model:=FileAccess.open(expected,FileAccess.READ)
		if model==null:return fail("Optional graphics model is missing.")
		var length:=model.get_length()
		model.close()
		if length!=int(entry.size) or FileAccess.get_sha256(expected)!=entry.sha256:
			return fail("Optional graphics model failed its integrity check.")
		if not ResourceLoader.get_dependencies(expected).is_empty():
			return fail("Optional graphics model unexpectedly references resources outside itself.")
	manifest=data.assets
	error=""
	status="ready"
	changed.emit(status)
	return true

func make_scene(id: String) -> Node3D:
	# The optional build already imported GLB data into bundled PackedScenes.
	# No runtime GLTF processing or external dependency fetch on Web.
	if status!="ready" or id not in ids_for(scope) or not manifest.has(id):return null
	var before:=Time.get_ticks_msec()
	var packed:=ResourceLoader.load(manifest[id].path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not is_visual_only(packed):return null
	var model:=packed.instantiate() as Node3D
	if is_instance_valid(model):decode_count+=1
	asset_load_ms+=Time.get_ticks_msec()-before
	return model

func request_high() -> void:
	if status=="ready" or status=="loading":return
	if mounted:fail("Optional resources could not be validated. Restart to try again.");return
	if not SCOPES.has(scope):fail("Unknown optional graphics scene.");return
	request_count+=1
	status="loading"
	error=""
	changed.emit(status)
	if not OS.has_feature("web"):
		# Editor/native build can use the separately produced adjacent pack.
		# Nothing in res://assets/wetland is replaced.
		var directory:=native_directory
		if directory.is_empty():
			directory=OS.get_executable_path().get_base_dir()
			if not FileAccess.file_exists(directory.path_join(authority_name(scope))):
				directory=ProjectSettings.globalize_path("res://exports/web")
		var index_path:=directory.path_join(authority_name(scope))
		if not FileAccess.file_exists(index_path):fail("Optional High assets are not installed.");return
		var f:=FileAccess.open(index_path,FileAccess.READ)
		if f==null:fail("Optional graphics index is unavailable.");return
		if f.get_length()>MAX_AUTHORITY_BYTES:f.close();fail("Optional graphics index is too large.");return
		var authority: Variant=JSON.parse_string(f.get_as_text())
		f.close()
		install_verified_file(directory.path_join(pack_name(scope)),authority)
		return
	var url: Variant=JavaScriptBridge.eval("(()=>{try{return new URL("+JSON.stringify(authority_name(scope))+",window.location.href).href}catch(e){return ''}})()")
	if not url is String or url.is_empty():fail("Optional graphics URL is unavailable.");return
	fetch(url,MAX_AUTHORITY_BYTES,received_authority.bind(url))

func fetch(url: String, limit: int, callback: Callable) -> void:
	if status!="loading":return
	var operation:=HTTPRequest.new()
	request=operation
	operation.timeout=35.0
	operation.max_redirects=0
	operation.body_size_limit=limit
	add_child(operation)
	operation.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray):
		if request!=operation:return
		request=null
		operation.queue_free()
		if status!="loading":return
		if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
			fail("Optional High assets could not be downloaded.")
			return
		callback.call(body)
	)
	if operation.request(url)!=OK:
		request=null
		operation.queue_free()
		fail("Optional High assets could not be requested.")

func received_authority(body: PackedByteArray, url: String) -> void:
	var authority: Variant=JSON.parse_string(body.get_string_from_utf8())
	if not valid_authority(authority,scope):fail("Optional graphics index is invalid.");return
	# The name is fixed and same-origin relative to the index, never supplied
	# as an arbitrary URL by downloaded data.
	var base:=url.get_base_dir()
	fetch(base.path_join(pack_name(scope)),int(authority.size),received_pack.bind(authority))

func received_pack(bytes: PackedByteArray, authority: Dictionary) -> void:
	if bytes.size()!=int(authority.size) or hash_bytes(bytes)!=authority.sha256:
		fail("Optional graphics pack failed its integrity check.")
		return
	var cache: String=CACHE_PATH if scope=="wetland" else "user://high-detail-"+scope+"-runtime.pck"
	var f:=FileAccess.open(cache,FileAccess.WRITE)
	if f==null:fail("Optional graphics pack could not be stored.");return
	f.store_buffer(bytes)
	f.close()
	install_verified_file(cache,authority)

func cancel_download() -> void:
	if status!="loading":return
	if is_instance_valid(request):
		request.cancel_request()
		request.queue_free()
		request=null
	status="idle"
	error=""
	changed.emit(status)
