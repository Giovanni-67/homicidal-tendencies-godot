extends SceneTree
var failures:=0
func _initialize():call_deferred("verify")
func check(ok:bool,msg:String):
 print(("PASS " if ok else "FAIL ")+msg)
 if not ok:failures+=1
func joint(actor:Node3D,name:String)->Vector3:
 return actor.to_local(actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.bone_ids[name]).origin))
func sample(actor:Node3D,count:int,step:float=.12):
 for _i in range(count):
  actor.pose_clock+=step
  actor.sample_pose(step)
func grip_ok(actor:Node3D)->bool:
 var left:=joint(actor,"LeftHand")
 var right:=joint(actor,"RightHand")
 var held:Transform3D=actor.review_paper.transform
 return actor.review_paper.visible and held.origin.distance_to((left+right)*.5)<.05 and absf(held.basis.x.dot((left-right).normalized()))>.999 and held.basis.y.y>0.0
func verify():
 var actor:Node3D=load("res://scripts/cast.gd").new()
 root.add_child(actor);actor.setup_identity("masuka")
 actor.set_process(false);actor.set_activity("Review")
 actor.sample_pose(.3);actor.animation.pause()
 var listener:=Node3D.new();root.add_child(listener);listener.position=Vector3(.15,1.62,2.0)
 sample(actor,12)
 var resting:Vector3=actor.review_paper.position
 var left_foot:=joint(actor,"LeftFoot");var right_foot:=joint(actor,"RightFoot")
 check(grip_ok(actor),"resting document remains attached")
 actor.set_attention_target(listener);sample(actor,12)
 var attending:Vector3=actor.review_paper.position
 var drop:=resting.y-attending.y
 print("PAGE resting=",resting," attending=",attending," drop=",drop)
 check(drop>.055 and drop<.22,"Masuka visibly lowers held page toward listener")
 check(grip_ok(actor),"attending document follows both hands")
 check(joint(actor,"LeftFoot").distance_to(left_foot)<.015 and joint(actor,"RightFoot").distance_to(right_foot)<.015,"attention does not alter planted feet")
 check(not actor.speaking and actor.attention_blend>.95,"silent listener focuses without speech")
 actor.set_attention_target(null);sample(actor,18)
 var returned:Vector3=actor.review_paper.position
 print("PAGE restored=",returned)
 check(returned.distance_to(resting)<.025,"page naturally returns to reading position")
 check(grip_ok(actor),"return retains grip")
 actor.set_activity("Idle");sample(actor,6)
 check(not actor.review_paper.visible,"leaving document review hides paper")
 # Match the actual V22 browser route: standing Talk, not held-paper review.
 actor.set_activity("Talk");actor.sample_pose(.3);actor.animation.pause()
 actor.set_attention_target(listener);sample(actor,12)
 var quiet_hand:=joint(actor,"RightHand")
 var quiet_other:=joint(actor,"LeftHand")
 actor.set_speaking(true,listener);sample(actor,12)
 actor.pose_clock=actor.speech_started_at+1.55;actor.sample_pose(.3)
 var paused_hand:=joint(actor,"RightHand")
 var paused_other:=joint(actor,"LeftHand")
 actor.pose_clock=actor.speech_started_at+.425;actor.sample_pose(.3)
 var emphasized:=joint(actor,"RightHand")
 var emphasized_other:=joint(actor,"LeftHand")
 var lift:=emphasized.y-paused_hand.y
 var displacement:=emphasized.distance_to(paused_hand)
 print("GESTURE quiet=",quiet_hand," pause=",paused_hand," peak=",emphasized," lift=",lift," displacement=",displacement)
 check(lift>.045 and lift<.20 and displacement>.075 and displacement<.23,"Masuka visible restrained conversational emphasis")
 check(emphasized_other.distance_to(paused_other)<.025,"the non-gesturing hand stays quiet")
 check(joint(actor,"LeftFoot").distance_to(left_foot)<.04 and joint(actor,"RightFoot").distance_to(right_foot)<.04,"standing gesture remains planted")
 actor.pose_clock=actor.speech_started_at+1.55;actor.sample_pose(.3)
 check(joint(actor,"RightHand").distance_to(paused_hand)<.02,"gesture returns to paused stance")
 actor.set_speaking(false);actor.set_attention_target(null);sample(actor,18)
 check(joint(actor,"RightHand").distance_to(quiet_hand)<.05 and joint(actor,"LeftHand").distance_to(quiet_other)<.05,"speech recedes into quiet stance")
 actor.queue_free()
 await process_frame
 # Rita's apartment actor is stationary rather than Metro-routine controlled.
 # Acquiring her actual listener should produce one quiet acknowledgement,
 # not restart a loop each physics frame or whenever the same panel repeats.
 var rita:Node3D=load("res://scripts/cast.gd").new()
 root.add_child(rita);rita.setup_identity("rita");rita.set_process(false)
 rita.sample_pose(.3);rita.animation.pause();sample(rita,12)
 var prior_yaw:=rita.rotation.y
 rita.set_attention_target(listener)
 var first_cue:float=rita.quiet_attention_started
 check(absf(first_cue-rita.pose_clock)<.001,"fixed Rita acknowledges a newly acquired listener")
 sample(rita,3)
 var head_peak:Quaternion=rita.skeleton.get_bone_global_pose(rita.bone_ids.Head).basis.get_rotation_quaternion()
 for _frame in range(12):
  rita.set_attention_target(listener);sample(rita,1)
 var head_rest:Quaternion=rita.skeleton.get_bone_global_pose(rita.bone_ids.Head).basis.get_rotation_quaternion()
 print("RITA acknowledgment head change=",head_peak.angle_to(head_rest)," cue=",first_cue," later=",rita.quiet_attention_started)
 check(head_peak.angle_to(head_rest)>.055,"Rita's one-shot head acknowledgement is visible")
 check(rita.quiet_attention_started==first_cue,"holding the same listener never retriggers acknowledgement")
 check(not rita.speaking and absf(rita.rotation.y-prior_yaw)<.001,"silent acknowledgment does not turn feet or imply speech")
 rita.set_attention_target(null);rita.set_attention_target(listener)
 check(rita.quiet_attention_started==first_cue,"brief panel replacement cannot retrigger the same gesture")
 rita.queue_free();listener.queue_free()
 await process_frame
 quit(1 if failures else 0)
