extends Node2D

@export var station_kind := "terminal"

func _draw() -> void:
	var dark := Color("17233c")
	var edge := Color("63d6d0")
	var screen := Color("789dff")
	draw_rect(Rect2(-22, -12, 44, 26), dark)
	draw_rect(Rect2(-20, -10, 40, 22), edge, false, 2.0)
	if station_kind == "telemetry":
		draw_rect(Rect2(-13, -6, 7, 10), screen)
		draw_rect(Rect2(-3, -9, 7, 13), Color("d78cff"))
		draw_rect(Rect2(7, -2, 7, 6), Color("ffd36e"))
	else:
		draw_rect(Rect2(-13, -7, 26, 12), screen)
		draw_rect(Rect2(-8, 8, 16, 3), edge)
		if station_kind == "terminal":
			draw_rect(Rect2(-9, -3, 3, 2), Color("f4f5ff"))
			draw_rect(Rect2(-4, -3, 3, 2), Color("f4f5ff"))
			draw_rect(Rect2(1, -3, 3, 2), Color("f4f5ff"))
