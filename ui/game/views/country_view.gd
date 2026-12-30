class_name CountryView
extends GameView
## ÜLKE DURUMU: ekonomik göstergeler, hazine, vergi, hükümet onayı ve sekiz
## grubun memnuniyeti. Yalnız gösterir; bütün değerler CardManager.country'den.

## Gösterge -> simge, ad, ölçeğin üst ucu (yüzde).
const INDICATOR_INFO := {
	CountryState.INFLATION: ["up", "Enflasyon", 20.0],
	CountryState.UNEMPLOYMENT: ["tool", "İşsizlik", 20.0],
}
const NUMBER_SIZE := UiTheme.FS_TITLE

func title() -> String:
	return L.t("Ülke")

func build() -> void:
	var country := CardManager.country
	var grid := UiKit.grid(2, 6)
	add_child(grid)
	for id in INDICATOR_INFO:
		var info: Array = INDICATOR_INFO[id]
		var value := country.indicator(id)
		_tile(grid, id, info[0], L.t(info[1]), L.pct(value, 1), UiKit.meter([[value / float(info[2]), UiTheme.ACCENT_TEXT]], 5.0))
	var income := UiKit.hbox(4)
	income.add_child(UiKit.icon("up", 12, UiTheme.OK))
	income.add_child(UiKit.label("+" + Economy.money_full(CardManager.expected_revenue()), UiTheme.FS_TINY, UiTheme.OK, true))
	income.tooltip_text = L.t("Tur sonu geliri")
	_tile(grid, "treasury", "bank", L.t("Hazine"), Economy.money_full(country.treasury()), income)
	_tile(grid, "tax", "coin", L.t("Vergi"), Economy.tax_title(country.tax_level()), _steps(country.tax_level() + 1, Economy.TAX_LEVELS.size()))
	if CardManager.has_approval():
		_approval()
	add_child(GovernmentView.actions_button(ctx))
	add_child(LawsView.button(ctx))
	section(L.t("Memnuniyet"))
	var values := {}
	var deltas := {}
	for group in VoterGroups.GROUP_IDS:
		values[group] = CardManager.satisfaction_of(String(group))
		deltas[group] = CardManager.satisfaction_trend(String(group))
	add_child(GameParts.groups(values, {"percent": false, "scale": 100.0, "deltas": deltas,
		"alerts": CardManager.society.protests.map(func(p): return String(p["group"]))}))

## Simge ve ad, altında büyük değer ve küçük gösterge.
func _tile(parent: Control, id: String, icon_name: String, text: String, value: String, gauge: Control) -> void:
	var box := UiKit.vbox(4)
	var head := UiKit.hbox(5)
	head.add_child(UiKit.icon(icon_name, 15, UiTheme.TEXT_MUTED))
	head.add_child(UiKit.fill_label(text, UiTheme.FS_SMALL, UiTheme.TEXT_MUTED))
	box.add_child(head)
	box.add_child(UiKit.fill_label(value, NUMBER_SIZE, UiTheme.TEXT, true))
	var foot := UiKit.hbox(0)
	foot.custom_minimum_size.y = 16
	gauge.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(gauge)
	box.add_child(foot)
	var card := UiKit.card(box)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.set_meta("country", id)
	parent.add_child(card)

## Kademe göstergesi: dolu / boş dilimler.
static func _steps(filled: int, total: int) -> HBoxContainer:
	var row := UiKit.hbox(3)
	for i in total:
		row.add_child(UiKit.meter([[1.0 if i < filled else 0.0, UiTheme.ACCENT_TEXT]], 5.0))
	return row

func _approval() -> void:
	var value := CardManager.approval_value()
	var box := UiKit.vbox(6)
	var row := UiKit.hbox(6)
	row.add_child(UiKit.icon("heart", 18, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(L.t("Hükümet onayı"), UiTheme.FS_BODY, UiTheme.TEXT_MUTED))
	row.add_child(GameParts.delta(CardManager.approval_delta(), 1))
	row.add_child(UiKit.label(L.pct(value, 0), NUMBER_SIZE, UiTheme.TEXT, true))
	box.add_child(row)
	# Çizgi %50: altı hükümete oy kaybettirir.
	box.add_child(UiKit.meter([[value / 100.0, UiTheme.OK if value >= PublicOpinion.APPROVAL_NEUTRAL else UiTheme.WARN]], 7.0, 0.5))
	var card := UiKit.card(box)
	card.set_meta("country", "approval")
	add_child(card)
