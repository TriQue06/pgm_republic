class_name AidPanel
extends PanelContainer
## YARDIM PANELİ (0.0.181; 0.0.405): kriz ekranı kapandıktan sonra, kendi
## sıranda YARDIM hamlesiyle açılır. Birden çok afet sürüyorsa üstte afet
## sekmeleri; altında gereken yardımın durumu ve yardım kararı (AidForm).

signal confirmed(party_m: float, state_m: float, disaster_id: int)
signal cancelled

const WIDTH := 520.0

var peer_id := -1
var disaster_id := -1
var form: AidForm
var _title: Label
var _icon: VoterGroupIcon
var _tabs: HBoxContainer
var _need: Label
var _bar: AidNeedBar

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 107
	var style := UiSkin.board()
	style.set_content_margin_all(UiTheme.PAD_L)
	UiSkin.apply_style(self, "panel", style)
	custom_minimum_size = Vector2(WIDTH, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	_icon = VoterGroupIcon.make("", 30.0)
	head.add_child(_icon)
	_title = UiTheme.mono_label("", 18, UiTheme.TEXT, true)
	head.add_child(_title)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	box.add_child(_tabs)
	_need = UiTheme.body_label("", 13, UiTheme.TEXT_MUTED)
	_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_need.custom_minimum_size.x = WIDTH - UiTheme.PAD_L * 2.0
	box.add_child(_need)
	_bar = AidNeedBar.new()
	box.add_child(_bar)
	form = AidForm.new()
	form.confirmed.connect(func(party_m: float, state_m: float): confirmed.emit(party_m, state_m, disaster_id))
	form.cancelled.connect(func(): cancelled.emit())
	box.add_child(form)

func open(p_peer: int, p_disaster: int = -1) -> void:
	peer_id = p_peer
	var targets := CardManager.aid_targets(peer_id)
	if targets.is_empty():
		return
	var entry: Dictionary = targets[0]
	for target in targets:
		if int(target["id"]) == p_disaster:
			entry = target
	disaster_id = int(entry["id"])
	var names: Array = []
	for province_id in entry["provinces"]:
		names.append(ElectionNightSim.province_name(String(province_id)))
	_icon.set_disaster(String(entry["kind"]))
	_title.text = L.t("%s · yardım götür") % Disaster.title(String(entry["kind"]))
	_need.text = "%s · %s" % [", ".join(PackedStringArray(names)), need_text(entry)]
	_bar.set_entry(entry)
	for child in _tabs.get_children():
		_tabs.remove_child(child)
		child.queue_free()
	_tabs.visible = targets.size() > 1
	for target in targets:
		var id := int(target["id"])
		var tab := Button.new()
		tab.text = "%s · %s" % [Disaster.title(String(target["kind"])), ElectionNightSim.province_name(String(target["provinces"][0]))]
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size.y = 34
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.clip_text = true
		tab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tab.add_theme_font_size_override("font_size", 14)
		UiSkin.skin_tab(tab, id == disaster_id)
		tab.pressed.connect(func(): open.call_deferred(peer_id, id))
		_tabs.add_child(tab)
	form.open(peer_id, disaster_id)

## "¤ 120 M / ¤ 200 M karşılandı · eksik ¤ 80 M".
static func need_text(entry: Dictionary) -> String:
	var need := float(entry["need"])
	var left := CardManager.disaster_need_left(entry)
	if left <= 0.0:
		return L.t("hükümet gereken %s yardımın tamamını sağladı") % Economy.money_full(need)
	return L.t("hükümet %s / %s sağladı, %s eksik") % [Economy.money_full(need - left), Economy.money_full(need), Economy.money_full(left)]
