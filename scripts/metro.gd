extends Node3D
const Lines = preload("res://scripts/voice_lines.gd")
const CheckpointIO = preload("res://scripts/checkpoint_io.gd")
const ComparisonProgress = preload("res://scripts/comparison_progress.gd")
const GraphicsProfile = preload("res://scripts/graphics_profile.gd")
const HighDetailPack = preload("res://scripts/high_detail_pack.gd")
const GRAPHICS_LOW := "Use Low graphics"
const GRAPHICS_HIGH := "Use High graphics"
const HIGH_PREPARING_TOAST := "Preparing optional High scenery. Low remains visible."
const HIGH_READY_TOAST := "High scenery ready."
const HIGH_PREP_TIMEOUT_TOAST := "High preparation exceeded 4 seconds. Low restored."
const APARTMENT_HIGH_PREPARATION_LIMIT_MS := 4000
const HintGuidance = preload("res://scripts/hint_guidance.gd")
var office: Node3D
var location := "metro"
var cast_review: Node3D
var state = preload("res://scripts/case_state.gd").new()
var settings = preload("res://scripts/game_settings.gd").new()
var player: CharacterBody3D
var canvas: CanvasLayer
var modal: PanelContainer
var modal_scrim: ColorRect
var prompt: Label
var status: Label
var toast: Label
var crosshair: Label
var pending_binding := ""
var bindings_page := 0
var webkit_compatibility_mode := false
var browser_engine_family := "native"
var browser_startup_msaa := -1
var browser_project_msaa := -1
var browser_auto_budget := GraphicsProfile.AutoBudget.new()
var browser_last_graphics_tick := 0
var high_pack: Node # Existing wetland service (compatibility for native probes).
var high_packs: Dictionary={}
var active_high_scope := ""
var active_high_owner: Node3D
var high_notice := ""
var high_validation_ms := 0.0
var high_preparing := false
var high_preparation_ms := 0
var high_warmup := GraphicsProfile.PreparationWindow.new()
var high_warmup_peak_ms := 0.0
var high_gameplay_peak_ms := 0.0
var playing := false
var stalled := 0.0
var search_distance := 0.0
var failed_interactions := 0
var hint_tier := 0
var hint_progress_key := ""
var document_id := "file"
var document_review_source := ""
var page := 0
var browser_elapsed := 0.0
var active_dialog := ""
var modal_speech_skip_reserved := false
var visible_choices: Array=[]
var visible_body := ""
var toast_seconds := 0.0
var toast_generation := 0
var toast_yields_to_prompt := false
var first_case_tip_shown := false
var save_warning := ""
var reset_save_failures: Array[String]=[]
var checkpoint_read_failures: Array[String]=[]
var social=preload("res://scripts/social_state.gd").new()
var observer: Node
var detection_panel: PanelContainer
var detection_text: Label
var detection_detail: Label
var detection_bar: ProgressBar
var social_save_elapsed := 0.0
var social_warning := ""
var question_announced := false
var transitioning := false
var wetland=preload("res://scripts/wetland_state.gd").new()
var browser_canvas: JavaScriptObject
var browser_document: JavaScriptObject
var browser_window: JavaScriptObject
var browser_blur_callback: JavaScriptObject
var browser_focus_callback: JavaScriptObject
var story=preload("res://scripts/story_state.gd").new()
var story_flow: RefCounted
var finale=preload("res://scripts/finale_state.gd").new()
var finale_flow: RefCounted
var finale_mode := false
var finale_review_from_title := false
var finale_stage: Node3D
var finale_scene_kind := ""
var finale_saved_controls: Dictionary={}
var routines: Node
var panel_listener: Node3D
var dialogue_reader_actor: Node3D
var dialogue_reader_side := ""
var dialogue_camera: Camera3D
var interview_presentation_camera:Camera3D
var interview_previous_camera:Camera3D
var dialogue_camera_basis := Quaternion.IDENTITY
var dialogue_transcript_caption := false
var relationships=preload("res://scripts/relationship_state.gd").new()
var reactions: RefCounted
var harry: Node3D
var offer_elapsed := 0.0
var forensics=preload("res://scripts/forensic_state.gd").new()
var calibration=preload("res://scripts/calibration_state.gd").new()
var calibration_flow:RefCounted
var calibration_context:=false
var calibration_read_warning:=""
var calibration_save_warning:=""
var calibration_dirty:=false
var knows = preload("res://scripts/someone_knows.gd").new()
var knows_flow: RefCounted
var after_hours = preload("res://scripts/after_hours_state.gd").new()
var after_hours_flow: RefCounted
# Transient, explicit private-review entry. Never a durable game record.
var review_entry_pending := ""
var review_entry_active := ""
# Title-only affordance from the isolated review launcher, never a placement request.
var review_after_hours_home:=false
var forensic_screen: Control
var forensic_context:=false
var forensic_hint_anchor:=Vector3.ZERO
var forensic_warning:=""
var audio: Node
var voice_subtitle: Label
# Safari/WebKit can reject automatic pointer lock after a panel callback;
# its WebGL multisample resolve also reports same-image blits. Do not
# change the existing native or Chromium render and input behavior.
static func uses_webkit_compatibility(user_agent:String) -> bool:
	var ua:=user_agent.to_lower()
	if not "applewebkit/" in ua:return false
	for chromium_token in ["chrome/","chromium/","crios/","edg/","opr/"]:
		if chromium_token in ua:return false
	return true

# Identify only engine families, not a device fingerprint. CriOS isn't
# proof of Chromium rendering, so it does not opt into the MSAA restore.
static func browser_family(user_agent:String) -> String:
	var ua:=user_agent.to_lower()
	if uses_webkit_compatibility(ua):return "webkit"
	if "crios/" in ua:return "unknown"
	for token in ["chrome/","chromium/","edg/","opr/"]:
		if token in ua:return "chromium"
	if "gecko/" in ua and "firefox/" in ua:return "gecko"
	return "unknown"

# Native desktop keeps its existing settings. Browser framebuffers stay at
# the safe 0x MSAA startup state; real-time profile changes affect shadow
# passes only. Enabling 4x + resizing the atlas on each toggle was costly and
# could leave a saved Auto choice unable to boot a struggling browser.
static func graphics_msaa(low: bool, engine_family: String) -> Viewport.MSAA:
	if not low and engine_family=="native":return Viewport.MSAA_4X
	return Viewport.MSAA_DISABLED

func effective_graphics_mode()->String:
	if browser_engine_family=="native":return "full" if high_visuals_active() else "low"
	if not supports_shadow_profiles():return "compatibility"
	return browser_auto_budget.profile(not high_visuals_active())

func apply_graphics_setting() -> void:
	var desired := graphics_msaa(effective_graphics_mode()!="full",browser_engine_family)
	if get_viewport().msaa_3d != desired:get_viewport().msaa_3d = desired
	# WebKit/unknown engine deliberately preserve the previous stable
	# framebuffer and authored shadows. Chromium/Gecko choose the atlas once
	# at initialization, not in response to any Low/Auto button.
	if browser_engine_family=="native":
		GraphicsProfile.apply_viewport(get_viewport(),effective_graphics_mode()!="full")
	elif supports_shadow_profiles():
		GraphicsProfile.apply_browser_viewport(get_viewport(),browser_auto_budget.capability)
	for stage in [office,finale_stage,cast_review]: apply_stage_graphics(stage)
	sync_high_visuals()

func supports_shadow_profiles()->bool:
	return browser_engine_family in ["native","chromium","gecko"]

func apply_stage_graphics(stage: Node)->void:
	if not is_instance_valid(stage):return
	if supports_shadow_profiles():
		# Requalify when entering a new room or cinematic: a fast room does
		# not prove the next heavier scene is safe. Keep any existing
		# session fallback lock and sync retained scene lights as well.
		if browser_engine_family!="native" and not stage.has_meta(GraphicsProfile.SUMMARY):
			browser_auto_budget.request_changed()
			high_validation_ms=0.0
			for retained in [office,finale_stage,cast_review]:
				if is_instance_valid(retained) and retained!=stage and retained.has_meta(GraphicsProfile.SUMMARY):
					GraphicsProfile.apply_stage_profile(retained,effective_graphics_mode())
		GraphicsProfile.apply_stage_profile(stage,effective_graphics_mode())
	else:
		# Read-only status; this compatibility path performs no shadow mutations.
		stage.set_meta(GraphicsProfile.SUMMARY,GraphicsProfile.measure_shadow_state(stage))

func configure_browser_compatibility() -> void:
	if OS.has_feature("web"):
		browser_startup_msaa=int(get_viewport().msaa_3d)
		browser_project_msaa=int(ProjectSettings.get_setting_with_override("rendering/anti_aliasing/quality/msaa_3d"))
		var ua=JavaScriptBridge.eval("navigator.userAgent")
		browser_engine_family=browser_family(ua) if ua is String else "unknown"
		webkit_compatibility_mode=browser_engine_family=="webkit"
		if supports_shadow_profiles():
			# Query the existing engine canvas context only; do not create a
			# separate probe context, expose raw data, or persist a device ID.
			var renderer=JavaScriptBridge.eval("(()=>{try{const c=document.getElementById('canvas');if(!c)return '';const gl=c.getContext('webgl2');if(!gl||gl.isContextLost())return '';const e=gl.getExtension('WEBGL_debug_renderer_info');return e?String(gl.getParameter(e.UNMASKED_RENDERER_WEBGL)):'';}catch(_){return '';}})()")
			browser_auto_budget.capability=GraphicsProfile.renderer_capability(renderer if renderer is String else "")
	apply_graphics_setting()

func tick_adaptive_graphics()->void:
	if not OS.has_feature("web") or not supports_shadow_profiles():return
	var now:=Time.get_ticks_msec()
	var frame_ms:=float(now-browser_last_graphics_tick) if browser_last_graphics_tick>0 else 0.0
	browser_last_graphics_tick=now
	if high_preparing or high_warmup.skip(now):
		high_warmup_peak_ms=maxf(high_warmup_peak_ms,frame_ms)
		browser_auto_budget.reset_window()
		return
	if high_visuals_active():high_gameplay_peak_ms=maxf(high_gameplay_peak_ms,frame_ms)
	# Actual scenic frames can qualify too: the courtroom is a fixed camera
	# with a narrative reader, not free movement. Pause/settings/background
	# frames must still never count as responsive visual evidence.
	var scenic_camera:=get_viewport().get_camera_3d()
	var cinematic: bool=is_instance_valid(finale_stage) and is_instance_valid(scenic_camera) and finale_stage.is_ancestor_of(scenic_camera) and active_dialog not in ["PAUSED","SETTINGS","KEYBINDINGS","HOMICIDAL TENDENCIES","PRESS A KEY","SWAP KEYS?"]
	var active:bool=(playing or finale_review_from_title) and (cinematic or (player.active and not is_instance_valid(modal))) and player.browser_input_focused and not transitioning and not is_instance_valid(cast_review) and not is_instance_valid(forensic_screen)
	var requested_low: bool=not settings.high_graphics_opt_in or not high_pack_ready()
	if browser_auto_budget.observe(frame_ms,active,requested_low):
		if browser_auto_budget.locked and settings.high_graphics_opt_in:
			fallback_high("High was turned off because the scene did not stay responsive. Low restored and saved. High can be tried again after restarting the game.")
			return
		apply_graphics_setting()
	if not requested_low and active and not browser_auto_budget.qualified:
		high_validation_ms+=minf(maxf(frame_ms,0.0),250.0)
		if high_validation_ms>=9000:
			fallback_high("This area could not meet the responsiveness check for High. Low restored and saved.")

func current_high_pack() -> Node:
	return high_packs.get(active_high_scope)

func high_pack_ready() -> bool:
	var pack:=current_high_pack()
	return is_instance_valid(pack) and pack.status=="ready"

# Explain the exact existing eligibility decision without changing any
# renderer allowance, sampling threshold, or automatic fallback. A small
# portrait viewport by itself says nothing about GPU compatibility.
func high_unavailable_reason() -> String:
	if browser_engine_family=="native":return ""
	if browser_engine_family=="webkit":return "webkit_compatibility"
	if not supports_shadow_profiles():return "browser_unverified"
	if browser_auto_budget.capability=="software":return "software_renderer"
	if browser_auto_budget.capability!="hardware":return "gpu_unverified"
	if browser_auto_budget.locked:return "performance_lock"
	return ""

func supports_high_detail() -> bool:
	return high_unavailable_reason().is_empty()

func high_unavailable_explanation() -> String:
	match high_unavailable_reason():
		"webkit_compatibility":return "High is not enabled in this browser's WebKit compatibility mode."
		"browser_unverified":return "High is not enabled because this browser's graphics mode could not be verified."
		"software_renderer":return "High requires verified hardware graphics. This browser reports software rendering instead."
		"gpu_unverified":return "High requires verified hardware graphics. The browser did not provide enough GPU information."
		"performance_lock":return "High did not stay responsive in this session. It can be tried again after restarting the game."
	return ""

func high_refusal_message() -> String:
	return high_unavailable_explanation()+" Low retained and saved; no new area downloads."

func visible_high_owner() -> Node3D:
	if not (playing or finale_review_from_title) or is_instance_valid(cast_review):return null
	return finale_stage if is_instance_valid(finale_stage) else office

func visible_high_scope(owner: Node3D) -> String:
	if not is_instance_valid(owner) or not owner.has_method("set_high_detail"):return ""
	var scope:=location
	if owner==finale_stage:
		if finale_scene_kind in ["courtroom","courtroom_outcome","courtroom_closing"]:scope="courtroom"
		elif finale_scene_kind in ["harbor","boat"]:scope="harbor"
		else:return ""
	elif location=="swamp":scope="wetland"
	return scope if high_packs.has(scope) else ""

func cancel_high_downloads() -> void:
	for pack in high_packs.values():pack.cancel_download()

func request_current_high() -> void:
	if not settings.high_graphics_opt_in or not supports_high_detail():return
	var pack:=current_high_pack()
	if is_instance_valid(pack) and pack.status not in ["ready","loading"]:pack.request_high()

func refresh_high_scene() -> void:
	var owner:=visible_high_owner()
	var scope:=visible_high_scope(owner)
	if scope.is_empty():owner=null
	if scope==active_high_scope and owner==active_high_owner:return
	# Two camera beats within one scenery stage share the same pack and do
	# not restart it. A different visible stage gets its own preparation and
	# qualification; abandoned in-flight downloads cannot activate there.
	var prior:=active_high_owner
	var old_pack:=current_high_pack()
	active_high_owner=owner
	active_high_scope=scope
	high_preparing=false
	high_validation_ms=0.0
	high_warmup.clear()
	high_warmup_peak_ms=0.0
	high_gameplay_peak_ms=0.0
	high_preparation_ms=0
	clear_high_graphics_toast()
	browser_auto_budget.request_changed()
	if is_instance_valid(prior) and prior.is_inside_tree() and not prior.is_queued_for_deletion() and prior.high_detail_active:
		prior.set_high_detail(false,old_pack)
	for key in high_packs:
		if key!=scope:high_packs[key].cancel_download()
	request_current_high()
	apply_graphics_setting()

func high_visuals_requested() -> bool:
	if not settings.high_graphics_opt_in or not high_pack_ready() or not is_instance_valid(active_high_owner) or active_high_owner!=visible_high_owner():return false
	return browser_engine_family=="native" or (supports_high_detail() and browser_auto_budget.qualified)

func high_visuals_active() -> bool:
	return high_visuals_requested() and active_high_owner.high_detail_active

func sync_high_visuals() -> void:
	var owner:=active_high_owner
	if not is_instance_valid(owner) or not owner.is_inside_tree() or owner.is_queued_for_deletion():return
	var enabled:=high_visuals_requested()
	var pack:=current_high_pack()
	if enabled and not owner.high_detail_active:
		if OS.has_feature("web"):
			if not high_preparing:
				high_preparing=true
				notify(HIGH_PREPARING_TOAST)
				prepare_high_visuals.call_deferred(owner.get_instance_id(),active_high_scope)
		else:
			var started:=Time.get_ticks_msec()
			if not owner.set_high_detail(true,pack):
				fallback_high("Optional High models were unavailable; Low restored.")
				return
			high_preparation_ms=Time.get_ticks_msec()-started
			apply_graphics_setting()
	elif not enabled and owner.high_detail_active:
		owner.set_high_detail(false,pack)

func prepare_high_visuals(owner_id: int,scope: String) -> void:
	# Show the preparation notice for a frame, then check the same scene,
	# consent and qualification again. A stale callback cannot swap a new stage.
	await get_tree().process_frame
	var owner:=instance_from_id(owner_id) as Node3D if is_instance_id_valid(owner_id) else null
	if active_high_scope!=scope or owner!=active_high_owner:return
	if not high_preparing or not is_instance_valid(owner) or not high_visuals_requested():
		high_preparing=false
		return
	var started:=Time.get_ticks_msec()
	var failure: String=""
	if scope=="apartment":
		failure=await prepare_apartment_high_materials(owner,current_high_pack())
	elif not owner.set_high_detail(true,current_high_pack()):failure="unavailable"
	if active_high_scope!=scope or owner!=active_high_owner:return
	high_preparation_ms=Time.get_ticks_msec()-started
	high_preparing=false
	if not failure.is_empty():
		# A timeout is a real preparation-budget failure, not missing models.
		# The same existing fallback restores Low and does not relax thresholds.
		fallback_high(high_preparation_failure_message(failure))
		if failure=="timeout" and playing and not is_instance_valid(modal):notify(HIGH_PREP_TIMEOUT_TOAST)
		return
	apply_graphics_setting()
	browser_auto_budget.reset_window()
	browser_last_graphics_tick=Time.get_ticks_msec()
	high_warmup_peak_ms=0.0
	high_gameplay_peak_ms=0.0
	high_warmup.begin(browser_last_graphics_tick)
	notify(HIGH_READY_TOAST,true)

# Render the finite Apartment High material set in the *same* camera/context
# during intentional preparation. The opaque veil is drawn while Low is still
# intact. A single actual draw of each new material avoids first-look shader
# compilation in Compatibility; temporary copies share all actual resources.
static func apartment_preparation_expired(elapsed_ms:int)->bool:
	return elapsed_ms>APARTMENT_HIGH_PREPARATION_LIMIT_MS

static func high_preparation_failure_message(reason:String)->String:
	if reason=="timeout":return "Apartment scenery preparation exceeded the 4-second limit. Low restored and saved."
	return "Optional High models were unavailable; Low restored and saved."

# Empty result means success; other outcomes preserve the reason from the
# exact guarded draw, instead of guessing from the outer duration counter.
func prepare_apartment_high_materials(owner:Node3D,pack:Node)->String:
	if transitioning or not is_instance_valid(canvas) or not is_instance_valid(player) or not owner.has_method("make_high_material_preview"):return "unavailable"
	var camera:Camera3D=get_viewport().get_camera_3d()
	if camera!=player.camera:return "unavailable"
	var before_player:=player
	var was_active:bool=player.active
	var was_physics:bool=player.is_physics_processing()
	var started:=Time.get_ticks_msec()
	transitioning=true;player.active=false;player.set_physics_process(false)
	var veil:=ColorRect.new()
	veil.name="ApartmentHighPreparationVeil";veil.z_index=100
	veil.color=Color("172329");veil.mouse_filter=Control.MOUSE_FILTER_STOP
	canvas.add_child(veil);veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message:=Label.new()
	message.text="Preparing optional sceneryâ€¦";message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;message.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size",24);message.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.add_child(message);message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await RenderingServer.frame_post_draw
	var preview:Node3D=null
	var timed_out:=apartment_preparation_expired(Time.get_ticks_msec()-started)
	var ok:=is_instance_valid(owner) and owner==active_high_owner and active_high_scope=="apartment" and is_instance_valid(camera) and camera==get_viewport().get_camera_3d() and high_visuals_requested() and not timed_out
	if ok:
		ok=owner.set_high_detail(true,pack)
		if ok:preview=owner.make_high_material_preview();ok=is_instance_valid(preview)
	if ok:
		camera.add_child(preview)
		await RenderingServer.frame_post_draw
		timed_out=apartment_preparation_expired(Time.get_ticks_msec()-started)
		ok=not timed_out and is_instance_valid(owner) and owner==active_high_owner and active_high_scope=="apartment" and high_visuals_requested()
	if is_instance_valid(preview):preview.free()
	if is_instance_valid(veil):veil.free()
	transitioning=false
	# This operation never changes the actual camera, input focus or transforms.
	# Do not apply a stale previous active flag to a different visible stage.
	if is_instance_valid(before_player) and before_player==player:
		player.set_physics_process(was_physics)
		if owner==active_high_owner:player.active=was_active and not is_instance_valid(modal)
	return "" if ok else "timeout" if timed_out else "unavailable"

func fallback_high(reason: String) -> void:
	settings.request_high_graphics(false)
	clear_high_graphics_toast()
	high_notice=reason
	high_validation_ms=0.0
	high_preparing=false
	high_warmup.clear()
	cancel_high_downloads()
	browser_auto_budget.request_changed()
	apply_graphics_setting()
	if is_instance_valid(audio):save_settings()
	if active_dialog=="SETTINGS":show_settings()

func restore_high_request() -> void:
	if not settings.high_graphics_opt_in:return
	if not supports_high_detail():
		fallback_high(high_refusal_message())
		return
	refresh_high_scene()
	request_current_high()

func high_pack_changed(pack_status: String,scope: String) -> void:
	if not settings.high_graphics_opt_in or scope!=active_high_scope:return
	if pack_status=="failed":
		fallback_high("Extra scenery for "+high_scope_label()+" was not loaded. "+current_high_pack().error+" Low retained and saved.")
		return
	apply_graphics_setting()
	if active_dialog=="SETTINGS":show_settings()

func high_pack_metrics() -> Dictionary:
	var count:=0
	var decodes:=0
	var ms:=0
	var statuses: Dictionary={}
	var requests_by_scene: Dictionary={}
	var decodes_by_scene: Dictionary={}
	for key in high_packs:
		var pack: Node=high_packs[key]
		count+=pack.request_count
		decodes+=pack.decode_count
		ms+=pack.asset_load_ms
		statuses[key]=pack.status
		requests_by_scene[key]=pack.request_count
		decodes_by_scene[key]=pack.decode_count
	return {"requests":count,"decodes":decodes,"load_ms":ms,"statuses":statuses,"requests_by_scene":requests_by_scene,"decodes_by_scene":decodes_by_scene}

func _ready() -> void:
	# Headless fixtures retain their authored design dimensions. Real native
	# and web windows expand the visible world instead of scaling it unevenly.
	if DisplayServer.get_name()!="headless":get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	for scope in HighDetailPack.SCOPES:
		var pack:=HighDetailPack.new(scope)
		high_packs[scope]=pack
		add_child(pack)
		pack.changed.connect(high_pack_changed.bind(scope))
	high_pack=high_packs["wetland"]
	configure_browser_compatibility()
	audio = preload("res://scripts/audio_director.gd").new(); add_child(audio); audio.initialize(self,settings); audio.set_room(location)
	office = preload("res://scripts/office.gd").new()
	office.name="Office"
	add_child(office)
	apply_stage_graphics(office)
	player = preload("res://scripts/player.gd").new()
	player.settings = settings
	add_child(player)
	player.position = Vector3(-8.5,0.1,5.5)
	player.pitch = -0.32
	canvas = CanvasLayer.new()
	add_child(canvas)
	# Shared contrast treatment keeps HUD readable against bright windows and dark rooms.
	status = label_at(Vector2(28,24),Vector2(650,72),18)
	status.add_theme_stylebox_override("normal",hud_backing())
	prompt = label_at(Vector2(430,700),Vector2(580,70),24)
	prompt.add_theme_stylebox_override("normal",hud_backing())
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.hide()
	crosshair = label_at(Vector2(710,440),Vector2(20,20),18)
	crosshair.text = "+"
	toast = label_at(Vector2(28,800),Vector2(1050,70),20)
	toast.add_theme_stylebox_override("normal",hud_backing())
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.hide()
	voice_subtitle = label_at(Vector2(135,811),Vector2(1170,78),24)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(.025,.063,.07,.91)
	backing.set_corner_radius_all(6)
	backing.content_margin_left = 12
	backing.content_margin_right = 12
	voice_subtitle.add_theme_stylebox_override("normal",backing)
	voice_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	voice_subtitle.z_index = 4
	voice_subtitle.hide()
	voice_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if load_checkpoint_records():
		reconcile_forensic_consequences()
		reconcile_chapter_hook()
		story_flow.stage_meeting()
		# A reload restores the authored entry, not the previous standing pose.
		# Do not point the returning investigator at an already recorded file.
		if wetland.location=="metro" and state.has("file"):player.pitch=-.12
	setup_routines()
	setup_detection()
	apply_hud_text_size()
	get_viewport().size_changed.connect(layout_responsive_viewport)
	layout_responsive_viewport()
	setup_observer()
	apply_profiling_flags()
	setup_browser_focus_tracking()
	configure_private_review_entry(private_review_entry())
	show_main_menu()
	if settings.high_graphics_opt_in:restore_high_request.call_deferred()

# The browser can deliver keydown to Godot but keyup to the enclosing
# launcher or a separate HTML input. Watch actual focus boundaries rather
# than moving focus programmatically or equating mouse capture with focus.
func setup_browser_focus_tracking() -> void:
	if not OS.has_feature("web"):return
	browser_document=JavaScriptBridge.get_interface("document")
	browser_window=JavaScriptBridge.get_interface("window")
	browser_canvas=browser_document.getElementById("canvas")
	browser_blur_callback=JavaScriptBridge.create_callback(_browser_focus_lost)
	browser_focus_callback=JavaScriptBridge.create_callback(_browser_focus_changed)
	browser_canvas.addEventListener("blur",browser_blur_callback)
	browser_canvas.addEventListener("focus",browser_focus_callback)
	browser_window.addEventListener("blur",browser_blur_callback)
	browser_window.addEventListener("focus",browser_focus_callback)
	browser_document.addEventListener("visibilitychange",browser_focus_callback)
	_browser_focus_changed([])

func _browser_focus_lost(_args: Array) -> void:
	if is_instance_valid(player):player.set_browser_input_focus(false)

func _browser_focus_changed(_args: Array) -> void:
	if is_instance_valid(player):
		var focused: bool=bool(browser_document.hasFocus()) and bool(browser_canvas.matches(":focus")) and not bool(browser_document.hidden)
		player.set_browser_input_focus(focused)

func _exit_tree() -> void:
	if OS.has_feature("web") and browser_blur_callback!=null:
		browser_canvas.removeEventListener("blur",browser_blur_callback)
		browser_canvas.removeEventListener("focus",browser_focus_callback)
		browser_window.removeEventListener("blur",browser_blur_callback)
		browser_window.removeEventListener("focus",browser_focus_callback)
		browser_document.removeEventListener("visibilitychange",browser_focus_callback)

func apply_profiling_flags() -> void:
	# Explicit launch arguments for local diagnostic exports; no mission mutation.
	var args := OS.get_cmdline_user_args()
	for light in office.find_children("*","Light3D",true,false):
		if "--diagnostic-no-shadows" in args:light.shadow_enabled=false
		if "--diagnostic-no-lights" in args:light.visible=false
	for animation in office.find_children("*","AnimationPlayer",true,false):
		if "--diagnostic-no-animation" in args:animation.pause()
	if "--diagnostic-no-animation" in args:
		for actor in office.find_children("*","Node3D",true,false):
			if actor.get_script()==preload("res://scripts/cast.gd"):actor.set_process(false)
	if "--diagnostic-no-cast" in args:
		for actor in get_tree().get_nodes_in_group("miami_metro_cast"):actor.visible=false
