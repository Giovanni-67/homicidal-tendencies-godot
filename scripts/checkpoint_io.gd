extends RefCounted
## Native checkpoints are staged beside their destination and committed by rename.
## A failed write must never truncate the player's previous complete checkpoint.
## Browser localStorage remains the synchronous primary for the existing web keys.

static func is_v1(version: Variant) -> bool:
	return (version is int or version is float) and version == 1

# Distinguish an empty first run from an existing unreadable checkpoint.
# Only the two existing fallback loaders (case/social) use a native file
# when browser localStorage has no key. A denied read is never "missing."
static func record_presence(path: String, web_key: String="", native_fallback: bool=false) -> String:
	if OS.has_feature("web") and not web_key.is_empty():
		var marker=JavaScriptBridge.eval("(()=>{try{const raw=localStorage.getItem("+JSON.stringify(web_key)+");if(raw===null)return 'missing';try{JSON.parse(raw);return 'present'}catch(e){return 'unreadable'}}catch(e){return 'unavailable'}})()")
		if marker in ["present","unreadable"]:return marker
		if marker!="missing":return "unavailable"
		if not native_fallback:return "missing"
	var file := FileAccess.open(path,FileAccess.READ)
	if file!=null:
		var raw:=file.get_as_text()
		file.close()
		return "present" if JSON.new().parse(raw)==OK else "unreadable"
	if FileAccess.get_open_error()==ERR_FILE_NOT_FOUND and not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):return "missing"
	return "unavailable"

# Web optional records use the same explicit string sentinel as the core
# checkpoint writers, plus exact readback. JavaScript booleans have not been
# reliable confirmation at this bridge boundary. Read first: a denied read
# must never turn an existing unknown record into a new overwrite.
# LocalStorage setItem is atomic; a failed confirmation never removes a key
# or rolls back an independently changed value in another browser context.
static func web_write_verified_script(key: String, serialized: String) -> String:
	return "(()=>{try{const key="+JSON.stringify(key)+",value="+JSON.stringify(serialized)+";localStorage.getItem(key);localStorage.setItem(key,value);return localStorage.getItem(key)===value?'saved':'failed';}catch(e){return 'failed';}})()"

static func write_web_verified(key: String, serialized: String) -> bool:
	if not OS.has_feature("web"):return false
	return JavaScriptBridge.eval(web_write_verified_script(key,serialized))=="saved"

static func write_text(path: String, serialized: String) -> bool:
	var pending := path + ".pending"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(serialized)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return _finish(path, pending, ok)

static func write_config(path: String, config: ConfigFile) -> bool:
	var pending := path + ".pending"
	return _finish(path, pending, config.save(pending) == OK)

static func _finish(path: String, pending: String, ok: bool) -> bool:
	# Never delete the destination first: replacing the directory entry is the
	# commit point, after the staged file has been flushed and closed.
	if ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(path)) == OK:
		return true
	if FileAccess.file_exists(pending):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(pending))
	return false
