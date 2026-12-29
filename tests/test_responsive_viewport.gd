extends SceneTree
var failures:=0
func _initialize():call_deferred("verify")
func check(ok:bool,message:String):
 print(("PASS " if ok else "FAIL ")+message)
 if not ok:failures+=1
func frames():
 for i in range(4):await process_frame
func snapshot()->Dictionary:
 var result:Dictionary={}
 for name:String in ["case.json","wetland.json","social.json","story.json","relationships.json","forensics.json","finale.json","calibration.json","someone-knows.json","after-hours.json","controls.cfg"]:
  var path:="user://"+name
  result[path]=[FileAccess.file_exists(path),FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()]
 return result
func verify():
 root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
 root.content_scale_size=Vector2i(1440,900)
 root.size=Vector2i(1440,900)
 await frames()
 var game=load("res://scenes/metro.tscn").instantiate()
 root.add_child(game)
 await frames()
 game.set_physics_process(false);game.player.set_physics_process(false)
 var saved:=snapshot()
 for width in [1440,1600,1665,2100,1440]:
  root.size=Vector2i(width,900)
  await frames()
  check(absf(root.get_visible_rect().size.x-width)<1.0,"expanded logical width matches real window "+str(width))
  var center:=root.get_visible_rect().get_center()
  var c:Camera3D=game.player.camera
  var aim:=c.unproject_position(c.global_position-c.global_basis.z*3.0)
  var reticle:Vector2=game.crosshair.get_global_rect().get_center()
  print("GEOMETRY "+str(width)+" aim="+str(aim)+" reticle="+str(reticle))
  check(absf(aim.x-reticle.x)<1.0 and absf(aim.y-reticle.y)<4.0,"native reticle matches camera at "+str(width))
  check(absf(game.prompt.get_global_rect().get_center().x-center.x)<1.0,"prompt centered at "+str(width))
  check(absf(game.voice_subtitle.get_global_rect().get_center().x-center.x)<1.0,"subtitle centered at "+str(width))
  check(absf(game.modal.get_global_rect().get_center().x-center.x)<1.0,"open title recenters at "+str(width))
  check(root.get_visible_rect().encloses(game.modal.get_global_rect()),"open title inside viewport "+str(width))
  check(snapshot()==saved,"resize leaves persisted records unchanged "+str(width))
 # A live resize may occur while a 150% settings reader is focused.
 game.settings.text_scale=1.5
 game.show_settings()
 await frames()
 var reader:ScrollContainer=game.modal_reader_scroll(game.modal)
 var original_modal:Control=game.modal
 var original_focus:Control=root.gui_get_focus_owner()
 var original_scroll:=reader.scroll_vertical
 var original_state:=snapshot()
 for width in [1600,2100,1440]:
  root.size=Vector2i(width,900)
  await frames()
  check(game.modal==original_modal and root.gui_get_focus_owner()==original_focus and reader.scroll_vertical==original_scroll,"150% settings reader/focus/scroll preserved "+str(width))
  check(root.get_visible_rect().encloses(game.modal.get_global_rect()),"150% settings in viewport "+str(width))
  check(snapshot()==original_state,"150% settings resize leaves records unchanged "+str(width))
 # The settings click has a real streaming Ogg cue. Stop/release the
 # scene, then let the audio server consume its queued playback cleanup
 # before terminating the engine (same teardown pattern as audio suites).
 game.audio.cancel_voice()
 for effect in game.audio.effects:effect.stop()
 game.queue_free()
 await frames()
 await create_timer(.12).timeout
 quit(1 if failures else 0)
