extends SceneTree

const Loader=preload("res://scripts/high_detail_pack.gd")
const IDS := ["tree_palmDetailedTall","tree_oak_soft","plant_bushDetailed"]
const PREFIX := "res://assets/high_detail/"
class InvalidVisualPack extends Node:
	var status := "ready"
	func make_scene(_id: String) -> Node3D:return Node3D.new()

class VisualOwnerFixture extends Node3D:
	var high_detail_active := false
	var swaps := 0
	func set_high_detail(enabled: bool,pack: Node) -> bool:
		if enabled==high_detail_active:return true
		if enabled:
			var staged: Array[Node3D]=[]
			for id in pack.ids_for(pack.scope):
				var model: Node3D=pack.make_scene(id)
				if model==null:
					for old in staged:old.free()
					return false
				staged.append(model)
			for model in staged:add_child(model)
		else:
			for model in get_children():model.free()
		high_detail_active=enabled
		swaps+=1
		return true

var failures := 0
func check(ok: bool, detail: String) -> void:
	if not ok:
		failures+=1
		push_error(detail)
func _initialize() -> void:call_deferred("verify")

func verify_settings() -> void:
	var Settings=load("res://scripts/game_settings.gd")
	var a=Settings.new("user://high-mode-fresh-test.cfg")
	check(a.low_graphics and a.get("high_graphics_opt_in")==false,"First launch requests Low and never High")
	if not a.has_method("request_high_graphics"):
		check(false,"Explicit graphics selection method exists")
		return
	var legacy: ConfigFile=a._config()
	legacy.erase_section_key("settings","high_graphics_opt_in")
	legacy.set_value("settings","low_graphics",false)
	check(a._restore_web_config(legacy.encode_to_text()) and a.low_graphics and not a.high_graphics_opt_in,"Old Auto migrates to Low without inferring High permission")
	check(a.request_high_graphics(true) and a.high_graphics_opt_in and not a.low_graphics and a.save(),"Explicit High request persists")
	var b=Settings.new("user://high-mode-fresh-test.cfg")
	check(b.high_graphics_opt_in and not b.low_graphics and b.requested_graphics_mode()=="high","Only explicit High survives reload")
	var before: String=b._config().encode_to_text()
	var malformed: ConfigFile=b._config()
	malformed.set_value("settings","low_graphics",true)
	check(not b._restore_web_config(malformed.encode_to_text()) and b._config().encode_to_text()==before,"Contradictory quality fields cannot replace saved controls")
	check(b.request_high_graphics(false) and b.low_graphics and not b.high_graphics_opt_in and b.save(),"Explicit Low cancels optional detail and persists")
	var c=Settings.new("user://high-mode-fresh-test.cfg")
	check(c.low_graphics and not c.high_graphics_opt_in,"Returning to Low survives reload")

func verify_preparation_window() -> void:
	var Profile=load("res://scripts/graphics_profile.gd")
	check(Profile.get_script_constant_map().has("PreparationWindow"),"One-time High preparation has a separately bounded sampling window")
	if not Profile.get_script_constant_map().has("PreparationWindow"):return
	var window=Profile.PreparationWindow.new()
	check(not window.skip(0),"Ordinary gameplay is sampled before any intentional preparation")
	window.begin(1000)
	check(window.skip(1010) and window.skip(2400),"Minimum completed-frame and elapsed-time limits keep initial rendering separate")
	for i in range(10):window.skip(2500+i*10)
	check(not window.skip(2700),"Responsive completed-frame warmup ends without delaying normal sampling")
	window.begin(3000)
	check(window.skip(9000),"A single long frame crossing the bounded deadline is excluded as preparation, not counted whole")
	check(not window.skip(9001),"The following real gameplay frame must be sampled even after a long first-render stall")
	window.begin(10000);window.clear()
	check(not window.skip(10001),"Explicit Low immediately clears preparation sampling state")

