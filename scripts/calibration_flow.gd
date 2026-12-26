extends RefCounted
## Optional text-only research review through the ordinary lab computer.
var host:Node
var state:RefCounted
func _init(game:Node, saved:RefCounted) -> void:host=game;state=saved
func choice(label:String,fn:Callable)->Dictionary:return host.action(label,fn)
func panel(title:String,body:String,choices:Array) -> void:
	if not host.calibration_read_warning.is_empty():body+="\n\n"+host.calibration_read_warning
	if not host.calibration_save_warning.is_empty():body+="\n\n"+host.calibration_save_warning
	host.show_panel("CALIBRATION REVIEW / "+title,body,choices,true)
func available()->bool:return host.calibration_available() and host.calibration_context and host.calibration_read_warning.is_empty()
func overview(feedback:String="") -> void:
	if not host.calibration_available() or not host.calibration_context:return
	var body:="OPTIONAL ARCHIVE RESEARCH\n\nThe laboratory supervisor has asked whether a disputed archive entry warrants an amendment. Review the three fictional records for Run A-17 and transcribe the bench identifier associated with the matching row. This optional review does not reopen prior investigations.\n\nRecorded sources: %d / 3" % state.evidence.size()
	var choices:Array=[]
	if host.calibration_read_warning.is_empty():
		for id in state.SOURCES:
			choices.append(choice(("Review " if id in state.evidence else "Read ")+state.SOURCES[id].title,document.bind(id)))
		if not state.compared:choices.append(choice("Compare recorded sources",comparison))
		elif not state.filed:choices.append(choice("Assess the supported finding",assessment))
		if state.filed:body+="\n\nFILED / "+state.FINDING
		if not host.calibration_save_warning.is_empty():choices.append(choice("Retry optional checkpoint",retry_save))
	else:choices.append(choice("Retry loading optional record",retry_load))
	if not feedback.is_empty():body+="\n\n"+feedback
	choices.append(choice("Return to laboratory",host.close_panel))
	panel("ARCHIVE QUERY",body,choices)
func document(id:String,feedback:String="") -> void:
	if not available() or not state.SOURCES.has(id):return
	var source:Dictionary=state.SOURCES[id]
	var body:String=source.title.to_upper()+"\n\n"+source.body+"\n\nWhich bench identifier is associated with Run A-17 in this record?"
	var choices:Array=[]
	if id in state.evidence:body+="\n\nRecorded copy: "+source.fact
	else:
		for row in ["K2","K4","K7"]:choices.append(choice("Record "+row,record_row.bind(id,row)))
	if not feedback.is_empty():body+="\n\n"+feedback
	choices.append(choice("Back to archive query",overview))
	panel("SOURCE",body,choices)
func record_row(id:String,row:String) -> void:
	if not available():return
	if not state.collect(id,row):document(id,"That bench identifier does not match Run A-17 in this source. Check the row again.");return
	host.persist_calibration();overview("The matching row is recorded.")
func comparison() -> void:
	if not available():return
	if state.evidence.size()!=3:overview("Record all three independent sources before comparing.");return
	var body:="Compare the records for A-17. Which source has the inconsistent bench identifier?\n\n"
	for id in state.evidence:body+=state.SOURCES[id].fact+"\n"
	panel("COMPARE",body,[choice("Original service log",record_comparison.bind("log")),choice("Copied archive index",record_comparison.bind("index")),choice("Independent register",record_comparison.bind("repeat")),choice("Back to archive query",overview)])
func record_comparison(id:String)->void:
	if not available():return
	if not state.compare(id):overview("Two independent records must corroborate the same identifier. Compare the three rows again.");return
	host.persist_calibration();assessment()
func assessment(feedback:String="") -> void:
	if not available() or not state.compared:return
	var body:="The copied index differs from both independent records. What can this packet support?"
	if not feedback.is_empty():body+="\n\n"+feedback
	panel("FINDING",body,[choice("Flag the copied record discrepancy",file.bind("record_discrepancy")),choice("Conclude the bench was faulty",file.bind("fault")),choice("Conclude a deliberate change",file.bind("intent")),choice("Back to archive query",overview)])
func file(value:String)->void:
	if not available():return
	if not state.file_finding(value):assessment("The records establish a disagreement, not a device fault or motive.");return
	host.persist_calibration();overview("The optional review is filed with limits.")
func retry_save()->void:
	if not available():return
	host.persist_calibration();overview()
func retry_load()->void:
	if not host.calibration_context:return
	host.load_calibration_review();state=host.calibration;overview()
