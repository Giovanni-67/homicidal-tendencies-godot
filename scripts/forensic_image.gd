extends Control
# Authored fictional optical fields, not medical imagery or a scientific model.
var sample:="r3"
var magnification:=40
var focus:=.15
func _draw() -> void:
	var center:=size/2
	draw_rect(Rect2(Vector2.ZERO,size),Color("172326"))
	var radius:=minf(size.x,size.y)*.45
	draw_circle(center,radius+5,Color("0a1114"),true,-1.0,true)
	draw_circle(center,radius,Color("e1d8ba"),true,-1.0,true)
	# The ring marks the optical field without adding any specimen evidence.
	draw_arc(center,radius+1,0,TAU,96,Color("8d9fa2"),1.0,true)
	var blur:=absf(focus-(.64 if sample=="r3" else .32))*13
	var grain_size:=4.5 if magnification==40 else 8.5 if magnification==100 else 16.0
	var fibre_extent:=Vector2(5,3) if magnification==40 else Vector2(11,5) if magnification==100 else Vector2(26,8)
	for i in range(23 if sample=="r3" else 9):
		var point:=center+Vector2(sin(i*8.3),cos(i*3.9))*radius*.58
		var tone:=Color("995c40") if sample=="r3" and i%3!=0 else Color("376c8a")
		for ghost in range(5):
			var offset:=Vector2(sin(ghost*TAU/5),cos(ghost*TAU/5))*blur
			var color:=tone;color.a=.22
			if sample=="r3" and i%3!=0:
				var polygon:=PackedVector2Array()
				for corner in range(5):polygon.append(point+offset+Vector2(cos(corner*TAU/5),sin(corner*TAU/5))*grain_size)
				draw_colored_polygon(polygon,color)
			else:
				var extent:=fibre_extent
				draw_line(point-extent+offset,point+extent+offset,color,3 if magnification==40 else 5 if magnification==100 else 6,true)
				if magnification==400 and blur<=.065*13:
					for groove in [-2,0,2]:draw_line(point-extent+Vector2(0,groove),point+extent+Vector2(0,groove),Color("8aafbd"),1)
	draw_line(center+Vector2(-8,0),center+Vector2(8,0),Color("55625c"),1)
	draw_line(center+Vector2(0,-8),center+Vector2(0,8),Color("55625c"),1)
