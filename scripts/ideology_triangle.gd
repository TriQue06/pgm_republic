class_name IdeologyTriangle
extends Control
## İDEOLOJİ ÜÇGENİ (0.0.406): köşeler üç yönelim, orta nokta merkez. Üstünde
## parti logoları ve seçmen grubu simgeleri durur; üst üste gelenler yan yana
## açılır, asıl yerlerine ince bir çizgi bağlar. Yalnız gösterir, hesap
## Ideology'dedir.

signal pole_pressed(id: String)

## [{"node": Control, "at": Vector2 (üçgen konumu), "side": px}]
var _markers: Array = []
var labels := true
var pickable := false
## Beklenen kayma oku: [başlangıç, bitiş] (üçgen konumu).
var arrow: Array = []
var _hover := ""

static func make(px: Vector2, show_labels: bool = true) -> IdeologyTriangle:
	var t := IdeologyTriangle.new()
	t.custom_minimum_size = px
	t.labels = show_labels
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _init() -> void:
	resized.connect(_layout)

func set_pickable() -> void:
	pickable = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func clear() -> void:
	for marker in _markers:
		(marker["node"] as Control).queue_free()
	_markers.clear()
	arrow = []

func add_party(party: Dictionary, at: Vector2, side: float, own: bool = false) -> void:
	var node := PartyBadge.build(party, Vector2(side, side), 64, own)
	_add(node, at, side)

func add_group(group: String, at: Vector2, side: float) -> void:
	_add(VoterGroupIcon.make(group, side), at, side)

func add_icon(icon_name: String, at: Vector2, side: float) -> void:
	_add(UiIcons.rect(icon_name, side, UiTheme.TEXT, 2.4), at, side)

func _add(node: Control, at: Vector2, side: float) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(node)
	_markers.append({"node": node, "at": at, "side": side})
	_layout()

## Üçgenin merkezi ve merkezden köşeye uzunluk (piksel).
func geometry() -> Array:
	var top := 16.0 if labels else 3.0
	var bottom := 16.0 if labels else 3.0
	var side_pad := UiTheme.d(6)
	var r := minf((size.y - top - bottom) / 1.5, (size.x - side_pad * 2.0) / Ideology.SIDE)
	return [Vector2(size.x * 0.5, top + r + (size.y - top - bottom - r * 1.5) * 0.5), maxf(1.0, r)]

func to_px(p: Vector2) -> Vector2:
	var g := geometry()
	return (g[0] as Vector2) + Vector2(p.x, -p.y) * float(g[1])

func to_position(px: Vector2) -> Vector2:
	var g := geometry()
	var v := (px - (g[0] as Vector2)) / float(g[1])
	return Vector2(v.x, -v.y)

func _layout() -> void:
	if size.x <= 0.0:
		return
	var spots: Array = []
	for i in _markers.size():
		# Aynı noktadakiler farklı yönlere açılsın diye çok küçük bir başlangıç farkı.
		spots.append(to_px(_markers[i]["at"]) + Vector2.from_angle(TAU * float(i) / maxf(1.0, _markers.size())) * 0.5)
	for _pass in 40:
		var moved := false
		for i in spots.size():
			for j in range(i + 1, spots.size()):
				var need := (float(_markers[i]["side"]) + float(_markers[j]["side"])) * 0.5 + 1.0
				var gap: Vector2 = spots[j] - spots[i]
				if gap.length() < need:
					var push := gap.normalized() * (need - gap.length()) * 0.5
					spots[i] -= push
					spots[j] += push
					moved = true
		if not moved:
			break
	for i in spots.size():
		var side := float(_markers[i]["side"])
		var half := Vector2(side, side) * 0.5
		var spot := (spots[i] as Vector2).clamp(half, (size - half).max(half))
		var node: Control = _markers[i]["node"]
		node.size = Vector2(side, side)
		node.position = spot - half
		_markers[i]["spot"] = spot
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not pickable:
		return
	if event is InputEventMouseMotion:
		var over := _pole_at(event.position)
		if over != _hover:
			_hover = over
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var id := _pole_at(event.position)
		if id != "":
			pole_pressed.emit(id)

