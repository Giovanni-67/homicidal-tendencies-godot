extends SceneTree
func _initialize() -> void:
	var source := ProjectSettings.globalize_path("res://art-source/cast/inputs/")
	var dest := ProjectSettings.globalize_path("res://art-source/cast/prepared-textures/")
	DirAccess.make_dir_recursive_absolute(dest)
	for directory in ["skins","eyes","textures"]:
		for file in DirAccess.get_files_at(source+directory):
			if not file.ends_with(".webp"): continue
			var image := Image.load_from_file(source+directory+"/"+file)
			if image == null or image.is_empty() or image.get_width()>1024 or image.get_height()>1024:
				push_error("Invalid or oversized character image: "+file)
				quit(1)
				return
			image.convert(Image.FORMAT_RGBA8)
			if (file.begins_with("clothes-male_casual") or file.begins_with("clothes-female_casual")) and not file.contains("casualsuit05"):
				for y in image.get_height():
					for x in image.get_width():
						var c := image.get_pixel(x,y)
						var value := clampf(.2+.8*(.299*c.r+.587*c.g+.114*c.b),0,1)
						image.set_pixel(x,y,Color(value,value,value,c.a))
			if file.begins_with("clothes-male_casualsuit01"):
				var light: Image = image.duplicate()
				for y in light.get_height():
					for x in light.get_width():
						var c := light.get_pixel(x,y)
						var value := .78+.22*c.r
						light.set_pixel(x,y,Color(value,value,value,c.a))
				if light.save_png(dest+file.get_basename()+"_white.png") != OK:
					push_error("Could not save forensic shirt variant")
					quit(1)
					return
			if file.begins_with("hair-") or file.begins_with("clothes-fedora"):
				for y in image.get_height():
					for x in image.get_width():
						var c := image.get_pixel(x,y)
						var luma := .299*c.r+.587*c.g+.114*c.b
						var value := pow(maxf(.001,luma),.45)
						if file.begins_with("clothes-fedora"):
							value = luma if luma<.18 else .75+.25*luma
						image.set_pixel(x,y,Color(value,value,value,c.a))
			var output := dest+file.get_basename()+".png"
			if image.save_png(output) != OK:
				push_error("Could not write character texture")
				quit(1)
				return
	if not make_patterns(dest):
		quit(1)
		return
	print("CAST TEXTURE DIMENSIONS AND CONVERSION: PASS")
	quit(0)

func make_patterns(dest: String) -> bool:
	# Original fabric patterns, baked to small standard PNGs. Reference photographs
	# are never loaded, sampled, traced or embedded in these material variants.
	for pattern in ["fabric_olive","fabric_navy","fabric_stone","plaid_blue","plaid_ochre","stripe_blue","pattern_brown","floral_green"]:
		var image := Image.create(512,512,false,Image.FORMAT_RGBA8)
		for y in 512:
			for x in 512:
				var grain := float((x*13+y*17)%5-2)/255.0
				var c := Color("888b80")
				match pattern:
					"fabric_olive": c = Color("66664b")*float(1.0+grain+(.035 if x%4==0 else 0.0))
					"fabric_navy": c = Color("17476a")*float(1.0+grain)
					"fabric_stone": c = Color(.88+grain,.88+grain,.87+grain)
					"stripe_blue":
						c = Color("284766")
						if x%24<2: c=Color("829aad")
						elif x%24==5: c=Color("4d6c8a")
					"plaid_blue", "plaid_ochre":
						c = Color("b6c3c7") if pattern=="plaid_blue" else Color("ddcfac")
						var dark := Color("24455f") if pattern=="plaid_blue" else Color("4c5554")
						if x%32<13: c=c.lerp(dark,.72)
						if y%32<13: c=c.lerp(dark,.62)
						if x%32<2 or y%32<2: c=Color("e0e0d3")
						if pattern=="plaid_ochre" and (x%32==23 or y%32==23): c=Color("a5783c")
					"pattern_brown":
						c=Color("4d332a")
						var radius:=Vector2(float(x%28)-14,float(y%28)-14).length()
						if radius>6 and radius<8: c=Color("735043")
						if x%28==14 and y%28==14: c=Color("ad8769")
					"floral_green":
						c=Color("82946c")
						var dx:=float(x%64)-32
						var dy:=float(y%64)-32
						var radius:=Vector2(dx,dy).length()
						if radius<10+4*cos(atan2(dy,dx)*5): c=Color("c5bc92")
						if radius<3: c=Color("7b6d47")
						if Vector2((dx-16)/9,(dy+14)/4).length()<1: c=Color("516e4f")
				c.a=1
				image.set_pixel(x,y,c)
		if image.save_png(dest+pattern+".png")!=OK:
			push_error("Could not save original fabric pattern: "+pattern)
			return false
	return true
