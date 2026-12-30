class_name AidForm
extends VBoxContainer
## YARDIM KARARI (0.0.405): afet kriz ekranının ve tur içindeki YARDIM panelinin
## ortak içeriği. Hükümet partisi devlet hazinesinden ve/veya kendi kasasından,
## diğerleri yalnız kasasından yardım seçer. Sınırlar ve engeller
## CardManager'dan okunur; refresh() seçilen tutarları korur.

signal confirmed(party_m: float, state_m: float)
signal cancelled

## Panelde vazgeç düğmesi yoktur (kriz ekranında "yardım etme").
var show_cancel := true:
	set(value):
		show_cancel = value
		_cancel.visible = value
var peer_id := -1
var disaster_id := -1
var _state_row: Control
var _state_slider: HSlider
var _state_value: Label
var _state_hint: Label
var _party_slider: HSlider
var _party_value: Label
var _party_hint: Label
var _effect: Label
var _note: Label
var _confirm: Button
var _cancel: Button

func _init() -> void:
	add_theme_constant_override("separation", 8)
	var state := _source(L.t("DEVLET HAZİNESİNDEN"), "bank", UiTheme.WARN)
	_state_row = state[0]
	_state_value = state[1]
	_state_slider = state[2]
	_state_hint = state[3]
	var party := _source(L.t("PARTİ KASASINDAN"), "wallet", FundingSlider.PARTY_COLOR)
	_party_value = party[1]
	_party_slider = party[2]
	_party_hint = party[3]
	_effect = UiKit.note("", UiTheme.OK)
	add_child(_effect)
	_note = UiKit.note("", UiTheme.WARN)
	add_child(_note)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	add_child(buttons)
	_confirm = Button.new()
	_confirm.focus_mode = Control.FOCUS_NONE
	_confirm.theme_type_variation = UiSkin.PRIMARY
	_confirm.custom_minimum_size = Vector2(0, UiTheme.CONTROL_H)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm.pressed.connect(func():
		AudioManager.play("click")
		confirmed.emit(_party_slider.value, _state_slider.value))
	buttons.add_child(_confirm)
	_cancel = Button.new()
	_cancel.text = L.t("Vazgeç")
	_cancel.focus_mode = Control.FOCUS_NONE
	_cancel.custom_minimum_size = Vector2(110, UiTheme.CONTROL_H)
	_cancel.pressed.connect(func():
		AudioManager.play("click")
		cancelled.emit())
	buttons.add_child(_cancel)

## Kaynak satırı: [satır, tutar, kaydırıcı, açıklama].
func _source(title: String, icon: String, color: Color) -> Array:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	row.add_child(head)
	var mark := UiIcons.rect(icon, 16.0, color)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(mark)
	head.add_child(UiKit.label(title, 12, UiTheme.TEXT, true))
	var hint := UiKit.note("", UiTheme.TEXT_DIM, UiTheme.FS_TINY)
	head.add_child(UiKit.spacer())
	var value := UiKit.label("", 17, UiTheme.TEXT, true)
	head.add_child(value)
	var slider := VectorSlider.new()
	slider.step = Disaster.AID_STEP
	slider.min_value = 0.0
	slider.value_changed.connect(func(_v: float): _refresh_texts())
	row.add_child(slider)
	row.add_child(hint)
	return [row, value, slider, hint]

## Seçili tutarlar [kasa, hazine]: form yeniden kurulurken korunur.
func values() -> Array:
	return [_party_slider.value, _state_slider.value]

func set_values(amounts: Array) -> void:
	_party_slider.set_value_no_signal(float(amounts[0]))
	_state_slider.set_value_no_signal(float(amounts[1]))
	_refresh_texts()

func set_cancel_text(text: String) -> void:
	_cancel.text = text

## Başlangıç tutarları: hükümet kendi payının eksiğini hazineden, yetmezse
## kasasından seçili bulur; diğerlerinde kasanın dörtte biri.
func open(p_peer: int, p_disaster: int) -> void:
	peer_id = p_peer
	disaster_id = p_disaster
	var entry := CardManager.disaster_by_id(disaster_id)
	if entry.is_empty():
		return
	refresh()
	var state := 0.0
	var party := 0.0
	if _state_row.visible:
		var due := CardManager.disaster_due_left(peer_id, entry)
		state = minf(due, _state_slider.max_value)
		party = minf(due - state, _party_slider.max_value)
	else:
		party = minf(Disaster.snap_amount(CardManager.funds_of(peer_id) * 0.25), _party_slider.max_value)
	_state_slider.set_value_no_signal(state)
	_party_slider.set_value_no_signal(party)
	_refresh_texts()

## Sınırları yeniler (başkaları ödedikçe eksik tutar azalır).
func refresh() -> void:
	if CardManager.disaster_by_id(disaster_id).is_empty() or peer_id == -1:
		return
	var limits := CardManager.aid_limits(peer_id, disaster_id)
	_state_row.visible = bool(limits["state_allowed"])
	_set_max(_state_slider, float(limits["state_max"]) if _state_row.visible else 0.0)
	_set_max(_party_slider, float(limits["party_max"]))
	_refresh_texts()

func _set_max(slider: HSlider, value: float) -> void:
	slider.max_value = maxf(0.0, value)
	slider.editable = value > 0.0

func _refresh_texts() -> void:
	var entry := CardManager.disaster_by_id(disaster_id)
	if entry.is_empty() or peer_id == -1:
		return
	var state := _state_slider.value
	var party := _party_slider.value
	_state_value.text = Economy.money_full(state)
	_party_value.text = Economy.money_full(party)
	_state_hint.text = L.t("kotandan %s kaldı · oy getirmez, borcu kapatır") % Economy.money_full(CardManager.state_quota(peer_id))
	_party_hint.text = L.t("kasanda %s var · oy getirir") % Economy.money_full(CardManager.funds_of(peer_id))
	var prev := CardManager.disaster_aid_of(peer_id, disaster_id)
	var provinces: Array = entry["provinces"]
	_effect.visible = party > 0.0
	_effect.text = L.t("Bölgede +%s oy · Ülke genelinde +%s") % [
		L.dec(Disaster.local_gain(prev, prev + party, provinces.size()), 1), L.dec(Disaster.national_gain(prev, prev + party), 1)]
	var reason := CardManager.aid_block_reason(peer_id, party, state, disaster_id)
	_note.text = reason
	_note.visible = reason != ""
	_confirm.disabled = reason != ""
	_confirm.text = L.t("YAPILAMIYOR") if reason != "" else L.t("YARDIM GÖTÜR · %s") % Economy.money_full(party + state)