func _pole_at(px: Vector2) -> String:
	var p := to_position(px)
	return "" if p.length() > 1.2 else Ideology.dominant(Ideology.clamp_point(p), 0.02)

func _draw() -> void:
	var corners := {}
	for id in Ideology.IDS:
		corners[id] = to_px(Ideology.POLES[id])
	var center := to_px(Vector2.ZERO)
	# Zemin: köşede yönelimin rengi, merkeze doğru panele karışır.
	for i in 3:
		var a := String(Ideology.IDS[i])
		var b := String(Ideology.IDS[(i + 1) % 3])
		draw_polygon(PackedVector2Array([center, corners[a], corners[b]]),
			PackedColorArray([UiTheme.SLOT, _tint(a), _tint(b)]))
	# Yarı bağlılık çizgisi ve merkezden köşelere kılavuzlar.
	var guide := Color(UiTheme.TEXT_MUTED, 0.28)
	var inner := PackedVector2Array()
	var outer := PackedVector2Array()
	for id in Ideology.IDS + [Ideology.IDS[0]]:
		inner.append(center.lerp(corners[id], 0.5))
		outer.append(corners[id])
	draw_polyline(inner, guide, 1.0, true)
	for id in Ideology.IDS:
		draw_line(center, corners[id], guide, 1.0, true)
	draw_polyline(outer, UiTheme.LINE_STRONG, UiTheme.d(3), true)
	for id in Ideology.IDS:
		draw_circle(corners[id], UiTheme.d(5), Ideology.color(id), true, -1.0, true)
	draw_circle(center, UiTheme.d(3), UiTheme.TEXT_MUTED, true, -1.0, true)
	if labels:
		_draw_labels(corners)
	for marker in _markers:
		var at := to_px(marker["at"])
		var spot: Vector2 = marker.get("spot", at)
		if at.distance_to(spot) > float(marker["side"]) * 0.5:
			draw_line(at, spot, Color(UiTheme.TEXT_MUTED, 0.6), 1.0, true)
	if arrow.size() == 2:
		_draw_arrow(to_px(arrow[0]), to_px(arrow[1]))

func _tint(id: String) -> Color:
	return UiTheme.SLOT.lerp(Ideology.color(id), 0.7 if _hover == id else 0.4)

func _draw_labels(corners: Dictionary) -> void:
	var font := UiTheme.font(true)
	var px := UiTheme.FS_TINY
	for id in Ideology.IDS:
		var text := Ideology.title(id)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at: Vector2 = corners[id]
		var x := at.x - w * 0.5
		var y := at.y - 5.0 if id == Ideology.LIBERAL else at.y + 14.0
		if id == Ideology.SOCIAL:
			x = maxf(0.0, minf(at.x - UiTheme.d(5), size.x * 0.5 - w - UiTheme.d(4)))
		elif id == Ideology.CONSERVATIVE:
			x = minf(size.x - w, maxf(at.x + UiTheme.d(5) - w, size.x * 0.5 + UiTheme.d(4)))
		draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UiTheme.TEXT_MUTED)

## Küçük kaymalar da görünsün: ok logonun kenarından başlar, boyu en az 10 px.
func _draw_arrow(from: Vector2, to: Vector2) -> void:
	if from.distance_to(to) < 0.5:
		return
	var dir := (to - from).normalized()
	var rim := 0.0
	for marker in _markers:
		if (marker["at"] as Vector2).is_equal_approx(arrow[0]):
			rim = float(marker["side"]) * 0.5 + UiTheme.d(3)
	var base := from + dir * rim
	var tip := base + dir * maxf(UiTheme.d(16), from.distance_to(to))
	var side := dir.orthogonal() * UiTheme.d(6)
	var neck := tip - dir * UiTheme.d(9)
	draw_line(base, neck, UiTheme.TEXT, UiTheme.d(4), true)
	draw_colored_polygon(PackedVector2Array([tip, neck + side, neck - side]), UiTheme.TEXT)