func label_at(pos: Vector2, size: Vector2, font_size: int) -> Label:
	var node := Label.new()
	node.position = pos
	node.size = size
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",Color("f4f2e6"))
	node.add_theme_color_override("font_shadow_color",Color.BLACK)
	node.add_theme_constant_override("shadow_offset_x",2)
	node.add_theme_constant_override("shadow_offset_y",2)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(node)
	return node
func hud_backing() -> StyleBoxFlat:
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(.025,.063,.07,.82)
	backing.border_color = Color(.56,.53,.38,.65)
	backing.set_border_width_all(1)
	backing.set_corner_radius_all(6)
	backing.content_margin_left = 12
	backing.content_margin_right = 12
	backing.content_margin_top = 8
	backing.content_margin_bottom = 8
	return backing
func apply_hud_text_size() -> void:
	# Keep the reticle stable; the readable HUD scales with the menus.
	for entry in [[status,18],[prompt,24],[toast,20],[voice_subtitle,24],[detection_text,20],[detection_detail,16]]:
		var label: Label = entry[0]
		label.add_theme_font_size_override("font_size", roundi(int(entry[1]) * settings.text_scale))
	layout_hud_label(status,870,260)
	layout_hud_label(prompt,800,200)
	position_toast()
	voice_subtitle.size = Vector2(1170,112)
	voice_subtitle.position.y = get_viewport().get_visible_rect().size.y-120.0
	position_hud_overlays()
