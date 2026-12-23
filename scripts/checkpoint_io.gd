extends RefCounted
## Native checkpoints are staged beside their destination and committed by rename.
## A failed write must never truncate the player's previous complete checkpoint.
## Browser localStorage remains the synchronous primary for the existing web keys.

static func is_v1(version: Variant) -> bool:
	return (version is int or version is float) and version == 1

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
