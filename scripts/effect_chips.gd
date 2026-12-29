class_name EffectChips
extends RefCounted
## BEKLENEN ETKİ ÇİPLERİ (0.0.406): simge + işaretli sayı. Hesap MoveRules'tadır.

## effects: {"groups": [{"group", "share"}], "pole", "lean", "consistency",
## "satisfaction": [{"group", "amount"}]} — olmayan alan çizilmez.
static func row(effects: Dictionary) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item in effects.get("groups", []):
		flow.add_child(chip(VoterGroupIcon.make(String(item["group"]), 16.0, true), signed(float(item["share"]), 1), float(item["share"])))
	for item in effects.get("satisfaction", []):
		var up := float(item["amount"]) > 0.0
		var face := UiIcons.rect("smile" if up else "frown", 16.0, VoterGroups.color(String(item["group"])))
		flow.add_child(chip(face, signed(float(item["amount"]), 0), float(item["amount"])))
	var pole := String(effects.get("pole", ""))
	if pole != "":
		flow.add_child(chip(UiIcons.rect("tri", 16.0, Ideology.color(pole), 3.4), signed(float(effects["lean"]), 0), 0.0))
	var drop := float(effects.get("consistency", 0.0))
	if absf(drop) >= 0.5:
		flow.add_child(chip(UiIcons.rect("shield", 16.0, UiTheme.INK), signed(drop, 0), drop))
	return flow

static func chip(icon: Control, text: String, tone: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiSkin.flat(UiTheme.ROW, 9)
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	panel.add_theme_stylebox_override("panel", style)
	var row_box := HBoxContainer.new()
	row_box.add_theme_constant_override("separation", 4)
	row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row_box)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_box.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.mono(true))
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", UiTheme.GREEN_DARK if tone > 0.0 else (UiTheme.CRISIS if tone < 0.0 else UiTheme.TEXT))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_box.add_child(label)
	return panel

static func signed(value: float, digits: int) -> String:
	var shown := snappedf(absf(value), pow(10.0, -digits))
	return ("+" if value > 0.0 else "−") + L.dec(shown, digits) if shown > 0.0 else "0"
