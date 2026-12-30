class_name TopBar
extends PanelContainer
## ÜST BAR: tarih ve tur | sıra ve süre | afet uyarısı. Sağ uçta kalıcı menü
## düğmesine (SettingsOverlay) yer ayrılır.

const HEIGHT := 50.0
const MENU_ROOM := 58

var ctx: GameContext
var _date: Label
var _sub: Label
var _turn_name: Label
var _time: Label
var _time_bar: ProgressBar
var _alerts: HBoxContainer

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
	var turn_box := UiKit.vbox(2)
	turn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_box.custom_minimum_size.x = 300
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
	row.add_child(UiKit.spacer())

func refresh() -> void:
	var round_number := mini(CardManager.round_number, GameRules.MAX_ROUNDS)
	_date.text = GameRules.period_label(maxi(1, round_number))
	_sub.text = "%s · %s" % [L.t("Tur %d/%d") % [round_number, GameRules.MAX_ROUNDS], GameParts.election_text()]
	_sub.tooltip_text = TurnPhases.title(TurnPhases.period(CardManager.round_number))
	_refresh_alerts()
	refresh_time()

func _refresh_alerts() -> void:
	UiKit.clear(_alerts)
	var disaster := CardManager.active_disaster()
	if not disaster.is_empty():
		var left := CardManager.disaster_need_left(disaster)
		_alert("fire", Disaster.title(String(disaster["kind"])), L.t("%s eksik") % Economy.money_full(left) if left > 0.0 else "", UiTheme.BAD,
			func(): ctx.open(&"aid", {"id": int(disaster["id"])}))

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
