class_name ActionBar
extends PanelContainer
## ALT BAR: solda eldeki kartlar, ortada hamleler (oylamada oy düğmeleri),
## sağda turu bitirme. Hamlelerin sırası RoleProfile'dan gelir.

const HEIGHT := 96.0
const CARD := Vector2(54, 72)
const MOVE_INFO := {
	&"organization": ["org", "Teşkilat"], &"miting": ["mega", "Miting"], &"invest": ["invest", "Yatırım"],
	&"parliament": ["parl", "Meclis"], &"aid": ["aid", "Yardım"], &"presidency": ["crown", "Başkanlık"],
}

var ctx: GameContext
var _hand: HBoxContainer
var _hand_title: Label
var _middle: HBoxContainer
var _pass: Button
var _vote_time: Label
## Açılan paketten uçan kartlar inene kadar elde görünmez.
var held_cards := 0

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	custom_minimum_size.y = HEIGHT
	add_theme_stylebox_override("panel", UiSkin.band(SIDE_TOP, UiTheme.PANEL))
	var row := UiKit.hbox(UiTheme.GAP_M)
	add_child(UiKit.margin(row, UiTheme.PAD, 8))
	var hand_box := UiKit.hbox(UiTheme.GAP_S)
	hand_box.custom_minimum_size.x = 250
	hand_box.size_flags_stretch_ratio = 0.7
	hand_box.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(hand_box)
	var info := UiKit.vbox(0)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_child(UiKit.icon("cards", 18, UiTheme.TEXT_MUTED))
	_hand_title = UiKit.muted("", UiTheme.FS_TINY)
	_hand_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_child(_hand_title)
	hand_box.add_child(info)
	var hand_scroll := ScrollContainer.new()
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	hand_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	hand_box.add_child(hand_scroll)
	_hand = UiKit.hbox(5)
	hand_scroll.add_child(_hand)
	row.add_child(UiKit.vrule(64))
	_middle = UiKit.hbox(6)
	_middle.size_flags_horizontal = SIZE_EXPAND_FILL
	_middle.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_middle)
	row.add_child(UiKit.vrule(64))
	_pass = UiKit.button(L.t("TURU BİTİR"), func():
		ctx.cancel_targeting()
		CardManager.pass_turn(), UiSkin.PRIMARY, "next")
	_pass.custom_minimum_size = Vector2(148, 60)
	_pass.size_flags_vertical = SIZE_SHRINK_CENTER
	_pass.set_meta("action_id", "pass")
	row.add_child(_pass)
	ctx.targeting_changed.connect(_refresh_middle)

func refresh() -> void:
	_refresh_hand()
	_refresh_middle()
	_pass.disabled = not ctx.can_move()

# --- El ---------------------------------------------------------------------------------

func _refresh_hand() -> void:
	var me := ctx.me()
	var hand := CardManager.my_inventory()
	var shown := maxi(0, hand.size() - held_cards)
	_hand_title.text = "%d/%d" % [CardManager.card_count(me), CardManager.MAX_HAND_SIZE]
	UiKit.clear(_hand)
	if shown == 0:
		var none := UiKit.label(L.t("Elinde kart yok"), UiTheme.FS_SMALL, UiTheme.TEXT_DIM)
		none.size_flags_vertical = SIZE_SHRINK_CENTER
		_hand.add_child(none)
		return
	for i in shown:
		var type := String(hand[i])
		var button := Button.new()
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = CARD
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.tooltip_text = CardPresets.card_title(type)
		button.set_meta("hand", i)
		var selected: bool = ctx.targeting.get("index", -1) == i
		for state in UiSkin.BUTTON_STATES:
			button.add_theme_stylebox_override(state, UiSkin.bordered(UiTheme.ROW,
				UiTheme.ACCENT_TEXT if selected or state == "hover" else UiTheme.LINE, 2 if selected else 1))
		var card := CollectorCard.make(type, CARD - Vector2(4, 4))
		card.position = Vector2(2, 2)
		button.add_child(card)
		button.pressed.connect(func(): ctx.open(&"card", {"index": i}))
		_hand.add_child(button)

func hand_target() -> Vector2:
	return _hand.global_position + Vector2(float(_hand.get_child_count()) * (CARD.x + 5.0), 0.0) + CARD * 0.5

# --- Hamleler ----------------------------------------------------------------------------

func _refresh_middle() -> void:
	UiKit.clear(_middle)
	_vote_time = null
	if GovernmentManager.is_voting():
		_build_vote()
		return
	for id in RoleProfile.moves(ctx.me()):
		_middle.add_child(_move_button(id))

