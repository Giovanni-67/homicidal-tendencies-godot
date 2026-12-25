extends RefCounted

# Read-only progress shared by the comparison guard and notebook display.
# Counts reveal no uncollected source title, contents, or conclusion.
static func evaluate(evidence: Array, required: Array, recorded: bool) -> Dictionary:
	var collected := 0
	for id in required:
		if id in evidence:collected+=1
	return {"status":"RECORDED" if recorded else "READY" if collected==required.size() else "MISSING","collected":collected,"required":required.size()}

static func description(label: String, progress: Dictionary) -> String:
	return "%s / %s (%d of %d records)" % [label,progress.status,progress.collected,progress.required]
