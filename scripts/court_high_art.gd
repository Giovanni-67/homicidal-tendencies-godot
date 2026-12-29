extends RefCounted
## Original scene-scale, static High-only courthouse millwork and fittings.
## Existing wall/cast/desk transforms, names, signs, cameras and light count
## remain authoritative. No scripts on staged art, physics, or network work.
const Geo=preload("res://scripts/scenic_geometry.gd")
const Palette=preload("res://scripts/surface_palette.gd")

# Fit one raised-panel bay to an actual wall face, arranged in the wall's
# local plane. A broad recessed field and raised frame read at fixed camera.
static func panel(fields:Array,frames:Array,at:Vector3,width:float,height:float,yaw:float,edge:float=.068)->void:
	var axis:=Basis(Vector3.UP,yaw)
	var horizontal:=absf(sin(yaw))>.5
	var field_size:=Vector3(width-edge*1.8,height-edge*1.8,.025)
	if horizontal:field_size=Vector3(field_size.z,field_size.y,field_size.x)
	fields.append([field_size,at])
	for side:float in [-1.0,1.0]:
		var upright:=Vector3(edge,height,.042)
		var rail:=Vector3(width-edge*2.0,edge,.042)
		if horizontal:upright=Vector3(upright.z,upright.y,upright.x);rail=Vector3(rail.z,rail.y,rail.x)
		frames.append([upright,at+axis*Vector3(side*(width-edge)*.5,0,.021)])
		frames.append([rail,at+axis*Vector3(0,side*(height-edge)*.5,.021)])

static func art_mesh(root:Node3D,id:String,parts:Array,mat:Material)->MeshInstance3D:
	var mesh:=Geo.place(root,id,Geo.boxes(parts),mat,Vector3.ZERO)
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

static func build(stage:Node3D)->Node3D:
	var layer:=Node3D.new()
	layer.name="CourtFurnitureHigh"
	var fields:Array=[]
	var frames:Array=[]
	var millwork:Array=[]
	var windows:Array=[]
	var desk_mats:Array=[]
	var fittings:Array=[]
	var seats:Array=[]
	# The actual side wainscots have interior planes x=+/-6.17, y<1.15.
	# Bays fit between the original pilasters, not across their faces.
	for side:float in [-1.0,1.0]:
		for z:float in [-5.55,-4.00,-2.72,-1.30,-.02,1.40,2.68,4.07,5.43]:
			panel(fields,frames,Vector3(side*6.158,.58,z),1.12,.82,-side*PI*.5,.072)
		millwork.append([Vector3(.18,.13,12.55),Vector3(side*6.105,.115,0)])
		millwork.append([Vector3(.16,.12,12.55),Vector3(side*6.12,3.865,0)])
		for i in 4:
			var z:float=-4.7+float(i)*2.7
			# Plinth/capital articulate the existing pilasters, no extended posts.
			millwork.append([Vector3(.15,.155,.34),Vector3(side*6.09,1.39,z)])
			millwork.append([Vector3(.15,.155,.34),Vector3(side*6.09,3.37,z)])
	# Rear raised-panel woodwork frames the judge, using contemporary
	# courthouse precedent. The original plaques/emblem and door faces sit
	# in front of this wall (z=-6.10), clear of the new trim (z<=-6.20).
	for x:float in [-2.87,-.95,.97,2.89]:
		panel(fields,frames,Vector3(x,.76,-6.175),1.68,1.14,0.0,.09)
		panel(fields,frames,Vector3(x,2.69,-6.288),1.67,2.12,0.0,.09)
	# Front wall's double door and original rear doors remain unchanged.
	for x:float in [-5.12,-3.65,-2.15,2.15,3.65,5.12]:
		panel(fields,frames,Vector3(x,.58,6.1725),1.17,.82,PI,.072)
	for z:float in [-6.10,6.10]:
		millwork.append([Vector3(12.5,.12,.13),Vector3(0,3.865,z)])
	# Deeper window reveals and warm timber sill edges. Keep original opaque
	# glazing and mullions, no transparent/refractive or reflection shaders.
	for i in 3:
		var z:float=-3.74+float(i)*2.7
		for side:float in [-1.0,1.0]:
			windows.append([Vector3(.18,1.89,.095),Vector3(6.105,2.67,z+side*.885)])
		windows.append([Vector3(.23,.115,1.97),Vector3(6.075,3.625,z)])
		windows.append([Vector3(.24,.07,1.99),Vector3(6.025,1.775,z)])
		windows.append([Vector3(.15,.055,1.70),Vector3(6.10,3.12,z)])
	# Original judge desk fascia gets visible stepped framing under the top
	# and a stable plinth; label at y1.045 above this rail remains readable.
	millwork.append([Vector3(3.98,.095,.09),Vector3(.75,1.055,-2.50)])
	millwork.append([Vector3(3.96,.105,.13),Vector3(.75,.455,-2.485)])
	for x:float in [-.58,.82,2.22]:
		panel(fields,frames,Vector3(x,.745,-2.489),.935,.324,0.0,.034)
	# Counsel front aprons and end-grain visible trim. Existing chair frame,
	# positions and desk contacts are not modified; mat lies beneath papers.
	for prefix:String in ["Counsel","Respondent"]:
		var top:Vector3=stage.get_node(prefix+"Top").position
		for z:float in [-1.0,1.0]:
			millwork.append([Vector3(2.10,.075,.065),top+Vector3(0,-.105,z*.455)])
		for x:float in [-1.0,1.0]:
			millwork.append([Vector3(.075,.075,.78),top+Vector3(x*1.125,-.105,0)])
		for i in 2:
			var back:Vector3=stage.get_node(prefix+"ChairBack%d"%i).position
			# Framed upholstered inset on the exposed reverse, not a seat shift.
			seats.append([Vector3(.46,.44,.026),back+Vector3(0,-.003,.050)])
			for x:float in [-1.0,1.0]:
				millwork.append([Vector3(.029,.475,.019),back+Vector3(x*.237,-.003,.052)])
			var paper:Vector3=stage.get_node(prefix+"Paper%d"%i).position
			desk_mats.append([Vector3(.50,.004,.51),Vector3(paper.x,top.y+.061,paper.z)])
		# Microphone-like static desk fittings: small weighted base/angled stem
		# and capsule, no simulated audio or interaction. Keep off documents.
		var mic:=top+Vector3(.98,.065,-.29)
		add_microphone(fittings,mic)
	var judge_folio:Vector3=stage.get_node("JudgeFolio").position
	desk_mats.append([Vector3(.75,.004,.50),Vector3(judge_folio.x,1.221,judge_folio.z)])
	add_microphone(fittings,Vector3(1.80,1.22,-3.15))
	var witness_folio:Vector3=stage.get_node("WitnessFolio").position
	desk_mats.append([Vector3(.31,.004,.54),Vector3(witness_folio.x,1.0535,witness_folio.z)])
	add_microphone(fittings,stage.witness_point(Vector3(3.97,1.0525,-1.05)))
	# Witness rail fitted trim frames the woodwork BELOW the WITNESS plaque;
	# not on top, not altering the actor's standing/seated sightline.
	millwork.append([Vector3(.075,.11,1.73),stage.witness_point(Vector3(3.35,.14,-.845))])
	panel(fields,frames,stage.witness_point(Vector3(3.35,.40,-.853)),1.50,.40,-PI*.5,.048)
	# Dedicated jury-side lower rail framing follows the actual enlarged
	# front rail, below its wall caption and clear of the seated cast.
	for z:float in [-1.85,-.80,.25]:
		panel(fields,frames,Vector3(4.298,.36,z),.95,.48,-PI*.5,.055)
	# Batches keep expensive material/mesh switches bounded, no new texture
	# allocation: the existing licensed oak and linen are shared.
	art_mesh(layer,"PanelFields",fields,Palette.surface("oak",Color("ad8b6c")))
	art_mesh(layer,"PanelMouldings",frames,Palette.surface("oak",Color("ceab84")))
	art_mesh(layer,"CourtMillwork",millwork,Palette.surface("oak",Color("8b6248")))
	art_mesh(layer,"WindowLinings",windows,Palette.surface("oak",Color("c2a078")))
	art_mesh(layer,"DeskLeather",desk_mats,stage.tone(Color("41524b"),.89))
	var metal:=Geo.place(layer,"MetalFittings",microphones(fittings),stage.tone(Color("414344"),.58),Vector3.ZERO)
	metal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Keep one upholstery draw with the real rotated judge chair back.
	var judge_back:=stage.get_node("JudgeChairBack") as MeshInstance3D
	var seat_batch:=SurfaceTool.new();seat_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	seat_batch.append_from(Geo.boxes(seats),0,Transform3D.IDENTITY)
	var pad:=BoxMesh.new();pad.size=Vector3(.66,.69,.035)
	seat_batch.append_from(pad,0,Transform3D(judge_back.basis,judge_back.position+judge_back.basis*Vector3(0,0,.060)))
	var upholstery:=Geo.place(layer,"SeatUpholstery",seat_batch.commit(),Palette.surface("linen",Color("45564b")),Vector3.ZERO)
	upholstery.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return layer

