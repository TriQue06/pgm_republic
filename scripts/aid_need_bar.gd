class_name AidNeedBar
extends Control
## GEREKEN YARDIM: hükümet partilerinin ödediği tutarlar kendi renklerinde yan
## yana dolar; kalan yer eksik tutardır.

var _parts: Array = []  # [[renk, pay], ...]

func _init() -> void:
	custom_minimum_size = Vector2(0, 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_entry(entry: Dictionary) -> void:
	var need := maxf(1.0, float(entry.get("need", 0.0)))
	var paid: Dictionary = entry.get("gov", {})
	var ids: Array = paid.keys()
	ids.sort()
	_parts = ids.map(func(pid): return [UiKit.party_color(int(pid)), float(paid[pid]) / need])
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.SLOT)
	var x := 0.0
	for part in _parts:
		var w := minf(size.x * float(part[1]), size.x - x)
		draw_rect(Rect2(x, 0, w, size.y), part[0])
		x += w
