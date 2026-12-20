extends SceneTree

var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("verify")

func escape_key() -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	return key

func verify() -> void:
	var game = load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.settings.bindings["notebook"] = KEY_N
	game.settings.bindings["interact"] = KEY_F
	game.show_about()
	check("N notebook" in game.visible_body and "F inspect" in game.visible_body,"About uses current bindings")
	game._input(escape_key())
	check(game.active_dialog == "HOMICIDAL TENDENCIES","Esc returns from About before play")

	game.show_settings()
	var settings_button: Button = game.modal.get_child(0).get_child(0).get_child(3)
	settings_button.grab_focus()
	game.show_settings()
	var focused := root.gui_get_focus_owner()
	check(focused is Button and focused.text.begins_with("Text size"),"Settings redraw keeps the selected option")
	game.show_bindings("Second page",true)
	game.capture_binding("notebook")
	game._input(escape_key())
	check("Previous controls" in game.visible_choices,"Cancelling a rebind keeps the second controls page")

	game.settings.text_scale = 1.5
	game.apply_hud_text_size()
	check(game.status.get_theme_font_size("font_size") == 27 and game.prompt.get_theme_font_size("font_size") == 36 and game.voice_subtitle.get_theme_font_size("font_size") == 36,"Readable HUD and captions respect 150 percent text")
	var paragraph := "Reader layout check. This record is intentionally long.\n\n"
	game.show_panel("RECORD",paragraph.repeat(28),[game.action("Return to the notebook",game.show_notebook)],true)
	for i in range(5): await process_frame
	var scroll: ScrollContainer = game.modal.get_child(0)
	check(scroll.get_v_scroll_bar().max_value > scroll.size.y,"Test record actually overflows")
	check(scroll.scroll_vertical == 0,"Long record opens at its heading, not the last paragraph")
	check(scroll.get_child(0).size.x <= scroll.size.x + 1.0,"Enlarged document fits the visible width")
	game.state.stage = 0
	game.start_case()
	check("[F] Inspect" in game.toast.text and "[N] Notebook" in game.toast.text,"First lead uses rebound keys")
	game._input(escape_key())
	check(game.active_dialog == "PAUSED","Esc pauses the investigation")
	game._input(escape_key())
	check(game.active_dialog.is_empty() and game.player.active,"Esc resumes from Pause")
	game.audio.cancel_voice()
	game.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	print("UI polish checks: ",failures," failures")
	quit(1 if failures else 0)