static func add_microphone(parts:Array,at:Vector3)->void:
	parts.append(at)

static func microphones(positions:Array)->ArrayMesh:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for at:Vector3 in positions:
		var base:=CylinderMesh.new()
		base.top_radius=.048;base.bottom_radius=.056;base.height=.025;base.radial_segments=16;base.rings=0
		mesh.append_from(base,0,Transform3D(Basis.IDENTITY,at+Vector3(0,.0125,0)))
		var neck_points:Array[Vector3]=[at+Vector3(0,.025,0),at+Vector3(0,.095,0),at+Vector3(0,.14,.018),at+Vector3(0,.159,.056)]
		for j in range(neck_points.size()-1):
			var a:=neck_points[j]
			var b:=neck_points[j+1]
			var stem:=CylinderMesh.new()
			stem.top_radius=.007;stem.bottom_radius=.007;stem.height=a.distance_to(b)+.005;stem.radial_segments=8;stem.rings=0
			mesh.append_from(stem,0,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5))
		var capsule:=CapsuleMesh.new()
		capsule.radius=.014;capsule.height=.047;capsule.radial_segments=10;capsule.rings=3
		mesh.append_from(capsule,0,Transform3D(Basis(Quaternion(Vector3.UP,Vector3(0,.24,.97).normalized())),neck_points[-1]+Vector3(0,.004,.019)))
	return mesh.commit()

# Apply only to newly staged High copies. This mutates neither the mesh's
# authored material nor a shared Low resource. No additional textures.
static func dress(mesh:MeshInstance3D,role:String)->void:
	for i in mesh.mesh.get_surface_count():
		var mat:=mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if mat==null:continue
		if role=="Judge" and mat.resource_name=="formal-suit":
			var robe:=mat.duplicate() as StandardMaterial3D
			robe.albedo_color=mat.albedo_color.darkened(.42)
			robe.roughness=.97
			mesh.set_surface_override_material(i,robe)
