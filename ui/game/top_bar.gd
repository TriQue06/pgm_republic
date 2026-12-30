class_name TopBar
extends PanelContainer
## ÜST BAR: tarih ve tur | partiler ve sıra | kaynaklar. Sağ uçta kalıcı menü
## düğmesine (SettingsOverlay) yer ayrılır.

const HEIGHT := 50.0
const MENU_ROOM := 58

var ctx: GameContext
var _date: Label
var _sub: Label
var _parties: HBoxContainer
var _turn_name: Label
var _time: Label
var _time_bar: ProgressBar
var _alerts: HBoxContainer
var _funds: Label
var _seats: Label
var _approval: Label
var _approval_box: Control
var _treasury: Label

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size.y = HEIGHT
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_BOTTOM, UiTheme.PANEL))
	var row := UiKit.hbox(UiTheme.GAP_M)
	var pad := UiKit.margin(row, UiTheme.PAD, 0)
	pad.add_theme_constant_override("margin_right", MENU_ROOM)
	add_child(pad)
	var date_box := UiKit.vbox(-3)
	date_box.alignment = BoxContainer.ALIGNMENT_CENTER
	date_box.custom_minimum_size.x = 150
	_date = UiKit.label("", UiTheme.FS_HEAD, UiTheme.TEXT, true)
	_sub = UiKit.muted("", UiTheme.FS_TINY)
	date_box.add_child(_date)
	date_box.add_child(_sub)
	row.add_child(date_box)
	row.add_child(UiKit.vrule(30))
	_parties = UiKit.hbox(3)
	row.add_child(_parties)
	var turn_box := UiKit.vbox(2)
	turn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_box.size_flags_horizontal = SIZE_EXPAND_FILL
	turn_box.custom_minimum_size.x = 90
	var turn_line := UiKit.hbox(6)
	_turn_name = UiKit.fill_label("", UiTheme.FS_BODY, UiTheme.TEXT, true)
	turn_line.add_child(_turn_name)
	_time = UiKit.muted("")
	turn_line.add_child(_time)
	turn_box.add_child(turn_line)
	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.max_value = 1.0
	_time_bar.step = 0.001
	_time_bar.custom_minimum_size.y = 3
	_time_bar.mouse_filter = MOUSE_FILTER_IGNORE
	turn_box.add_child(_time_bar)
	row.add_child(turn_box)
	_alerts = UiKit.hbox(6)
	row.add_child(_alerts)
	row.add_child(UiKit.vrule(30))
	_funds = _stat(row, "wallet", L.t("Parti kasası"), &"market")
	_seats = _stat(row, "parl", L.t("Vekillerin / hükümet çoğunluğu"), &"parliament")
	_approval = _stat(row, "heart", L.t("Hükümet onayı"), &"government")
	_approval_box = _approval.get_parent().get_parent()
	_treasury = _stat(row, "coin", L.t("Devlet hazinesi"), &"government")

## Simge + değer; dokununca ilgili görünüm açılır.
func _stat(row: Control, icon: String, tip: String, view: StringName) -> Label:
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.tooltip_text = tip
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.set_meta("stat", icon)
	for state in UiSkin.BUTTON_STATES:
		button.add_theme_stylebox_override(state, UiSkin.button_box(Color.TRANSPARENT, state))
	button.pressed.connect(func(): ctx.open(view))
	var box := UiKit.hbox(5)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(UiKit.icon(icon, 16, UiTheme.TEXT_MUTED))
	var value := UiKit.label("", UiTheme.FS_BODY, UiTheme.TEXT, true)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(value)
	button.add_child(box)
	box.minimum_size_changed.connect(func(): button.custom_minimum_size = Vector2(box.get_combined_minimum_size().x + 10, 32))
	row.add_child(button)
	return value

func refresh() -> void:
	var me := ctx.me()
	var round_number := mini(CardManager.round_number, GameRules.MAX_ROUNDS)
	_date.text = GameRules.period_label(maxi(1, round_number))
	_sub.text = "%s · %s" % [L.t("Tur %d/%d") % [round_number, GameRules.MAX_ROUNDS], GameParts.election_text()]
	_sub.tooltip_text = TurnPhases.title(TurnPhases.period(CardManager.round_number))
	_refresh_parties(me)
	_refresh_alerts()
	UiMotion.count_label(_funds, CardManager.funds_of(me), GameRules.amount)
	var total := GovernmentManager.total_seats()
	var own := int(CardManager.last_seats.get(CardManager.party_of(me), 0))
	_seats.text = "%d/%d" % [own, total] if not CardManager.last_seats.is_empty() else "–"
	_approval_box.visible = CardManager.has_approval()
	if CardManager.has_approval():
		_approval.text = L.pct(CardManager.approval_value(), 0)
	UiMotion.count_label(_treasury, CardManager.state_treasury(), GameRules.amount)
	refresh_time()

