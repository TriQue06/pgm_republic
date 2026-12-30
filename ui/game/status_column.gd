class_name StatusColumn
extends PanelContainer
## SAĞ SÜTUN: üç sabit bölüm (Ülkenin durumu, Meclis, Hükümet), altında ayrıntı
## (ContextPanel) ve oyuncu durumu. Bir bölüm açık durur, ötekiler tek satırdır.
## Ayrıntı açıkken üçü de tek satıra iner. Açık bölümün başlığı ayrıntısını açar.

const WIDTH := 320.0
const HEAD := 36.0

## Ekran seçimden sonra yeniden açılınca açık bölüm korunur.
static var saved_section: StringName = &"country"

var ctx: GameContext
var panel := ContextPanel.new()
var card := PlayerCard.new()
var _sections: VBoxContainer
var _tabs: HBoxContainer

func setup(context: GameContext) -> void:
	ctx = context
	panel.setup(context)
	card.setup(context)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_LEFT, UiTheme.PANEL))
	var rows := UiKit.vbox(0)
	add_child(rows)
	_sections = UiKit.vbox(0)
	rows.add_child(_sections)
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	rows.add_child(panel)
	_tabs = UiKit.hbox(4)
	rows.add_child(UiKit.margin(_tabs, 8, 6))
	rows.add_child(card)
	panel.view_changed.connect(func(_id): refresh())

func refresh() -> void:
	card.refresh()
	var detail := panel.current != &""
	_sections.size_flags_vertical = SIZE_FILL if detail else SIZE_EXPAND_FILL
	_tabs.get_parent().visible = not detail
	UiKit.clear(_sections)
	for id in RoleProfile.SECTIONS:
		var open: bool = not detail and id == saved_section
		_sections.add_child(_header(id, open))
		if open:
			var box := UiKit.vbox(6)
			match id:
				&"country": _country(box)
				&"parliament": _parliament(box)
				&"government": _government(box)
			_sections.add_child(UiKit.margin(box, UiTheme.PAD, 8))
			_sections.add_child(UiKit.rule())
	UiKit.clear(_tabs)
	for id in RoleProfile.nav_items(ctx.me()):
		_tabs.add_child(_tab(id))

