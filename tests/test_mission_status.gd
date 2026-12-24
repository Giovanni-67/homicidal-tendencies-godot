extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	# Instantiate only the controller, without creating the scene or reading
	# durable checkpoints. Every progression state below is an isolated fixture.
	var game=preload("res://scripts/metro.gd").new()
	game.settings.bindings["notebook"]=KEY_N
	check("Begin with the case file." in game.mission_status(),"Fresh case has its starting objective")
	check("[N] Notebook" in game.mission_status(),"Status respects remapped notebook control")
	check(not ("SECOND SIGNATURE" in game.mission_status()),"Future case remains undisclosed")
	game.state.stage=3
	check("Review your comparisons" in game.mission_status(),"Supported records prompt a notebook review")
	game.state.stage=4
	check("Submit your supported finding." in game.mission_status(),"A finding prompts submission")
	game.state.accused=true
	check("Revisit the record" in game.mission_status(),"Unresolved correction takes priority over submission")
	game.state.corrected=true
	check("Submit your supported finding." in game.mission_status(),"Corrected record allows return to submission prompt")
	game.state.stage=5
	check("THE MISSING SAMPLE FILED" in game.mission_status(),"Resume reflects the closed case")
	game.location="swamp"
	game.wetland.finding=true
	check("Return to Miami Metro" in game.mission_status(),"Recorded field finding permits a clear return prompt")
	game.settings.hints_enabled=false
	check(not ("Harry" in game.mission_status()),"Disabled hints have no visible shortcut")
	game.location="metro"
	check("File the field follow-up" in game.mission_status(),"Returned field case prompts filing")
	game.wetland.completed=true
	check("THE SECOND SIGNATURE" in game.mission_status() and "Batista" in game.mission_status(),"Completed prerequisite shows the new case")
	game.story.evidence.append("callback")
	check("Gather and compare" in game.mission_status(),"New case directs investigation without showing uncollected evidence")
	game.location="apartment"
	check("DEXTER'S APARTMENT" in game.mission_status() and not ("MISSING SAMPLE" in game.mission_status()),"Home status names the current location")
	var prior=game.story.record().duplicate(true)
	game.mission_status()
	check(prior==game.story.record(),"Reading status cannot mutate the underlying story")
	game.free()
	print("MISSION STATUS: ", "PASS" if failures==0 else "FAIL", " / failures ", failures)
	quit(0 if failures==0 else 1)