func fixture_pack(scope: String="wetland",extra: bool=false) -> Dictionary:
	# Source models are small existing CC0 base GLBs used only as a loader
	# fixture; they do not claim an art upgrade. Pack path is test-owned.
	var key:=scope+("-extra" if extra else "")
	var path:="user://high-detail-fixture-"+key+".pck"
	var entries: Dictionary={}
	var packer:=PCKPacker.new()
	if packer.pck_start(path)!=OK:return {}
	for id in Loader.ids_for(scope):
		var source: String="res://assets/wetland/"+(id if scope=="wetland" else "tree_oak_soft")+".glb"
		var target: String=Loader.model_path(scope,id)
		var prepared: String="user://high-detail-fixture-"+key+"-"+id+".scn"
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		if doc.append_from_buffer(FileAccess.get_file_as_bytes(source),"",state)!=OK:return {}
		var node:=doc.generate_scene(state)
		var packed:=PackedScene.new()
		if packed.pack(node)!=OK:node.free();return {}
		node.free()
		if ResourceSaver.save(packed,prepared,ResourceSaver.FLAG_BUNDLE_RESOURCES|ResourceSaver.FLAG_COMPRESS)!=OK:return {}
		if not ResourceLoader.get_dependencies(prepared).is_empty():return {}
		var bytes:=FileAccess.get_file_as_bytes(prepared)
		entries[id]={"path":target,"size":bytes.size(),"sha256":FileAccess.get_sha256(prepared)}
		if packer.add_file(target,prepared)!=OK:return {}
	var manifest_path:="user://high-detail-fixture-"+key+"-manifest.json"
	var manifest:=FileAccess.open(manifest_path,FileAccess.WRITE)
	if manifest==null:return {}
	manifest.store_string(JSON.stringify({"schema":1,"assets":entries}))
	manifest.close()
	if packer.add_file(Loader.manifest_path(scope),manifest_path)!=OK:return {}
	if extra and packer.add_file("res://unapproved-detail-fixture.json",manifest_path)!=OK:return {}
	if packer.flush()!=OK:return {}
	var file:=FileAccess.open(path,FileAccess.READ)
	var size:=file.get_length()
	file.close()
	return {"path":path,"authority":{"schema":1,"name":Loader.pack_name(scope),"size":size,"sha256":FileAccess.get_sha256(path)}}

func publish_fixture(fixture: Dictionary,scope: String) -> String:
	var folder:=ProjectSettings.globalize_path("user://scene-pack-fixture")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:return ""
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(fixture.path),folder.path_join(Loader.pack_name(scope)))!=OK:return ""
	var authority:=FileAccess.open(folder.path_join(Loader.authority_name(scope)),FileAccess.WRITE)
	if authority==null:return ""
	authority.store_string(JSON.stringify(fixture.authority));authority.close()
	return folder