func layout_hud_label(label: Label, max_width: float, min_width: float) -> void:
	# Fit the contrast panel to text, rather than masking unused areas of the scene.
	# Only reflow on text or scale changes, not on every rendered frame.
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var lines := label.text.split("\n")
	var widest := 0.0
	for line in lines:
		widest = maxf(widest,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	var style := label.get_theme_stylebox("normal")
	var horizontal_padding := style.get_minimum_size().x
	var width := clampf(ceilf(widest+horizontal_padding)+4,min_width,max_width)
	# Disabling wrap when every authored line fits avoids a stale minimum height
	# computed at the previous (often much narrower) label width.
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if widest+horizontal_padding+2 <= width else TextServer.AUTOWRAP_WORD_SMART
	label.size.x = width
	label.size.y = 0
	# A wrapped label can invalidate its minimum size deferred after a width
	# change. Reapply the shrink after that notification, only for this text.
	finish_hud_layout.call_deferred(label,label.text,font_size,width)
func finish_hud_layout(label: Label, text: String, font_size: int, width: float) -> void:
	if not is_instance_valid(label) or label.text!=text or label.get_theme_font_size("font_size")!=font_size: return
	label.size = Vector2(width,0)
	position_hud_overlays()
func position_toast() -> void:
	layout_hud_label(toast,1050,260)
	position_hud_overlays()
# Wider landscape viewports expose more world with the same vertical field of
# view. Keep actual aim and centered overlays on the viewport center; retain
# authored margins and widths so text does not stretch across ultrawide.
func layout_responsive_viewport() -> void:
	if not is_instance_valid(crosshair):return
	var view:=get_viewport().get_visible_rect().size
	crosshair.position=(view-crosshair.size)*.5
	voice_subtitle.position=Vector2((view.x-voice_subtitle.size.x)*.5,view.y-120.0)
	detection_panel.position.x=maxf(0.0,view.x-455.0)
	position_hud_overlays()
	if is_instance_valid(modal):
		var anchor:String=modal.get_meta("horizontal_reader_anchor","")
		if anchor=="center":modal.position.x=(view.x-modal.size.x)*.5
		elif anchor=="right":modal.position.x=view.x-modal.size.x-44.0
		# Resize to the same vertical reading region only if height changed.
		# This does not reset the heading intent, focus or action callbacks.
		var previous_height:float=modal.get_meta("reader_viewport_height",view.y)
		if not is_equal_approx(previous_height,view.y):
			modal.set_meta("reader_viewport_height",view.y)
			var ids:Array=modal.get_meta("reader_fit_ids",[])
			if ids.size()==2:fit_panel.call_deferred(modal.get_instance_id(),ids[0],false,ids[1])

func position_hud_overlays() -> void:
	# Bottom overlays share the same layout budget. Reserve actual rendered
	# heights (including enlarged or wrapped text), not fixed assumed rows.
	var gap := 12.0
	var bottom_delta:=get_viewport().get_visible_rect().size.y-900.0
	var prompt_bottom := 766.0+bottom_delta
	if voice_subtitle.visible:
		toast.position.y = status.position.y+status.size.y+gap
		prompt_bottom = minf(prompt_bottom,voice_subtitle.position.y-gap)
	else:
		toast.position.y = 864+bottom_delta-toast.size.y
		if toast.visible: prompt_bottom = minf(prompt_bottom,toast.position.y-gap)
	prompt.position = Vector2((get_viewport().get_visible_rect().size.x-prompt.size.x)*.5,prompt_bottom-prompt.size.y)

func modal_action_style(fill: Color, edge: Color, focus_ring := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(3 if focus_ring else 1)
	box.set_corner_radius_all(5)
	box.draw_center = not focus_ring
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 7
	box.content_margin_bottom = 7
	return box

func setup_routines() -> void:
	if location!="metro":return
	routines=preload("res://scripts/metro_routines.gd").new();add_child(routines)
	routines.ambient_line.connect(audio.exchange)
	routines.initialize(office,player)
func conversation_panel(id: String, title: String, body: String, choices: Array) -> void:
	# A new physical task supersedes the optional lab hint.
	if forensic_context:hint_tier=0
	forensic_context=false
	if is_instance_valid(routines):routines.face_speaker(id,id=="debra")
	var extended=choices.duplicate()
	if id in ["batista","debra","masuka","doakes"] and state.stage==5 and not forensics.findings.is_empty():extended.append(action("Discuss the R3 laboratory addendum",forensic_conversation.bind(id)))
	if id in relationships.IDS:extended.append(action("Talk about how work is going",reactions.discuss.bind(id)))
	var personal := ""
	if id == "debra" and knows_flow.available():
		var private_talk:=action("Someone Knows / speak privately",knows_flow.talk)
		if knows.finished:extended.append(private_talk)
		else:extended.push_front(private_talk)
		if knows.finished: personal = "\n\nDebra: " + ("See you at our window seat on Friday. Let me know if plans change." if knows.plan=="chair" else "Call when you get off shift. I want to hear about you, not work.")
		if review_entry_active=="someone-knows" and not knows.finished:
			# Actual fresh optional entry, without borrowing future personal lines.
			show_panel(title,"DEBRA: Hey, Dex. Have you got a minute? There's something I want to talk through.",extended,false,[],id);return
		if after_hours_flow.available():
			var appointment := action("A Case After Hours / reconstruction", after_hours_flow.open)
			if after_hours.result!="complete":extended.push_front(appointment)
			else:extended.append(appointment)
			# An existing exercise is never reset to offer a fresh rehearsal.
			if after_hours.started() and not after_hours.unreadable:
				var practice := action(after_hours_flow.PRACTICE_ACTION,after_hours_flow.practice_start)
				if after_hours.result!="complete":extended.insert(1,practice)
				else:extended.append(practice)
			if after_hours.started() or not review_after_hours_branch().is_empty() or review_entry_active=="after-hours-fresh":
				# Original unvoiced context for the earned optional arrangement.
				# Old case questions remain available; no unrelated recording is
				# selected as though it spoke this new dialogue.
				show_panel(title,after_hours_flow.greeting(),extended,false,[],id);return
	show_panel(title,body+reactions.summary(id)+personal,extended,false,[],id)
func action(label: String, fn: Callable, consequential:bool=false) -> Dictionary:
	var entry={"label":label,"call":fn}
	if consequential:entry["requires_explicit_choice"]=true
	return entry
func notebook_row(text: String, source: String = "") -> Dictionary:
	return {"source":source,"text":text}
func notebook_section(title: String, rows: Array) -> Dictionary:
	return {"title":title,"rows":rows}
func notebook_label(text: String, font_size: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size",roundi(font_size*settings.text_scale))
	label.add_theme_color_override("font_color",ink)
	label.add_theme_constant_override("line_spacing",5)
	return label
func notebook_content(sections: Array) -> VBoxContainer:
	# Sections and their labels stay in one reader so keyboard action order,
	# focus treatment and document scrolling are identical to ordinary panels.
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",16)
	for section in sections:
		var card := PanelContainer.new()
		card.set_meta("notebook_section",section.title)
		var paper := StyleBoxFlat.new()
		paper.bg_color = Color("f3eddc")
		paper.border_color = Color("b5a67e")
		paper.border_width_left = 3
		paper.border_width_bottom = 1
		paper.set_corner_radius_all(4)
		paper.content_margin_left = 14
		paper.content_margin_right = 14
		paper.content_margin_top = 10
		paper.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel",paper)
		content.add_child(card)
		var entries := VBoxContainer.new()
		entries.add_theme_constant_override("separation",12)
		card.add_child(entries)
		var header := notebook_label(section.title,18,Color("31483e"))
		header.name="NotebookSectionHeading"
		var emphasized:=FontVariation.new();emphasized.base_font=ThemeDB.fallback_font;emphasized.variation_embolden=.4
		header.add_theme_font_override("font",emphasized)
		var underline := StyleBoxFlat.new()
		underline.bg_color = Color.TRANSPARENT
		underline.border_color = Color("c7bfaa")
		underline.border_width_bottom = 1
		underline.content_margin_bottom = 6
		header.add_theme_stylebox_override("normal",underline)
		entries.add_child(header)
		for row in section.rows:
			var entry := VBoxContainer.new()
			entry.add_theme_constant_override("separation",5)
			entries.add_child(entry)
			if not row.source.is_empty():
				var source_label:=notebook_label(row.source,16,Color("605330"))
				source_label.name="NotebookSourceLabel"
				source_label.add_theme_font_override("font",emphasized)
				entry.add_child(source_label)
			var fact:=notebook_label(row.text,19,Color("263330"))
			fact.name="NotebookFactLabel"
			fact.add_theme_constant_override("line_spacing",7)
			entry.add_child(fact)
	return content
func notebook_focus_status(status_label:Label, choice:String) -> void:
	status_label.text="Focused action: "+choice+"\nScroll: wheel / Page Up/Down | Home/End: top/bottom | Tab/Enter: choose"

func style_reader_scroll(reader:ScrollContainer, paper:bool) -> void:
	# Make the scroll range and thumb visible without a costly new UI texture.
	var bar:=reader.get_v_scroll_bar()
	bar.custom_minimum_size.x=22
	bar.mouse_default_cursor_shape=Control.CURSOR_VSIZE
	var track:=StyleBoxFlat.new()
	track.bg_color=Color("c7bda3") if paper else Color("294346")
	track.set_corner_radius_all(4)
	track.content_margin_left=11;track.content_margin_right=11
	track.content_margin_top=4;track.content_margin_bottom=4
	var thumb:=track.duplicate() as StyleBoxFlat
	thumb.bg_color=Color("425b54") if paper else Color("ae955e")
	var active:=thumb.duplicate() as StyleBoxFlat
	active.bg_color=Color("243e38") if paper else Color("ffe3a0")
	bar.add_theme_stylebox_override("scroll",track)
	bar.add_theme_stylebox_override("scroll_focus",track)
	bar.add_theme_stylebox_override("grabber",thumb)
	bar.add_theme_stylebox_override("grabber_highlight",active)
	bar.add_theme_stylebox_override("grabber_pressed",active)

func show_notebook_panel(title: String, sections: Array, choices: Array, source:String, result_section:String="") -> void:
	# Keep the browser's read-only accessible transcript synchronized with the
	# same recorded data rather than inventing hidden evidence or duplicate prose.
	var blocks: Array[String] = []
	for section in sections:
		var lines: Array[String] = [section.title]
		for row in section.rows:
			if not row.source.is_empty(): lines.append(row.source)
			lines.append(row.text)
		blocks.append("\n".join(lines))
	show_panel(title,"\n\n".join(blocks),choices,true,sections,"",notebook_footer(source))
	# Only an explicit, successful comparison jumps to its newly recorded
	# result. Opening or switching notebooks still begins at the heading.
	if not result_section.is_empty():scroll_notebook_result.call_deferred(modal,result_section)

func scroll_notebook_result(target:PanelContainer,section:String)->void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(target) or target!=modal:return
	var reader:=modal_reader_scroll(target)
	if not is_instance_valid(reader):return
	for card in reader.find_children("*","PanelContainer",true,false):
		if card.get_meta("notebook_section","")==section:
			var bar:=reader.get_v_scroll_bar()
			var offset:float=card.get_global_rect().position.y-reader.get_global_rect().position.y+float(reader.scroll_vertical)
			reader.scroll_vertical=roundi(clampf(offset,0.0,maxf(0.0,bar.max_value-bar.page)))
			return

func show_finale_notebook(body:String,choices:Array)->void:
	show_panel("THE LAST LEDGER / NOTEBOOK",body,choices,true,[],"",notebook_footer("finale"))

func in_person_actor(id: String) -> Node3D:
	if id.is_empty() or not is_instance_valid(office):return null
	for candidate in get_tree().get_nodes_in_group("miami_metro_cast"):
		if candidate.get_meta("cast_id","")==id and office.is_ancestor_of(candidate):return candidate as Node3D
	return null

func set_panel_listener(id: String = "") -> void:
	# Routines own their moving colleagues. Fixed actors (e.g. Rita) should
	# continue looking toward the player while the player reads a silent
	# or finished line. This is attention, never fabricated speech/eye rig.
	var candidate := in_person_actor(id)
	if is_instance_valid(panel_listener):
		panel_listener.set_attention_target(null)
		if panel_listener!=candidate and panel_listener.get_meta("cast_id","")=="rita" and location=="apartment" and is_instance_valid(office) and office.has_method("end_rita_dialogue_facing"):
			office.end_rita_dialogue_facing(panel_listener)
	panel_listener=null
	if is_instance_valid(candidate) and not candidate.has_meta("routine_controlled"):
		panel_listener=candidate
		panel_listener.set_attention_target(player)
		if id=="rita" and location=="apartment" and office.has_method("begin_rita_dialogue_facing"):
			office.begin_rita_dialogue_facing(candidate,player)

func clear_dialogue_presentation() -> void:
	# Ordinary dialogue restores only its child camera rotation. The witnessed
	# interview owns a separate inside-room shot: return to the exact original
	# camera without changing the player's position, yaw, pitch or controls.
	if is_instance_valid(interview_presentation_camera):
		if get_viewport().get_camera_3d()==interview_presentation_camera and is_instance_valid(interview_previous_camera):interview_previous_camera.make_current()
		remove_child(interview_presentation_camera)
		interview_presentation_camera.queue_free()
	interview_presentation_camera=null
	interview_previous_camera=null
	if is_instance_valid(dialogue_camera):dialogue_camera.quaternion=dialogue_camera_basis
	dialogue_camera=null
	dialogue_reader_actor=null
	dialogue_reader_side=""
	dialogue_transcript_caption=false

func projected_dialogue_head(actor: Node3D) -> Vector2:
	if not is_instance_valid(actor) or not is_instance_valid(player) or not is_instance_valid(player.camera):return Vector2(-1,-1)
	var camera: Camera3D=interview_presentation_camera if is_instance_valid(interview_presentation_camera) else player.camera
	var head: Vector3=actor.view_origin()
	if camera.is_position_behind(head):return Vector2(-1,-1)
	var view_size := camera.get_viewport().get_visible_rect().size
	if view_size.x<=0 or view_size.y<=0:return Vector2(-1,-1)
	return camera.unproject_position(head)

func prepare_witnessed_interview_reader(actor:Node3D,title:String)->bool:
	# Only the actual arranged witnessed meeting gets this authored interior
	# composition. No camera changes for remote conversations, the private
	# meeting, other Metro interactions or the original gameplay transform.
	if location!="metro" or story.approach!="witnessed" or actor.get_meta("cast_id","")!="quinn":return false
	if not title.begins_with("INTERVIEW / ") and title!="QUINN / PROVE IT":return false
	var witness:=in_person_actor("lundy")
	if not is_instance_valid(witness) or not is_instance_valid(office):return false
	if office.to_local(actor.global_position).distance_to(Vector3(10.3,0,7.5))>.35 or office.to_local(witness.global_position).distance_to(Vector3(7.1,0,7.35))>.35:return false
	interview_previous_camera=get_viewport().get_camera_3d()
	interview_presentation_camera=Camera3D.new()
	interview_presentation_camera.name="WitnessedInterviewReaderCamera"
	interview_presentation_camera.fov=70.0
	interview_presentation_camera.near=player.camera.near
	interview_presentation_camera.far=player.camera.far
	interview_presentation_camera.cull_mask=player.camera.cull_mask
	interview_presentation_camera.environment=player.camera.environment
	add_child(interview_presentation_camera)
	# Southwest interior corner, clear of the door swing and table; both
	# actors and the envelope occupy the right of the dialogue reader.
	interview_presentation_camera.global_position=office.to_global(Vector3(6.30,1.82,10.60))
	interview_presentation_camera.look_at(office.to_global(Vector3(7.65,.78,5.90)))
	interview_presentation_camera.make_current()
	dialogue_reader_side="left"
	return true

func prepare_dialogue_reader(actor: Node3D,title:String="") -> void:
	dialogue_reader_actor=actor
	dialogue_reader_side="right"
	if not is_instance_valid(player) or not is_instance_valid(player.camera):return
	# Scripted or remote text is not a camera jump to a distant colleague.
	if player.global_position.distance_to(actor.global_position)>3.7:return
	if prepare_witnessed_interview_reader(actor,title):return
	var camera: Camera3D=player.camera
	var head: Vector3=actor.view_origin()
	var view_size:=camera.get_viewport().get_visible_rect().size
	var projected:=projected_dialogue_head(actor)*Vector2(1440,900)/view_size
	# Aim assistance can select a body near the screen edge. Only if its
	# face is poorly framed, rotate the existing first-person child camera
	# slightly toward the head. No translation, position/yaw/pitch change,
	# collision bypass or third-person camera replacement is involved.
	if not player.third_person and not camera.is_position_behind(head) and (projected.x<100.0 or projected.x>1340.0 or projected.y<80.0 or projected.y>690.0):
		var direction := camera.global_basis.inverse()*(head-camera.global_position)
		if direction.length_squared()>.01:
			var arc := Quaternion(Vector3.FORWARD,direction.normalized())
			if arc.get_angle()>.01 and arc.get_angle()<.85:
				dialogue_camera=camera
				dialogue_camera_basis=camera.quaternion
				camera.quaternion=dialogue_camera_basis*Quaternion(arc.get_axis(),minf(.28,arc.get_angle()))
				projected=projected_dialogue_head(actor)*Vector2(1440,900)/view_size
	# Reserve the wider half opposite the actual projected face. Keep this
	# side stable throughout the modal, rather than chasing tiny head motion.
	if projected.x>720.0:dialogue_reader_side="left"

func refresh_voice_subtitle() -> void:
	if voice_subtitle.text != audio.voice_caption:
		voice_subtitle.text=audio.voice_caption
		position_toast()
	# The complete recorded text stays in the focusable/scrollable reader.
	# Do not mask the actor with a second full-width copy of those same words.
	# Non-modal narration, ambience, document captions and scenic subtitles
	# keep their existing dedicated area and cadence.
	voice_subtitle.visible=not audio.voice_caption.is_empty() and not (is_instance_valid(modal) and dialogue_transcript_caption)

# A reading gesture must never consume a move or commit an optional
# decision. Explicit choice panels begin on their neutral transcript, while
# existing informational Continue/Close/Retry-save affordances remain direct.
func dialogue_requires_explicit_choice(title:String,choices:Array)->bool:
	if choices.size()<2:return false
	if title in ["A CASE AFTER HOURS / LATE SHIFT","A CASE AFTER HOURS / RECONSTRUCTION","A CASE AFTER HOURS / DEBRA ARRIVES","A CASE AFTER HOURS / CONCLUSION","A CASE AFTER HOURS / CHECKPOINT RETRY","SOMEONE KNOWS / THE SECOND CUP","SOMEONE KNOWS / ON THE BACK","SOMEONE KNOWS / BACK AT HER DESK"]:return true
	var primary:String=choices[0].label
	for prefix in ["File allegation","Submit the","Dismiss her","Keep the arrangement"]:
		if primary.begins_with(prefix):return true
	return false

func show_panel(title: String, body: String, choices: Array, document: bool = false, notebook_sections: Array = [], dialogue_actor: String = "", notebook_controls:Array=[]) -> void:
	if is_instance_valid(after_hours_flow) and not after_hours_flow.presenting_practice_panel:after_hours_flow.discard_practice()
	clear_dialogue_presentation()
	modal_speech_skip_reserved = false
	audio.cancel_voice()
	set_panel_listener(dialogue_actor)
	if title!="HOMICIDAL TENDENCIES": audio.cue("folder" if document else "menu")
	if is_instance_valid(harry) and not title.begins_with("HARRY"):harry.dismiss()
	var recorded: bool = not document and audio.has_panel_recording(body)
	visible_body=body
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	if not is_instance_valid(modal_scrim):
		modal_scrim = ColorRect.new()
		modal_scrim.color = Color(.015,.025,.03,.55)
		modal_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
		modal_scrim.z_index = 1
		canvas.add_child(modal_scrim)
		modal_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title_menu := title=="HOMICIDAL TENDENCIES"
	# Only a validated same-save review Home gains extra pinned actions.
	# Ordinary campaign titles keep their established guide-only footer.
	var same_profile_title:=title_menu and after_hours_home_available()
	var settings_reader:=title in ["SETTINGS","AUDIO SETTINGS","KEYBINDINGS"]
	var notebook_reader:=not notebook_controls.is_empty()
	var notebook_navigation:=notebook_reader or title=="CASE INDEX"
	var scenic_reader := is_instance_valid(finale_stage)
	# After an explicit campaign-ending/title transition, use a deliberate
	# neutral title backdrop instead of whatever wall the old camera faced.
	# The saved world/location/camera are still restored for revisiting.
	var completed_title := not scenic_reader and campaign_completed() and (title_menu or finale_review_from_title)
	# Court testimony can exceed the reader even at 100% text. Keep its existing
	# choices visible while the player reads, without changing the authored text,
	# camera, callbacks or save flow. Other readers keep their established layout.
	var court_reader := scenic_reader and title in ["THE LAST LEDGER / EXPERT TESTIMONY","THE LAST LEDGER / COURT OUTCOME"]
	# Completion is a scene-side epilogue when reached live. Review from
	# title remains neutral, but its original actions are equally readable.
	var ending_reader := (scenic_reader or completed_title) and title in ["THE LAST LEDGER / AFTERMATH","THE LAST LEDGER / ON THE RECORD","THE LAST LEDGER / A PRIVATE RECKONING"]
	var court_scene_reader:=court_reader or (ending_reader and scenic_reader and finale_scene_kind=="courtroom_closing")
	# The attributed phone transcript can exceed the entire canvas at 150%.
	# Keep its existing three actions visible while the full text scrolls.
	var phone_reader:=not scenic_reader and title=="THE LAST LEDGER / ACCOUNT"
	var actor: Node3D = in_person_actor(dialogue_actor) if not scenic_reader else null
	var in_person_reader := is_instance_valid(actor)
	var optional_reader:bool=title.begins_with("A CASE AFTER HOURS /") or title.begins_with("SOMEONE KNOWS /") or (dialogue_actor=="debra" and title=="DEBRA MORGAN" and knows_flow.available())
	var dialogue_layout:bool=not notebook_navigation and not scenic_reader and (in_person_reader or optional_reader)
	# Main-story choices declare intent at their callback rather than inferring
	# consequence from display copy or whether a character is in view.
	var explicit_decision:bool=choices.size()>1 and choices.any(func(choice):return choice.get("requires_explicit_choice",false))
	var deliberate_dialogue:=explicit_decision or (dialogue_layout and dialogue_requires_explicit_choice(title,choices))
	if in_person_reader:prepare_dialogue_reader(actor,title)
	dialogue_transcript_caption=recorded and in_person_reader
	# A title does not claim the world behind it is the loaded checkpoint.
	# Use a neutral solid backdrop and the existing checkpoint-specific text.
	# Preserve the V6 completed ending review mask too; scenic readers still
	# leave the authored court/harbor stage visible.
	modal_scrim.color = Color("102426") if title_menu or completed_title else Color(.015,.025,.03,.28 if scenic_reader or in_person_reader else .55)
	modal = PanelContainer.new()
	modal.z_index = 2
	var responsive_reader:=title_menu or settings_reader or (notebook_navigation and not scenic_reader)
	var view_size:=get_viewport().get_visible_rect().size
	var panel_width := minf(900.0,maxf(240.0,view_size.x-48.0)) if responsive_reader else 540.0 if scenic_reader or in_person_reader else 760.0
	modal.position = Vector2((view_size.x-panel_width)*.5,32) if responsive_reader else Vector2(32,100) if scenic_reader else Vector2(44 if dialogue_reader_side=="left" else view_size.x-panel_width-44.0,100) if in_person_reader else Vector2((view_size.x-panel_width)*.5,100)
	var court_bottom:=court_scene_reader and (view_size.x<1000.0 or view_size.x/maxf(1.0,view_size.y)<1.25)
	if court_scene_reader:
		panel_width=maxf(240.0,view_size.x-40.0) if court_bottom else clampf(view_size.x*.345,320.0,505.0)
		modal.position=Vector2(20.0,100.0) if court_bottom else Vector2(24.0,100.0)
		modal.set_meta("reader_layout","court_bottom" if court_bottom else "court_side")
	elif responsive_reader:modal.set_meta("reader_layout","settings" if settings_reader else "title" if title_menu else "notebook")
	elif dialogue_layout:
		modal.set_meta("reader_layout","dialogue")
		if view_size.x<1440:
			panel_width=minf(panel_width,maxf(240.0,view_size.x-48.0))
			modal.position.x=(44.0 if dialogue_reader_side=="left" else view_size.x-panel_width-44.0) if in_person_reader and view_size.x>=1000 else (view_size.x-panel_width)*.5
	# Resize only the same panel's horizontal position. Do not recreate its
	# actions/scroll/focus or trigger a story/save callback.
	var anchor_kind:="left" if scenic_reader else "right" if in_person_reader and dialogue_reader_side=="right" and view_size.x>=1000 else "left" if in_person_reader and view_size.x>=1000 else "center"
	if responsive_reader:anchor_kind="center"
	if court_scene_reader:anchor_kind="left"
	modal.set_meta("horizontal_reader_anchor",anchor_kind)
	modal.custom_minimum_size = Vector2(panel_width,0)
	modal.size = Vector2(panel_width,700)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("e6dfc9") if document else Color("132729") if title_menu else Color("172d30")
	style.border_color = Color("a78d58")
	style.set_border_width_all(1 if title_menu else 2)
	if title_menu or ending_reader: style.border_width_left = 4
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0,0,0,.45)
	style.shadow_size = 12
	style.shadow_offset = Vector2(0,4)
	style.content_margin_left = 20 if court_scene_reader else 28
	style.content_margin_right = 20 if court_scene_reader else 28
	style.content_margin_top = 16 if court_scene_reader else 24
	style.content_margin_bottom = 16 if court_scene_reader else 24
	modal.add_theme_stylebox_override("panel",style)
	canvas.add_child(modal)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",10 if title_menu else 14)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	# Initial fit may reset a default-focused reader to its heading, but
	# never overwrite deliberate physical scroll or focus navigation.
	scroll.set_meta("heading_fit_pending",document or title not in ["SETTINGS","AUDIO SETTINGS","KEYBINDINGS"])
	scroll.accessibility_name = title
	scroll.accessibility_description = "Use Tab to move between actions. Page Up, Page Down, Home and End scroll the reader."
	if in_person_reader:scroll.accessibility_description += " Speaker: "+str(actor.profile(dialogue_actor).name)+". The full conversation text is in this reader."
	var pinned_actions: Container
	var notebook_status: Label
	# ScrollContainer clips its own expanded focus StyleBox to the scroll
	# viewport. A non-interactive padded parent reserves a complete ring,
	# without modifying scroll/input ownership or moving content on focus.
	var reader_container:Control=scroll
	if deliberate_dialogue:
		var frame:=PanelContainer.new()
		frame.name="DialogueReaderFocusFrame"
		frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
		frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
		frame.focus_mode=Control.FOCUS_NONE
		var outline:=StyleBoxFlat.new()
		var focus_color:=Color("243e38") if document else Color("ffe3a0")
		outline.border_color=Color.TRANSPARENT
		outline.set_border_width_all(3)
		outline.set_content_margin_all(5)
		outline.set_corner_radius_all(4)
		outline.draw_center=false
		frame.add_theme_stylebox_override("panel",outline)
		frame.add_child(scroll)
		scroll.focus_entered.connect(func():outline.border_color=focus_color)
		scroll.focus_exited.connect(func():outline.border_color=Color.TRANSPARENT)
		reader_container=frame
	if court_reader or ending_reader or phone_reader or notebook_reader or title_menu or dialogue_layout or settings_reader:
		var layout := VBoxContainer.new()
		layout.name = "SettingsReaderLayout" if settings_reader else "NotebookReaderLayout" if notebook_reader else "TitleReaderLayout" if title_menu else "DialogueReaderLayout" if dialogue_layout else "PhoneTranscriptReaderLayout" if phone_reader else "EndingReaderLayout" if ending_reader else "CourtReaderLayout"
		layout.add_theme_constant_override("separation",10)
		modal.add_child(layout)
		scroll.name = "SettingsReaderScroll" if settings_reader else "NotebookReaderScroll" if notebook_reader else "TitleReaderScroll" if title_menu else "DialogueReaderScroll" if dialogue_layout else "PhoneTranscriptReaderScroll" if phone_reader else "EndingReaderScroll" if ending_reader else "CourtReaderScroll"
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y = 120
		scroll.accessibility_description += " Back stays visible below the settings reader. Escape also goes back." if settings_reader else " Notebook navigation and Close stay visible below the reader." if notebook_reader else " Ordinary Continue, same-save After Hours actions and investigation help stay visible below this title reader." if same_profile_title else " Investigation help stays visible below the title menu." if title_menu else " Primary dialogue actions remain visible; scroll for more." if dialogue_layout else " Transcript actions remain visible below the full message." if phone_reader else " Ending actions remain visible below the reader." if ending_reader else " Court actions remain visible below the reader."
		layout.add_child(reader_container)
		if notebook_reader:
			notebook_status=notebook_label("",15,Color("34453d"))
			notebook_status.name="NotebookReaderStatus"
			var status_paper:=StyleBoxFlat.new()
			status_paper.bg_color=Color("d4cbb1")
			status_paper.set_corner_radius_all(4)
			status_paper.content_margin_left=10;status_paper.content_margin_right=10
			status_paper.content_margin_top=5;status_paper.content_margin_bottom=5
			notebook_status.add_theme_stylebox_override("normal",status_paper)
			notebook_focus_status(notebook_status,"None")
			layout.add_child(notebook_status)
		pinned_actions = HBoxContainer.new() if notebook_reader or settings_reader else VBoxContainer.new()
		pinned_actions.name = "SettingsReaderActions" if settings_reader else "NotebookReaderActions" if notebook_reader else "TitleReaderActions" if title_menu else "DialogueReaderActions" if dialogue_layout else "PhoneTranscriptReaderActions" if phone_reader else "EndingReaderActions" if ending_reader else "CourtReaderActions"
		pinned_actions.add_theme_constant_override("separation",8)
		pinned_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		layout.add_child(pinned_actions)
	else:
		modal.add_child(reader_container)
	scroll.add_child(column)
	if title_menu or notebook_navigation or dialogue_layout or deliberate_dialogue or phone_reader or ending_reader or court_scene_reader or settings_reader:style_reader_scroll(scroll,notebook_navigation or document)
	var heading := Label.new()
	# The full chapter/title remains in the accessible reader and browser
	# transcript; a shorter visual optional heading frees portrait reading space.
	heading.text = title.trim_prefix("THE LAST LEDGER / ") if court_scene_reader else title.trim_prefix("A CASE AFTER HOURS / ").trim_prefix("SOMEONE KNOWS / ") if dialogue_layout and optional_reader else title
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size",int((38 if title_menu else 30)*settings.text_scale))
	heading.add_theme_color_override("font_color",Color("263330") if document else Color("ead4a0") if title_menu or ending_reader else Color("e7e0ca"))
	if title_menu or document or ending_reader:
		var rule := StyleBoxFlat.new()
		rule.bg_color = Color.TRANSPARENT
		rule.border_color = Color("a78d58")
		rule.border_width_bottom = 1
		rule.content_margin_bottom = 9
		heading.add_theme_stylebox_override("normal",rule)
	column.add_child(heading)
	if notebook_sections.is_empty():
		var text := Label.new()
		text.text = body
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_theme_font_size_override("font_size",int((18 if title_menu else 24 if optional_reader else 20)*settings.text_scale))
		text.add_theme_color_override("font_color",Color("263330") if document else Color("ccd4cd") if title_menu else Color("e7e0ca"))
		text.add_theme_constant_override("line_spacing",4 if title_menu or document else 3)
		column.add_child(text)
	else:
		column.add_child(notebook_content(notebook_sections))
	var normal := modal_action_style(Color("203a3c"),Color("637674"))
	var hover := modal_action_style(Color("2f4d4c"),Color("c6ac75"))
	var pressed := modal_action_style(Color("122d2e"),Color("e0c687"))
	var focus := modal_action_style(Color.TRANSPARENT,Color("ffe3a0"),true)
	if title_menu or notebook_navigation or dialogue_layout or deliberate_dialogue:
		focus.set_border_width_all(4)
		hover=normal # Only the actual focused selection has the accent.
	var panel_choices := choices.duplicate()
	if recorded:
		# Append after every original action: preserve ordering, initial focus
		# and decision callbacks. Replay belongs only to this specific modal.
		panel_choices.append(action("Replay recorded dialogue", replay_panel_dialogue.bind(modal)))
	var ordinary_action_count:=panel_choices.size()
	if notebook_reader:panel_choices.append_array(notebook_controls)
	var high_available:=title!="SETTINGS" or supports_high_detail()
	visible_choices=panel_choices.filter(func(c):return high_available or c.label!=GRAPHICS_HIGH).map(func(c): return c.label)
	var dialogue_buttons:Array[Button]=[]
	if deliberate_dialogue and not dialogue_layout:
		var choice_guidance:=notebook_label("Read first: wheel or Page Up / Page Down. Tab or click to choose.",15,Color("263330") if document else Color("d9dfd8"))
		choice_guidance.name="DecisionReaderGuidance"
		column.add_child(choice_guidance)
	if court_scene_reader:
		# Full authored prose stays in the reader and every original action
		# remains pinned. The visible cue makes below-fold text discoverable.
		var court_guidance:=notebook_label("Scroll to read the full text / Page Down or End.",int(16*settings.text_scale),Color("263330") if document else Color("e7e0ca"))
		court_guidance.name="CourtReaderGuidance"
		pinned_actions.add_child(court_guidance)
	if phone_reader:
		var guidance:=notebook_label("Scroll or Page Up / Page Down to read the full message.",16,Color("263330"))
		guidance.name="PhoneTranscriptReaderGuidance"
		pinned_actions.add_child(guidance)
	if dialogue_layout:
		# A failed optional write stays visible even if the player scrolls
		# the transcript. The actual Retry callback is first, never automatic.
		var unsaved:=optional_reader and body.begins_with("SESSION ONLY:")
		var help_text:="Scroll: wheel or Page Up / Page Down. Tab chooses; Enter selects."
		if deliberate_dialogue:help_text="Read first: wheel or Page Up / Page Down. Tab or click to choose."
		var guidance:=notebook_label("SESSION ONLY / NOT SAVED. Retry before reload." if unsaved else help_text,15,Color("fff3db") if unsaved else Color("263330") if document else Color("d9dfd8"))
		guidance.name="DialogueSaveWarning" if unsaved else "DialogueReaderGuidance"
		if unsaved:
			var alert:=StyleBoxFlat.new()
			alert.bg_color=Color("6e332c")
			alert.set_corner_radius_all(4)
			alert.content_margin_left=7;alert.content_margin_right=7
			alert.content_margin_top=4;alert.content_margin_bottom=4
			guidance.add_theme_stylebox_override("normal",alert)
		pinned_actions.add_child(guidance)
	if settings_reader:
		var escape_hint:=notebook_label("Esc also goes back",16,Color("d9dfd8"))
		escape_hint.name="SettingsEscapeHint";escape_hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		escape_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		pinned_actions.add_child(escape_hint)
	for i in panel_choices.size():
		var choice:Dictionary=panel_choices[i]
		var footer_action:=notebook_reader and i>=ordinary_action_count
		var settings_back:bool=settings_reader and choice.label=="Back"
		var title_help:bool=title_menu and choice.label=="How to investigate"
		var title_home_primary:bool=same_profile_title and (i==0 or choice.label.begins_with("Fresh Practice - After Hours") or choice.label.begins_with("Resume saved After Hours") or choice.label.begins_with("Begin fresh After Hours"))
		# Keep the primary actionâ€”and all short optional decision setsâ€”on
		# screen. Secondary old-case questions remain in the readable scroll.
		var pinned_dialogue:bool=dialogue_layout and (i==0 or (optional_reader and panel_choices.size()<=3 and view_size.x>=1000))
		var action_column:Container=pinned_actions if court_reader or ending_reader or phone_reader or footer_action or title_help or title_home_primary or pinned_dialogue or settings_back else column
		var button := Button.new()
		if footer_action or settings_back:button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if settings_back:
			button.name="SettingsBackAction";button.accessibility_description="Return to the previous menu. Escape also goes back."
		button.add_theme_stylebox_override("normal",normal)
		button.add_theme_stylebox_override("hover",hover)
		button.add_theme_stylebox_override("pressed",pressed)
		button.add_theme_stylebox_override("focus",focus)
		button.add_theme_color_override("font_color",Color("f5f0df"))
		if title_menu or notebook_navigation or dialogue_layout or deliberate_dialogue:
			button.add_theme_color_override("font_focus_color",Color("ffe3a0"))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.text = choice.label
		button.custom_minimum_size.y = 40 if title_menu else 45
		button.add_theme_font_size_override("font_size",int((18 if title_menu else 24 if optional_reader else 20)*settings.text_scale))
		button.pressed.connect(func(): choice.call.call(); audio.cue("menu"))
		if is_instance_valid(notebook_status):
			button.focus_entered.connect(notebook_focus_status.bind(notebook_status,button.text))
		if title=="SETTINGS" and choice.label==GRAPHICS_HIGH:
			# An unavailable setting is a real disabled Control, not an action
			# that keyboard or pointer users must attempt to learn why it fails.
			button.name="SettingsHighChoice"
			if not high_available:
				button.text="High graphics unavailable"
				button.disabled=true;button.focus_mode=Control.FOCUS_NONE
				button.mouse_default_cursor_shape=Control.CURSOR_ARROW
				button.add_theme_stylebox_override("disabled",modal_action_style(Color("16292c"),Color("435250")))
				button.add_theme_color_override("font_disabled_color",Color("bac8c0"))
				button.accessibility_name="High graphics unavailable"
			# Keep the reason visible and accessible even without focusing High.
			var high_group:=VBoxContainer.new()
			high_group.name="HighGraphicsChoiceGroup";high_group.add_theme_constant_override("separation",5)
			high_group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			action_column.add_child(high_group);high_group.add_child(button)
			var feedback:=Label.new()
			feedback.name="SettingsHighFeedback";feedback.text=graphics_inline_feedback()
			feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			feedback.add_theme_font_size_override("font_size",roundi(20*settings.text_scale))
			feedback.add_theme_color_override("font_color",Color("ead4a0") if not high_notice.is_empty() or not supports_high_detail() else Color("e7e0ca"))
			feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			feedback.focus_mode=Control.FOCUS_NONE;feedback.mouse_filter=Control.MOUSE_FILTER_IGNORE
			feedback.accessibility_name="High graphics status";feedback.accessibility_description=feedback.text
			button.accessibility_description=feedback.text
			high_group.add_child(feedback)
		else:action_column.add_child(button)
		if title=="SETTINGS" and ((high_available and choice.label==GRAPHICS_HIGH) or (not high_available and choice.label in [GRAPHICS_LOW,"Change keybindings"])):
			var owner_id:=modal.get_instance_id();var button_id:=button.get_instance_id()
			button.focus_entered.connect(func():ensure_settings_focus.call_deferred(owner_id,button_id))
		if dialogue_layout or deliberate_dialogue or same_profile_title:dialogue_buttons.append(button)
	if (dialogue_layout or deliberate_dialogue or same_profile_title) and not dialogue_buttons.is_empty():
		# Visual footer ordering must not change Tab order or duplicate
		# keyboard/mouse focus. Both activate the same actual Button callback.
		for i in dialogue_buttons.size():
			var b:Button=dialogue_buttons[i]
			b.focus_next=b.get_path_to(scroll if deliberate_dialogue and i==dialogue_buttons.size()-1 else dialogue_buttons[(i+1)%dialogue_buttons.size()])
			b.focus_previous=b.get_path_to(scroll if deliberate_dialogue and i==0 else dialogue_buttons[(i+dialogue_buttons.size()-1)%dialogue_buttons.size()])
		if deliberate_dialogue:
			scroll.focus_mode=Control.FOCUS_ALL
			scroll.focus_next=scroll.get_path_to(dialogue_buttons[0])
			scroll.focus_previous=scroll.get_path_to(dialogue_buttons[-1])
			scroll.accessibility_description+=" Read first. Tab to select a response; Enter only activates an explicitly focused action."
			scroll.grab_focus()
		else:dialogue_buttons[0].grab_focus()
	elif (court_reader or ending_reader or phone_reader) and is_instance_valid(pinned_actions):
		for child in pinned_actions.get_children():
			if child is Button:child.grab_focus();break
	elif column.get_child_count()>2: column.get_child(2).grab_focus()
	elif settings_reader and is_instance_valid(pinned_actions):
		for child in pinned_actions.get_children():
			if child is Button:child.grab_focus();break
	elif notebook_reader and is_instance_valid(pinned_actions) and pinned_actions.get_child_count()>0:pinned_actions.get_child(0).grab_focus()
	sync_browser(title)
	modal.set_meta("reader_fit_ids",[column.get_instance_id(),pinned_actions.get_instance_id() if is_instance_valid(pinned_actions) else 0])
	modal.set_meta("reader_viewport_height",get_viewport().get_visible_rect().size.y)
	fit_panel.call_deferred(modal.get_instance_id(),column.get_instance_id(),document or title not in ["SETTINGS","AUDIO SETTINGS","KEYBINDINGS"],pinned_actions.get_instance_id() if is_instance_valid(pinned_actions) else 0)
	if not document:
		audio.speak_panel(body)
		# Reserve the documented skip key for this recorded conversation,
		# even after a clip completes or the player has already skipped it.
		modal_speech_skip_reserved = recorded
	refresh_voice_subtitle()
func replay_panel_dialogue(owner: PanelContainer) -> void:
	# No redraw, decision callback, save or state mutation; keep the current
	# focus and reuse the original authored queue, captions and speaker.
	if not is_instance_valid(owner) or owner!=modal or not modal_speech_skip_reserved:return
	audio.speak_panel(visible_body)
	refresh_voice_subtitle()

func modal_reader_scroll(owner: PanelContainer) -> ScrollContainer:
	# Ordinary panels keep their ScrollContainer directly; courtroom, phone and
	# notebook readers use dedicated wrappers for pinned navigation.
	if not is_instance_valid(owner) or owner.get_child_count()==0:return null
	var first := owner.get_child(0)
	if first is ScrollContainer:return first as ScrollContainer
	var frame:=first if first.name=="DialogueReaderFocusFrame" else first.get_node_or_null("DialogueReaderFocusFrame")
	if is_instance_valid(frame) and frame.get_child_count()>0 and frame.get_child(0) is ScrollContainer:return frame.get_child(0) as ScrollContainer
	for name in ["CourtReaderScroll","EndingReaderScroll","PhoneTranscriptReaderScroll","NotebookReaderScroll","TitleReaderScroll","DialogueReaderScroll","SettingsReaderScroll"]:
		var reader:=first.get_node_or_null(name) as ScrollContainer
		if is_instance_valid(reader):return reader
	return null

func fit_panel(target_id: int, column_id: int, begin_at_heading := false, pinned_actions_id: int = 0) -> void:
	# A rapid menu replacement may free the nodes before this deferred call
	# even starts. Pass stable integer IDs instead of typed stale Objects.
	await get_tree().process_frame
	if not is_instance_id_valid(target_id) or not is_instance_id_valid(column_id):return
	var target:=instance_from_id(target_id) as PanelContainer
	var column:=instance_from_id(column_id) as VBoxContainer
	if not is_instance_valid(target) or target!=modal or not is_instance_valid(column) or not target.is_ancestor_of(column):return
	var pinned_actions: Container=instance_from_id(pinned_actions_id) as Container if is_instance_id_valid(pinned_actions_id) else null
	if is_instance_valid(pinned_actions) and not target.is_ancestor_of(pinned_actions):pinned_actions=null
	var desired_height := column.get_combined_minimum_size().y+52
	var layout_kind:String=target.get_meta("reader_layout","")
	if is_instance_valid(pinned_actions):
		if not layout_kind.is_empty() or target.get_child(0).name=="NotebookReaderLayout":
			# Include the actual wrapped status row and footer, not a fixed
			# assumed height; the scroller owns the remaining vertical space.
			var layout:=target.get_child(0) as VBoxContainer
			var scroller:=modal_reader_scroll(target)
			desired_height+=layout.get_combined_minimum_size().y-scroller.get_combined_minimum_size().y
		else:desired_height+=pinned_actions.get_combined_minimum_size().y+10
	var height_limit:=700.0
	var canvas_height:=get_viewport().get_visible_rect().size.y
	if not layout_kind.is_empty():
		canvas_height=get_viewport().get_visible_rect().size.y
		height_limit=maxf(180.0,canvas_height-64.0)
	if layout_kind=="court_bottom":
		# Use the real viewport rather than the legacy 900px center: leave
		# a visible upper court composition while fitting scroll + actions.
		height_limit=minf(canvas_height-32.0,maxf(target.get_combined_minimum_size().y,canvas_height*.50))
	target.size.y=clampf(desired_height,180.0,height_limit)
	target.position.y=canvas_height-target.size.y-16.0 if layout_kind=="court_bottom" else (canvas_height-target.size.y)*.5
	if begin_at_heading:
		# Untouched readers start at the text, never the actions below it.
		# Explicit input before layout fit owns the reading position instead.
		var scroll:=modal_reader_scroll(target)
		if is_instance_valid(scroll):
			var intent:String=scroll.get_meta("heading_fit_intent","")
			if intent.is_empty():scroll.scroll_vertical=0
			elif intent=="focus":
				var focused:=get_viewport().gui_get_focus_owner()
				if is_instance_valid(focused) and scroll.is_ancestor_of(focused):
					finish_opening_focus.call_deferred(target_id,focused.get_instance_id())
					return
			scroll.set_meta("heading_fit_pending",false)
func note_opening_reader_intent(intent:String)->void:
	var scroll:=modal_reader_scroll(modal)
	if is_instance_valid(scroll) and scroll.get_meta("heading_fit_pending",false):scroll.set_meta("heading_fit_intent",intent)
func finish_opening_focus(target_id:int,focus_id:int)->void:
	# Reflow shrinks the reader after Tab's built-in follow-focus scroll.
	# Resolve against final geometry only, and only if newer input has not
	# taken over or opened a different modal. No timer or repeated snapping.
	await get_tree().process_frame
	if not is_instance_id_valid(target_id):return
	var target:=instance_from_id(target_id) as PanelContainer
	if not is_instance_valid(target) or target!=modal:return
	var scroll:=modal_reader_scroll(target)
	if not is_instance_valid(scroll):return
	if scroll.get_meta("heading_fit_intent","")=="focus" and is_instance_id_valid(focus_id):
		var focused:=instance_from_id(focus_id) as Control
		if is_instance_valid(focused) and focused==get_viewport().gui_get_focus_owner() and scroll.is_ancestor_of(focused) and not scroll.get_global_rect().encloses(focused.get_global_rect()):scroll.ensure_control_visible(focused)
	scroll.set_meta("heading_fit_pending",false)
func scroll_modal_reader(event: InputEventKey) -> bool:
	if not is_instance_valid(modal) or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	# Preserve built-in slider navigation in the audio settings.
	if get_viewport().gui_get_focus_owner() is Range: return false
	var scroll:=modal_reader_scroll(modal)
	if not is_instance_valid(scroll):return false
	var bar := scroll.get_v_scroll_bar()
	var bottom := maxf(0.0,bar.max_value-bar.page)
	if bottom <= 0.0: return false
	var target := float(scroll.scroll_vertical)
	match event.physical_keycode:
		KEY_PAGEUP: target -= bar.page*.85
		KEY_PAGEDOWN: target += bar.page*.85
		KEY_HOME: target = 0.0
		KEY_END: target = bottom
		_: return false
	note_opening_reader_intent("scroll")
	scroll.scroll_vertical = roundi(clampf(target,0.0,bottom))
	return true
func close_panel(resume_game: bool = true) -> void:
	if is_instance_valid(after_hours_flow):after_hours_flow.discard_practice()
	clear_dialogue_presentation()
	set_panel_listener()
	calibration_context=false
	# Fixed-camera chapters and title-only review cannot resume legacy
	# movement by closing a modal. Resume the authored checkpoint or title.
	if resume_game and finale_flow.courtroom_review>0:finale_flow.end_courtroom_review();return
	if resume_game and finale_review_from_title:show_main_menu();return
	if resume_game and is_instance_valid(finale_stage):finale_flow.resume();return
	modal_speech_skip_reserved = false
	audio.cancel_voice()
	audio.cue("close")
	if is_instance_valid(harry):harry.dismiss()
	if is_instance_valid(routines):routines.speaker=""
	if is_instance_valid(modal):
		canvas.remove_child(modal)
		modal.queue_free()
	modal = null
	if is_instance_valid(modal_scrim):
		canvas.remove_child(modal_scrim)
		modal_scrim.queue_free()
	modal_scrim = null
	pending_binding = ""
	visible_choices=[]
	visible_body=""
	sync_browser("")
	if playing and resume_game:
		player.active = true
		# WebKit must be allowed to resume without automatic pointer capture.
		# A real click in the gameplay canvas remains the explicit retry.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if webkit_compatibility_mode else Input.MOUSE_MODE_CAPTURED
func chapter_three_completed() -> bool:
	# A valid story record alone does not prove all other records loaded.
	return checkpoint_read_failures.is_empty() and story.available(state,wetland) and story.ended

func campaign_completed() -> bool:
	return chapter_three_completed() and finale.beat==5 and finale.ending==finale.route and not finale.ending.is_empty()

func finale_ending_title() -> String:
	return "ON THE RECORD" if finale.ending=="official" else "A PRIVATE RECKONING"

# The neutral title backdrop may still retain Metro before Continue mounts
# the saved area. A valid durable checkpoint, not the temporary camera or a
# selector query, determines the location/phase named on that title.
func saved_finale_heading() -> String:
	if finale.route=="official":
		if finale.beat==2:return "THE LAST LEDGER / COURTROOM TESTIMONY"
		if finale.beat==3:return "THE LAST LEDGER / COURTROOM OUTCOME"
	elif finale.route=="dark":
		if finale.beat==3:return "THE LAST LEDGER / HARBOR - ABOARD THE BOAT" if finale.harbor_boarded else "THE LAST LEDGER / HARBOR ARRIVAL"
		if finale.beat==4:return "THE LAST LEDGER / HARBOR AFTERMATH"
	elif finale.started and wetland.location=="apartment":return "DEXTER'S APARTMENT / THE LAST LEDGER"
	return ""

func campaign_title_body() -> String:
	var opening := "THE MISSING SAMPLE / MIAMI METRO\n\nA case on your desk. A missing blood sample. Someone needs the facts."
	if not checkpoint_read_failures.is_empty():
		opening = "INVESTIGATION CHECKPOINT UNAVAILABLE\n\nYour existing records must be loaded before progress can be displayed."
	elif campaign_completed():
		opening = "INVESTIGATION COMPLETE\n\nThe Missing Sample: filed\nMile Nine: filed\nThe Second Signature: "+story_flow.ending_title()+"\nThe Last Ledger: "+finale_ending_title()
		if not reset_save_failures.is_empty():opening+="\nSAVE NOT CONFIRMED - current session only."
		opening+="\n\nRevisit the completed investigation or review either ending. Starting fresh requires confirmation."
	elif chapter_three_completed():
		var heading:=saved_finale_heading()
		opening = (heading+"\n\n" if not heading.is_empty() else "")+"CHAPTER THREE COMPLETE\n\nThe Missing Sample: filed\nMile Nine: filed\nThe Second Signature: "+story_flow.ending_title()+"\nThe Last Ledger: "+("in progress" if finale.started else "available")
		if not reset_save_failures.is_empty():opening+="\nSAVE NOT CONFIRMED - current session only."
		opening+="\n\nContinue to the separate final chapter or revisit your earlier records."
	elif story.available(state,wetland):
		var heading:="DEXTER'S APARTMENT / THE SECOND SIGNATURE" if wetland.location=="apartment" else "THE SECOND SIGNATURE / FOLLOW-UP"
		opening = heading+"\n\nThe Missing Sample and Mile Nine are filed. The current investigation remains open."
	elif state.stage==5:
		opening = "MILE NINE / FIELD FOLLOW-UP\n\nThe Missing Sample is filed. The field follow-up remains open."
	if checkpoint_read_failures.is_empty() and state.stage>0 and not campaign_completed():
		opening+="\n\nAfter reloading, Continue keeps your recorded progress and returns to a safe entry point; exact standing position is not saved."
	return opening+"\n\n"+keyboard_controls_hint()+". Click the game for mouse look; clicking does not walk. Tab / Enter navigate menus.\n[%s] Inspect / [%s] Notebook / Esc Pause.\nHeadphones recommended. Space skips speech. Adjust the mix in Settings." % [settings.key_label("interact"),settings.key_label("notebook")]

func review_second_signature_ending() -> void:
	if not chapter_three_completed():show_main_menu();return
	playing=false
	story_flow.show_completed_ending(true)

func review_completed_ending() -> void:
	if not campaign_completed():show_main_menu();return
	playing=false
	finale_mode=false
	finale_review_from_title=true
	finale_flow.completion()

func start_finale() -> void:
	if not chapter_three_completed() or campaign_completed() or transitioning:show_main_menu();return
	finale_flow.courtroom_review=0
	leave_finale_scene()
	finale_mode=true
	finale_review_from_title=false
	playing=true
	# Resume the old world only for the evidence-gathering stage; cinematic
	# checkpoints own their own camera and never write wetland.location.
	if finale.route.is_empty():
		var destination: String=wetland.location
		if destination=="swamp" and not wetland.lead_ready(state):destination="metro"
		if location!=destination:await change_location(destination)
	finale_flow.open_reference()

func finale_scene_for_checkpoint() -> String:
	if not chapter_three_completed():return ""
	# A completed official ending may inspect the courtroom again without
	# changing the persisted beat, route, location or earlier records.
	if finale_flow.courtroom_review>0:
		if finale_flow.courtroom_review not in [1,2] or not (finale_mode or finale_review_from_title) or not campaign_completed() or finale.route!="official":return ""
		return "courtroom" if finale_flow.courtroom_review==1 else "courtroom_outcome"
	if not finale_mode:return ""
	if finale.route=="official":
		if finale.beat==2:return "courtroom"
		if finale.beat==3:return "courtroom_outcome"
		if finale.beat in [4,5]:return "courtroom_closing"
	elif finale.route=="dark":
		if finale.beat==1:return "dark_room"
		if finale.beat==3:return "boat" if finale.harbor_boarded else "harbor"
		# Retain or reconstruct the same quiet boat tableau through the live
		# aftermath/completion. Title-only review still has no scenic mount.
		if finale.beat in [4,5] and finale.harbor_boarded:return "boat"
	return ""

func enter_finale_scene(kind: String) -> void:
	if kind.is_empty() or kind!=finale_scene_for_checkpoint():return
	# Scenic stages are intentionally separate from the four legacy
	# locations. Keep a single scene and retain the old world/player state.
	var same_harbor := kind in ["harbor","boat"] and finale_scene_kind in ["harbor","boat"]
	var same_courtroom := kind in ["courtroom","courtroom_outcome","courtroom_closing"] and finale_scene_kind in ["courtroom","courtroom_outcome","courtroom_closing"]
	if not is_instance_valid(finale_stage):
		finale_saved_controls={"player_physics":player.is_physics_processing(),"player_visible":player.visible,"office_visible":office.visible,"office_process":office.process_mode}
		player.active=false
		player.set_physics_process(false)
		player.hide()
		office.hide()
		office.process_mode=Node.PROCESS_MODE_DISABLED
		if is_instance_valid(observer):observer.enabled=false
		if is_instance_valid(routines):routines.enabled=false
	elif finale_scene_kind!=kind and not (same_harbor or same_courtroom):
		remove_child(finale_stage)
		finale_stage.queue_free()
		finale_stage=null
	if not is_instance_valid(finale_stage):
		match kind:
			"dark_room":finale_stage=preload("res://scripts/finale_scene.gd").new()
			"courtroom","courtroom_outcome","courtroom_closing":finale_stage=preload("res://scripts/courtroom_scene.gd").new()
			_:finale_stage=preload("res://scripts/harbor_epilogue_scene.gd").new()
		finale_stage.name="LastLedgerStage"
		# Scene cameras aim at their local-origin subject during _ready. Move
		# the entire built tableau together, after those camera poses exist.
		add_child(finale_stage)
		apply_stage_graphics(finale_stage)
		finale_stage.position=Vector3(0,0,200)
		if kind in ["harbor","boat"]:finale_stage.anchor_window_reflections()
	finale_scene_kind=kind
	if kind in ["courtroom","courtroom_outcome","courtroom_closing"]:finale_stage.set_courtroom_pose(kind)
	# Re-entering the already committed scenic beat (including an early
	# reflection choice or Resume) settles any presentation in progress.
	if kind in ["harbor","boat"] and finale_stage.board_motion_active:finale_stage.cancel_boarding_shot()
	player.active=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var camera_name: String={"dark_room":"FinaleCamera","harbor":"HarborCamera","boat":"BoatCamera","courtroom":"CourtroomCamera","courtroom_outcome":"WitnessCamera","courtroom_closing":"CourtClosingCamera"}[kind]
	finale_stage.get_node(camera_name).make_current()
	refresh_high_scene()

func clear_harbor_transition() -> void:
	if is_instance_valid(finale_stage) and finale_scene_kind in ["harbor","boat"]:finale_stage.cancel_boarding_shot()
	if not is_instance_valid(canvas):return
	var old:=canvas.get_node_or_null("HarborSceneFade")
	if is_instance_valid(old):
		canvas.remove_child(old)
		old.queue_free()

# A neutral scenic presentation only, after the existing committed choice.
# Boarding uses actual visible camera movement with immediate interaction;
# the arrival and aftermath retain their brief behind-reader fades.
func present_harbor_transition(kind: String) -> void:
	if not is_instance_valid(finale_stage) or finale_scene_kind not in ["harbor","boat"]:return
	if kind not in ["arrival_fade","arrival_exterior","board","aftermath"]:return
	clear_harbor_transition()
	if kind=="board":
		finale_stage.begin_boarding_shot()
		return
	var veil:=ColorRect.new()
	veil.name="HarborSceneFade"
	veil.z_index=0
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.focus_mode=Control.FOCUS_NONE
	var opacity:=.88 if kind=="arrival_fade" else .72 if kind=="arrival_exterior" else .42
	veil.color=Color(.025,.05,.065,opacity)
	canvas.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var transition:=veil.create_tween()
	transition.tween_property(veil,"color:a",0.0,.82 if kind=="arrival_fade" else .65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	transition.tween_callback(veil.queue_free)

func leave_finale_scene() -> void:
	clear_harbor_transition()
	if not is_instance_valid(finale_stage):return
	remove_child(finale_stage)
	finale_stage.queue_free()
	finale_stage=null
	finale_scene_kind=""
	if is_instance_valid(office):
		office.visible=finale_saved_controls.get("office_visible",true)
		office.process_mode=finale_saved_controls.get("office_process",Node.PROCESS_MODE_INHERIT)
	if is_instance_valid(player):
		player.visible=finale_saved_controls.get("player_visible",true)
		player.set_physics_process(finale_saved_controls.get("player_physics",true))
		player.active=false
		player.camera.make_current()
	finale_saved_controls.clear()
	refresh_high_scene()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

# The dedicated same-origin review shell supplies this request only on an
# explicitly selected checkpoint. Ordinary game URLs and review Resume do not.
# Even a forged query cannot unlock, complete or write a case record.
# This read-only distinction is for narrative provenance, not a save gate.
func is_private_review_session() -> bool:
	# The public browser release never accepts review checkpoint context.
	return false

func private_review_entry() -> String:
	# No public URL or containing page can activate test-only entry routes.
	return ""

func configure_private_review_entry(id:String) -> void:
	if OS.has_feature("web"):return
	# Native automated tests alone exercise this isolated context.
	# Unlike the selected scene fixtures this marker does not move the
	# player on ordinary Continue, and stays available on the same Home.
	review_after_hours_home=id=="after-hours-home"
	review_entry_pending="" if review_after_hours_home else id

func review_entry_matches(id: String) -> bool:
	if location!="metro" or wetland.location!="metro" or state.stage!=5 or not wetland.completed or not checkpoint_read_failures.is_empty():return false
	# Calibration is earned separately from the two Debra stories. This
	# marker only names the review; it never unlocks the archive or grants data.
	if id=="calibration-review":return true
	if knows.unreadable or after_hours.unreadable:return false
	match id:
		"someone-knows":return not knows.finished and knows.stance.is_empty() and knows.plan.is_empty() and not after_hours.started()
		"after-hours-home":return knows.finished
		"after-hours-fresh":return knows.finished and not after_hours.started()
		"after-hours-open":return knows.finished and knows.stance=="open" and knows.plan=="chair" and after_hours.interruption()
		"after-hours-boundary":return knows.finished and knows.stance=="boundary" and knows.plan=="call" and after_hours.interruption()
	return false

func review_entry_label(id: String) -> String:
	match id:
		"someone-knows":return "Someone Knows / first conversation"
		"calibration-review":return "Calibration Review / archive records"
		"after-hours-home":return "A Case After Hours / Same-profile review"
		"after-hours-fresh":return "A Case After Hours / Fresh reconstruction"
		"after-hours-open":return "A Case After Hours / Friday lunch"
		"after-hours-boundary":return "A Case After Hours / After-shift call"
	return ""

func review_after_hours_branch() -> String:
	if location!="metro" or not knows.finished:return ""
	if review_entry_active=="after-hours-open" and knows.plan=="chair":return "Friday lunch"
	if review_entry_active=="after-hours-boundary" and knows.plan=="call":return "After-shift call"
	return ""

# Search a small set of ordinary standing points around the actual colleague.
# Only take a clearance-tested point where the existing physical interact ray
# already selects Debra. This does not move the NPC, create a new interaction,
# open dialogue or grant evidence. If none works, keep the normal lab spawn.
func place_review_player() -> bool:
	if not is_instance_valid(routines) or not is_instance_valid(player) or player.third_person or player.crouched:return false
	var target: Node3D=routines.actor_for("debra")
	if not is_instance_valid(target):return false
	var prior_transform: Transform3D=player.global_transform
	var prior_pivot: Transform3D=player.pivot.transform
	var prior_camera: Transform3D=player.camera.transform
	var prior_yaw: float=player.yaw
	var prior_pitch: float=player.pitch
	var prior_velocity: Vector3=player.velocity
	var space=player.get_world_3d().direct_space_state
	var shape:=PhysicsShapeQueryParameters3D.new()
	shape.shape=player.body_shape.shape
	shape.collision_mask=player.collision_mask
	shape.exclude=[player.get_rid()]
	for offset in [Vector3(-2.0,0,.5),Vector3(-1.55,0,-1.45),Vector3(0,0,-2.1),Vector3(2.0,0,-.45),Vector3(-1.45,0,1.5),Vector3(0,0,2.1)]:
		var point: Vector3=target.global_position+offset+Vector3(0,.10,0)
		shape.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.85)
		if not space.intersect_shape(shape,1).is_empty():continue
		# Confirm a supporting walkable floor under the proposed spawn.
		var floor_ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.2,point-Vector3.UP*.5,1)
		var floor_hit: Dictionary=space.intersect_ray(floor_ray)
		if floor_hit.is_empty() or floor_hit.normal.y<.9:continue
		var direction: Vector3=target.global_position+Vector3.UP*1.25-(point+Vector3.UP*1.62)
		player.global_position=point
		player.yaw=atan2(-direction.x,-direction.z)
		player.pitch=atan2(direction.y,Vector2(direction.x,direction.z).length())
		player.rotation.y=player.yaw
		player.pivot.position=Vector3.UP*1.62
		player.pivot.rotation=Vector3(player.pitch,0,0)
		player.camera.position=Vector3.ZERO
		player.camera.rotation=Vector3.ZERO
		player.camera.force_update_transform()
		if player.focus_hit().get("id","")=="debra":
			player.velocity=Vector3.ZERO
			return true
	player.global_transform=prior_transform
	player.pivot.transform=prior_pivot
	player.camera.transform=prior_camera
	player.yaw=prior_yaw;player.pitch=prior_pitch;player.velocity=prior_velocity
	player.camera.force_update_transform()
	return false

func review_hud() -> String:
	if review_entry_active.is_empty() or not playing or location!="metro" or finale_mode:return ""
	if review_entry_active=="calibration-review":
		if not review_entry_matches(review_entry_active):return ""
		var instruction: String="Use the laboratory computer at Dexter's west lab desk. Open Case records / Optional calibration archive review."
		if not calibration_read_warning.is_empty():instruction="Retry loading the optional record at the laboratory computer (Case records)."
		elif not calibration_save_warning.is_empty():instruction="Retry saving the optional record at the laboratory computer (Case records)."
		elif calibration.filed:instruction="Calibration Review filed. Revisit through the laboratory computer if desired."
		return "PRIVATE REVIEW / CALIBRATION REVIEW\n"+instruction+"\nMain case: available in the notebook."+hud_control_suffix("[%s] Notebook / Esc Pause / [%s] Interact" % [settings.key_label("notebook"),settings.key_label("interact")])
	if review_entry_active=="someone-knows" and knows.finished:return ""
	if review_entry_active!="someone-knows" and after_hours.result=="complete":return ""
	var label:=review_entry_label(review_entry_active)
	if label.is_empty():return ""
	var instruction: String=optional_metro_objective()
	if instruction.is_empty():return ""
	return "PRIVATE REVIEW / "+label.to_upper()+"\n"+instruction+"\nMain case: available in the notebook."+hud_control_suffix("[%s] Notebook / Esc Pause / [%s] Interact" % [settings.key_label("notebook"),settings.key_label("interact")])

func after_hours_home_available() -> bool:
	return review_after_hours_home and review_entry_matches("after-hours-home")

func start_after_hours_home(practice:bool) -> void:
	# A deliberate optional shortcut only with the actual saved prerequisites.
	# This never resets a case, writes a record, or begins an exercise.
	if not after_hours_home_available() or (practice and not after_hours.started()):show_main_menu();return
	start_case()
	if not playing or location!="metro" or transitioning:return
	if not place_review_player():
		notify("After Hours is available with Debra in the east bullpen. Speak to her for reconstruction or temporary practice.")
		return
	review_entry_active="after-hours-home"
	if practice:after_hours_flow.practice_start()
	else:after_hours_flow.open()

func show_main_menu() -> void:
	calibration_context=false
	playing = false
	finale_mode=false
	finale_review_from_title=false
	finale_flow.courtroom_review=0
	leave_finale_scene()
	refresh_high_scene()
	var choices=[action("Settings and controls",show_settings),action("About this preview",show_about),action("Inspect the Miami Metro cast",show_cast_lineup),action("Start a fresh investigation",confirm_restart)]
	if checkpoint_read_failures.is_empty():
		if campaign_completed():
			choices.push_front(action("Review Second Signature ending",review_second_signature_ending))
			choices.push_front(action("Review ending",review_completed_ending))
			choices.push_front(action("Revisit completed investigation",start_case))
		elif chapter_three_completed():
			choices.push_front(action("Review Second Signature ending",review_second_signature_ending))
			choices.push_front(action("Revisit prior investigation",start_case))
			choices.push_front(action("Continue The Last Ledger" if finale.started else "Begin The Last Ledger",start_finale))
		else:choices.push_front(action("Continue case" if state.stage > 0 else "Begin case",start_case))
		choices.append(action("Archive stealth exercise",exercise_brief))
		if not reset_save_failures.is_empty():choices.append(action("Retry saving current investigation",retry_case_snapshot))
	else:
		choices.push_front(action("Retry loading investigation",retry_loading_checkpoint))
	choices.append(action("How to investigate",show_investigation_guide))
	var review_banner := "PRIVATE REVIEW CHECKPOINT / "+review_entry_label(review_entry_pending)+"\n\n" if review_entry_matches(review_entry_pending) else ""
	if after_hours_home_available():
		review_banner="PRIVATE REVIEW / AFTER HOURS (SAME SAVE)\n"
		if after_hours.started():
			var used:int=after_hours.moves.size()
			review_banner+="Saved attempt: %d/7 moves used; %d left. Fresh Practice starts at zero without changing that saved attempt.\n\n" % [used,after_hours.remaining()]
			choices.insert(1,action("Fresh Practice - After Hours (not saved)",start_after_hours_home.bind(true)))
			choices.insert(2,action("Resume saved After Hours (%d used, %d left)" % [used,after_hours.remaining()],start_after_hours_home.bind(false)))
		else:
			review_banner+="Earned relationship; no existing reconstruction moves. Begin the fresh briefing in this save.\n\n"
			choices.insert(1,action("Begin fresh After Hours (0/7 used)",start_after_hours_home.bind(false)))
	show_panel("HOMICIDAL TENDENCIES", review_banner+campaign_title_body()+checkpoint_read_notice()+reset_storage_notice(),choices)
func show_cast_lineup() -> void:
	close_panel(false)
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	canvas.visible = false
	cast_review = load("res://scripts/cast_lineup.gd").new()
	cast_review.text_scale=settings.text_scale
	cast_review.position = Vector3(0,0,40)
	cast_review.view_changed.connect(sync_browser)
	cast_review.closed.connect(close_cast_lineup)
	add_child(cast_review)
	apply_stage_graphics(cast_review)
	sync_browser("CAST LINEUP / ALL")
func close_cast_lineup() -> void:
	cast_review.queue_free()
	cast_review = null
	player.camera.make_current()
	canvas.visible = true
	show_main_menu()
func start_case() -> void:
	if not checkpoint_read_failures.is_empty():show_main_menu();return
	finale_mode=false
	finale_review_from_title=false
	finale_flow.courtroom_review=0
	leave_finale_scene()
	playing = true
	if wetland.location=="swamp" and wetland.lead_ready(state) and location!="swamp":change_location("swamp")
	if location=="archive":change_location("metro")
	if wetland.location=="apartment" and location!="apartment":change_location("apartment")
	var review_id:=review_entry_pending
	review_entry_pending=""
	var review_placed:=false
	if review_entry_matches(review_id):
		review_entry_active=review_id
		# Calibration uses the ordinary lab spawn and physical computer. Only
		# Debra reviews need the existing safe proximity placement.
		review_placed=true if review_id=="calibration-review" else place_review_player()
	close_panel()
	if not review_id.is_empty() and review_id==review_entry_active:
		# The short review HUD and ordinary real interact prompt are sufficient.
		if not review_placed:notify("Review checkpoint: Debra is in the east bullpen.")
		return
	if state.hook_inferred and state.hook_choice.is_empty() and not wetland.completed:
		chapter_one_hook();return
	show_first_case_tip()

# The title, optional HUD legend and complete controls guide already teach
# movement. Repeating that tutorial in a second toast at every Continue hides
# scenery and replays stale help. Keep just the initial actionable clue.
func show_first_case_tip() -> void:
	if first_case_tip_shown or state.stage!=0 or location!="metro":return
	first_case_tip_shown=true
	notify("Start with the file on the desk. [%s] Inspect / [%s] Notebook." % [settings.key_label("interact"),settings.key_label("notebook")],true)
func show_about() -> void:
	show_panel("ABOUT THE PREVIEW","Original fan-game investigation. Reused source art has license records in the repository. Ten stylized characters share a CC0 human asset family. Dialogue uses original scripts and stock Kokoro voices. Space skips speech. Facial likenesses remain approximate, and Metro is not an exact set reconstruction.\n\n%s" % controls_summary(),[action("Back",show_main_menu),action("Asset credits and licenses",show_asset_credits)])
func controls_summary() -> String:
	return "%s/%s/%s/%s move / mouse or %s look / %s inspect / %s crouch / %s,%s peek / %s camera / %s notebook / %s hints / Esc pause\nIn readers: Page Up / Page Down / Home / End scroll." % [settings.key_label("forward"),settings.key_label("left"),settings.key_label("back"),settings.key_label("right"),keyboard_look_keys(),settings.key_label("interact"),settings.key_label("crouch"),settings.key_label("peek_left"),settings.key_label("peek_right"),settings.key_label("camera"),settings.key_label("notebook"),settings.key_label("hint")]
func investigation_guide_text() -> String:
	var movement := "/".join([settings.key_label("forward"),settings.key_label("left"),settings.key_label("back"),settings.key_label("right")])
	var hint_control := "[%s] Ask Dad for optional guidance." % settings.key_label("hint") if settings.hints_enabled else "Harry's optional guidance is off; enable it in Settings if you want it."
	var sections := [
		"GET YOUR BEARINGS\n%s move. Clicking does not walk; click the game for mouse look, or use %s. [%s] changes camera." % [movement,keyboard_look_keys(),settings.key_label("camera")],
		"BUILD YOUR RECORD\nAim at a desk, item or colleague until the interaction prompt appears. [%s] inspects or talks. Read each page and use the final record action to keep the evidence. In conversation, choose a relevant question or statement when offered." % settings.key_label("interact"),
		"COMPARE BEFORE DECIDING\n[%s] opens the notebook. It separates records from interpretations. Compare the collected sources, propose a finding, and follow the case objective to file it. An unsupported claim is not the end: examine the missing sources and use the correction options when available." % settings.key_label("notebook"),
		"WHEN YOU NEED DIRECTION\nFollow the current objective at the top of the screen. Pause's Location directory describes visible landmarks. "+hint_control+" Use marked exits and travel briefings to move between locations when the investigation permits.",
		"FIELD AND READER CONTROLS\n[%s] crouch / [%s], [%s] peek. Esc pauses or returns to the previous menu; Tab moves between actions and Enter selects. Page Up / Page Down / Home / End scroll readers. Space skips speech. The Replay recorded dialogue action repeats recorded lines without advancing a choice." % [settings.key_label("crouch"),settings.key_label("peek_left"),settings.key_label("peek_right")],
		"KEEP YOUR PROGRESS\nSettings and investigation records stay on this browser or device. Read any storage warnings. Continue the existing case from the title; starting fresh replaces its records only after confirmation."
	]
	return "\n\n".join(sections)
func show_investigation_guide() -> void:
	# An optional, silent reader; it never advances the investigation.
	show_panel("HOW TO INVESTIGATE",investigation_guide_text(),[action("Back to pause" if playing else "Back to title",show_pause if playing else show_main_menu)],true)

func movement_hint() -> String:
	var actions := ["forward","left","back","right"]
	var keys: PackedStringArray = []
	var defaults := true
	for action in actions:
		keys.append(settings.key_label(action))
		if settings.bindings[action] != settings.DEFAULTS[action]:defaults=false
	return "WASD: move" if defaults else "Move: "+"/".join(keys)+" keys"

func keyboard_controls_hint() -> String:
	return movement_hint()+" / "+keyboard_look_hint()

# Compact keeps the current mission and live keyed interaction prompt.
# The reversible full control legend remains available in Pause/Settings.
func movement_help_suffix(separator: String = "\n") -> String:
	if not settings.hud_movement_help:return ""
	return separator+keyboard_controls_hint()+(" / click game for mouse" if webkit_compatibility_mode else "")

func hud_control_suffix(controls: String) -> String:
	if not settings.hud_movement_help:return ""
	return "\n"+controls+movement_help_suffix()

func keyboard_look_keys() -> String:
	return "/".join([settings.key_label("look_left"),settings.key_label("look_right"),settings.key_label("look_up"),settings.key_label("look_down")])
# Keep the default hint in plain words. If any physical key is remapped,
# advertise the actual saved bindings instead of implying arrows still work.
func keyboard_look_hint() -> String:
	for action in settings.LOOK_ACTIONS:
		if settings.bindings[action] != settings.DEFAULTS[action]:
			return "Look around: "+keyboard_look_keys()+" keys"
	return "Arrow keys: look around"

func show_asset_credits() -> void:
	show_panel("ASSET CREDITS", "Office Phone by dook - CC BY 3.0\nhttps://poly.pizza/m/YxfMuchpUF\n\nKeyboard by Alex Safayan - CC BY 3.0\nhttps://poly.pizza/m/fOy2zvPJAj-\nLicense: https://creativecommons.org/licenses/by/3.0/\nPlacement, scale and orientation changed; source model files unchanged.\n\nCC0 props: Monitor and Computer Mouse by CreativeTrio; Office Chair by Quaternius. Poly Haven: Industrial Microscope by Lukas Walzer; Vintage Microscope by Luis Jose Fernandez Rodriguez; Metal Stool 01 by Ulan Cabanilla.\n\nCast: MakeHuman/MPFB core human assets (CC0), selected converted data via HumanForge. Original character shapes, styling and animation; no actor scans.\n\nSound effects by Kenney (CC0). Original music and room sounds. Stock Kokoro voices with original dialogue. Source and license records in the repository.",[action("Back",show_about),action("Open full source and license record",OS.shell_open.bind("https://github.com/Giovanni-67/homicidal-tendencies-godot/blob/main/assets/CREDITS.md"))])
func show_settings(focus_label: String="") -> void:
	# Restore focus after the new layout has its final size. Keeping only the
	# old button's text before layout can leave focus above the viewport.
	var previous_focus:=focus_label
	if previous_focus.is_empty() and active_dialog=="SETTINGS":
		var current:=get_viewport().gui_get_focus_owner()
		if current is Button:previous_focus=current.text
	if not supports_high_detail() and previous_focus in [GRAPHICS_HIGH,"High graphics unavailable"]:previous_focus=GRAPHICS_LOW
	var requested: String="High" if settings.high_graphics_opt_in else "Low"
	show_panel("SETTINGS", "Graphics: "+requested+" (selected)\n"+graphics_setting_summary()+"\nLow is the default; your graphics choice is saved on this device."+"\n\nProgress and controls stay on this browser/device.\n%s (remap in Change keybindings).\nText: %d%% / Sensitivity: %.1f / Harry hints: %s\nHUD movement help: %s\nVertical mouse look: %s / Ambient volume: %d%%\n%s" % [keyboard_controls_hint(),settings.text_scale*100,settings.sensitivity,"On" if settings.hints_enabled else "Off","Shown" if settings.hud_movement_help else "Hidden","Inverted" if settings.invert_mouse_y else "Normal",settings.ambient_volume*100,settings.load_warning],[action(GRAPHICS_LOW,choose_graphics.bind(false)),action(GRAPHICS_HIGH,choose_graphics.bind(true)),action("Change keybindings",show_bindings),action("Text size: cycle 100-150%",cycle_text),action("Mouse sensitivity: cycle",cycle_sensitivity),action("Invert vertical mouse look",toggle_mouse_inversion),action("Toggle Harry hints",toggle_hints),action("Audio: master / dialogue / music / environment / effects",show_audio_settings),action("Ambient volume: cycle mute / 25 / 50 / 75 / 100%",cycle_volume),action("Toggle HUD movement help",toggle_movement_help),action("Back",show_pause if playing else show_main_menu)])
	if not previous_focus.is_empty():
		for control in modal.find_children("*","Button",true,false):
			if control.text==previous_focus and not control.disabled and control.focus_mode!=Control.FOCUS_NONE:
				control.grab_focus()
				# These rows have their own listener to reveal adjacent High status.
				if not (control.text==GRAPHICS_HIGH or (not supports_high_detail() and control.text in [GRAPHICS_LOW,"Change keybindings"])):ensure_settings_focus.call_deferred(modal.get_instance_id(),control.get_instance_id())
				break

func ensure_settings_focus(owner_id: int, button_id: int) -> void:
	# fit_panel is deferred and waits for layout. Do not steal focus if the
	# player navigated elsewhere while the replacement panel was arranging.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_id_valid(owner_id) or not is_instance_id_valid(button_id):return
	var owner:=instance_from_id(owner_id) as PanelContainer
	var button:=instance_from_id(button_id) as Button
	if not is_instance_valid(owner) or owner!=modal or not is_instance_valid(button) or not owner.is_ancestor_of(button) or get_viewport().gui_get_focus_owner()!=button:return
	var reader:=modal_reader_scroll(owner)
	if is_instance_valid(reader) and reader.is_ancestor_of(button):
		# Preserve actual button focus but scroll its whole compact High
		# group into view. The reason must not be stranded above the scroll.
		var group:=owner.find_child("HighGraphicsChoiceGroup",true,false) as Control
		var reveal_group:=button.text==GRAPHICS_HIGH or (not supports_high_detail() and button.text in [GRAPHICS_LOW,"Change keybindings"])
		if reveal_group and is_instance_valid(group):
			# ensure_control_visible on a nested Container can over-scroll in
			# the compatibility layout. Measure the already-laid-out global
			# rectangles and move only enough to reveal the entire group.
			var area:=group.get_global_rect().merge(button.get_global_rect())
			var view:=reader.get_global_rect()
			if area.size.y>view.size.y:
				reader.ensure_control_visible(button);return
			var target_scroll:=reader.scroll_vertical
			if area.position.y<view.position.y:target_scroll+=floori(area.position.y-view.position.y)-4
			elif area.end.y>view.end.y:target_scroll+=ceili(area.end.y-view.end.y)+4
			var bar:=reader.get_v_scroll_bar()
			reader.scroll_vertical=clampi(target_scroll,0,maxi(0,floori(bar.max_value-bar.page)))
		else:reader.ensure_control_visible(button)

func show_audio_settings() -> void:
	show_panel("AUDIO SETTINGS", "Set Dialogue to zero for subtitles only. Press Space to skip speech during a conversation. Levels are saved on this device.", [action("Back",show_settings)])
	var column: VBoxContainer = modal_reader_scroll(modal).get_child(0)
	for entry in [["Master","master_volume"],["Dialogue","dialogue_volume"],["Music","music_volume"],["Environment","ambient_volume"],["Sound effects","sfx_volume"]]:
		var caption := Label.new(); caption.text = "%s: %d%%" % [entry[0],settings.get(entry[1])*100]; column.add_child(caption)
		caption.add_theme_font_size_override("font_size",roundi(20*settings.text_scale))
		var slider := HSlider.new(); slider.min_value=0; slider.max_value=100; slider.step=5; slider.value=settings.get(entry[1])*100; slider.custom_minimum_size=Vector2(500,36)
		slider.accessibility_name=entry[0]+" volume"
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		column.add_child(slider)
		slider.value_changed.connect(func(value): settings.set(entry[1],value/100.0); caption.text="%s: %d%%" % [entry[0],value]; save_settings())
	# The original show_panel fit already runs after these controls are laid out.
func cycle_volume() -> void:
	settings.ambient_volume=0 if settings.ambient_volume>=1 else minf(1,ceilf(settings.ambient_volume*4+.01)/4)
	save_settings();show_settings()
func save_settings() -> void:
	audio.apply_settings()
	if not settings.save(): settings.load_warning = "Settings applied this session; local storage write failed."
# Integer ticks prevent 1.4000000000000004 from skipping 150 percent.
static func next_text_scale(current: float) -> float:
	var tick:=clampi(roundi(current*10),10,15)
	return 1.0 if tick==15 else float(tick+1)/10.0

func cycle_text() -> void:
	settings.text_scale = next_text_scale(settings.text_scale)
	apply_hud_text_size()
	save_settings()
	show_settings()
func cycle_sensitivity() -> void:
	settings.sensitivity = 0.5 if settings.sensitivity >= 2 else settings.sensitivity+0.5
	save_settings()
	show_settings()
func toggle_mouse_inversion() -> void:
	settings.invert_mouse_y = not settings.invert_mouse_y
	save_settings()
	show_settings()
func high_scope_label() -> String:
	return {"wetland":"Mile Nine","courtroom":"courtroom","metro":"Miami Metro","apartment":"apartment","harbor":"harbor"}.get(active_high_scope,active_high_scope)

func graphics_inline_feedback() -> String:
	var unavailable:=high_unavailable_explanation()
	if not unavailable.is_empty():
		if not high_notice.is_empty():return high_notice if unavailable in high_notice else unavailable+" "+high_notice
		return unavailable+" Low is active."
	if not high_notice.is_empty():return high_notice
	return "High loads extra scenery for the current area only, after you opt in. Low downloads none."

func graphics_setting_summary() -> String:
	var standard: String="Low (default): standard scenery and no extra downloads. Menus and evidence stay sharp."
	if not supports_shadow_profiles():standard="Low: standard scenery with the stable browser renderer. Menus and evidence stay sharp."
	elif effective_graphics_mode()=="software":standard="Low: standard scenery, reduced shadows for software rendering. Menus and evidence stay sharp."
	var guide: String="High: after you opt in, only the current area's pack downloads. Other areas load separately when you enter them. Low never downloads extra scenery."
	if not high_notice.is_empty():return standard+"\n"+graphics_inline_feedback()+"\n"+guide
	if not settings.high_graphics_opt_in:
		var unavailable:=high_unavailable_explanation()
		return standard+"\n"+guide+("\n"+unavailable if not unavailable.is_empty() else "")
	if active_high_scope.is_empty():return "High selected. No extra scenery downloads in menus or areas without enhanced art. Only the current area's pack downloads when you enter it."
	if not high_pack_ready():return "High selected: downloading extra scenery for "+high_scope_label()+" only. Low stays active until it is ready."
	if high_preparing:return "High selected: preparing "+high_scope_label()+" scenery. Low stays available until preparation finishes."
	if not high_visuals_active():return "High selected: the "+high_scope_label()+" pack is ready. Resume play to check that High stays responsive."
	return "High active: enhanced "+high_scope_label()+" scenery. Menus and evidence stay sharp."

func choose_graphics(high: bool) -> void:
	if high and not supports_high_detail():
		fallback_high(high_refusal_message())
		show_settings(GRAPHICS_HIGH)
		return
	settings.request_high_graphics(high)
	clear_high_graphics_toast()
	high_notice=""
	high_validation_ms=0.0
	high_preparing=false
	high_warmup.clear()
	browser_auto_budget.request_changed()
	if not high:cancel_high_downloads()
	refresh_high_scene()
	apply_graphics_setting()
	save_settings()
	if high:request_current_high()
	show_settings(GRAPHICS_HIGH if high else GRAPHICS_LOW)

func toggle_hints() -> void:
	settings.hints_enabled = not settings.hints_enabled
	save_settings()
	show_settings()
func toggle_movement_help(from_pause: bool = false) -> void:
	settings.hud_movement_help=not settings.hud_movement_help
	save_settings()
	if from_pause:
		show_pause()
		for button in modal.find_children("*","Button",true,false):
			if button.text=="Toggle HUD movement help":button.grab_focus();break
	else:show_settings()

func binding_name(binding: String) -> String:
	var names := {"forward":"Move forward","back":"Move backward","left":"Move left","right":"Move right","interact":"Inspect / interact","crouch":"Crouch","peek_left":"Peek left","peek_right":"Peek right","camera":"First / third person","notebook":"Notebook","hint":"Ask Dad","look_left":"Turn left","look_right":"Turn right","look_up":"Look up","look_down":"Look down"}
	return names.get(binding,binding)
func show_bindings(message: String = "Select a control, then press a key. Esc cancels. Assigned keys can be swapped after confirmation.", page_index: int = 0) -> void:
	var choices: Array = []
	bindings_page = clampi(page_index,0,2)
	var pages := [["forward","back","left","right","interact","crouch"],["peek_left","peek_right","camera","notebook","hint"],["look_left","look_right","look_up","look_down"]]
	for binding in pages[bindings_page]:
		choices.append(action(binding_name(binding)+": "+settings.key_label(binding),capture_binding.bind(binding)))
	if bindings_page < pages.size()-1:choices.append(action("More controls",show_bindings.bind(message,bindings_page+1)))
	if bindings_page > 0:choices.append(action("Previous controls",show_bindings.bind(message,bindings_page-1)))
	choices.append(action("Reset controls",reset_bindings))
	choices.append(action("Back",show_settings))
	show_panel("KEYBINDINGS",message,choices)
	modal.position.y = 20
func capture_binding(binding: String) -> void:
	pending_binding = binding
	show_panel("PRESS A KEY", "Changing: "+binding_name(binding)+"\nEsc cancels. An assigned key can be swapped after confirmation. System shortcuts are unavailable.",[])
func choose_binding(target: String, key: int) -> void:
	var other: String = settings.binding_owner(key)
	if not other.is_empty() and other!=target:
		var current_key: String = settings.key_label(target)
		var selected_key: String = settings.key_label(other)
		show_panel("SWAP CONTROLS?", "%s already uses %s. Confirm both changes:\n%s: %s to %s\n%s: %s to %s" % [binding_name(other),selected_key,binding_name(target),current_key,selected_key,binding_name(other),selected_key,current_key],[action("Cancel",show_bindings.bind("Change cancelled.",bindings_page)),action("Swap keys",confirm_binding_swap.bind(target,key,other,bindings_page))])
	else:
		show_bindings("Control saved on this device." if settings.rebind(target,key) else "Key is reserved or could not be saved.",bindings_page)
func confirm_binding_swap(target: String, key: int, other: String, page_index: int) -> void:
	var saved: bool = settings.binding_owner(key)==other and settings.swap_binding(target,key)
	show_bindings("Both controls saved on this device." if saved else "Controls could not be swapped; previous controls kept.",page_index)
func reset_bindings() -> void:
	show_bindings("Defaults saved." if settings.reset_defaults() else "Defaults applied; saving failed.",bindings_page)
func show_pause() -> void:
	if is_instance_valid(finale_stage):
		if finale_flow.courtroom_review>0:finale_flow.resume();return
		var scenic_choices=[action("Resume",finale_flow.resume),action("Settings",show_settings),action("Main menu",show_main_menu)]
		if not reset_save_failures.is_empty():scenic_choices.append(action("Retry saving current investigation",retry_case_snapshot))
		show_panel("PAUSED","The Last Ledger remains at the current cinematic checkpoint."+reset_storage_notice(),scenic_choices)
		return
	var choices=[action("Resume",close_panel),action("Settings",show_settings),action("Notebook",show_notebook),action("Main menu",show_main_menu)]
	choices.append(action("Toggle HUD movement help",toggle_movement_help.bind(true)))
	if finale_mode and not finale.route.is_empty() and not campaign_completed():choices.append(action("Continue The Last Ledger",finale_flow.resume))
	if location=="archive":choices.append(action("Return to Miami Metro",change_location.bind("metro")))
	if not reset_save_failures.is_empty():choices.append(action("Retry saving current investigation",retry_case_snapshot))
	choices.append(action("Location directory",show_location_directory))
	choices.append(action("How to investigate",show_investigation_guide))
	var movement_notice := "\nHUD movement help: "+("Shown" if settings.hud_movement_help else "Hidden")+". Interact, notebook and pause remain available."
	if not settings.load_warning.is_empty():movement_notice+="\n"+settings.load_warning
	show_panel("PAUSED", ("Your investigation and exercise records remain on this device." if reset_save_failures.is_empty() and social_warning.is_empty() else "Local checkpoint warning:")+reset_storage_notice()+"\n"+social_warning+movement_notice,choices)
# Orientation describes public, physically authored landmarks, never current
# objectives, evidence positions, patrol behavior or any investigation findings.
func location_directory_text(area: String) -> String:
	match area:
		"metro":
			return "MIAMI METRO / HOMICIDE\n\nRECEPTION\nThe wood-fronted counter borders the open bullpen.\n\nBULLPEN\nCentral workstations and dark desk dividers. Debra works at the east bullpen desks near the homicide crest. From the lab, follow the eye-level BULLPEN sign through the open aisle, not the closed blinds. Then walk toward the east desks and aim at Debra until her Talk prompt appears.\n\nFORENSICS / RECORDS\nBlue cabinets and silver stools behind the lab's glass divider.\n\nCOMMAND OFFICES\nMATTHEWS / COMMAND, LUNDY / FEDERAL REVIEW and CASE COORDINATION line the outer office wall.\n\nINTERVIEW / 01\nThe enclosed room beside reception, through the marked door.\n\nTRAVEL\nEXIT / APARTMENT and FIELD TRAVEL placards sit along the wall near reception. Access remains subject to the investigation."
		"apartment":
			return "DEXTER'S APARTMENT\n\nENTRY\nThe writing desk is directly ahead of the arrival point. Approach the upright PERSONAL NOTES holder behind the notebook; the answering machine is the telephone on its right. Aim at the labelled target and press the shown Interact key. The door behind the desk returns to Miami Metro.\n\nLIVING AREA\nThe white open shelf divider, seating and shuttered windows form the lounge.\n\nDINING / KITCHEN\nThe round dining table sits near the open kitchen.\n\nBEDROOM\nThe bedroom is beyond the interior partition, reached through the open connection."
		"swamp":
			var access: String="WEST PATH OPEN / EAST BANK SUPERVISED ACCESS\nYour supervised inspection is recorded. The public closure remains in effect for others." if wetland.escorted else "WEST PATH OPEN / EAST BANK CLOSED\nRequest supervised access at the marked East Bank sign on the service boardwalk before entering the closed bank."
			return "MILE NINE\n\nBOARDWALK\nThe raised planks and rails mark the service landing.\n\n"+access+"\n\nRETURN / MIAMI METRO\nThe return marker is at the service landing behind the arrival point."
		"archive":
			return "ARCHIVE EXERCISE\n\nPUBLIC INTAKE\nThe intake desk is in the public area by the entrance.\n\nRESTRICTED ARCHIVE\nThe painted floor boundary separates the controlled area. Follow the exercise briefing.\n\nRETURN\nUse the intake or Return to Miami Metro from Pause."
		_:
			return "No directory is available for this location."
func show_location_directory() -> void:
	# Use the existing document reader (large text, keyboard scroll and focus),
	# with a single way back to Pause. Reading cannot travel or record evidence.
	show_panel("LOCATION DIRECTORY",location_directory_text(location),[action("Back to pause",show_pause)],true)
const NOTEBOOK_NAMES := {"case":"The Missing Sample","field":"Mile Nine","story":"The Second Signature","finale":"The Last Ledger","personal":"Someone Knows (optional)","after_hours":"A Case After Hours (optional)"}
const NOTEBOOK_DIALOGS := ["CASE NOTEBOOK","MILE NINE / NOTEBOOK","THE SECOND SIGNATURE / NOTEBOOK","THE LAST LEDGER / NOTEBOOK","SOMEONE KNOWS / NOTEBOOK","A CASE AFTER HOURS / NOTEBOOK","CASE INDEX"]

func available_notebook_sources() -> Array[String]:
	var available: Array[String]=["case"]
	# Only chapters already reached by real records (or the current field
	# scene) are listed, never a later case's title as a locked spoiler.
	if not checkpoint_read_failures.is_empty():return available
	if state.stage==5 or not wetland.evidence.is_empty() or location=="swamp":available.append("field")
	if story_flow.available():available.append("story")
	if chapter_three_completed() and finale.started:available.append("finale")
	if knows_flow.available():
		if not knows.stance.is_empty() or knows.unreadable or review_entry_active=="someone-knows":available.append("personal")
		if after_hours_flow.available():available.append("after_hours")
	return available

func active_notebook_source() -> String:
	var available:=available_notebook_sources()
	# Most recent available investigation, except a field visit before
	# Chapter 1's report: the current field scene remains usable.
	if "finale" in available:return "finale"
	# An explicit optional review or an actual unfinished exercise starts
	# in its own evidence-neutral notebook. Main case remains in the index.
	if "after_hours" in available and after_hours.result!="complete" and (after_hours.started() or not review_after_hours_branch().is_empty() or review_entry_active=="after-hours-fresh"):return "after_hours"
	if "personal" in available and not knows.finished and (review_entry_active=="someone-knows" or not knows.stance.is_empty()):return "personal"
	if "story" in available:return "story"
	if "field" in available and (location=="swamp" or state.stage==5):return "field"
	return "case"

func show_notebook() -> void:
	if forensic_context:hint_tier=0
	forensic_context=false
	open_notebook_source(active_notebook_source())

func open_notebook_source(source:String) -> void:
	# This is a read-only navigation dispatch; changing tabs cannot advance
	# a case, move the player, grant a document, or write a checkpoint.
	if not source in available_notebook_sources():return
	match source:
		"case":show_case_notebook()
		"field":show_wetland_notebook()
		"story":story_flow.notebook()
		"finale":finale_flow.notebook()
		"personal":show_personal_notebook()
		"after_hours":show_after_hours_notebook()

func show_personal_notebook() -> void:
	var text: String="Speak to Debra in the bullpen if you want to hear what she has to say."
	if knows.unreadable:text="This optional checkpoint could not be read. Return to Debra to retry; no earlier case is affected."
	elif knows.finished:text=knows.outcome()
	elif not knows.stance.is_empty():
		text="Debra left a folded receipt. Read the back." if knows.plan.is_empty() else "You penciled an arrangement, not yet a promise. Return to Debra to confirm it."
	var choices:Array=[]
	if not knows.unreadable and not knows.stance.is_empty():choices.append(action("Read Debra's folded receipt",knows_flow.note))
	var sections:Array=[notebook_section("OPTIONAL CONVERSATION",[notebook_row(text)])]
	if knows.dirty:sections.push_front(notebook_section("LOCAL RECORD",[notebook_row("SESSION ONLY: This optional conversation is not confirmed saved. Return to Debra and retry before reloading.")]))
	show_notebook_panel("SOMEONE KNOWS / NOTEBOOK",sections,choices,"personal")

func show_after_hours_notebook() -> void:
	var sections:Array=[]
	var progress: String=after_hours_flow.objective()
	if after_hours.started():progress+="\n"+after_hours_flow.saved_meter()+"\n"+after_hours_flow.saved_progress_context()
	if not review_after_hours_branch().is_empty():progress="Review checkpoint: "+review_after_hours_branch()+"\n"+progress
	sections.append(notebook_section("OPTIONAL RECONSTRUCTION",[notebook_row(progress)]))
	var observations:Array=[]
	for id in after_hours.clues:
		observations.append(notebook_row(after_hours_flow.FINDINGS[id]))
	if observations.is_empty():observations.append(notebook_row("No reconstruction observations recorded yet."))
	sections.append(notebook_section("OBSERVATIONS RECORDED / %d OF 3"%after_hours.clues.size(),observations))
	if after_hours.result=="complete":sections.append(notebook_section("CORRECTION REQUESTED",[notebook_row("Independent accounts contradict the identification. Cause remains unconfirmed.")]))
	if after_hours.dirty:sections.push_front(notebook_section("LOCAL RECORD",[notebook_row("SESSION ONLY: This device did not confirm saving the exercise. Return to it and retry saving before reloading.")]))
	show_notebook_panel("A CASE AFTER HOURS / NOTEBOOK",sections,[],"after_hours")

func notebook_footer(source:String) -> Array:
	var controls:Array=[]
	if available_notebook_sources().size()>1:controls.append(action("Case index",show_notebook_index.bind(source)))
	controls.append(action("Close notebook",close_panel))
	return controls

func show_notebook_index(source:String) -> void:
	var available:=available_notebook_sources()
	var current:=active_notebook_source()
	if not source in available:source=current
	# Put the active case first; earlier earned cases remain single-select.
	available.erase(current);available.push_front(current)
	var body: Array[String]=["Current notebook: "+NOTEBOOK_NAMES[current],"Viewing: "+NOTEBOOK_NAMES[source],"Main cases and optional stories are separate. Switching notebooks does not change your progress."]
	var choices:Array=[]
	for id in available:
		choices.append(action(NOTEBOOK_NAMES[id],open_notebook_source.bind(id)))
	choices.append(action("Back to notebook",open_notebook_source.bind(source)))
	show_panel("CASE INDEX","\n\n".join(body),choices,true)

func show_case_notebook(focus_result:bool=false) -> void:
	var sections: Array = []
	var overview: Array = [notebook_row("%d recorded / %d comparisons" % [state.evidence.size(),state.comparisons.size()],"CASE CLOSED" if state.stage==5 else "INVESTIGATION RECORD")]
	overview.append(notebook_row("Batista trust: "+("intact" if state.trust==2 else "repairing" if state.trust==1 else "damaged - correction required")))
	if state.accused: overview.append(notebook_row("Your diversion allegation: "+("corrected on record" if state.corrected else "unsubstantiated; review access evidence and correct it with Batista")))
	if state.stage==5: overview.append(notebook_row("CASE CLOSED / "+("Correction filed before resolution." if state.corrected else "Evidence reviewed before escalation.")))
	sections.append(notebook_section("CASE STATUS",overview))
	var records: Array = []
	for id in state.evidence:
		if state.definition.documents.has(id):
			var document: Dictionary = state.definition.documents[id]
			records.append(notebook_row(document.fact,document.title+" / "+document.date))
		elif state.definition.statements.has(id):
			records.append(notebook_row(state.definition.statements[id].fact,id.to_upper()+" / ATTRIBUTED STATEMENT"))
	if records.is_empty(): records.append(notebook_row("No evidence recorded."))
	sections.append(notebook_section("CONFIRMED RECORDS / ATTRIBUTED STATEMENTS",records))
	var comparison_actions = [["identifiers","Compare dispatch and intake"],["custody","Compare analysis and transport"],["access","Compare access, duty and witness"]]
	var readiness: Array = []
	for pair in comparison_actions:
		readiness.append(notebook_row(ComparisonProgress.description(pair[1],state.comparison_progress(pair[0]))))
	sections.append(notebook_section("COMPARISON READINESS",readiness))
	var interpretations: Array = []
	if "identifiers" in state.comparisons: interpretations.append(notebook_row("Same seal and time, different sample numbers and destinations. A typing error is possible; intentional relabelling is another hypothesis.","DISPATCH AND INTAKE"))
	if "custody" in state.comparisons: interpretations.append(notebook_row("Analysis identifies the contents; transport records a sealed arrival. Neither alone proves intent.","ANALYSIS AND TRANSPORT"))
	if "access" in state.comparisons: interpretations.append(notebook_row("The access event also fits an assigned repair escort. No witness links Voss to the missing evidence package (seal Q442).","ACCESS, DUTY AND WITNESS"))
	if interpretations.is_empty(): interpretations.append(notebook_row("No comparisons recorded. Review records before proposing a conclusion."))
	if state.stage<4 and not state.supported():
		interpretations.append(notebook_row("Collect independent records, compare the required sources and obtain a witness account before deciding what happened."))
	if state.stage<4 and state.has("access") and state.evidence.size()>=2 and not state.accused:
		interpretations.append(notebook_row("An allegation is sent to Batista; an unsupported claim can damage trust."))
	if state.stage==4:interpretations.append(notebook_row("Supported finding recorded. Return to Batista to file the report."))
	sections.append(notebook_section("CONTRADICTIONS / INTERPRETATIONS",interpretations))
	if state.hook_ready():
		var hook_rows=[notebook_row("P-06: the archive receipt predates the routing bulletin. The name on the note is Dexter's. Compare the times and the exact pair of identifiers.","PERSONAL CHRONOLOGY")]
		if state.hook_inferred:hook_rows.append(notebook_row("The note anticipated the correction. It is not proof of who wrote it or why.","DEXTER'S INFERENCE"))
		if not state.hook_choice.is_empty():hook_rows.append(notebook_row("Batista received the discrepancy directly." if state.hook_choice=="share" else "Masuka was asked to validate chronology; Doakes is questioning the personal connection.","RECORDED RESPONSE"))
		sections.append(notebook_section("THE NOTE THAT CAME FIRST",hook_rows))
	var choices: Array=[]
	for pair in comparison_actions:
		choices.append(action(pair[1],record_comparison.bind(pair[0])))
	if state.stage<4:
		if state.supported():choices.append(action("Hypothesis: clerical error and authorized rerouting",conclude.bind("deduce_transfer")))
		if state.has("access") and state.evidence.size()>=2 and not state.accused:
			choices.append(action("File allegation: Voss deliberately diverted the sample",conclude.bind("deduce_voss")))
	if state.hook_ready():choices.append(action("Review the personal chronology",chapter_one_hook))
	append_notebook_addenda(sections,choices)
	if not recorded_document_ids("case").is_empty():choices.append(action("Review recorded documents",show_recorded_documents.bind("case")))
	show_notebook_panel("CASE NOTEBOOK",sections,choices,"case","CONTRADICTIONS / INTERPRETATIONS" if focus_result else "")

func append_notebook_addenda(sections:Array,choices:Array)->void:
	if state.stage<5 and "control_slide" in forensics.findings:
		var calibration: Array = [notebook_row(forensics.FACTS["control_slide"],"RECORDED REFERENCE OBSERVATION")]
		if not forensic_warning.is_empty():calibration.append(notebook_row("SESSION ONLY / storage write failed"))
		sections.append(notebook_section("LABORATORY CALIBRATION",calibration))
	elif state.stage==5 and not forensics.findings.is_empty():
		var lab: Array = []
		for id in forensics.findings: lab.append(notebook_row(forensics.FACTS[id],"RECORDED OBSERVATION"))
		lab.append(notebook_row("Interpretations: "+("\n".join(forensics.comparisons.map(func(id):return forensics.CONNECTIONS[id])) if not forensics.comparisons.is_empty() else "not yet connected")))
		lab.append(notebook_row("Report: "+("SESSION ONLY / storage write failed" if not forensic_warning.is_empty() else "corrected and filed" if forensics.corrected else "filed with limits" if forensics.submitted else "returned for review" if forensics.rejected else "not submitted")))
		sections.append(notebook_section("LABORATORY ADDENDUM / R3",lab))
		choices.append(action("R3 laboratory comparisons",open_forensics.bind("report")))
	if state.stage==5 and not calibration.evidence.is_empty():
		var review_rows:Array=[]
		for source in calibration.evidence:review_rows.append(notebook_row(calibration.SOURCES[source].fact,"RECORDED ARCHIVE ROW"))
		if calibration.filed:review_rows.append(notebook_row(calibration.FINDING,"OPTIONAL REVIEW FILED"))
		else:review_rows.append(notebook_row("Return to the Metro laboratory computer to continue the optional archive review."))
		if not calibration_save_warning.is_empty():review_rows.append(notebook_row(calibration_save_warning))
		sections.append(notebook_section("OPTIONAL CALIBRATION REVIEW",review_rows))
	if not reset_save_failures.is_empty(): sections.append(notebook_section("LOCAL RECORD", [notebook_row(reset_storage_notice().strip_edges())]))
	elif not save_warning.is_empty(): sections.append(notebook_section("LOCAL RECORD", [notebook_row(save_warning)]))
	if knows_flow.available():
		var personal := "Debra has set a second coffee on her desk. Speak to her in the Metro bullpen if you want to know why."
		if knows.unreadable: personal = "This optional conversation could not be loaded. Speak to Debra to retry. Other records are unaffected."
		elif knows.finished: personal = knows.outcome()
		elif not knows.stance.is_empty():
			personal = "Debra left a folded receipt. Read the back." if knows.plan.is_empty() else "You penciled an answer on the receipt. Return to Debra in the bullpen to give it to her."
		if not knows.unreadable and not knows.stance.is_empty(): choices.append(action("Read Debra's folded receipt", knows_flow.note))
		if knows.dirty: personal += " Session only: optional checkpoint not saved."
		sections.append(notebook_section("PERSONAL / SOMEONE KNOWS", [notebook_row(personal)]))
	if after_hours_flow.available():
		var summary := "Debra has an independent review appointment about a wrongly identified caretaker. Speak to her in the bullpen."
		if after_hours.unreadable: summary = "The optional exercise could not be loaded. Speak to Debra to retry."
		elif after_hours.result == "complete": summary = "CORRECTION REQUESTED / Independent accounts contradict the caretaker's identification. Cause remains unconfirmed."
		elif not after_hours.result.is_empty(): summary = "Exercise interrupted. Speak to Debra to retry from its checkpoint."
		elif after_hours.started(): summary = after_hours_flow.objective() + " " + after_hours_flow.saved_meter()
		if after_hours.dirty: summary += " Session only: exercise checkpoint not saved."
		sections.append(notebook_section("OPTIONAL / AFTER HOURS", [notebook_row(summary)]))
func record_comparison(id: String) -> void:
	if state.compare(id):
		persist_case()
		show_case_notebook(true)
	else: show_panel("COMPARISON", "This comparison is already recorded, or the required records/statements have not been collected. Find the original evidence; the notebook cannot supply missing facts.",[action("Review notebook",show_case_notebook)],true)
func conclude(choice: String) -> void:
	if not state.advance(choice):
		show_panel("HYPOTHESIS NEEDS EVIDENCE","Connect the dispatch/intake and analysis/transport records, and obtain a witness statement before resolving the case. A diversion allegation needs an access entry and another clue. Repeating an allegation adds no new evidence.",[action("Review notebook",show_case_notebook)])
		return
	persist_case()
	if choice=="deduce_voss":social.tick(0,false,true);persist_social()
	if choice=="deduce_voss":
		show_panel("ALLEGATION RECORDED",Lines.text("batista_allegation"),[action("Review notebook",show_case_notebook)])
	else: show_panel("SUPPORTED FINDING","The linked records support a clerical error and authorized rerouting. Take your finding to Batista. Any outstanding allegation still requires a correction.",[action("Review notebook",show_case_notebook)])
func recorded_document_ids(source: String) -> Array[String]:
	var record: RefCounted
	match source:
		"case": record=state
		"field": record=wetland
		"story": record=story
		_: return []
	var ids: Array[String]=[]
	for id in record.evidence:
		if record.definition.documents.has(id):ids.append(id)
	return ids
func show_recorded_documents(source: String) -> void:
	var title: String
	var record: RefCounted
	var return_to_notebook: Callable
	match source:
		"case":
			title="RECORDED CASE DOCUMENTS";record=state;return_to_notebook=show_case_notebook
		"field":
			title="RECORDED FIELD DOCUMENTS";record=wetland;return_to_notebook=show_wetland_notebook
		"story":
			title="RECORDED STORY DOCUMENTS";record=story;return_to_notebook=story_flow.notebook
		_: return
	document_review_source=""
	var choices: Array=[]
	var entries: Array[String]=["Read-only copies of records already collected. Review the original pages without recording evidence again."]
	for id in recorded_document_ids(source):
		var doc: Dictionary=record.definition.documents[id]
		entries.append("%s / %s / %d page%s" % [doc.title,doc.date,doc.pages.size(),"" if doc.pages.size()==1 else "s"])
		choices.append(action("Review "+doc.title,review_recorded_document.bind(source,id)))
	choices.append(action("Return to notebook",return_to_notebook))
	show_panel(title,"\n\n".join(entries),choices,true)
func review_recorded_document(source: String, id: String) -> void:
	# A notebook review must never disclose or collect a record not yet earned.
	if not id in recorded_document_ids(source):return
	document_review_source=source
	document_id=id
	page=0
	show_document()
func open_document(id: String) -> void:
	if id in wetland.PERSONAL_SOURCES.values() and not wetland.personal_source_available(id,state):return
	document_review_source=""
	document_id=id
	page=0
	show_document()
func show_document() -> void:
	var doc: Dictionary=document_definition()
	var choices: Array=[]
	if page>0: choices.append(action("Previous page",document_page.bind(-1)))
	if page<doc.pages.size()-1: choices.append(action("Next page",document_page.bind(1)))
	if document_review_source.is_empty():choices.append(action("Record document and close",finish_document))
	else:choices.append(action("Back to recorded documents",show_recorded_documents.bind(document_review_source)))
	var body: String = doc.date+"\n"+doc.department+"\n\n"+doc.pages[page]
	if not document_review_source.is_empty():body="RECORDED COPY / REVIEW ONLY\n\n"+body
	if story.definition.documents.has(document_id): body = story_flow.with_save_warning(body)
	show_panel(doc.title+" / PAGE %d OF %d" % [page+1,doc.pages.size()],body,choices,true)
	# The reader's forward/finish action owns initial focus on every page.
	# Previous remains reachable with Shift+Tab; keyboard Enter never
	# silently sends a forward-reading player back to the previous page.
	var primary: String = "Next page" if page<doc.pages.size()-1 else ("Record document and close" if document_review_source.is_empty() else "Back to recorded documents")
	for button in modal.find_children("*","Button",true,false):
		if button.text==primary:button.grab_focus();break
func document_page(direction: int) -> void:
	var doc: Dictionary=document_definition()
	audio.cue("page")
	page=clampi(page+direction,0,doc.pages.size()-1)
	show_document()
func finish_document() -> void:
	if not document_review_source.is_empty():
		show_recorded_documents(document_review_source)
		return
	# Recording requires examining every page, rather than acquiring unseen facts.
	var doc: Dictionary=document_definition()
	if page<doc.pages.size()-1:
		page+=1
		show_document()
		return
	var discovered := false
	if story.definition.documents.has(document_id):
		discovered = story_flow.available() and story.collect(document_id)
		if discovered: story_flow.save()
	elif wetland.definition.documents.has(document_id):
		discovered = wetland.collect_personal_source(document_id,state) if document_id in wetland.PERSONAL_SOURCES.values() else wetland.collect(document_id)
		if discovered: persist_wetland()
	else:
		discovered = state.collect(document_id)
		if discovered: evidence_changed()
	close_panel()
	# Existing evidence lists double as the one-shot narration history.
	var thought := "dexter_find_"+document_id
	if discovered and Lines.entries.has(thought):
		audio.speak("dexter",Lines.text(thought))
func document_definition() -> Dictionary:
	if story.definition.documents.has(document_id):return story.definition.documents[document_id]
	return wetland.definition.documents[document_id] if wetland.definition.documents.has(document_id) else state.definition.documents[document_id]
func evidence_changed() -> void:
	stalled=0;search_distance=0;hint_tier=0;failed_interactions=0
	for id in state.evidence:social.credit_work(id)
	persist_social()
	persist_case()
func witness(id: String) -> void:
	if state.collect(id): evidence_changed()
	show_panel("STATEMENT RECORDED",state.definition.statements[id].text,[action("End conversation",close_panel)],false,[],id)
func talk(id: String) -> void:
	var names={"batista":"ANGEL BATISTA","debra":"DEBRA MORGAN","masuka":"VINCE MASUKA","doakes":"JAMES DOAKES"}
	var text: String = Lines.text("debra_hello") if id=="debra" else Lines.text("doakes_hello")
	var choices: Array=[]
	if id=="batista":
		text=Lines.text("batista_hello")
		if state.accused and not state.corrected:
			text=Lines.text("batista_pending")
			if state.can_correct(): choices.append(action("Correct the unsupported allegation",correct_allegation))
		if state.stage==4 and (not state.accused or state.corrected): choices.append(action("Submit the supported finding",submit_report))
		if state.stage==5:
			text=Lines.text("batista_filed")+"\nTHE MISSING SAMPLE - COMPLETE."
			if state.hook_ready() and state.hook_choice.is_empty():choices.append(action("Review the personal chronology",chapter_one_hook))
			if state.hook_choice=="share":text+="\n\nAbout the note: you brought me a discrepancy, not a suspect. I'll keep it separate from the closed custody report."
			elif state.hook_choice=="review":text+="\n\nMasuka has your chronology question. Keep both of us informed when the archive is checked."
		if wetland.finding and not wetland.completed and location=="metro":choices.append(action("Submit Mile Nine follow-up finding",submit_wetland))
		if wetland.completed:text+="\nMile Nine follow-up filed. The original custody correction stands; the empty survey cooler was a separate lead."
	elif id in ["debra","doakes"]:
		choices.append(action("Ask what you personally observed",witness.bind(id)))
		if id=="doakes" and (social.question_pending or social.suspicion>=20):
			choices.append(action("Discuss Doakes's concerns",discuss_doakes))
			text=Lines.text("doakes_corner")
		if id=="doakes" and state.has("access"): text=Lines.text("doakes_log")
		if id=="debra" and state.has("transfer"): text=Lines.text("debra_cart")
	elif id=="masuka":
		text=Lines.text("masuka_hello")
		if state.has("sample") and state.has("file"): text=Lines.text("masuka_seal")
		if state.has("lab"): text+="\n"+Lines.text("masuka_lab")
		if intake_receipt_pending():
			text+="\n\nDOCUMENT LOCATION: The labeled INTAKE RECEIPT is on Masuka's desk. Leave the conversation, aim down at the receipt, and press [%s] when the document prompt appears. Talking and reading the receipt are separate actions." % settings.key_label("interact")
	if id=="doakes" and state.hook_choice=="review":text+="\n\nThat note named you before the report was filed. I'm asking why. The archive review will settle the dates, not the motive."
	elif id=="doakes" and state.hook_choice=="share":text+="\n\nBatista showed me the note. A discrepancy isn't an accusation. Still, your name is on it."
	elif id=="masuka" and state.hook_choice=="review":text+="\n\nI have the P-06 chronology question. I'll compare the archive's receipt with the actual bulletin; no speculation about the author."
	if id=="batista" and wetland.personal_source_available("p06_index",state):
		if "p06_index" not in wetland.evidence:
			text+="\n\nI requested the archive index you pointed out. It refers to an older survey register. Read the copy before you go."
			choices.append(action("Read Batista's authorized archive index",open_document.bind("p06_index")))
	elif id=="masuka" and wetland.personal_source_available("p06_provenance",state):
		if "p06_provenance" not in wetland.evidence:
			text+="\n\nThe note's old receipt reference is real, but the link needs independent field corroboration. Read my comparison."
			choices.append(action("Read Masuka's independent provenance review",open_document.bind("p06_provenance")))
	if state.has("access"): choices.append(action("Question the corridor access",access_question.bind(id)))
	if state.has("lab") and state.has("transfer"): choices.append(action("Question the intact seal and route",custody_question.bind(id)))
	choices.append(action("End conversation",close_panel))
	conversation_panel(id,names[id],text,choices)
func access_question(id: String) -> void:
	show_panel("CORRIDOR ACCESS", Lines.text(id+"_access") if id!="doakes" else state.definition.statements.doakes.text,[action("Back to conversation",talk.bind(id))],false,[],id)
func custody_question(id: String) -> void:
	show_panel("CUSTODY QUESTION", Lines.text(id+"_route"),[action("Back to conversation",talk.bind(id))],false,[],id)
func correct_allegation() -> void:
	if state.advance("correct_accusation"): persist_case()
	if state.corrected:social.credit_work("correction");persist_social()
	talk("batista")
func submit_report() -> void:
	if state.advance("report"):
		persist_case()
		chapter_one_hook()
		return
	talk("batista")
func chapter_one_hook() -> void:
	if not state.hook_ready():return
	var warning="\n\n"+save_warning if not save_warning.is_empty() else ""
	if not state.hook_choice.is_empty():
		var response="BATISTA: I'll keep the note open as a separate question. Your custody report stands. We have no suspect." if state.hook_choice=="share" else "MASUKA: I'll verify the archive date independently.\n\nDOAKES: Your name is in this, Morgan. I'm going to have questions."
		show_panel("P-06 / THE NEXT QUESTION","The evidence package is accounted for. The author of the note isn't.\n\n"+response+"\n\nDEXTER: Someone wanted me to see the error. Now I want to know why."+warning,[action("Return to investigation",close_panel),action("Review case notebook",show_case_notebook)],true)
		return
	if not state.hook_inferred:
		show_panel("THE MISSING SAMPLE / THE NOTE THAT CAME FIRST","BATISTA has filed the custody correction. To Miami Metro, this is a misplaced package, not a theft.\n\nDEXTER: The little P-06 stamp on the dispatch bothered me. Masuka's retained archive copy matches it. I turn the pages over.\n\nP-06 / 19:40 archival receipt. Typed line: B-17 / B-71. Cold Storage 2. For Dexter Morgan. You always check the seal.\n\nDEXTER: My name. I need to find out when these words could have been written. Which independent record would test that?"+warning,[action("Compare the archived note with the routing bulletin",chapter_hook_compare.bind("bulletin"),true),action("Compare the note with the intact-seal analysis",chapter_hook_compare.bind("seal"),true),action("Return to records",show_case_notebook)],true)
		return
	show_panel("P-06 / WHO WAS WAITING FOR ME?","The note predicted the exact swapped identifiers and destination before the recorded fault notice. That does not prove the outage was deliberate, who wrote it, or any violence. But someone knew my name, and the correction I would reach.\n\nDEXTER: I was looking for a sample. Someone else was looking for me.\n\nDo I tell Batista about the personal discrepancy now, or ask Masuka to verify the archive date independently before discussing the author?"+warning,[action("Show Batista the chronology now",resolve_chapter_hook.bind("share"),true),action("Ask Masuka for independent date verification",resolve_chapter_hook.bind("review"),true),action("Leave decision open",close_panel)],true)
func chapter_hook_compare(source:String)->void:
	if not state.hook_ready() or state.hook_inferred:return
	if source!="bulletin":
		show_panel("P-06 / A DIFFERENT QUESTION","The intact-seal analysis tells you what the package contains. It cannot establish when the words on the note were written. Find a record of when the routing change became known.",[action("Return to evidence",chapter_one_hook)],true)
		return
	# Compare separately earned sources; first reveal the dates, then ask
	# the player to separate the supported inference from the possibilities.
	show_panel("P-06 / COMPARE THE TIMES","ARCHIVE COPY / 15 NOV / 19:40\nB-17 / B-71. Cold Storage 2. For Dexter Morgan. You always check the seal.\n\nTRANSPORT RECORD / 15 NOV / 21:18\nThe sealed package arrived under B-71.\n\nROUTING BULLETIN / 15 NOV / 20:50\nFirst recorded notice of reroute from Evidence C to Cold Storage 2.\n\nINTAKE / 15 NOV / 21:10\nB-71 / seal Q442.\n\nDEXTER: Which conclusion survives these dates?",[action("The note anticipates the correction, before the routing notice",record_chapter_inference.bind("anticipated"),true),action("The note proves the refrigeration fault was deliberate",record_chapter_inference.bind("fault"),true),action("The note merely repeats today's official report",record_chapter_inference.bind("late"),true),action("Return to evidence",chapter_one_hook)],true)
func record_chapter_inference(value:String) -> void:
	if state.record_hook_inference(value):
		persist_case()
		chapter_one_hook()
	elif state.hook_ready() and not state.hook_inferred:
		show_panel("P-06 / CHECK THE DATES","The archival receipt predates both the bulletin and intake. That establishes chronology, not motive. The intact seal independently rules out the alleged theft. Neither source identifies an author or proves how the refrigeration fault occurred.",[action("Compare the chronology again",chapter_hook_compare.bind("bulletin"))],true)
func resolve_chapter_hook(value:String) -> void:
	if not state.resolve_hook(value):return
	persist_case()
	chapter_one_hook()
func reconcile_chapter_hook(persist_records:bool=true)->void:
	if state.hook_choice.is_empty():return
	var id="batista" if state.hook_choice=="share" else "masuka"
	var changed=relationships.respond(id+":chronology",true)
	if social.chronology_result(state.hook_choice) and persist_records:persist_social()
	if changed and persist_records:reactions.persist()
func confirm_restart() -> void:
	var message="Start a fresh investigation? This replaces this browser's case progress; controls remain saved."
	if not checkpoint_read_failures.is_empty():message="Existing checkpoint data could not be loaded. Starting fresh will replace the existing investigation records on this device, even if some cannot currently be read. Controls remain saved. Choose Keep current case to leave all records untouched."
	show_panel("REOPEN THE CASE?",message,[action("Keep current case",show_main_menu),action("Start fresh case",restart_case)])

# Load into fresh in-memory records on each attempt so a transient retry
# cannot combine two different reads. No ordinary gameplay is allowed until
# every existing record is readable or the player confirms starting fresh.
func load_checkpoint_records(prefix: String="user://") -> bool:
	reset_case_records()
	checkpoint_read_failures.clear()
	for entry in [["case",state,state.WEB_CASE_KEY,true],["wetland",wetland,wetland.KEY,false],["social",social,social.WEB_KEY,true],["story",story,story.KEY,false],["relationships",relationships,relationships.KEY,false],["forensics",forensics,forensics.KEY,false],["finale",finale,finale.KEY,false]]:
		var path: String=prefix+entry[0]+".json"
		var presence:=CheckpointIO.record_presence(path,entry[2] if prefix=="user://" else "",entry[3])
		if presence=="missing":continue
		if presence=="unavailable":checkpoint_read_failures.append(entry[0]+" (unavailable)")
		elif presence=="unreadable" or not entry[1].load_from(path):checkpoint_read_failures.append(entry[0]+" (unreadable)")
	if checkpoint_read_failures.is_empty() and finale.started and not (story.available(state,wetland) and story.ended):
		checkpoint_read_failures.append("finale (prior investigation incomplete)")
	if checkpoint_read_failures.is_empty():
		var response=state.hook_choice
		if not wetland.personal_branch().is_empty() and wetland.personal_branch()!=response:checkpoint_read_failures.append("wetland (personal source does not match selected route)")
		if not social.chronology_response.is_empty() and social.chronology_response!=response:checkpoint_read_failures.append("social (personal chronology mismatch)")
		for id in ["batista","masuka"]:
			if id+":chronology" in relationships.responses and ((id=="batista" and response!="share") or (id=="masuka" and response!="review")):checkpoint_read_failures.append("relationships (personal chronology mismatch)")
	load_calibration_review(prefix)
	knows.load_from(prefix)
	after_hours.load_from(prefix)
	return checkpoint_read_failures.is_empty()
func checkpoint_read_notice() -> String:
	if checkpoint_read_failures.is_empty():return ""
	return "\n\nSTORAGE READ WARNING: Existing checkpoint could not be loaded: "+", ".join(checkpoint_read_failures)+". No investigation records have been replaced. Retry loading, or explicitly confirm starting fresh to replace them."
func retry_loading_checkpoint() -> void:
	if load_checkpoint_records():
		reconcile_forensic_consequences()
		reconcile_chapter_hook()
		story_flow.stage_meeting()
	show_main_menu()
# Only the explicit fresh-case confirmation calls this. Recreate every case
# progress record together before saving any of them; preferences are separate.
func reset_case_records() -> void:
	review_entry_pending="";review_entry_active="";review_after_hours_home=false
	leave_finale_scene()
	finale_mode=false;finale_review_from_title=false
	state=preload("res://scripts/case_state.gd").new()
	wetland=preload("res://scripts/wetland_state.gd").new()
	story=preload("res://scripts/story_state.gd").new()
	story_flow=preload("res://scripts/story_flow.gd").new(self,story)
	finale=preload("res://scripts/finale_state.gd").new()
	finale_flow=preload("res://scripts/finale_flow.gd").new(self,finale)
	relationships=preload("res://scripts/relationship_state.gd").new()
	reactions=preload("res://scripts/reactive_conversations.gd").new(self,relationships)
	forensics=preload("res://scripts/forensic_state.gd").new()
	calibration=preload("res://scripts/calibration_state.gd").new()
	calibration_flow=preload("res://scripts/calibration_flow.gd").new(self,calibration)
	knows=preload("res://scripts/someone_knows.gd").new()
	knows_flow=preload("res://scripts/someone_knows_flow.gd").new(self)
	after_hours=preload("res://scripts/after_hours_state.gd").new()
	after_hours_flow=preload("res://scripts/after_hours_flow.gd").new(self)
	calibration_context=false;calibration_dirty=false;calibration_read_warning="";calibration_save_warning=""
	social=preload("res://scripts/social_state.gd").new()
	forensic_context=false;forensic_hint_anchor=Vector3.ZERO
	question_announced=false;social_save_elapsed=0;offer_elapsed=0
	stalled=0;search_distance=0;hint_tier=0;failed_interactions=0
	if is_instance_valid(observer):
		observer.case_state=state;observer.record=social
		# Keep the observer aligned with the existing player's action serial.
		if is_instance_valid(player):observer.previous_serial=player.suspicious_actions
func confirmed_fresh_records() -> void:
	checkpoint_read_failures.clear()
	reset_case_records()
	calibration_dirty=true
	knows.dirty=true
	after_hours.dirty=true
func restart_case() -> void:
	confirmed_fresh_records()
	story_flow.stage_meeting()
	if location!="metro":await change_location("metro")
	player.position=Vector3(-8.5,.1,5.5);player.velocity=Vector3.ZERO;player.yaw=0;player.pitch=-.32
	player.set_crouched(false)
	write_case_snapshot()
	show_main_menu()

# Write all independent existing records, preserving each prior durable file
# on failure. Do not let a later success mask an incomplete multi-record reset.
# The explicit retry writes current in-memory progress; it never resets it.
func write_case_snapshot(prefix: String="user://") -> bool:
	if not checkpoint_read_failures.is_empty():return false
	var failures: Array[String]=[]
	# As in ordinary lab saves, apply the existing consequences only once
	# the lab report is durable. The dependent records are then saved below,
	# so recovery has the same result before and after a reload.
	if forensics.save_to(prefix+"forensics.json"):reconcile_forensic_consequences(false)
	else:failures.append("forensics")
	for entry in [["case",state],["wetland",wetland],["social",social],["story",story],["relationships",relationships],["finale",finale]]:
		if not entry[1].save_to(prefix+entry[0]+".json"):failures.append(entry[0])
		elif entry[0]=="case":reconcile_chapter_hook(false)
	if calibration_dirty and not persist_calibration(prefix):failures.append("calibration")
	if knows.dirty and not knows.save_to(prefix): failures.append("someone-knows")
	if after_hours.dirty and not after_hours.save_to(prefix): failures.append("after-hours")
	reset_save_failures=failures
	save_warning="Progress is session-only; storage write failed." if "case" in failures else ""
	social_warning="Suspicion/exercise changes are session-only; storage write failed." if "social" in failures else ""
	forensic_warning="Laboratory findings are session-only; storage write failed." if "forensics" in failures else ""
	story_flow.save_warning="Story decisions are session-only; storage write failed." if "story" in failures else ""
	finale_flow.save_warning="The Last Ledger progress is session-only; storage write failed." if "finale" in failures else ""
	return failures.is_empty()
func reset_storage_notice() -> String:
	if reset_save_failures.is_empty():return ""
	return "\n\nSTORAGE WARNING: Could not save: "+", ".join(reset_save_failures)+". This investigation may be only partly saved; older progress may return after reload. Retry saving from Pause or the main menu before closing."
func record_storage_result(record_name: String, ok: bool) -> void:
	# A later individual write does not prove that the entire checkpoint is coherent.
	if not ok and record_name not in reset_save_failures:reset_save_failures.append(record_name)
func retry_case_snapshot() -> void:
	write_case_snapshot()
	if playing:show_pause()
	else:show_main_menu()
func interact(id: String) -> void:
	if is_instance_valid(finale_stage) or not checkpoint_read_failures.is_empty():return
	# These are the existing physical colliders, only in explicit Last Ledger
	# play mode. Prior investigations remain accessible in legacy revisit mode.
	if finale_mode and finale.started and chapter_three_completed():
		var source := ""
		if location=="metro" and id=="batista":source="referral"
		elif location=="metro" and id=="lab":source="ledger"
		elif location=="apartment" and id=="home_phone":source="account"
		if not source.is_empty() and finale_flow.offer_source(source):return
	if id in ["lab_microscope","trace_packet","lab_computer"]:
		open_forensics({"lab_microscope":"scope","trace_packet":"object","lab_computer":"records"}[id],id=="lab_computer");return
	# A new physical task supersedes the optional lab hint.
	if forensic_context:hint_tier=0
	forensic_context=false
	if is_instance_valid(routines):routines.face_speaker(id,id=="debra")
	if id in ["batista","debra","masuka","doakes","quinn","rita"] and story_flow.conversation(id):return
	if "callback" in story.evidence:
		if id=="lab":story_flow.laboratory();return
		if id=="home_phone":story_flow.telephone();return
		if id=="home_notes":story_flow.personal_notes();return
	if wetland.definition.documents.has(id):open_document(id);return
	match id:
		"wetland_travel":travel_brief()
		"wetland_escort":
			if wetland.escorted:show_panel("QUINN / SURVEY ACCESS","Your supervised inspection remains recorded. The public closure still applies to others.",[action("Return to the trail",close_panel)])
			else:show_panel("QUINN / SURVEY ACCESS",Lines.text("quinn_trail"),[action("Request supervised access",request_wetland_escort),action("Return to the trail",close_panel)])
		"wetland_return":show_panel("LEAVE MILE NINE","Return to Miami Metro? Your field observations and custody finding stay recorded. The bank remains available for another visit.",[action("Return to Miami Metro",change_location.bind("metro")),action("Stay at the scene",close_panel)])
		"exercise_file":exercise_file()
		"exercise_exit":exercise_exit()
		"debra", "doakes", "batista", "masuka": talk(id)
		"matthews": show_panel("THOMAS MATTHEWS",Lines.text("matthews_review"),[action("End conversation",close_panel)],false,[],"matthews")
		"quinn": show_panel("JOEY QUINN",Lines.text("quinn_hello"),[action("End conversation",close_panel)],false,[],"quinn")
		"lundy": show_panel("FRANK LUNDY",Lines.text("lundy_review"),[action("End conversation",close_panel)],false,[],"lundy")
		"rita": show_panel("RITA",Lines.text("rita_home")+"\n\n"+Lines.text("dexter_rita"),[action("End conversation",close_panel)],false,[],"rita")
		"interview_door":
			if office.toggle_interview(): audio.cue("doorClose_1" if is_zero_approx(office.get_node("InterviewDoor").rotation.y) else "door")
			else: notify("Step clear of the door swing before opening or closing it.")
		"go_home": show_panel("LEAVE MIAMI METRO", "Return to Dexter's apartment? Case progress and controls stay on this device.",[action("Go home",change_location.bind("apartment")),action("Stay at Metro",close_panel)])
		"return_metro": change_location("metro")
		"home_notes": show_notebook()
		"home_phone": show_panel("TELEPHONE", "No new messages. The missing-sample investigation is recorded in your notebook.",[action("Put down receiver",close_panel)])
		"file", "sample", "lab", "transfer", "access", "duty": open_document(id)
func progress(event: String) -> bool:
	if not state.advance(event):
		failed_interactions += 1
		return false
	stalled = 0.0
	search_distance = 0.0
	hint_tier = 0
	failed_interactions = 0
	persist_case()
	return true
func persist_case() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=state.save_to("user://case.json")
	record_storage_result("case",ok)
	save_warning = "" if ok else "Progress is session-only; storage write failed."
	if ok:reconcile_chapter_hook()
# Optional R3 guidance belongs to the current work session, not the rest
# of a player's investigation after they close the workstation.
func forensic_hint_active() -> bool:
	return location=="metro" and state.stage==5 and forensic_context and not forensics.submitted and is_instance_valid(player) and forensic_hint_anchor.distance_squared_to(player.position)<=9.0

func current_hint_topic() -> String:
	if forensic_hint_active():return "forensics"
	if location=="swamp":return "swamp"
	if location=="archive":return "archive"
	if story.available(state,wetland):return "story"
	if state.stage==5 and not wetland.completed:return "field"
	return "case"

func next_hint_panel() -> Dictionary:
	var topic := current_hint_topic()
	var key := HintGuidance.progress_key(self, topic)
	# Asking repeatedly within one task reveals more, but actual progress
	# or a different context starts a new hint sequence.
	if key != hint_progress_key:
		hint_tier=0
		hint_progress_key=key
	var panel := HintGuidance.content(self, topic, hint_tier)
	if topic!="archive":hint_tier=mini(hint_tier+1,2)
	return panel

func show_hint() -> void:
	if not settings.hints_enabled: notify("Harry hints are disabled in Settings.");return
	if finale_mode and finale.started and chapter_three_completed():finale_flow.resume();return
	if is_instance_valid(harry):remove_child(harry);harry.queue_free()
	harry=preload("res://scripts/harry_memory.gd").new();add_child(harry)
	if not harry.appear(player):remove_child(harry);harry.queue_free();harry=null;notify("Step into a clear space for Harry to appear. His guidance is still available.")
	var panel := next_hint_panel()
	show_panel(panel.title,panel.body,[action("Thanks, Dad",close_panel)])
func clear_high_graphics_toast() -> void:
	# These notices describe the previous High request, not story or evidence
	# progress. Clearing only these specific messages also fixes a stale success toast when
	# the player selects Low while the settings reader pauses toast expiry.
	if not is_instance_valid(toast) or toast.text not in [HIGH_PREPARING_TOAST,HIGH_READY_TOAST,HIGH_PREP_TIMEOUT_TOAST]:return
	notify("")

# A generation identifies the exact notice, so completion of a transition
# cannot erase a newer save/error/task message. Routine tips may yield to the
# real interaction prompt; ordinary notices/warnings retain their visibility.
func notify(message: String,routine:bool=false) -> int:
	toast_generation+=1
	toast_yields_to_prompt=routine
	toast.text=message
	toast_seconds=6.0 if not message.is_empty() else 0.0
	update_toast_visibility(0.0)
	position_toast()
	return toast_generation

func update_toast_visibility(delta:float) -> void:
	var reader_open:=is_instance_valid(modal) or is_instance_valid(forensic_screen)
	# Don't replay a stale routine tip after a reader or prompt. Important
	# notices keep their remaining time while reading, as before.
	if not reader_open or toast_yields_to_prompt:toast_seconds-=delta
	if toast_seconds<=0:toast.text=""
	toast.visible=not reader_open and not toast.text.is_empty() and not (toast_yields_to_prompt and prompt.visible)
func _input(event: InputEvent) -> void:
	if transitioning:return
	if is_instance_valid(forensic_screen):
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE:
			close_forensics();get_viewport().set_input_as_handled()
		return
	if is_instance_valid(cast_review):
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			close_cast_lineup()
			get_viewport().set_input_as_handled()
		return
	# Detect deliberate pointer/touch scrolling in the current reader before
	# GUI dispatch, without interpreting clicks on unrelated modal controls.
	if event is InputEventMouseButton and event.pressed:
		var reader:=modal_reader_scroll(modal)
		if is_instance_valid(reader) and reader.get_global_rect().has_point(event.position):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] or (event.button_index==MOUSE_BUTTON_LEFT and reader.get_v_scroll_bar().get_global_rect().has_point(event.position)):note_opening_reader_intent("scroll")
	elif event is InputEventScreenDrag:
		var reader:=modal_reader_scroll(modal)
		if is_instance_valid(reader) and reader.get_global_rect().has_point(event.position):note_opening_reader_intent("scroll")
	# A recorded modal owns both halves of the skip key, including held
	# key repeats, so the GUI cannot interpret an extra Space as acceptance.
	if event is InputEventKey and event.physical_keycode==KEY_SPACE and is_instance_valid(modal) and modal_speech_skip_reserved:
		if event.pressed and not event.echo and audio.voice.playing:audio.cancel_voice()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE and audio.voice.playing and (is_instance_valid(modal) or KEY_SPACE not in settings.bindings.values()):
			audio.cancel_voice()
			get_viewport().set_input_as_handled()
			return
		if not pending_binding.is_empty():
			var key: int = event.physical_keycode
			var target := pending_binding
			pending_binding = ""
			if key == KEY_ESCAPE: show_bindings("Change cancelled.",bindings_page)
			elif event.ctrl_pressed or event.alt_pressed or event.meta_pressed: show_bindings("System shortcuts cannot be assigned.",bindings_page)
			else: choose_binding(target,key)
			get_viewport().set_input_as_handled()
			return
		if playing and player.browser_input_focused and is_instance_valid(modal) and active_dialog in NOTEBOOK_DIALOGS and event.is_action_pressed("notebook") and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and event.physical_keycode not in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END,KEY_PAGEUP,KEY_PAGEDOWN]:
			close_panel()
			get_viewport().set_input_as_handled()
			return
		if scroll_modal_reader(event):
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode==KEY_TAB and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:note_opening_reader_intent("focus")
		if event.physical_keycode == KEY_ESCAPE:
			if finale_flow.courtroom_review>0:finale_flow.end_courtroom_review();get_viewport().set_input_as_handled();return
			if finale_review_from_title:show_main_menu();get_viewport().set_input_as_handled();return
			match active_dialog:
				"PAUSED": close_panel()
				"LOCATION DIRECTORY": show_pause()
				"AUDIO SETTINGS", "KEYBINDINGS": show_settings()
				"SWAP CONTROLS?": show_bindings("Change cancelled.",bindings_page)
				"HOW TO INVESTIGATE":
					if playing: show_pause()
					else: show_main_menu()
				"SETTINGS":
					if playing: show_pause()
					else: show_main_menu()
				"ASSET CREDITS": show_about()
				"EPILOGUE / ON THE RECORD", "EPILOGUE / A PRIVATE DEBT":
					if playing:show_pause()
					else:show_main_menu()
				"ABOUT THE PREVIEW", "REOPEN THE CASE?", "ARCHIVE STEALTH EXERCISE": show_main_menu()
				_:
					if playing: show_pause()
			get_viewport().set_input_as_handled()
