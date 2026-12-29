class_name AidNeedBar
extends Control
## GEREKEN YARDIM ÇUBUĞU (0.0.405): hükümet partilerinin ödediği tutarlar kendi
## parti renklerinde yan yana dolar; kalan yer eksik tutardır.

var _need := 1.0
var _parts: Array = []  # [[renk, tutar], ...]

func _init() -> void:
	custom_minimum_size = Vector2(0, 18)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_entry(entry: Dictionary) -> void:
	_need = maxf(1.0, float(entry.get("need", 0.0)))
	_parts = []
	var paid: Dictionary = entry.get("gov", {})
	var ids: Array = paid.keys()
	ids.sort()
	for pid in ids:
		_parts.append([PartyManager.data_of(int(pid)).get("bg_color", UiTheme.GOLD), float(paid[pid])])
	queue_redraw()

func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(size.y * 0.5))
	box.anti_aliasing = true
	box.bg_color = UiTheme.SLOT
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var sum := 0.0
	for part in _parts:
		sum += float(part[1])
	# Sondan başa çizilir: her parça soldan başlar, üsttekiler kısalır.
	for i in range(_parts.size() - 1, -1, -1):
		var width := size.x * clampf(sum / _need, 0.0, 1.0)
		sum -= float(_parts[i][1])
		if width >= 1.0:
			box.bg_color = _parts[i][0]
			draw_style_box(box, Rect2(0, 0, maxf(size.y, width), size.y))