func verify_scene_host(court: Dictionary,harbor: Dictionary) -> void:
	# Actual host Settings/selection and loader with isolated model fixtures.
	# No progression is bypassed in production; the two neutral fake scenic
	# owners isolate the scene routing contract from actual cast/camera tests.
	var game=load("res://scenes/metro.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	# This host fixture checks graphics, not menu audio. Stop the initial
	# click and prevent further SFX while the simulation drives choices;
	# native audio pool/shutdown has its own canonical suite.
	game.audio.cue_cooldown=10000.0
	for source in game.audio.effects:source.stop();source.stream=null
	game.choose_graphics(false)
	var prior: String=JSON.stringify([game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record()])
	var player_transform: Transform3D=game.player.global_transform
	var court_pack: Node=game.high_packs["courtroom"]
	var harbor_pack: Node=game.high_packs["harbor"]
	court_pack.native_directory=publish_fixture(court,"courtroom")
	harbor_pack.native_directory=publish_fixture(harbor,"harbor")
	check(not court_pack.native_directory.is_empty() and not harbor_pack.native_directory.is_empty(),"Isolated scene fixture authority and PCK files exist separately")
	game.choose_graphics(true)
	check(game.settings.high_graphics_opt_in and game.high_pack_metrics().requests==0 and game.active_high_scope.is_empty(),"Explicit title High stores intent, not scene downloads")
	var court_owner:=VisualOwnerFixture.new()
	game.add_child(court_owner)
	game.finale_stage=court_owner
	game.finale_scene_kind="courtroom"
	game.playing=true
	game.refresh_high_scene()
	check(game.active_high_scope=="courtroom" and court_pack.request_count==1 and court_pack.decode_count==3 and court_owner.high_detail_active and harbor_pack.request_count==0 and game.high_pack.request_count==0,"Only visible courtroom receives its pack and three explicit fixture models")
	game.finale_scene_kind="courtroom_outcome"
	game.refresh_high_scene()
	check(court_owner.swaps==1 and court_pack.request_count==1,"Same courtroom across two camera beats reuses one pack and one visual swap")
	var harbor_owner:=VisualOwnerFixture.new()
	game.add_child(harbor_owner)
	game.finale_stage=harbor_owner
	game.finale_scene_kind="harbor"
	game.refresh_high_scene()
	check(game.active_high_scope=="harbor" and harbor_owner.high_detail_active and harbor_pack.request_count==1 and not court_owner.high_detail_active and court_owner.swaps==2 and game.high_pack.request_count==0,"New scene restores old Low and loads only its own pack")
	game.high_pack_changed("failed","courtroom")
	check(game.settings.high_graphics_opt_in and harbor_owner.high_detail_active,"Stale failure from departed scene does not disable current High")
	# An abandoned loading service cannot keep downloading after departure.
	# Simulate only the service state, not a real HTTP request or story state.
	var orphan: Node=game.high_packs["metro"];orphan.status="loading"
	game.finale_scene_kind="boat";game.refresh_high_scene()
	check(harbor_pack.request_count==1 and harbor_owner.swaps==1,"Boat reuses harbor scope")
	game.choose_graphics(false)
	check(orphan.status=="idle","Opting out cancels even an inactive in-flight service")
	check(not harbor_owner.high_detail_active and game.high_pack_metrics().requests==2 and game.settings.low_graphics,"Explicit Low restores current visual without another download")
	game.finale_stage=court_owner;game.finale_scene_kind="courtroom";game.refresh_high_scene()
	check(not court_owner.high_detail_active and game.high_pack_metrics().requests==2,"Re-entering a scene in Low does not instantiate cached High")
	game.choose_graphics(true)
	check(court_owner.high_detail_active and court_pack.request_count==1 and court_pack.decode_count==6,"Repeat High in mounted eligible scene reuses verified assets")
	game.choose_graphics(false)
	check(prior==JSON.stringify([game.state.evidence,game.wetland.record(),game.story.record(),game.finale.record()]) and player_transform==game.player.global_transform,"Scene graphics switching preserves exact records and player transform")
	# Missing pack failure in a distinct registered visual scope persists Low;
	# no other pack is requested. An invalid/late result for old scope is ignored.
	game.finale_stage=null
	game.finale_scene_kind=""
	var old_office: Node3D=game.office
	var lacking:=VisualOwnerFixture.new();game.add_child(lacking);game.office=lacking;game.location="apartment"
	var missing: Node=game.high_packs["apartment"]
	missing.native_directory=ProjectSettings.globalize_path("user://absent-per-scene-pack-fixture")
	game.refresh_high_scene();game.choose_graphics(true)
	check(game.settings.low_graphics and not game.settings.high_graphics_opt_in and missing.status=="failed" and missing.request_count==1 and not lacking.high_detail_active and game.high_pack_metrics().requests==3,"Missing active scene pack safely persists Low, no other fetch")
	game.office=old_office;game.location="metro";game.playing=false;game.refresh_high_scene()
	# Dispose modal/deferred callbacks before SceneTree shutdown, including
	# the shared scratch profile left by other canonical suites.
	for source in game.audio.effects:source.stop();source.stream=null
	await create_timer(.12).timeout
	for i in range(4):await process_frame
	game.queue_free()
	for i in range(4):await process_frame

func geometry_snapshot(swamp: Node3D) -> Array:
	var values: Array=[]
	for body in swamp.find_children("*","CollisionObject3D",true,false):
		for shape in body.get_children():
			if shape is CollisionShape3D:
				values.append([body.get_meta("interaction",""),body.global_transform,body.collision_layer,shape.transform,shape.shape.get_class(),shape.shape.get_rid()])
	return values

func shared_marsh_batches(swamp:Node3D)->Array[int]:
	var ids:Array[int]=[]
	for child in swamp.get_children():
		if child is MultiMeshInstance3D and child.get_meta("vegetation_kind","") in ["tree_oak_dark","grass_large","grass_leafsLarge"]:
			ids.append(child.get_instance_id())
	ids.sort()
	return ids

func mesh_batches(swamp: Node3D, high: bool) -> int:
	var count:=0
	for child in swamp.get_children():
		if child is MultiMeshInstance3D and child.get_meta("vegetation_kind","") in IDS and child.get_meta("high_detail",false)==high:
			count+=1
	return count

func verify() -> void:
	verify_settings()
	verify_preparation_window()
	var path:="res://scripts/high_detail_pack.gd"
	check(ResourceLoader.exists(path),"Optional asset loader exists separately from Low scene")
	if not ResourceLoader.exists(path):
		quit(1)
		return
	var service: Node=Loader.new()
	root.add_child(service)
	check(service.status=="idle" and service.decode_count==0 and service.request_count==0,"Constructing Low host performs no pack request or model decode")
	for scope in Loader.SCOPES:
		for item in Loader.expected_paths(scope):check(not FileAccess.file_exists(item),"Base project excludes all optional scene resources: "+item)
	var illicit:=Node3D.new();var area:=Area3D.new();illicit.add_child(area);area.owner=illicit
	var illicit_scene:=PackedScene.new();illicit_scene.pack(illicit);illicit.free()
	check(not Loader.is_visual_only(illicit_scene),"Optional packed scenes cannot contain interaction/collision nodes")
	var swamp=load("res://scripts/wetland.gd").new()
	root.add_child(swamp)
	await process_frame
	var before:=geometry_snapshot(swamp)
	var low_count:=mesh_batches(swamp,false)
	var shared_before:=shared_marsh_batches(swamp)
	check(shared_before.size()==3,"Distant canopy and the two ground-foliage models are shared base visuals")
	check(low_count>0 and mesh_batches(swamp,true)==0 and service.decode_count==0,"Initial Low scene contains only existing base vegetation")
	var fixture:=fixture_pack()
	check(not fixture.is_empty(),"Construct valid deterministic local PCK fixture")
	if fixture.is_empty():
		quit(1)
		return
	var corrupt: Dictionary=fixture.authority.duplicate()
	corrupt.sha256="0".repeat(64)
	check(not service.install_verified_file(fixture.path,corrupt) and service.status!="ready" and not FileAccess.file_exists(PREFIX+"manifest.json"),"Mismatched optional pack fails before mounting")
	check(Loader.exact_pack_paths(fixture.path,"wetland") and not Loader.exact_pack_paths(fixture.path,"courtroom"),"Pack table matches only its fixed scene namespace")
	var forged: Dictionary=fixture.authority.duplicate();forged.name=Loader.pack_name("courtroom")
	var cross:=Loader.new("courtroom");root.add_child(cross)
	check(not cross.install_verified_file(fixture.path,forged) and not cross.mounted and not FileAccess.file_exists(Loader.manifest_path("courtroom")),"Correct hash with wrong scene namespace fails before mounting")
	var excessive:=fixture_pack("courtroom",true)
	check(not excessive.is_empty(),"Build fixture with unexpected extra PCK path")
	if not excessive.is_empty():
		var extra_loader:=Loader.new("courtroom");root.add_child(extra_loader)
		check(not extra_loader.install_verified_file(excessive.path,excessive.authority) and not extra_loader.mounted and not FileAccess.file_exists("res://unapproved-detail-fixture.json"),"Unexpected extra resource rejected before mounting despite correct hash")
	var valid: Node=Loader.new()
	root.add_child(valid)
	check(valid.install_verified_file(fixture.path,fixture.authority) and valid.status=="ready","Exact optional pack hash and names validate")
	check(valid.decode_count==0 and mesh_batches(swamp,true)==0,"Mounted resource pack does not itself instantiate/render High assets")
	var broken:=InvalidVisualPack.new()
	root.add_child(broken)
	check(not swamp.set_high_detail(true,broken) and mesh_batches(swamp,true)==0 and mesh_batches(swamp,false)==low_count and geometry_snapshot(swamp)==before,"A broken optional model cannot partially replace the Low scene")
	check(swamp.set_high_detail(true,valid) and mesh_batches(swamp,true)>0 and mesh_batches(swamp,false)==0,"Explicit High visual replacement uses the mounted models")
	check(valid.decode_count==IDS.size() and geometry_snapshot(swamp)==before,"High replaces only visuals, retaining exact collision and interaction geometry")
	check(shared_marsh_batches(swamp)==shared_before,"High never rebuilds or downloads common distant/tree-card and ground foliage")
	check(swamp.set_high_detail(false,valid) and mesh_batches(swamp,true)==0 and mesh_batches(swamp,false)==low_count,"Low restores original visual batches")
	check(geometry_snapshot(swamp)==before and valid.decode_count==IDS.size(),"Returning to Low neither changes gameplay geometry nor decodes another High model")
	check(shared_marsh_batches(swamp)==shared_before,"Low restoration keeps identical common backdrop and ground foliage nodes")
	var court:=fixture_pack("courtroom")
	var harbor:=fixture_pack("harbor")
	check(not court.is_empty() and not harbor.is_empty(),"Build separate courtroom and harbor visual-only fixture packs")
	if not court.is_empty() and not harbor.is_empty():await verify_scene_host(court,harbor)
	for child in root.get_children():child.queue_free()
	for i in range(4):await process_frame
	print("HIGH DETAIL OPT-IN / ",failures," failures")
	quit(0 if failures==0 else 1)