func _move_button(id: StringName) -> Button:
	var info: Array = MOVE_INFO[id]
	var reason := move_reason(id)
	var active: bool = ctx.targeting.get("move", &"") == id
	var tone := UiTheme.TEXT if reason == "" else UiTheme.TEXT_DIM
	var content := UiKit.vbox(2)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	var icon := UiKit.icon(info[0], 20, tone)
	icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	content.add_child(icon)
	var text := UiKit.fill_label(L.t(info[1]), UiTheme.FS_SMALL, tone, true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(text)
	var button := UiKit.row_button(content, func(): _on_move(id), 60, active)
	button.custom_minimum_size.x = 100
	button.size_flags_horizontal = SIZE_FILL
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.disabled = reason != ""
	button.tooltip_text = reason
	button.set_meta("move", id)
	return button

## Hamle neden başlatılamıyor ("" başlatılabilir).
func move_reason(id: StringName) -> String:
	if id in [&"parliament", &"presidency", &"aid"]:
		return ""  # görünüm her zaman açılır; engeli kendisi yazar
	if CardManager.game_finished:
		return L.t("Oyun bitti.")
	if not CardManager.can_act():
		return L.t("Sıra sende değil.") if not CardManager.is_my_turn() else L.t("Şu an yapılamaz.")
	var lock := TurnPhases.lock_label(String(id), CardManager.round_number)
	if lock != "":
		return lock
	if ctx.move_provinces(id).is_empty():
		var price := {&"miting": CardManager.miting_tier_cost(0), &"invest": 0.0}.get(id, 0.0) as float
		if price > CardManager.funds_of(ctx.me()):
			return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(price)
		return L.t("Şu an uygun il yok.")
	return ""

func _on_move(id: StringName) -> void:
	match id:
		&"parliament", &"aid":
			ctx.open(id)
		&"presidency":
			ctx.overlay_requested.emit(id)
		_:
			if ctx.targeting.get("move", &"") == id:
				ctx.cancel_targeting()
				return
			var province := ctx.province
			ctx.begin_targeting({"kind": "move", "move": id})
			# İl zaten seçiliyse haritadan yeniden seçtirmeden sayfası açılır.
			if province != "" and ctx.move_provinces(id).has(province):
				var page: String = {&"miting": ProvinceView.MITING, &"invest": ProvinceView.INVEST}.get(id, "")
				ctx.open(&"province", {"id": province, "page": page})

# --- Oylama -------------------------------------------------------------------------------

func _build_vote() -> void:
	var me := ctx.me()
	var summary := VoteSummary.current()
	var box := UiKit.vbox(4)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := UiKit.hbox(6)
	head.add_child(UiKit.badge(PartyManager.data_of(GovernmentManager.proposal_peer_id), 22))
	head.add_child(UiKit.fill_label("%s · %s" % [summary["title"], summary["text"]] if summary["text"] != "" else String(summary["title"]), UiTheme.FS_BODY, UiTheme.TEXT, true))
	_vote_time = UiKit.label(GameRules.format_seconds(GovernmentManager.phase_seconds_left()), UiTheme.FS_BODY, UiTheme.WARN, true)
	head.add_child(_vote_time)
	box.add_child(head)
	box.add_child(_vote_meter())
	box.add_child(UiKit.fill_label(VoteSummary.status(me), UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	_middle.add_child(box)
	if not GovernmentManager.eligible_voter_ids().has(me) or GovernmentManager.has_voted(me):
		return
	var votes := UiKit.hbox(4)
	votes.alignment = BoxContainer.ALIGNMENT_CENTER
	_vote_button(votes, L.t("EVET"), GovernmentManager.VOTE_YES, UiSkin.POSITIVE, "check", summary["yes_target"])
	if not GovernmentManager.is_coalition_stage():
		_vote_button(votes, L.t("ÇEKİMSER"), GovernmentManager.VOTE_ABSTAIN, &"", "dash", "")
	_vote_button(votes, L.t("HAYIR"), GovernmentManager.VOTE_NO, UiSkin.DANGER, "x", summary["no_target"])
	_middle.add_child(votes)

func _vote_button(parent: Control, text: String, choice: int, kind: StringName, icon: String, target: String) -> void:
	var button := UiKit.button(text, func(): GovernmentManager.cast_vote(choice), kind, icon)
	button.custom_minimum_size = Vector2(84, 46)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", UiTheme.FS_SMALL)
	button.set_meta("vote", choice)
	if target != "":
		# Bu oy hedeflediğin seçmen grubuna yarar.
		button.tooltip_text = L.t("Hedefin: %s") % VoterGroups.title(target)
		var mark := UiKit.icon("target", 12, UiTheme.ON_COLOR)
		mark.position = Vector2(4, 4)
		mark.size = Vector2(12, 12)
		button.add_child(mark)
	parent.add_child(button)

## Evet soldan, hayır sağdan dolar; çizgi geçme sınırıdır.
func _vote_meter() -> Control:
	if GovernmentManager.is_coalition_stage():
		var ids := GovernmentManager.eligible_voter_ids()
		var given := ids.filter(func(id): return GovernmentManager.has_voted(int(id))).size()
		return UiKit.meter([[float(given) / maxf(1.0, ids.size()), UiTheme.OK]], 8.0)
	var total := float(maxi(1, GovernmentManager.total_seats()))
	var votes := GovernmentManager.vote_seat_totals()
	var yes := votes.x / total
	var no := votes.y / total
	var abstain := GovernmentManager.abstain_seats() / total
	var mark := 0.5
	if GovernmentManager.proposal_kind == GovernmentManager.KIND_CONSTITUTION:
		mark = GovernmentManager.constitution_threshold_seats() / total
	var row := UiKit.hbox(8)
	row.add_child(UiKit.label(str(votes.x), UiTheme.FS_BODY, UiSkin.readable(UiTheme.OK), true))
	row.add_child(UiKit.meter([[yes, UiTheme.OK], [maxf(0.0, 1.0 - yes - no - abstain), UiTheme.SLOT], [abstain, UiTheme.NEUTRAL], [no, UiTheme.BAD]], 8.0, mark))
	row.add_child(UiKit.label(str(votes.y), UiTheme.FS_BODY, UiSkin.readable(UiTheme.BAD), true))
	return row

func refresh_time() -> void:
	if _vote_time != null:
		_vote_time.text = GameRules.format_seconds(GovernmentManager.phase_seconds_left())
