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
		flow.add_child(chip(UiIcons.rect("shield", 16.0, UiTheme.TEXT), signed(drop, 0), drop))
	return flow

static func chip(icon: Control, text: String, tone: float) -> PanelContainer:
	var line := UiKit.hbox(4)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(icon)
	line.add_child(UiKit.label(text, UiTheme.FS_SMALL, UiTheme.TEXT if tone == 0.0 else UiSkin.readable(UiTheme.OK if tone > 0.0 else UiTheme.BAD), true))
	var style := UiSkin.bordered(UiTheme.ROW, UiTheme.LINE)
	style.content_margin_left = 6
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return UiKit.panel(style, line)

static func signed(value: float, digits: int) -> String:
	var shown := snappedf(absf(value), pow(10.0, -digits))
	return ("+" if value > 0.0 else "−") + L.dec(shown, digits) if shown > 0.0 else "0"
