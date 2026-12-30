class_name MapMarks
extends Node2D
## HARİTA İŞARETLERİ: hedef seçilebilen iller ve seçili il. ProvinceMap'in
## çocuğudur; çizgi kalınlığı yakınlaşmadan etkilenmez.

var _targets: Array = []
var _selected := ""
var _unit := 1.0

func _ready() -> void:
	z_index = 1

func set_marks(targets: Array, selected: String) -> void:
	if targets == _targets and selected == _selected:
		return
	_targets = targets.duplicate()
	_selected = selected
	queue_redraw()

func _process(_delta: float) -> void:
	if _targets.is_empty() and _selected == "":
		return
	var unit := 1.0 / maxf(0.0001, (get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale().x)
	if not is_equal_approx(unit, _unit):
		_unit = unit
		queue_redraw()

func _draw() -> void:
	var map := get_parent()
	if not _targets.is_empty():
		# Uygun olmayan iller kararır; uygunlar ince çerçeveyle öne çıkar.
		for id in GameMap.province_ids():
			if not _targets.has(id):
				map.fill_region(String(id), Color(UiTheme.BG, 0.62), self)
		for id in _targets:
			for edge in map.edges_of(String(id)):
				draw_line(edge[0], edge[1], UiTheme.ACCENT_TEXT, 1.6 * _unit, true)
	if _selected != "":
		map.fill_region(_selected, Color(1, 1, 1, 0.1), self)
		for edge in map.edges_of(_selected):
			draw_line(edge[0], edge[1], UiTheme.BG, 5.0 * _unit, true)
		for edge in map.edges_of(_selected):
			draw_line(edge[0], edge[1], UiTheme.TEXT, 2.4 * _unit, true)