func _unhandled_input(event: InputEvent) -> void:
	if transitioning or not playing or not player.browser_input_focused or is_instance_valid(finale_stage) or is_instance_valid(modal) or is_instance_valid(cast_review) or is_instance_valid(forensic_screen): return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and player.active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("interact"):
		var hit: Dictionary = player.focus_hit()
		if not hit.is_empty(): interact(hit.id)
		else: failed_interactions += 1
	if event.is_action_pressed("notebook"): show_notebook()
	if event.is_action_pressed("hint"): show_hint()
# The notebook compares accounts; the physical apartment notes handle
# assessment and preparation. The callback introduces each valid source.
func story_objective() -> String:
	var home:=location=="apartment"
	if story.ended:return "Case complete. Free to revisit your records."
	if not story.outcome.is_empty():
		if "batista" not in story.reactions:return "Return to Miami Metro to speak to Batista." if home else "Speak to Batista about the interview."
		if "rita" not in story.reactions:return "Check in with Rita by the lounge entrance." if home else "Return home and check in with Rita."
		return "Open your personal notes to close the evening. Read the PERSONAL NOTES holder on the writing desk." if home else "Return home to review your personal notes."
	if not story.approach.is_empty():
		return "Return to Miami Metro for the arranged interview." if home else "Meet Quinn in the southeast interview room."
	if story.compared:
		if story.reviewed:return "Prepare for the interview in your personal notes. Read the PERSONAL NOTES holder on the writing desk." if home else "Return home to prepare for the interview in your personal notes."
		return "Review your interpretation in your personal notes. Read the PERSONAL NOTES holder on the writing desk." if home else "Return home to review your interpretation in your personal notes."
	if story.evidence.is_empty():return "Return to Miami Metro to check in with Batista." if home else "Check in with Batista in the bullpen about the follow-up."
	if story.evidence.size()==story.definition.documents.size():return "Compare the collected accounts in the story notebook."
	# Name the interaction targets, but not the contents or conclusions.
	if home:
		if "voicemail" not in story.evidence:return "Listen to the answering machine (telephone on the right side of the writing desk)."
		return "Return to Miami Metro for the remaining accounts."
	if "trace_review" not in story.evidence:return "Review RETAINED RECORDS on the west laboratory bench."
	if "quinn_account" not in story.evidence:return "Speak with Quinn about the callback."
	return "Return home to listen to the answering machine."

