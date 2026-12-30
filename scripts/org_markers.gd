class_name OrgMarkers
extends RefCounted
## TEŞKİLAT ŞEKİLLERİ: 1. seviye daire, 2. seviye üçgen, 3. seviye kare
## (harita animasyonları kullanır).

const OUTLINE := UiTheme.BG
const OUTLINE_WIDTH := 2.6
## Üç şeklin alanı göze aynı görünsün.
const LEVEL_SCALE := [1.0, 0.8, 1.22, 1.0]

## Seviye şekli (gösterge de aynısını kullanır). canvas: çizilecek öğe.
static func draw_shape(canvas: CanvasItem, center: Vector2, level: int, r: float, fill: Color,
		outline: Color = OUTLINE, width: float = OUTLINE_WIDTH) -> void:
	r *= float(LEVEL_SCALE[clampi(level, 0, LEVEL_SCALE.size() - 1)])
	var points := shape_points(center, level, r)
	if points.is_empty():
		return
	# Altta hafif gölge, sonra dolgu ve kapalı kontur.
	var shadow := PackedVector2Array()
	for p in points:
		shadow.append(p + Vector2(0, r * 0.22))
	canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.28))
	var loop := points.duplicate()
	loop.append(points[0])
	canvas.draw_colored_polygon(points, fill)
	canvas.draw_polyline(loop, outline, width, true)
	if level >= 3:
		# Destansı: karenin içinde ikinci, altın çerçeve.
		var inner := shape_points(center, 3, r * 0.55)
		var inner_loop := inner.duplicate()
		inner_loop.append(inner[0])
		canvas.draw_polyline(inner_loop, Color(UiTheme.WARN, 0.95), maxf(1.0, width * 0.6), true)

static func shape_points(center: Vector2, level: int, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	match level:
		1:
			for i in 20:
				points.append(center + Vector2.from_angle(TAU * i / 20.0) * r)
		2:
			var h := r * 1.18
			points.append_array([center + Vector2(0, -h), center + Vector2(h * 0.94, h * 0.62), center + Vector2(-h * 0.94, h * 0.62)])
		_:
			if level >= 3:
				var s := r * 0.9
				points.append_array([center + Vector2(-s, -s), center + Vector2(s, -s), center + Vector2(s, s), center + Vector2(-s, s)])
	return points
