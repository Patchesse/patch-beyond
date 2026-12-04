extends Node2D

func _draw() -> void:
	var floor_a := Color("202c43")
	var floor_b := Color("24334c")
	var wall := Color("33415b")
	var seam := Color("182237")
	draw_rect(Rect2(0, 0, 960, 640), floor_a)
	for row in range(2, 38):
		for column in range(0, 60):
			if (row + column) % 2 == 0:
				draw_rect(Rect2(column * 16, row * 16, 16, 16), floor_b)
	for x in range(0, 961, 16):
		draw_line(Vector2(x, 32), Vector2(x, 608), seam, 1.0)
	for y in range(32, 609, 16):
		draw_line(Vector2(32, y), Vector2(928, y), seam, 1.0)
	draw_rect(Rect2(0, 0, 960, 32), wall)
	draw_rect(Rect2(0, 608, 960, 32), wall)
	draw_rect(Rect2(0, 32, 32, 576), wall)
	draw_rect(Rect2(928, 32, 32, 576), wall)
	draw_rect(Rect2(70, 60, 260, 76), Color("182338"))
	draw_rect(Rect2(78, 68, 244, 60), Color("31516a"))
	draw_rect(Rect2(80, 70, 240, 4), Color("70c8d0"))
	draw_rect(Rect2(680, 62, 190, 6), Color("62718c"))
	draw_rect(Rect2(680, 76, 130, 4), Color("465975"))
	draw_rect(Rect2(680, 88, 160, 4), Color("465975"))
	draw_rect(Rect2(688, 548, 210, 28), Color("182338"))
	draw_rect(Rect2(696, 556, 34, 12), Color("d78cff"))
	draw_rect(Rect2(742, 556, 34, 12), Color("63d6d0"))
	draw_rect(Rect2(788, 556, 34, 12), Color("ffd36e"))