func original_case_objective(home: bool = false) -> String:
	# A premature trip home should not erase the active custody or field task.
	if state.stage==5:
		if wetland.finding and not wetland.completed:
			if not state.hook_choice.is_empty() and not wetland.p06_inferred:return "Connect P-06 with the field register in the notebook."
			return "Return to Miami Metro to file the field follow-up with Batista." if home else "File the field follow-up with Batista."
		if wetland.lead_ready(state):
			return "Return to Miami Metro to review the Mile Nine travel briefing." if home else "Review the Mile Nine travel briefing."
		return "Return to Miami Metro to read the field-origin record on the west lab bench." if home else "Read the field-origin record at the upright FIELD ORIGIN SUPPLEMENT holder on the west lab bench."
	if state.accused and not state.corrected:
		return "Return to Miami Metro to revisit the evidence for your correction." if home else "Revisit the record before closing the case."
	if state.stage==4:
		return "Return to Miami Metro to submit your supported finding." if home else "Submit your supported finding."
	if state.stage==3:
		return "Review your comparisons in the notebook, then return to Miami Metro." if home else "Review your comparisons in the notebook."
	if state.stage==0:
		return "Return to Miami Metro to begin with the case file." if home else "Begin with the case file."
	# Suggest one currently relevant source without enforcing an order or
	# disclosing the content of a record the player has not collected yet.
	var lead: String="Compare the collected records in the notebook."
	if "file" not in state.evidence:lead="Read the case file on Dexter's desk."
	elif "sample" not in state.evidence:lead="Read the INTAKE RECEIPT on Masuka's desk (aim down at the document, not the colleague)."
	elif "lab" not in state.evidence:lead="Read the analysis report on the west laboratory bench."
	elif "transfer" not in state.evidence:lead="Read the COLD STORAGE TRANSFER holder on the bullpen desk nearest the lab divider."
	elif "debra" not in state.evidence and "doakes" not in state.evidence:lead="Speak to Debra or Doakes in the bullpen."
	return "Return to Miami Metro. Suggested lead: "+lead if home else "Suggested lead: "+lead

