extends RefCounted
## Context comes from existing investigation records, never from a duplicate save.
const Lines = preload("res://scripts/voice_lines.gd")

static func progress_key(game: Node, topic: String) -> String:
	var progress: Array = []
	match topic:
		"forensics":
			var lab = game.forensics
			progress = [lab.findings, lab.comparisons, lab.rejected, lab.submitted, lab.corrected]
		"story":
			var story = game.story
			progress = [story.evidence, story.compared, story.reviewed, story.approach, story.beat, story.outcome, story.reactions, story.repaired, story.ended]
		"swamp", "field":
			var field = game.wetland
			progress = [field.evidence, field.escorted, field.compared, field.premature, field.finding, field.completed]
		"archive":
			progress = [game.social.exercise_carried]
		_:
			var investigation = game.state
			progress = [investigation.stage, investigation.evidence, investigation.comparisons, investigation.accused, investigation.corrected]
	return JSON.stringify([topic, game.location, progress])

static func content(game: Node, topic: String, tier: int) -> Dictionary:
	tier = clampi(tier, 0, 2)
	match topic:
		"forensics":
			return {"title":"HARRY / LABORATORY LIMITS", "body":game.forensics.hint(tier)}
		"story":
			var body: String=game.story_flow.hint(tier)+"\n\nNext: "+game.story_objective()
			if tier>=1 and game.location=="metro" and "callback" in game.story.evidence and not "trace_review" in game.story.evidence:
				body+="\n\nLook for the RETAINED RECORDS cover on the west laboratory bench."
				if tier==2:body+=" Select Read the retained duplicate review. The R3 microscope is optional."
			return {"title":"HARRY / THE SECOND SIGNATURE", "body":body}
		"swamp":
			return {"title":"HARRY / MARSH REVIEW", "body":field_body(game, tier, true)}
		"field":
			return {"title":"HARRY / FIELD FOLLOW-UP", "body":field_body(game, tier, false)}
		"archive":
			return {"title":"HARRY / COVER", "body":Lines.text("harry_cover")}
	return {"title":"HARRY MORGAN / MEMORY", "body":game.state.hint(tier)}

# A closed custody report is not the end of the field follow-up. These new
# progress-specific lines are text-only; keep the approved recorded paragraphs
# intact where they are still relevant and avoid giving away uncollected facts.
static func field_body(game: Node, tier: int, on_site: bool) -> String:
	var field = game.wetland
	if field.completed:
		return "Harry: The field follow-up is already filed. You can return to Miami Metro when you're ready."
	if field.finding:
		return "Harry: You've documented your field finding. "+("Take it to Batista's desk to file the follow-up." if game.location=="metro" else "Return to Miami Metro and file the follow-up with Batista.")
	if not on_site:
		var home: bool = game.location=="apartment"
		if not field.lead_ready(game.state):
			var lead_hints = [
				"Harry: The custody report is closed, but the field lead still deserves its own review.",
				"Harry: Start with the field-origin record at the laboratory bench.",
				"Harry: Read and record the field-origin document at the laboratory bench, then check the Mile Nine travel briefing."
			]
			return lead_hints[tier]+"\n\nReturn to Miami Metro first." if home else lead_hints[tier]
		return "Harry: The field lead is recorded. Review the Mile Nine travel briefing before heading out."+("\n\nReturn to Miami Metro first." if home else "")
	if field.compared:
		if field.premature and "screening" not in field.evidence:
			return Lines.text("harry_marsh_3")+"\n\nNext: Review the screening note before revising your finding."
		return "Harry: You've compared the field records. Open the field notebook and choose a finding supported by those records."
	if "cooler_tag" in field.evidence and "survey_log" in field.evidence:
		return Lines.text("harry_marsh_3")+"\n\nNext: Compare the collected records in the field notebook."
	if "cooler_tag" in field.evidence:
		return "Harry: Your supervised bank access is recorded. Read the survey log on the eastern platform." if field.escorted else "Harry: The survey log is on the eastern platform. Request supervised access at the boardwalk's East Bank sign before entering the closed bank."
	if "survey_log" in field.evidence:
		return Lines.text("harry_marsh_1")+"\n\nNext: Check the cooler tag on the open west trail."
	return Lines.text("harry_marsh_1")+"\n\nNext: Check the cooler tag on the open west trail. "+("Your supervised bank access is recorded." if field.escorted else "Request supervised access at the East Bank sign on the boardwalk.")