func _refresh_parties(me: int) -> void:
	UiKit.clear(_parties)
	var order: Array = CardManager.turn_order if not CardManager.turn_order.is_empty() else MultiplayerManager.players.keys()
	var current := CardManager.current_turn_peer_id()
	var shown: Array = []
	for peer_id in order:
		var pid := CardManager.party_of(int(peer_id))
		if shown.has(pid):
			continue
		shown.append(pid)
		var button := UiKit.button("", func(): ctx.open(&"party", {"id": pid}))
		button.custom_minimum_size = Vector2(34, 38)
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.tooltip_text = "%s · %s" % [UiKit.party_name(pid), PoliticianPresets.display_name(pid)]
		button.set_meta("party", pid)
		var active := current != -1 and CardManager.party_of(current) == pid and not CardManager.game_finished
		for state in UiSkin.BUTTON_STATES:
			var box := UiSkin.flat(UiTheme.SLOT if active else (UiTheme.ROW_HOVER if state == "hover" else Color.TRANSPARENT))
			if active:
				box.border_width_bottom = 3
				box.border_color = UiTheme.ACCENT_TEXT
			button.add_theme_stylebox_override(state, box)
		var badge := UiKit.badge(PartyManager.data_of(pid), 26, pid == CardManager.party_of(me))
		badge.position = Vector2(4, 5)
		badge.size = Vector2(26, 26)
		button.add_child(badge)
		_parties.add_child(button)

func _refresh_alerts() -> void:
	UiKit.clear(_alerts)
	var disaster := CardManager.active_disaster()
	if not disaster.is_empty():
		var left := CardManager.disaster_need_left(disaster)
		_alert("fire", Disaster.title(String(disaster["kind"])), L.t("%s eksik") % Economy.money_full(left) if left > 0.0 else "", UiTheme.BAD,
			func(): ctx.open(&"aid", {"id": int(disaster["id"])}))
	var agenda := CardPresets.agenda_data(CardManager.agenda_type())
	if not agenda.is_empty():
		_alert("bolt", L.t(String(agenda.get("title", ""))), L.t("%s için yasa çok daha etkili") % String(agenda.get("group_title", "")), UiTheme.WARN,
			func(): ctx.open(&"parliament", {"page": "group", "group": String(agenda.get("group", ""))}))

func _alert(icon: String, text: String, tip: String, color: Color, action: Callable) -> void:
	var button := UiKit.button(text, action, &"", icon)
	button.tooltip_text = tip
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.custom_minimum_size.y = 28
	button.add_theme_font_size_override("font_size", UiTheme.FS_SMALL)
	for state in UiSkin.BUTTON_STATES:
		var box := UiSkin.bordered(Color(color, 0.26 if state == "hover" else 0.14), Color(color, 0.6))
		box.content_margin_left = 7
		box.content_margin_right = 7
		button.add_theme_stylebox_override(state, box)
	button.set_meta("alert", icon)
	_alerts.add_child(button)

## Saniyede birkaç kez: süre ve sıra yazısı.
func refresh_time() -> void:
	var current := CardManager.current_turn_peer_id()
	var left := CardManager.turn_seconds_left()
	var full := GameRules.TURN_TIMEOUT
	var color := UiTheme.ACCENT_TEXT
	if CardManager.game_finished:
		_turn_name.text = L.t("Oyun bitti")
		_time.text = ""
		return
	if GovernmentManager.is_voting():
		_turn_name.text = L.t("Meclis oyluyor") if not GovernmentManager.is_coalition_stage() else L.t("Koalisyon görüşmesi")
		left = GovernmentManager.phase_seconds_left()
		color = UiTheme.WARN
	elif GovernmentManager.phase == GovernmentManager.Phase.FORMING:
		_turn_name.text = L.t("Hükümet kuruluyor")
		left = GovernmentManager.phase_seconds_left()
		full = GameRules.FORMATION_TIMEOUT
		color = UiTheme.WARN
	elif current == ctx.me():
		_turn_name.text = L.t("Sıra sende")
	else:
		_turn_name.text = UiKit.party_name(current) if current != -1 else ""
	_time.text = GameRules.format_seconds(left)
	_time_bar.value = clampf(left / maxf(1.0, full), 0.0, 1.0)
	if _time_bar.get_meta("tone", Color.TRANSPARENT) != color:
		_time_bar.set_meta("tone", color)
		_time_bar.add_theme_stylebox_override("fill", UiSkin.flat(color, 0))
		_time_bar.add_theme_stylebox_override("background", UiSkin.flat(UiTheme.SLOT, 0))
		_turn_name.add_theme_color_override("font_color", UiTheme.TEXT)