func optional_metro_objective() -> String:
	# Optional personal stories do not replace, advance, or rewrite the main
	# investigation. Both tracks derive their instructions from saved records.
	if not playing or location!="metro" or state.stage!=5 or finale_mode or not checkpoint_read_failures.is_empty():return ""
	if knows.unreadable:return "Optional: Someone Knows - speak to Debra to retry its record."
	if not knows.finished:
		if knows.stance.is_empty():return "Optional: Someone Knows - talk to Debra in the bullpen (east desks)."
		if knows.plan.is_empty():return "Optional: Someone Knows - read Debra's receipt in the [%s] notebook." % settings.key_label("notebook")
		return "Optional: Someone Knows - return to Debra in the bullpen (east desks)."
	if after_hours.result=="complete":return ""
	return "Optional: A Case After Hours - "+preload("res://scripts/after_hours_flow.gd").objective_for(after_hours)

func mission_status() -> String:
	var review_status:=review_hud()
	if not review_status.is_empty():return review_status
	# Read the existing checkpoints; this display never changes the active
	# objective, reveals uncollected records or selects an interpretation.
	if finale_mode and finale.started and chapter_three_completed():
		var objective: String
		if finale.compared:objective="Review the current decision in the Last Ledger notebook."
		else:
			var count: int=finale.evidence.size()
			var lead: String="Compare the collected sources in the Last Ledger notebook."
			if location=="apartment" and "account" not in finale.evidence:lead="Check the answering machine."
			elif "referral" not in finale.evidence:lead="Return to Miami Metro and speak to Batista." if location!="metro" else "Speak to Batista about the harbor referral."
			elif "ledger" not in finale.evidence:lead="Return to Metro for RETAINED LEDGER on the west lab bench." if location!="metro" else "Review RETAINED LEDGER on the west laboratory bench."
			elif "account" not in finale.evidence:lead="Return home to check the answering machine."
			objective="%s (%d / 3)" % [lead,count]
		if not finale.route.is_empty():objective="Continue the Last Ledger decision from Pause or the notebook."
		if campaign_completed():objective="The Last Ledger is complete. Revisit your records or return to title."
		var heading:String={"metro":"MIAMI METRO","apartment":"DEXTER'S APARTMENT","swamp":"MILE NINE","archive":"ARCHIVE EXERCISE"}.get(location,location.to_upper())
		return heading+" / THE LAST LEDGER\n"+objective+hud_control_suffix("[%s] Notebook / Esc Pause / [%s] Interact" % [settings.key_label("notebook"),settings.key_label("interact")])
	var controls := "[%s] Notebook / Esc Pause%s" % [settings.key_label("notebook")," / [%s] Ask Dad" % settings.key_label("hint") if settings.hints_enabled and hint_available() else ""]
	var title := "MIAMI METRO / THE MISSING SAMPLE"
	var objective := ""
	if location=="archive":
		return "ARCHIVE EXERCISE / "+("RETURN RECORD TO INTAKE" if social.exercise_carried else "SECURE THE DECOY RECORD")+"\nSouth intake is public. Beyond the line, use cover."+hud_control_suffix("Esc Pause / [%s] Interact" % settings.key_label("interact"))
	if location=="swamp":
		title="MILE NINE / FIELD FOLLOW-UP"
		controls="[%s] Notebook%s / Esc Pause" % [settings.key_label("notebook")," / [%s] Harry" % settings.key_label("hint") if settings.hints_enabled else ""]
		if wetland.completed:objective="Follow-up filed. Return when ready."
		elif wetland.finding:objective="Connect P-06 in the field notebook before filing." if not state.hook_choice.is_empty() and not wetland.p06_inferred else "Return to Miami Metro to file the follow-up."
		elif wetland.compared:
			objective="Review the screening note before revising your finding." if wetland.premature and "screening" not in wetland.evidence else "Review your findings in the notebook."
		elif "cooler_tag" in wetland.evidence and "survey_log" in wetland.evidence:objective="Compare the collected records in the field notebook."
		elif "survey_log" in wetland.evidence:objective="Review the west trail cooler tag."
		elif wetland.escorted:objective="Supervised east bank access granted. Read the survey log." if "cooler_tag" in wetland.evidence else "Supervised bank access granted. Check the west trail cooler tag and survey log."
		elif "cooler_tag" in wetland.evidence:objective="Request access at the boardwalk East Bank sign; read the survey log."
		else:objective="Check the west trail cooler tag. Request supervised access at the boardwalk sign."
	elif location=="apartment":
		title="DEXTER'S APARTMENT"
		if story.available(state,wetland):objective=story_objective()
		else:objective=original_case_objective(true)
	elif story.available(state,wetland):
		title="MIAMI METRO / THE SECOND SIGNATURE"
		objective=story_objective()
	else:
		if state.stage==5:title="MIAMI METRO / THE MISSING SAMPLE FILED"
		objective=original_case_objective()
	var optional := optional_metro_objective()
	if not optional.is_empty():objective="Main case: "+objective+"\n"+optional
	return title+"\n"+objective+hud_control_suffix(controls+" / [%s] Interact" % settings.key_label("interact"))

