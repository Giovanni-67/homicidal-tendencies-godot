extends RefCounted
# Scope shadow-budget changes to active scene lights. Do not downsample the 3D
# world, HUD, reader text or independent evidence viewport.
const LOW_POSITIONAL_ATLAS := 2048
const ORIGINAL := &"graphics_profile_original_shadow"
const VIEWPORT_ORIGINAL := &"graphics_profile_original_view"
const VIEWPORT_BROWSER_FIXED := &"graphics_profile_browser_fixed"
const SUMMARY := &"graphics_profile_shadow_summary"

# No device identity or raw renderer is retained. A reported GPU name only
# permits a performance qualification; it never assumes a high-end device.
static func renderer_capability(renderer:String, explicitly_software:bool=false)->String:
	var r:=renderer.to_lower()
	if explicitly_software:return "software"
	for marker in ["swiftshader","llvmpipe","softpipe","swrast","software","microsoft basic render","warp"]:
		if marker in r:return "software"
	for marker in ["nvidia","geforce","radeon","amd","intel","apple","adreno","mali","powervr","qualcomm"]:
		if marker in r:return "hardware"
	return "unknown"

# Session-only qualification. Start conservative, upgrade only after
# sustained responsive gameplay (with headroom), downgrade once and latch
# for this session. Background tabs, transitions and modal time aren't samples.
class AutoBudget:
	var capability: String = "unknown"
	var qualified := false
	var locked := false
	var elapsed_ms := 0.0
	var frames := 0
	var slow_frames := 0
	var severe_frames := 0

	func reset_window()->void:
		elapsed_ms=0.0;frames=0;slow_frames=0;severe_frames=0

	func request_changed()->void:
		qualified=false
		reset_window()

	func profile(requested_low:bool)->String:
		if capability=="software":return "software"
		if capability!="hardware":return "safe"
		if requested_low or locked or not qualified:return "low"
		return "full"

	func observe(frame_ms:float,active:bool,requested_low:bool)->bool:
		if capability!="hardware" or requested_low or locked or not active or not is_finite(frame_ms) or frame_ms<=0:
			reset_window()
			return false
		elapsed_ms+=frame_ms;frames+=1
		if frame_ms>35.0:slow_frames+=1
		if frame_ms>100.0:severe_frames+=1
		# On high detail a single long gap could be a scheduling hiccup; three
		# separate severe frames trigger a quick fail-down, even before 1.2s.
		if qualified:
			if severe_frames>=3 or (elapsed_ms>=1200.0 and (elapsed_ms/float(frames)>47.0 or float(slow_frames)/float(frames)>.48)):
				qualified=false;locked=true;reset_window();return true
			if elapsed_ms>=1200.0:reset_window()
		elif elapsed_ms>=3000.0:
			# Require ~45 FPS or better continuously before adding authored
			# shadow passes; slow or unstable renderers never auto-promote.
			var stable:=frames>=135 and float(slow_frames)/float(frames)<=.08 and severe_frames==0
			reset_window()
			if stable:qualified=true;return true
		return false


# Bounded settling for one intentional High visual upload. The first frame
# crossing the deadline still belongs to that preparation, so its whole gap
# cannot be misclassified as a representative gameplay sample. The next
# frame always enters ordinary strict AutoBudget observation.
class PreparationWindow:
	var minimum_until := 0
	var deadline := 0
	var frames := 0
	func begin(now: int) -> void:
		minimum_until=now+1200
		deadline=now+4000
		frames=0
	func clear() -> void:
		minimum_until=0;deadline=0;frames=0
	func skip(now: int) -> bool:
		if deadline==0:return false
		frames+=1
		if now>=deadline or (now>=minimum_until and frames>=12):clear()
		return true

static func apply_viewport(viewport: Viewport, low: bool) -> void:
	if not viewport.has_meta(VIEWPORT_ORIGINAL):
		viewport.set_meta(VIEWPORT_ORIGINAL,viewport.positional_shadow_atlas_size)
	var original: int=viewport.get_meta(VIEWPORT_ORIGINAL)
	var atlas: int=mini(original,LOW_POSITIONAL_ATLAS) if low else original
	if viewport.positional_shadow_atlas_size!=atlas:viewport.positional_shadow_atlas_size=atlas

# Browser framebuffer sizes are chosen ONCE before scene creation. A user
# toggling Low/Auto never reallocates MSAA or shadow-atlas textures live.
static func apply_browser_viewport(viewport:Viewport,capability:String)->void:
	if viewport.has_meta(VIEWPORT_BROWSER_FIXED):return
	viewport.set_meta(VIEWPORT_BROWSER_FIXED,true)
	var atlas:=viewport.positional_shadow_atlas_size
	if capability=="software":atlas=mini(atlas,1024)
	elif capability!="hardware":atlas=mini(atlas,LOW_POSITIONAL_ATLAS)
	if viewport.positional_shadow_atlas_size!=atlas:viewport.positional_shadow_atlas_size=atlas

static func apply_stage(stage: Node, low: bool) -> void:
	apply_stage_profile(stage,"low" if low else "full")

static func apply_stage_profile(stage:Node,profile:String)->void:
	if not is_instance_valid(stage):return
	var lights := stage.find_children("*","Light3D",true,false)
	var sun_present := false
	for light: Light3D in lights:
		if not light.has_meta(ORIGINAL):
			var original := {"enabled":light.shadow_enabled}
			if light is DirectionalLight3D: original["mode"]=light.directional_shadow_mode
			light.set_meta(ORIGINAL,original)
		if light is DirectionalLight3D and light.get_meta(ORIGINAL)["enabled"]:
			sun_present=true
	for light:Light3D in lights:
		var original:Dictionary=light.get_meta(ORIGINAL)
		# Hardware Low preserves the established authored key shadow. Unknown
		# hardware gets one directional shadow split. Known software renderers
		# skip the expensive shadow passes entirely but retain all lighting,
		# geometry, textures and readable native-resolution evidence/UI.
		var enabled:bool=original["enabled"]
		if profile=="software":enabled=false
		elif profile in ["low","safe"] and sun_present and light is OmniLight3D:enabled=false
		if light.shadow_enabled!=enabled:light.shadow_enabled=enabled
		if light is DirectionalLight3D:
			var desired:int=original["mode"]
			if profile=="low":desired=mini(desired,DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
			elif profile=="safe":desired=DirectionalLight3D.SHADOW_ORTHOGONAL
			if light.directional_shadow_mode!=desired:light.directional_shadow_mode=desired
	stage.set_meta(SUMMARY,measure_shadow_state(stage))

static func shadow_state(stage: Node)->Dictionary:
	return stage.get_meta(SUMMARY,{}) if is_instance_valid(stage) else {}

static func measure_shadow_state(stage: Node)->Dictionary:
	var result:={"directional":0,"directional_splits":0,"omni":0,"spot":0}
	if not is_instance_valid(stage):return result
	for light: Light3D in stage.find_children("*","Light3D",true,false):
		if not light.shadow_enabled:continue
		if light is DirectionalLight3D:
			result.directional+=1
			result.directional_splits+=1 if light.directional_shadow_mode==DirectionalLight3D.SHADOW_ORTHOGONAL else 2 if light.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS else 4
		elif light is SpotLight3D:result.spot+=1
		elif light is OmniLight3D:result.omni+=1
	return result
