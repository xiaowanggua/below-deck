@tool
extends Dresser
## Caged lamps along the grating walkways: one on every fourth stretch of wall, every third of
## those dead.


func _init() -> void:
	id = "walkway"
	name = "布置步道笼灯"
	hint = "沿格栅步道的墙每隔几格挂一盏笼灯"


func dress(lay: ShipLayout, f: Furnisher, only: Array = []) -> void:
	for l in lay.L.size():
		f.layer = l
		var m: Array = lay.L[l].map
		var n := 0
		for j in m.size():
			for i in (m[j] as String).length():
				var c := Vector2i(i, j)
				if lay.ch(l, c) != "." or not _wanted(only, l, c):
					continue
				for d: Vector2i in ShipLayout.DIRS:
					if lay.ch(l, c + d) != "#":
						continue
					n += 1
					if n % 4 != 0:
						continue
					var p := lay.center(l, c) + Vector3(d.x, 0, d.y) * (ZoneDefs.S * 0.5 - ZoneDefs.T * 0.5)
					f.cage(p + Vector3(0, 2.3, 0), -Vector3(d.x, 0, d.y), 1.1, 6.0, n % 8 == 0, "on" if n % 12 != 0 else "dead")
					break
