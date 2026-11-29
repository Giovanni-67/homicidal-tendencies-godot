extends SceneTree
func _initialize() -> void:
	var edits: Array = JSON.parse_string(FileAccess.get_file_as_string("res://art-source/cast/skin-edits.json"))
	var directory := ProjectSettings.globalize_path("res://art-source/cast/prepared-textures/")
	for edit in edits:
		var image: Image = Image.load_from_file(directory+edit.source)
		var original: Image = image.duplicate()
		var width := image.get_width()
		var height := image.get_height()
		var eye := Vector3(edit.eye[0],edit.eye[1],edit.eye[2])
		var forehead := Color(0,0,0,1)
		var samples := 0
		for triangle in edit.triangles:
			for k in range(3):
				var x: float = triangle[k*5+2]
				var y: float = triangle[k*5+3]
				var z: float = triangle[k*5+4]
				if absf(x)<.04 and y>eye.y+.025 and y<eye.y+.05 and z>eye.z-.01:
					forehead += original.get_pixel(clampi(int(triangle[k*5]*width),0,width-1),clampi(int(triangle[k*5+1]*height),0,height-1))
					samples += 1
		if samples == 0:
			push_error("Could not sample character forehead")
			quit(1)
			return
		forehead /= samples
		forehead.a = 1
		for triangle in edit.triangles:
			var uv: Array[Vector2] = []
			var position: Array[Vector3] = []
			for k in range(3):
				uv.append(Vector2(triangle[k*5]*width,triangle[k*5+1]*height))
				position.append(Vector3(triangle[k*5+2],triangle[k*5+3],triangle[k*5+4]))
			var area := (uv[1]-uv[0]).cross(uv[2]-uv[0])
			if absf(area)<.001: continue
			var low := uv[0].min(uv[1]).min(uv[2]).floor()
			var high := uv[0].max(uv[1]).max(uv[2]).ceil()
			for py in range(maxi(0,int(low.y)),mini(height,int(high.y)+1)):
				for px in range(maxi(0,int(low.x)),mini(width,int(high.x)+1)):
					var pixel := Vector2(px+.5,py+.5)
					var b := (pixel-uv[0]).cross(uv[2]-uv[0])/area
					var c := (uv[1]-uv[0]).cross(pixel-uv[0])/area
					var a := 1-b-c
					if minf(a,minf(b,c)) < -.001: continue
					var p := position[0]*a+position[1]*b+position[2]*c
					var result := original.get_pixel(px,py)
					var noise := fposmod(sin(px*12.9898+py*78.233)*43758.5453,1.0)
					if edit.bald:
						var back := 1-smoothstep(eye.z-.09,eye.z-.04,p.z)
						var side := smoothstep(.035,.065,absf(p.x))
						# Clean the temples and occiput too; the former mask left a baked hair cap.
						var hairline := eye.y+lerpf(.065,-.012,back)
						if edit.id in ["doakes","masuka"]:hairline = eye.y+lerpf(.055,-.055,maxf(back,side))
						var coverage := smoothstep(hairline-.008,hairline+.005,p.y)
						var scalp := forehead*(.98+noise*.04)
						scalp.a = 1
						result = result.lerp(scalp,coverage)
					if (edit.beard or edit.get("stubble",false)) and p.z>eye.z-.025:
						var dy := eye.y-p.y
						var mustache := Vector2(p.x/.040,(dy-.061)/.011).length()
						var goatee := Vector2(p.x/.025,(dy-.114)/.026).length()
						var coverage := maxf(1-smoothstep(.73,1.0,mustache),1-smoothstep(.7,1.0,goatee))
						coverage *= (.3+noise*.18) if edit.get("stubble",false) else (.75+noise*.18)
						result = result.lerp(Color(.14,.105,.075),coverage)
					result.a = 1
					image.set_pixel(px,py,result)
		if image.save_png(directory+edit.id+"_skin.png") != OK:
			push_error("Could not save cast skin styling")
			quit(1)
			return
	print("CAST FACIAL HAIR AND SCALP STYLING: PASS")
	quit(0)
