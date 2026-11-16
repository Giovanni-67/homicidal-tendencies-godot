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
			var output := dest+file.get_basename()+".png"
			if image.save_png(output) != OK:
				push_error("Could not write character texture")
				quit(1)
				return
	print("CAST TEXTURE DIMENSIONS AND CONVERSION: PASS")
	quit(0)
