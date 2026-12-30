class_name PlayerCard
extends PanelContainer
## OYUNCU DURUMU (sağ alt köşe): kendi partin ve turu bitirme.

var ctx: GameContext
var _top: VBoxContainer
var _pass: Button

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_TOP, UiTheme.ROW))
	var box := UiKit.vbox(8)
	add_child(UiKit.margin(box, UiTheme.PAD, 9))
	_top = UiKit.vbox(0)
	box.add_child(_top)
	_pass = UiKit.button(L.t("TURU BİTİR"), func():
		ctx.cancel_targeting()
		CardManager.pass_turn(), UiSkin.PRIMARY, "next")
	_pass.custom_minimum_size.y = 42
	_pass.set_meta("action_id", "pass")
	box.add_child(_pass)

func refresh() -> void:
	_pass.disabled = not ctx.can_move()
	UiKit.clear(_top)
	var me := ctx.me()
	var pid := ctx.party()
	var independent := PartyManager.is_independent(me)
	var content := UiKit.vbox(7)
	var head := UiKit.hbox()
	head.add_child(UiKit.badge(PartyManager.data_of(me), 32, true))
	var names := UiKit.vbox(-2)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiKit.fill_label(L.t("Bağımsız") if independent else UiKit.party_name(pid), UiTheme.FS_HEAD, UiTheme.TEXT, true))
	var sub: PackedStringArray = [GameParts.role_text(me)]
	var pole := "" if independent else Ideology.dominant(CardManager.ideology_of(me))
	if pole != "":
		sub.append(Ideology.title(pole))
	names.add_child(UiKit.fill_label(" · ".join(sub), UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	head.add_child(names)
	head.add_child(UiKit.icon("chevR", 14, UiTheme.TEXT_DIM))
	content.add_child(head)
	var grid := UiKit.grid(2, 0)
	grid.add_theme_constant_override("h_separation", UiTheme.GAP_L)
	grid.add_theme_constant_override("v_separation", 2)
	content.add_child(grid)
	_stat(grid, "wallet", L.t("Kasa"), GameRules.amount(CardManager.funds_of(me)))
	_stat(grid, "parl", L.t("Vekil"), str(int(CardManager.last_seats.get(pid, 0))) if not CardManager.last_seats.is_empty() else "–")
	_stat(grid, "ballot", L.t("Oy"), GameParts.percent(float(CardManager.last_vote_shares.get(pid, -1.0))))
	if not independent:
		var vitality := CardManager.society.vitality_of(pid)
		_stat(grid, "bolt", L.t("Canlılık"), str(roundi(vitality)), UiTheme.BAD if VoterModel.vitality_leak(vitality) > 0.0 else UiTheme.TEXT)
		_stat(grid, "shield", L.t("Tutarlılık"), L.pct(CardManager.consistency_of(me) * 100.0, 0))
	_stat(grid, "target", L.t("Puan"), str(GovernmentManager.score_of(me)))
	var button := UiKit.row_button(content, func(): ctx.open(&"party", {"id": pid, "toggle": true}), 0)
	for state in UiSkin.BUTTON_STATES:
		button.add_theme_stylebox_override(state, UiSkin.flat(UiTheme.ROW_HOVER if state == "hover" else Color.TRANSPARENT))
	content.offset_left = 0
	content.offset_right = 0
	button.custom_minimum_size.y = content.get_combined_minimum_size().y
	content.minimum_size_changed.connect(func(): button.custom_minimum_size.y = content.get_combined_minimum_size().y)
	button.set_meta("action_id", "own_party")
	_top.add_child(button)

func _stat(parent: Control, icon: String, text: String, value: String, color: Color = UiTheme.TEXT) -> void:
	var row := UiKit.hbox(6)
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(UiKit.icon(icon, 14, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(text, UiTheme.FS_SMALL, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.label(value, UiTheme.FS_BODY, color, true))
	parent.add_child(row)