# Mirror the existing physical document dispatch in its label. This does not
# choose a story route, collect a document or change any prerequisites.
func lab_record_kind() -> String:
	if finale_mode and finale.started and chapter_three_completed() and finale.ending.is_empty() and (finale.route.is_empty() or "ledger" in finale.evidence):return "ledger"
	if "callback" in story.evidence:return "retained"
	return "analysis"

func intake_receipt_pending() -> bool:
	return state.stage<3 and not (state.accused and not state.corrected) and state.has("file") and not state.has("sample")

func route_interaction_label(hit: Dictionary) -> String:
	match str(hit.get("id","")):
		"file":
			if state.has("file"):return "Review recorded chain-of-custody file"
		"sample":return "Review recorded intake receipt" if state.has("sample") else "Read intake receipt"
		"masuka":
			if intake_receipt_pending():return "Talk to Masuka (receipt on desk)"
		"lab":
			match lab_record_kind():
				"ledger":return "Review retained harbor ledger"
				"retained":return "Review retained laboratory records"
				_:return "Read analysis bench report"
		"lab_microscope":return "Use optional R3 optical bench" if state.stage==5 else "Use optical bench (optional calibration)"
		"trace_packet":return "Examine optional retained R3 packet" if state.stage==5 else "Examine sealed packet (optional)"
		"lab_computer":
			if review_entry_active=="calibration-review" and review_entry_matches(review_entry_active):return "Use laboratory computer (Calibration Review)"
			return "Use laboratory computer (optional R3 records)" if state.stage==5 else "Use laboratory computer (optional)"
		"wetland_escort":return "Review supervised bank access" if wetland.escorted else "Request supervised bank access"
	return str(hit.get("label",""))

func sync_route_guidance() -> void:
	if not is_instance_valid(office):return
	if location=="metro" and office.has_method("set_lab_record_label"):
		var kind:=lab_record_kind()
		office.set_lab_record_label("RETAINED\nLEDGER" if kind=="ledger" else "RETAINED\nRECORDS" if kind=="retained" else "ANALYSIS\nREPORT")
	elif location=="swamp" and office.has_method("set_access_guidance"):
		office.set_access_guidance(wetland.escorted)

func _process(delta: float) -> void:
	if not is_instance_valid(player): return
	refresh_high_scene()
	tick_adaptive_graphics()
	if playing and not is_instance_valid(modal) and not is_instance_valid(cast_review) and not is_instance_valid(forensic_screen):
		if forensic_context and not forensic_hint_active():
			forensic_context=false
			hint_tier=0
		stalled += delta
		search_distance += player.velocity.length()*delta
	sync_route_guidance()
	var hit: Dictionary = player.focus_hit() if player.active else {}
	var next_prompt := "[%s] %s" % [settings.key_label("interact"),route_interaction_label(hit)] if not hit.is_empty() else ""
	if prompt.text != next_prompt:
		prompt.text = next_prompt
		layout_hud_label(prompt,800,200)
		position_hud_overlays()
	prompt.visible = not hit.is_empty()
	crosshair.visible = player.active
	status.visible = player.active
	var next_status := mission_status()
	if not player.browser_input_focused:next_status+="\nKeyboard not focused: Tab back or click game."
	if status.text != next_status:
		status.text = next_status
		layout_hud_label(status,870,260)
		if not voice_subtitle.text.is_empty(): position_toast()
	if not is_instance_valid(finale_stage) and location=="swamp" and office.initialized:office.update_audio(delta,player.active,1.0)
	audio.tick(delta,player.active,player.velocity.length()>.3,player.crouched,(location in ["archive","swamp"] and office.initialized and office.guard.awareness>10) or active_dialog.begins_with("INTERVIEW /"))
	refresh_voice_subtitle()
	browser_elapsed += delta
	if browser_elapsed >= 0.1:
		browser_elapsed = 0.0
		sync_browser(active_dialog)
	# The objective and live prompt retain priority over routine notices.
	update_toast_visibility(delta)
	position_hud_overlays()

