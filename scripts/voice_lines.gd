extends RefCounted
## Spoken paragraphs share the written script. Recording availability never gates text.
static var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue.json"))

static func text(id: String) -> String:
	return entries[id].text
