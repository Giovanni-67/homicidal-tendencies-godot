extends RefCounted
var stage: int = 0
var suspicion: int = 0
var notes: Array[String] = []
var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/case.json"))
func advance(event: String) -> bool:
	if stage >= definition.stages.size(): return false
	if event == "deduce_voss" and stage == 3:
		suspicion = mini(suspicion + 1, 100)
		return false
	if definition.stages[stage].event != event: return false
	notes.append(definition.stages[stage].note)
	stage += 1
	return true
func save_to(path: String) -> bool:
	var f = FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"version":1,"stage":stage,"suspicion":suspicion}))
	f.close()
	return true
func load_from(path: String) -> bool:
	if not FileAccess.file_exists(path): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary: return false
	if d.get("version") != 1: return false
	for key in ["stage", "suspicion"]:
		var v = d.get(key)
		if not (v is float or v is int) or not is_finite(v) or v != int(v): return false
	if d.stage < 0 or d.stage > definition.stages.size() or d.suspicion < 0 or d.suspicion > 100: return false
	stage = int(d.stage)
	suspicion = int(d.suspicion)
	notes.clear()
	for i in range(stage): notes.append(definition.stages[i].note)
	return true
func hint(tier: int) -> String:
	if stage >= definition.hints.size(): return "You followed the evidence. For now, that's enough."
	return definition.hints[stage][clampi(tier, 0, 2)]