func sync_browser(dialog: String) -> void:
	active_dialog = dialog
	if not OS.has_feature("web"): return
	# Read-only browser metadata makes canvas state identifiable to assistive
	# tooling and integration tests without exposing state-changing commands.
	var snapshot := JSON.stringify({"stage":state.stage,"choices":visible_choices,"body":visible_body,"dialog":dialog,"interact":settings.key_label("interact"),"position":[player.position.x,player.position.y,player.position.z],"yaw":player.yaw,"pitch":player.pitch,"location":location,"evidence":state.evidence,"comparisons":state.comparisons,"trust":state.trust,"accused":state.accused,"corrected":state.corrected,"fps":Performance.get_monitor(Performance.TIME_FPS)})
	var identified: Dictionary = JSON.parse_string(snapshot)
	identified["camera_position"]=[player.camera.global_position.x,player.camera.global_position.y,player.camera.global_position.z]
	var view_size:=get_viewport().get_visible_rect().size
	var reticle_center:=crosshair.get_global_rect().get_center()
	var ray_center:Vector2=player.camera.unproject_position(player.camera.global_position-player.camera.global_basis.z*3.0)
	identified["viewport_geometry"]={"logical_size":[view_size.x,view_size.y],"reticle":[reticle_center.x,reticle_center.y],"ray":[ray_center.x,ray_center.y],"prompt_x":prompt.get_global_rect().get_center().x,"subtitle_x":voice_subtitle.get_global_rect().get_center().x,"modal":[modal.position.x,modal.position.y,modal.size.x,modal.size.y] if is_instance_valid(modal) else []}
	identified["crouched"]=player.crouched
	identified["third_person"]=player.third_person
	identified["avatar_visible"]=player.cast.visible
	identified["lean"]=player.lean
	identified["social"]=social.record()
	identified["wetland"]=wetland.record()
	identified["story"]=story.record()
	identified["finale"]=finale.record()
	identified["finale_scene"]=finale_scene_kind
	identified["finale_mode"]=finale_mode
	identified["finale_camera"]=str(get_viewport().get_camera_3d().name) if is_instance_valid(finale_stage) and is_instance_valid(get_viewport().get_camera_3d()) else ""
	identified["relationships"]=relationships.record()
	identified["routines"]=routines.snapshot() if is_instance_valid(routines) else {}
	identified["harry"]={"visible":is_instance_valid(harry) and not harry.dismissing,"opacity":harry.opacity if is_instance_valid(harry) else 0,"position":[harry.global_position.x,harry.global_position.y,harry.global_position.z] if is_instance_valid(harry) else []}
	identified["live_nodes"]=get_tree().get_node_count()
	identified["last_blocker"]=player.get_meta("last_blocker","")
	identified["player_active"]=player.active
	identified["hud"]=status.text if status.visible else ""
	identified["interact_prompt"]=prompt.text if prompt.visible else ""
	identified["toast"]=toast.text if toast.visible else ""
	var detail_metrics:=high_pack_metrics()
	var active_pack:=current_high_pack()
	identified["browser_compatibility"]={"engine_family":browser_engine_family,"webkit_mode":webkit_compatibility_mode,"startup_msaa":browser_startup_msaa,"project_msaa":browser_project_msaa,"viewport_msaa":int(get_viewport().msaa_3d),"graphics_mode":settings.requested_graphics_mode(),"high_unavailable_reason":high_unavailable_reason(),"high_pack_scope":active_high_scope,"high_pack_status":active_pack.status if is_instance_valid(active_pack) else "idle","high_pack_status_by_scene":detail_metrics.statuses,"high_pack_requests_by_scene":detail_metrics.requests_by_scene,"high_decodes_by_scene":detail_metrics.decodes_by_scene,"high_pack_requests":detail_metrics.requests,"high_decodes":detail_metrics.decodes,"high_visuals_active":high_visuals_active(),"high_preparing":high_preparing,"high_preparation_ms":high_preparation_ms,"high_warmup_peak_ms":high_warmup_peak_ms,"high_gameplay_peak_ms":high_gameplay_peak_ms,"high_asset_load_ms":detail_metrics.load_ms,"effective_graphics_mode":effective_graphics_mode(),"renderer_capability":browser_auto_budget.capability if browser_engine_family!="native" else "native","auto_locked":browser_auto_budget.locked,"world_scale":get_viewport().scaling_3d_scale,"shadow_atlas":get_viewport().positional_shadow_atlas_size,"shadows":GraphicsProfile.shadow_state(finale_stage if is_instance_valid(finale_stage) else office)}
	identified["keyboard_focused"]=player.browser_input_focused
	if active_dialog in ["SETTINGS","AUDIO SETTINGS","KEYBINDINGS"]:
		var back_action:=modal.find_child("SettingsBackAction",true,false) as Button
		if is_instance_valid(back_action):
			var b:=back_action.get_global_rect();var panel:=modal.get_global_rect();var viewport_rect:=get_viewport().get_visible_rect()
			identified["settings_back"]={"label":back_action.text,"visible":panel.encloses(b) and viewport_rect.encloses(b),"shortcut":"Escape"}
	if active_dialog=="SETTINGS":
		var focus_owner:=get_viewport().gui_get_focus_owner()
		var reader:=modal_reader_scroll(modal)
		var visible_in_reader:=false
		if is_instance_valid(reader) and focus_owner is Button:
			var b:=focus_owner.get_global_rect()
			var r:=reader.get_global_rect()
			visible_in_reader=b.position.y>=r.position.y-1 and b.end.y<=r.end.y+1
			if focus_owner.name=="SettingsBackAction":visible_in_reader=modal.get_global_rect().encloses(b) and get_viewport().get_visible_rect().encloses(b)
		identified["settings_focus"]={"label":focus_owner.text if focus_owner is Button else "","visible":visible_in_reader}
		var feedbacks:=modal.find_children("SettingsHighFeedback","Label",true,false)
		var feedback_visible:=false
		var feedback_text:=""
		if feedbacks.size()==1 and is_instance_valid(reader):
			var label:Label=feedbacks[0]
			var f:=label.get_global_rect();var r:=reader.get_global_rect()
			feedback_text=label.text
			feedback_visible=label.is_visible_in_tree() and f.position.y>=r.position.y-1 and f.end.y<=r.end.y+1
		identified["settings_high_feedback"]={"text":feedback_text,"visible":feedback_visible}
		var high_choice:=modal.find_child("SettingsHighChoice",true,false) as Button
		if is_instance_valid(high_choice) and is_instance_valid(reader):
			var box:=high_choice.get_global_rect();var view:=reader.get_global_rect()
			identified["settings_high_choice"]={"label":high_choice.text,"disabled":high_choice.disabled,"focusable":high_choice.focus_mode!=Control.FOCUS_NONE,"visible":box.position.y>=view.position.y-1 and box.end.y<=view.end.y+1}
	identified["forensics"]=forensics.record()
	identified["audio"]=audio.diagnostics()
	if is_instance_valid(dialogue_reader_actor) and is_instance_valid(modal):
		var head:=projected_dialogue_head(dialogue_reader_actor)
		identified["dialogue_layout"]={"actor":dialogue_reader_actor.get_meta("cast_id",""),"side":dialogue_reader_side,"head":[head.x,head.y],"reader":[modal.position.x,modal.position.y,modal.size.x,modal.size.y],"caption_overlay":voice_subtitle.visible,"transcript":dialogue_transcript_caption,"camera_adjusted":is_instance_valid(dialogue_camera) or is_instance_valid(interview_presentation_camera)}
		if is_instance_valid(interview_presentation_camera):
			var witness_head:=projected_dialogue_head(in_person_actor("lundy"))
			identified["dialogue_layout"]["witness_head"]=[witness_head.x,witness_head.y]
	# Visible rectangles support actual pointer accessibility verification;
	# metadata never dispatches a choice or changes focus/scroll/records.
	if is_instance_valid(modal) and modal.get_meta("reader_layout","")=="dialogue":
		var reader:=modal_reader_scroll(modal)
		var actions:Array=[]
		var viewport_size:=get_viewport().get_visible_rect().size
		for button:Button in modal.find_children("*","Button",true,false):
			var r:=button.get_global_rect()
			var clip:=reader.get_global_rect() if is_instance_valid(reader) and reader.is_ancestor_of(button) else modal.get_global_rect()
			actions.append({"label":button.text,"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"visible":clip.grow(1).encloses(r),"focused":button.has_focus()})
		identified["dialogue_actions"]={"viewport":[viewport_size.x,viewport_size.y],"buttons":actions}
		var alert:=modal.find_child("DialogueSaveWarning",true,false) as Label
		if is_instance_valid(alert):
			var rect:=alert.get_global_rect()
			identified["dialogue_actions"]["save_warning"]={"text":alert.text,"rect":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"visible":modal.get_global_rect().grow(1).encloses(rect)}
	identified["workstation"]=forensic_screen.snapshot() if is_instance_valid(forensic_screen) else {}
	# Read-only presentation data for the actual browser HUD acceptance.
	if is_instance_valid(detection_panel):
		identified["detection_indicator"]={"visible":detection_panel.visible,"title":detection_text.text if detection_panel.visible else "","detail":detection_detail.text if detection_panel.visible else ""}
		if location in ["archive","swamp"] and office.initialized and is_instance_valid(office.guard.label):
			identified["detection_indicator"]["world_label_visible"]=office.guard.label.visible
	identified["performance"]={"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"objects":Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),"process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000,"physics_ms":Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000,"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}
	identified["doakes_visible"]=observer.sensor.can_see if is_instance_valid(observer) else false
	if location in ["archive","swamp"] and office.initialized:
		var guard=office.guard
		identified["guard"]={"position":[guard.position.x,guard.position.y,guard.position.z],"yaw":guard.rotation.y,"mode":guard.mode,"awareness":guard.awareness,"visible":guard.sensor.can_see,"last_known":[guard.sensor.last_known_position.x,guard.sensor.last_known_position.y,guard.sensor.last_known_position.z],"rays":guard.sensor.ray_count,"paths":office.navigation.path_requests,"path_failures":guard.failures_to_path}
	snapshot=JSON.stringify(identified)
	# Reuse the DOM interface instead of compiling a new eval script every 100ms.
	if browser_canvas==null:browser_canvas=JavaScriptBridge.get_interface("document").getElementById("canvas")
	browser_canvas.setAttribute("data-game-state",snapshot)
	browser_canvas.setAttribute("aria-label","Homicidal Tendencies: "+dialog)

func hint_available() -> bool:
	return stalled >= 60 and (search_distance > 8 or failed_interactions >= 2)

# Only change the initial view when the actual story objective is the notes:
# the normal entry position, collision, reach and explicit choices remain.
func apartment_notes_due() -> bool:
	if finale_mode or not story.available(state,wetland) or story.ended:return false
	if not story.outcome.is_empty():return "batista" in story.reactions and "rita" in story.reactions
	return story.compared and story.approach.is_empty()

func change_location(destination: String) -> void:
	if is_instance_valid(finale_stage):return
	if destination not in ["metro","apartment","archive","swamp"]: return
	if destination=="swamp" and not wetland.lead_ready(state):return
	if transitioning:return
	transitioning=true;player.active=false
	forensic_context=false
	hint_tier=0
	if is_instance_valid(harry):remove_child(harry);harry.queue_free();harry=null
	if is_instance_valid(routines):remove_child(routines);routines.queue_free();routines=null
	audio.cue("door")
	close_panel(false)
	var travel_notice:=notify("Travelling to Mile Nine..." if destination=="swamp" else "Returning to "+destination.capitalize()+"...",true)
	if is_instance_valid(observer):remove_child(observer);observer.queue_free();observer=null
	remove_child(office)
	office.queue_free()
	location = destination
	if destination!="metro":review_entry_active="";review_entry_pending=""
	audio.set_room(location)
	var scene_path="res://scripts/wetland.gd" if destination=="swamp" else "res://scripts/archive_exercise.gd" if destination=="archive" else "res://scripts/apartment.gd" if destination=="apartment" else "res://scripts/office.gd"
	office = load(scene_path).new()
	office.name="ArchiveExercise" if destination=="archive" else "Office" if destination=="metro" else "Apartment"
	add_child(office)
	apply_stage_graphics(office)
	refresh_high_scene()
	player.position = Vector3(-6,.1,4.8) if destination=="archive" else Vector3(-5.5,.1,5.4) if destination == "apartment" else Vector3(3.6,.1,9.5)
	if destination=="swamp":player.position=Vector3(0,.2,12)
	player.velocity = Vector3.ZERO
	player.yaw = 0
	player.pitch = -.25 if destination=="apartment" and apartment_notes_due() else -.15
	player.set_crouched(false)
	if destination in ["archive","swamp"]:
		await office.initialize(player,social)
		if is_instance_valid(office) and location=="archive":office.guard.caught.connect(exercise_caught)
		if is_instance_valid(office) and location=="swamp":office.guard.caught.connect(wetland_caught)
	else:
		story_flow.stage_meeting()
		setup_routines()
		setup_observer()
	if destination!="archive":wetland.location=destination;persist_wetland()
	# Arrival replaces the status text immediately. Leave any newer warning
	# issued during initialization/persistence untouched.
	if toast_generation==travel_notice:notify("")
	transitioning=false
	close_panel()

func setup_observer() -> void:
	if location!="metro":return
	for actor in get_tree().get_nodes_in_group("miami_metro_cast"):
		if office.is_ancestor_of(actor) and actor.get_meta("cast_id","")=="doakes":
			observer=preload("res://scripts/doakes_observer.gd").new()
			observer.target=player;observer.actor=actor;observer.record=social;observer.case_state=state
			observer.previous_serial=player.suspicious_actions
			observer.changed.connect(persist_social)
			add_child(observer)
			break
func setup_detection() -> void:
	detection_panel=PanelContainer.new();detection_panel.position=Vector2(985,22);detection_panel.custom_minimum_size=Vector2(425,100)
	var style := StyleBoxFlat.new();style.bg_color=Color("172d30");style.content_margin_left=16;style.content_margin_right=16;style.content_margin_top=12;style.content_margin_bottom=12
	detection_panel.add_theme_stylebox_override("panel",style);detection_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE;canvas.add_child(detection_panel)
	var column := VBoxContainer.new();detection_panel.add_child(column)
	detection_text=Label.new();detection_text.add_theme_font_size_override("font_size",20);column.add_child(detection_text)
	detection_bar=ProgressBar.new();detection_bar.custom_minimum_size=Vector2(385,12);detection_bar.show_percentage=false;column.add_child(detection_bar)
	detection_detail=Label.new();detection_detail.add_theme_font_size_override("font_size",16);detection_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(detection_detail)
	detection_panel.visible=false
func _physics_process(delta: float) -> void:
	if not checkpoint_read_failures.is_empty() or is_instance_valid(finale_stage):return
	# A persisted narrative decision establishes scrutiny without replaying one-off penalties.
	if story.rash:social.scrutiny=maxf(social.scrutiny,.5)
	if story.outcome=="leverage":
		social.scrutiny=maxf(social.scrutiny,1.0 if story.repaired else 2.0)
		if location=="metro":social.suspicion=maxf(social.suspicion,10.0 if story.repaired else 30.0)
	if player==null:return
	var active: bool=playing and player.active and not is_instance_valid(modal) and not is_instance_valid(cast_review)
	if is_instance_valid(routines):
		routines.enabled=active
		offer_elapsed+=delta if active else 0
		if offer_elapsed>=12 and routines.ready_for_work:
			offer_elapsed=0;reactions.offer_nearby()
	if is_instance_valid(observer):observer.enabled=active
	if location=="archive" and office.initialized:
		office.guard.enabled=active and not social.exercise_caught
		if active and office.guard.awareness>.05 and not social.exercise_seen:
			social.exercise_seen=true;social.dirty=true;persist_social()
	if location=="swamp" and office.initialized:
		office.guard.enabled=active
		if wetland.escorted and not office.guard.authorized:
			office.guard.authorized=true;office.guard.awareness=0;office.guard.change_mode("Returning")
			office.guard.refresh_status_label()
		if active and office.guard.awareness>.05 and not wetland.seen:wetland.seen=true;persist_wetland()
	if active and social.question_pending and not question_announced and location=="metro":
		question_announced=true;notify("Doakes wants an explanation. Speak with him; the case remains available.")
	if not social.question_pending:question_announced=false
	social_save_elapsed+=delta
	if social_save_elapsed>5:
		social_save_elapsed=0
		if social.dirty:persist_social()
	update_detection(active)
func update_detection(active: bool) -> void:
	detection_panel.visible=false
	if not active:return
	if location in ["archive","swamp"] and office.initialized:
		# The field objective/sign already describe authorized access. A
		# transient Returning pose must not show an unrelated observer alert.
		if location=="swamp" and wetland.escorted:return
		var guard=office.guard
		if guard.awareness<=.05 and guard.mode in ["Patrolling","Observing"]:return
		detection_panel.visible=true;detection_bar.value=guard.awareness
		detection_text.text="OBSERVER / %s / %d%%" % [guard.mode.to_upper(),roundi(guard.awareness)]
		detection_detail.text="In view - reach cover before 100%." if guard.sensor.can_see else "Out of view - observer checks the last seen area."
		if location=="swamp":
			detection_text.text="QUINN / %s / %d%%" % [guard.mode.to_upper(),roundi(guard.awareness)]
			detection_detail.text="Supervised access required. Request it at the East Bank sign or speak to Quinn."
		if location=="archive" and guard.sensor.can_see and player.position.z>=1 and guard.mode not in ["Alerted","Pursuing"]:detection_detail.text="Public intake - suspicion eases while the observer finishes checking."
	elif location=="metro" and (social.question_pending or (social.suspicion>1 and is_instance_valid(observer) and observer.sensor.can_see)):
		detection_panel.visible=true;detection_bar.value=social.suspicion
		detection_text.text="DOAKES / %s / %d%%" % ["QUESTIONING" if social.question_pending else "SUSPICIOUS",roundi(social.suspicion)]
		detection_detail.text="Scrutiny %.1f / 5. Explain your work or return to legitimate tasks." % social.scrutiny
func persist_social() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=social.save_to()
	record_storage_result("social",ok)
	social_warning="" if ok else "Suspicion/exercise changes are session-only; storage write failed."
	if not social_warning.is_empty():notify(social_warning)
func open_forensics(page: String="records", physical_computer:bool=false) -> void:
	audio.cancel_voice(); audio.cue("computer" if page=="records" else "scope")
	close_panel(false);close_forensics(false)
	calibration_context=physical_computer and calibration_available()
	forensic_context=location=="metro" and state.stage==5 and not forensics.submitted
	forensic_hint_anchor=player.position
	hint_tier=0
	player.active=false;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	forensic_screen=preload("res://scripts/forensic_workspace.gd").new()
	canvas.add_child(forensic_screen);forensic_screen.initialize(self,forensics,page)
	sync_browser("FORENSICS / "+page.to_upper())
func close_forensics(resume_game: bool=true) -> void:
	if is_instance_valid(forensic_screen):canvas.remove_child(forensic_screen);forensic_screen.queue_free()
	forensic_screen=null
	if resume_game:close_panel()
# The optional archive record is independent. Its unreadable data never
# blocks the existing campaign, and is not overwritten by a generic retry.
func calibration_available()->bool:
	return playing and location=="metro" and state.stage==5 and not finale_mode and checkpoint_read_failures.is_empty()
func open_calibration_review()->void:
	if not calibration_available() or not calibration_context:return
	close_forensics(false)
	forensic_context=false
	calibration_flow.overview()
func load_calibration_review(prefix:String="user://") -> void:
	var path:=prefix+"calibration.json"
	var candidate=preload("res://scripts/calibration_state.gd").new()
	var presence:=CheckpointIO.record_presence(path,candidate.KEY if prefix=="user://" else "",false)
	if presence!="missing" and (presence!="present" or not candidate.load_from(path)):
		calibration_read_warning="OPTIONAL RECORD WARNING: The calibration review could not be loaded. Existing campaign records are unaffected. Retry loading before editing this review."
		return
	calibration=candidate;calibration_flow.state=calibration
	calibration_read_warning="";calibration_save_warning="";calibration_dirty=false
func persist_calibration(prefix:String="user://") -> bool:
	if not calibration_read_warning.is_empty():return false
	var ok:bool=calibration.save_to(prefix+"calibration.json")
	calibration_dirty=not ok
	calibration_save_warning="" if ok else "OPTIONAL RECORD WARNING: The review is session-only. Retry saving before closing."
	return ok

func persist_forensics() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=forensics.save_to()
	record_storage_result("forensics",ok)
	forensic_warning="" if ok else "Laboratory findings are session-only; storage write failed."
	if not forensic_warning.is_empty():notify(forensic_warning);return
	reconcile_forensic_consequences()
func reconcile_forensic_consequences(persist_records: bool=true) -> void:
	var changed:=false
	for event in ["returned","corrected"]:
		if (event=="returned" and not forensics.rejected) or (event=="corrected" and not forensics.corrected):continue
		for id in ["batista","masuka"]:
			changed=relationships.respond(id+":forensic_"+event,event=="corrected") or changed
		if social.forensic_result(event) and persist_records:persist_social()
	if changed and persist_records:reactions.persist()
func forensic_conversation(id: String) -> void:
	var text: String
	if forensics.corrected:text=Lines.text(id+"_lab_corrected")
	elif forensics.rejected:text=Lines.text(id+"_lab_rejected")
	elif forensics.submitted:text=Lines.text(id+"_lab_submitted")
	else:text={"masuka":Lines.text("masuka_pending_lab"),"batista":Lines.text("batista_pending_lab"),"debra":Lines.text("debra_pending_lab"),"doakes":Lines.text("doakes_pending_lab")}[id]

	show_panel(id.to_upper()+" / R3 ADDENDUM",text,[action("Review laboratory comparisons",open_forensics.bind("report")),action("End conversation",close_panel)],false,[],id)
func discuss_doakes() -> void:
	social.question_pending=true
	var choices=[action("Brush off Doakes's question",answer_doakes.bind(false))]
	if not state.evidence.is_empty():choices.push_front(action("Explain the recorded case work",answer_doakes.bind(true)))
	choices.append(action("Return to conversation",talk.bind("doakes")))
	show_panel("DOAKES / PROFESSIONAL SCRUTINY",Lines.text("doakes_scrutiny")+"\n\nA documented explanation can calm the conversation. It does not erase an outstanding allegation or Batista's report requirements.",choices,false,[],"doakes")
func answer_doakes(explain_work: bool) -> void:
	if explain_work and state.evidence.is_empty():return
	social.answer(explain_work);persist_social()
	show_panel("DOAKES / RESPONSE",Lines.text("doakes_satisfied") if explain_work else Lines.text("doakes_unsatisfied"),[action("End conversation",close_panel)],false,[],"doakes")
func exercise_brief() -> void:
	if not checkpoint_read_failures.is_empty():show_main_menu();return
	var text="OPTIONAL ARCHIVE OBSERVATION EXERCISE\n\nSecure the sealed decoy record at the north desk, then return it to intake in the south. Quinn is acting as the observer. South of the marked line is the public intake area. Beyond it, stay out of his sight: west cabinets give tall cover; east counters require timing and crouching. Watch his facing, break line of sight and use the existing peek/camera controls.\n\nAt 100% he alerts and follows his last sighting. If he reaches you, the exercise halts and you can retry. This does not change Missing Sample evidence or Batista trust. Patrols restart on entry; your record and any secured file remain saved."
	if social.exercise_carried:text+="\n\nSaved objective: the decoy record is already secured. Return it to intake."
	if social.exercise_completed:text+="\n\nPrevious completion recorded / "+("unobserved" if social.exercise_unobserved else "observed")
	var fresh: bool=social.exercise_caught or (social.exercise_completed and not social.exercise_carried)
	show_panel("ARCHIVE STEALTH EXERCISE",text,[action("Retry exercise" if social.exercise_caught else "Enter exercise",enter_exercise.bind(fresh)),action("Back",show_main_menu)])
func enter_exercise(retry: bool=false) -> void:
	if retry:
		social.exercise_carried=false;social.exercise_seen=false;social.exercise_caught=false;social.dirty=true;persist_social()
	playing=true
	change_location("archive")
func exercise_caught() -> void:
	if social.exercise_caught:return
	social.exercise_caught=true;social.exercise_carried=false;social.exercise_seen=true;social.exercise_catches+=1;social.dirty=true;persist_social()
	show_panel("EXERCISE HALTED",Lines.text("quinn_training")+"\n\nYour Missing Sample investigation is unchanged.",[action("Retry exercise",enter_exercise.bind(true)),action("Return to Miami Metro",change_location.bind("metro"))])
func exercise_file() -> void:
	if social.exercise_carried:
		show_panel("RECORD SECURED","Return the sealed decoy record to intake at the south desk.",[action("Continue",close_panel)])
	else:show_panel("SEALED DECOY RECORD","The exercise record is here. Secure it and return to intake; the observer is still on patrol when you close this reader.",[action("Secure the decoy record",secure_exercise_file),action("Leave it",close_panel)])
func secure_exercise_file() -> void:
	social.exercise_carried=true;social.dirty=true;persist_social();office.file_visual.visible=false;close_panel()
func exercise_exit() -> void:
	if not social.exercise_carried:
		show_panel("ARCHIVE INTAKE","The decoy record remains at the north archive desk. You can continue the exercise or leave at any time.",[action("Continue exercise",close_panel),action("Return to Miami Metro",change_location.bind("metro"))]);return
	social.exercise_carried=false;social.exercise_completed=true;social.exercise_unobserved=social.exercise_unobserved or not social.exercise_seen;social.dirty=true;persist_social()
	show_panel("EXERCISE COMPLETE","Intake logged the sealed decoy record.\n\n"+("Unobserved approach: no visual suspicion was recorded." if not social.exercise_seen else "Completed after observation. Try the other cover route for an unobserved result.")+"\n\nYour investigation and controls are unchanged.",[action("Try another approach",enter_exercise.bind(true)),action("Return to Miami Metro",change_location.bind("metro"))])

func persist_wetland() -> void:
	if not checkpoint_read_failures.is_empty():return
	var ok: bool=wetland.save_to()
	record_storage_result("wetland",ok)
	if not ok:notify("Field notes are session-only; storage write failed.")
func travel_brief() -> void:
	if not wetland.lead_ready(state):
		show_panel("FIELD TRAVEL / LEAD REQUIRED","Read the field-origin supplement on the west laboratory bench, together with the custody request and independent analysis. Establish why Mile Nine relates to B-17 before taking the trip.",[action("Stay at Metro",close_panel)]);return
	var access: String="Your supervised inspection is already authorized. The public closure remains in effect." if wetland.escorted else "Request supervised access at the marked East Bank sign on the service boardwalk before entering the closed eastern bank. The closure remains in effect for unsupervised entry."
	var choices=[action("Travel to Mile Nine",change_location.bind("swamp"))]
	var personal=""
	if not wetland.completed and not state.hook_choice.is_empty():
		var source=wetland.PERSONAL_SOURCES[state.hook_choice]
		personal="\n\nP-06: "+("Batista obtained an authorized archive index. Read it before leaving." if state.hook_choice=="share" else "Masuka independently checked P-06's provenance. Read the comparison and seek a separate sealed screening intake reference at the scene.")
		if source not in wetland.evidence:choices.append(action("Read Batista's authorized archive index" if state.hook_choice=="share" else "Read Masuka's independent provenance review",open_document.bind(source)))
		else:personal+=" The selected source is already recorded."
	choices.append(action("Stay at Metro",close_panel))
	show_panel("MILE NINE / FOLLOW-UP","The field supplement links B-17's collection site to an unverified empty cooler marked R3. Check the container against the survey record; this does not overturn the custody correction at Metro.\n\nA short trip takes you to the open western trail. Quinn holds the unstable eastern bank. "+access+" You can return from the service boardwalk at any time."+personal+"\n\nProgress saves at travel and discoveries. Reloading resumes at the safe access point, with records intact.",choices)
func show_wetland_notebook(focus_result:bool=false) -> void:
	var sections: Array = []
	var overview: Array = [notebook_row("%d recorded" % wetland.evidence.size(),"FOLLOW-UP FILED" if wetland.completed else "FIELD RECORD")]
	overview.append(notebook_row("Bank approach: "+("supervised inspection" if wetland.escorted else "observed" if wetland.seen else "unobserved so far")))
	if wetland.completed: overview.append(notebook_row("MILE NINE FOLLOW-UP FILED. Original Missing Sample outcome preserved."))
	sections.append(notebook_section("FIELD STATUS",overview))
	var records: Array = []
	for id in wetland.evidence:
		var document: Dictionary = wetland.definition.documents[id]
		records.append(notebook_row(document.fact,document.title+" / "+document.date))
	if records.is_empty(): records.append(notebook_row("No field evidence recorded."))
	sections.append(notebook_section("CONFIRMED RECORDS / FIELD FOLLOW-UP",records))
	var comparison_label := "Compare cooler tag and survey log"
	sections.append(notebook_section("COMPARISON READINESS",[notebook_row(ComparisonProgress.description(comparison_label,wetland.comparison_progress()))]))
	var interpretations: Array = []
	if wetland.compared: interpretations.append(notebook_row("The protected R3/C9 tag and independent retrieval log identify the same container before the missing evidence package (seal Q442) was dispatched. Consider whether this supports a dumped sample or an unrelated survey container.","RECORDED COMPARISON"))
	elif "field_lead" in wetland.evidence or "cooler_tag" in wetland.evidence:
		interpretations.append(notebook_row("The empty cooler is an unresolved lead. Match independent identifiers and dates before deciding."))
	else: interpretations.append(notebook_row("No conclusion recorded. Read the field-origin record and compare independent sources before deciding."))
	if wetland.premature: interpretations.append(notebook_row("Earlier dumping claim corrected after additional verification." if wetland.finding else "Your early dumping claim needs correction: obtain the screening note before revising the finding. Quinn will require verification of any further claim."))
	if wetland.finding: interpretations.append(notebook_row("Supported interpretation recorded: the survey cooler does not establish removal of the missing evidence package (seal Q442). Return to Batista for the follow-up report."))
	sections.append(notebook_section("INTERPRETATIONS / NOT AUTOMATIC FACTS",interpretations))
	var choices=[action(comparison_label,compare_wetland)]
	if wetland.compared and not wetland.finding:
		choices.append(action("Finding: unrelated survey container",conclude_wetland))
	if "cooler_tag" in wetland.evidence and not wetland.premature and not wetland.finding:
		choices.append(action("Claim: missing evidence package (seal Q442) was dumped here",premature_wetland))
	if not state.hook_choice.is_empty() and (not wetland.completed or wetland.p06_inferred):
		var rows=[notebook_row("Selected route: "+("Batista / authorized archive index" if state.hook_choice=="share" else "Masuka / independent provenance + separate screening reference"),"P-06 / PERSONAL QUESTION")]
		var progress=wetland.personal_progress(state.hook_choice)
		rows.append(notebook_row(ComparisonProgress.description("Connect P-06 with the field register",progress)))
		if wetland.p06_inferred:
			rows.append(notebook_row("P-06 points to N-214, an older survey register with an unaccounted second recipient line. Someone appears to have directed Dexter toward the gap. This does not identify the author or establish a crime.","DEXTER'S SUPPORTED INFERENCE"))
		elif wetland.personal_branch().is_empty():
			rows.append(notebook_row("Read the selected colleague's copy at the Metro travel briefing before filing."))
		elif state.hook_choice=="review" and "screening" not in wetland.evidence:
			rows.append(notebook_row("Read the separate sealed field screening intake note at the numbered evidence station. It provides the independent reference unavailable from Masuka's review alone."))
		else:rows.append(notebook_row("Compare the actual cooler tag and survey log to establish the container first, then connect the personal reference."))
		sections.append(notebook_section("P-06 / THE EARLIER REGISTER",rows))
		if not wetland.completed and not wetland.p06_inferred:choices.append(action("Connect P-06 with the field register",field_personal_panel))
	append_notebook_addenda(sections,choices)
	if not recorded_document_ids("field").is_empty():choices.append(action("Review recorded documents",show_recorded_documents.bind("field")))
	show_notebook_panel("MILE NINE / NOTEBOOK",sections,choices,"field","INTERPRETATIONS / NOT AUTOMATIC FACTS" if focus_result else "")
func compare_wetland() -> void:
	if wetland.compare():persist_wetland();show_wetland_notebook(true)
	else:show_panel("COMPARISON NEEDS RECORDS","Examine the protected cooler tag and the survey retrieval log. Neither a track nor an empty container supplies both identifiers and dates.",[action("Back to field notebook",show_wetland_notebook)])
func field_personal_panel()->void:
	if wetland.completed or state.hook_choice.is_empty():return
	if wetland.p06_inferred:
		show_panel("N-214 / THE BLANK LINE","Dexter: The note wasn't simply about a misplaced sample. Its reference points to a survey register that existed a day before P-06. One recipient line is blank. It is a question only the source can answer.",[action("Review field notebook",show_wetland_notebook)],true)
		return
	var progress=wetland.personal_progress(state.hook_choice)
	if not wetland.compared or progress.collected!=progress.required:
		var missing=wetland.personal_requirements(state.hook_choice).filter(func(id):return id not in wetland.evidence)
		var labels=[]
		for id in missing:labels.append(wetland.definition.documents[id].title)
		var text="The cooler tag and independent survey log must be compared first." if not wetland.compared else "The personal reference needs independently recorded support."
		if not labels.is_empty():text+="\n\nStill missing: "+", ".join(labels)+"."
		show_panel("P-06 / CONNECTION NOT READY",text,[action("Return to field notebook",show_wetland_notebook)],true)
		return
	var branch_detail="BATISTA'S INDEX: P-06 cross-references N-214 on 14 November. The second recipient line is referenced, but the name is absent." if state.hook_choice=="share" else "MASUKA'S REVIEW: The P-06 copy contains N-214. Independent screening intake: N-214 / R3 / C9. The separate reference now corroborates the physical link."
	show_panel("P-06 / THE FIELD CONNECTION","P-06 / 15 November / For Dexter Morgan.\n\n"+branch_detail+"\n\nCOOLER TAG / 14 November 16:20 / R3 / C9 / N-214.\nSURVEY LOG / 14 November 17:05 / N-214 / blank second recipient line.\n\nDEXTER: The department has accounted for the container. What does the earlier reference actually establish?",[action("P-06 directs attention to an older register and missing recipient line",resolve_field_personal.bind("survey_link"),true),action("The missing recipient must have authored P-06",resolve_field_personal.bind("author"),true),action("The personal reference proves the missing package left Metro",resolve_field_personal.bind("theft"),true),action("Return to field notebook",show_wetland_notebook)],true)
func resolve_field_personal(value:String)->void:
	if wetland.record_personal_inference(value,state):
		persist_wetland()
		field_personal_panel()
	elif not wetland.completed and not wetland.p06_inferred:
		show_panel("P-06 / KEEP THE FINDINGS SEPARATE","N-214 connects the older survey documents to P-06. The sealed Q442 package remained at Metro, and neither record identifies the author of the personal note. Follow the missing line rather than inventing a culprit.",[action("Compare the actual field records again",field_personal_panel)],true)
func conclude_wetland() -> void:
	if wetland.conclude():persist_wetland();show_wetland_notebook(true)
	else:show_panel("FINDING NEEDS SUPPORT","Compare the actual tag and independent survey log first. If you already made a dumping allegation, also examine the sealed screening packet to support its correction.",[action("Back to field notebook",show_wetland_notebook)])
func premature_wetland() -> void:
	if wetland.finding:show_wetland_notebook();return
	wetland.premature=true;persist_wetland()
	show_panel("UNSUPPORTED FIELD CLAIM",Lines.text("quinn_claim")+"\n\nYou can still investigate every clue and correct this finding.",[action("Review the field notebook",show_wetland_notebook)])
func wetland_caught() -> void:
	wetland.catches+=1;wetland.seen=true;wetland.escorted=true;persist_wetland()
	office.guard.enabled=false
	show_panel("QUINN / BANK CLOSURE",Lines.text("quinn_bank")+"\n\nThe survey log remains on the eastern field desk. No evidence is removed and your investigation stays available. You may also return to Metro and revisit later.",[action("Accept the supervised inspection",close_panel)])
func request_wetland_escort() -> void:
	wetland.escorted=true;persist_wetland();office.guard.enabled=false;close_panel()
func submit_wetland() -> void:
	if not wetland.finding or location!="metro" or wetland.completed:return
	if not wetland.can_submit(state):
		show_panel("P-06 / FOLLOW-UP STILL OPEN","Batista can file the unrelated survey container finding. But the personal archive reference you chose to pursue is still open. Connect the selected source to the actual N-214 field records in the notebook before closing this follow-up.",[action("Review field notebook",show_wetland_notebook),action("Return to investigation",close_panel)],true)
		return
	wetland.completed=true;persist_wetland()
	var personal=""
	if wetland.p06_inferred:
		personal="\n\n"+("BATISTA: The index you asked me for matches N-214. I'm requesting the original recipient line." if wetland.personal_branch()=="share" else "BATISTA: Masuka's independent review and your screening intake reference agree. I can request the original recipient line now. DOAKES: That's an actual link, Morgan. Still no author.")+"\n\nDEXTER: Someone wrote my name next to a correction before it happened. The department had separate records; I found the link. Perhaps someone wanted me to follow that missing line."
	# Recorded speech is used only where its evidence and open-case claims
	# are true for this save. New contextual prose remains a written response.
	var field_summary=Lines.text("batista_field") if "screening" in wetland.evidence else "Batista: The R3 tag and survey log identify an earlier environmental sample. That's separate from Q442. I'll file the two corroborating records."
	var callback=Lines.text("batista_field_callback") if state.stage<5 else "Batista: The witness desk has a separate callback about a second signature. Speak with me about the account."
	show_panel("MILE NINE / FOLLOW-UP FILED",field_summary+"\n\nMILE NINE FOLLOW-UP COMPLETE.\nThe original Missing Sample case and any trust correction remain unchanged."+personal+"\n\n"+callback,[action("End conversation",close_panel)])