func _header(id: StringName, open: bool) -> Button:
	var info: Array = RoleProfile.SECTIONS[id]
	# Alt görünümler kendi başlığının altında yanar.
	var owner_id: StringName = {&"actions": &"government", &"laws": &"parliament"}.get(panel.current, panel.current)
	var active := open or owner_id == id
	var row := UiKit.hbox()
	row.add_child(UiKit.icon(info[0], 17, UiTheme.TEXT if active else UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(L.t(info[1]), UiTheme.FS_BODY, UiTheme.TEXT, true))
	row.add_child(UiKit.muted(L.t("Ayrıntı") if open else _digest(id)))
	row.add_child(UiKit.icon("chevR", 14, UiTheme.TEXT_DIM))
	var button := UiKit.row_button(row, _on_header.bind(id), HEAD)
	for state in UiSkin.BUTTON_STATES:
		var box := UiSkin.band(SIDE_BOTTOM, UiTheme.ROW_HOVER if state == "hover" else (UiTheme.SLOT if active and not open else UiTheme.PANEL))
		button.add_theme_stylebox_override(state, box)
	row.offset_left = UiTheme.PAD
	row.offset_right = -UiTheme.PAD
	button.set_meta("section", id)
	button.set_meta("open", open)
	return button

## Kapalı bölüm önce açılır; açık bölüme yeniden dokunmak ayrıntı sayfasını açar.
func _on_header(id: StringName) -> void:
	if panel.current == &"" and saved_section == id:
		ctx.open(id)
		return
	saved_section = id
	if panel.current != &"":
		panel.close()
	else:
		refresh()

## Kapalı bölümün tek satırlık özeti.
func _digest(id: StringName) -> String:
	match id:
		&"country":
			return L.t("Enf. %s · İşs. %s") % [L.pct(CardManager.country.indicator(CountryState.INFLATION), 1),
				L.pct(CardManager.country.indicator(CountryState.UNEMPLOYMENT), 1)]
		&"parliament":
			return "%d / %d" % [GovernmentManager.government_seats(), GovernmentManager.total_seats()] if GovernmentManager.has_government() else ""
	if not GovernmentManager.has_government():
		return L.t("Hükümet yok")
	return L.t("Onay %s") % L.pct(CardManager.approval_value(), 0) if CardManager.has_approval() else ""

func _country(box: VBoxContainer) -> void:
	var country := CardManager.country
	var grid := UiKit.grid(2, 6)
	box.add_child(grid)
	for id in CountryView.INDICATOR_INFO:
		var info: Array = CountryView.INDICATOR_INFO[id]
		_tile(grid, info[0], L.t(info[1]), L.pct(country.indicator(id), 1))
	_tile(grid, "bank", L.t("Hazine"), GameRules.amount(country.treasury()))
	_tile(grid, "coin", L.t("Vergi"), Economy.tax_title(country.tax_level()))
	var values := {}
	for group in VoterGroups.GROUP_IDS:
		values[group] = CardManager.satisfaction_of(String(group))
	box.add_child(GameParts.groups(values, {"percent": false, "scale": 100.0,
		"alerts": CardManager.society.protests.map(func(p): return String(p["group"]))}))

static func _tile(parent: Control, icon: String, text: String, value: String) -> void:
	var row := UiKit.hbox(5)
	row.add_child(UiKit.icon(icon, 14, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(text, UiTheme.FS_SMALL, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.label(value, UiTheme.FS_BODY, UiTheme.TEXT, true))
	var tile := UiKit.card(row)
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(tile)

func _parliament(box: VBoxContainer) -> void:
	box.add_child(GameParts.parliament(128))
	if GovernmentManager.has_government():
		var seats := GovernmentManager.government_seats()
		var total := maxi(1, GovernmentManager.total_seats())
		box.add_child(UiKit.kv(L.t("Hükümet"), "%d / %d" % [seats, total], UiTheme.TEXT if seats * 2 > total else UiTheme.WARN, "gov"))
		box.add_child(UiKit.meter([[float(seats) / total, UiTheme.ACCENT]], 5.0, 0.5))
	box.add_child(UiKit.kv(L.t("Sonraki seçim"), GameParts.election_text(), UiTheme.TEXT, "ballot"))
	box.add_child(LawsView.button(ctx))

func _government(box: VBoxContainer) -> void:
	if not GovernmentManager.has_government():
		box.add_child(UiKit.empty(L.t("Hükümet yok")))
		return
	for pid in GovernmentManager.government_party_ids():
		box.add_child(UiKit.card(GameParts.party_line(int(pid), GameParts.posts_text(int(pid), GovernmentManager.government),
			[str(GovernmentManager.seats_of(int(pid)))], int(pid) == ctx.party())))
	if CardManager.has_approval():
		var value := CardManager.approval_value()
		var row := UiKit.kv(L.t("Hükümet onayı"), L.pct(value, 0), UiTheme.TEXT, "heart")
		row.add_child(GameParts.delta(CardManager.approval_delta(), 1))
		box.add_child(row)
		box.add_child(UiKit.meter([[value / 100.0, UiTheme.OK if value >= PublicOpinion.APPROVAL_NEUTRAL else UiTheme.WARN]], 6.0, 0.5))
	box.add_child(GovernmentView.actions_button(ctx))

func _tab(id: StringName) -> Button:
	var info: Array = RoleProfile.NAV[id]
	var count := CardManager.society.protests.size() if id == &"society" else 0
	var button := UiKit.button(L.t(info[1]) + (" (%d)" % count if count > 0 else ""), func(): ctx.open(id), &"", info[0])
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.set_meta("nav", id)
	return button
