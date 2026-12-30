class_name CabinetMeeting
extends Control
## KABİNE TOPLANTISI EKRANI (0.0.410). Durum CardManager.cabinet'te; her
## değişimde sync() yeniden kurar. Bu ekran yalnız gösterir ve kararı iletir.
##   draft  : bakanlıklar solda, seçili bakanlığın üç icraat kartı sağda.
##   decide : bütün öneriler tek listede; başbakan her birini kabul / reddeder.
##   reveal : kararlar. Muhalefet toplantı sürerken yalnız bekler.

const BOARD := Vector2(1120, 620)
const SIDE := 210.0

var _round := -1
var _stage := ""
## Seçili bakanlığın masa sırası.
var _picked := -1
var _deadline_ms := 0
var _timer: Label
var _board: PanelContainer
var _closing := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 120
	add_child(UiKit.dim(0.8))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	_board = UiKit.panel(UiSkin.board())
	center.add_child(_board)
	resized.connect(_fit)
	_fit()
	UiMotion.fade_in(self, 0.2)
	sync()

func _fit() -> void:
	_board.custom_minimum_size = BOARD.min(size - Vector2(40, 40)).max(Vector2(600, 400))

func _process(_delta: float) -> void:
	if is_instance_valid(_timer):
		_timer.text = GameRules.format_seconds(float(_deadline_ms - Time.get_ticks_msec()) / 1000.0)

func sync() -> void:
	if _closing:
		return
	var stage := CardManager.cabinet_stage()
	if stage == "":
		close()
		return
	if int(CardManager.cabinet["round"]) != _round:
		_round = int(CardManager.cabinet["round"])
		_picked = -1
	if stage == "reveal" and _stage != "reveal":
		AudioManager.play("paper_slap")
	_stage = stage
	_deadline_ms = Time.get_ticks_msec() + int(CardManager.cabinet_seconds_left() * 1000.0)
	_build()

func close() -> void:
	if _closing:
		return
	_closing = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)

func _me() -> int:
	return CardManager.party_of(multiplayer.get_unique_id())

func _build() -> void:
	UiKit.clear(_board)
	var box := UiKit.vbox(UiTheme.GAP_M)
	_board.add_child(box)
	box.add_child(_header())
	box.add_child(UiKit.rule())
	var body: Control
	if not CardManager.cabinet_parties().has(_me()):
		body = _proposals(true) if _stage == "reveal" else _waiting(L.t("Kabine toplantıda"))
	elif _stage == "draft":
		body = _draft()
	else:
		body = _proposals(_stage == "reveal")
	body.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(body)

# --- Üst şerit: aşama, hazine, süre -------------------------------------------------------
func _header() -> Control:
	var row := UiKit.hbox(UiTheme.GAP_M)
	row.add_child(UiKit.icon("gov", 24))
	row.add_child(UiKit.label(L.t("Kabine Toplantısı"), UiTheme.FS_TITLE, UiTheme.TEXT, true))
	for step in [["draft", L.t("Bakanlar")], ["decide", ActionParts.head_title()], ["reveal", L.t("Sonuç")]]:
		row.add_child(UiKit.chip(step[1], UiTheme.ACCENT_TEXT if step[0] == _stage else UiTheme.TEXT_DIM))
	row.add_child(UiKit.spacer())
	var money := UiKit.hbox(6)
	money.set_meta("cabinet_treasury", true)
	money.add_child(UiKit.icon("coin", 18, UiTheme.TEXT_MUTED))
	money.add_child(UiKit.label(Economy.money_full(CardManager.state_treasury()), UiTheme.FS_TITLE, UiTheme.TEXT, true))
	var spent := 0.0
	for desk in CardManager.cabinet_desks():
		if desk["decision"] == "approve":
			spent += float(CardManager.desk_action(desk)["cost"])
	if spent > 0.0:
		money.add_child(UiKit.label("−" + GameRules.amount(spent), UiTheme.FS_SMALL, UiTheme.BAD, true))
	row.add_child(money)
	if _stage != "reveal":
		row.add_child(UiKit.vrule(24))
		row.add_child(UiKit.icon("clock", 16, UiTheme.TEXT_MUTED))
		_timer = UiKit.label("", UiTheme.FS_HEAD, UiTheme.TEXT, true)
		_timer.custom_minimum_size.x = 40
		row.add_child(_timer)
		_process(0.0)
	return row

func _waiting(text: String) -> Control:
	var center := CenterContainer.new()
	var box := UiKit.vbox(UiTheme.GAP_M)
	center.add_child(box)
	var badges := UiKit.hbox(UiTheme.GAP_M)
	badges.alignment = BoxContainer.ALIGNMENT_CENTER
	for pid in CardManager.cabinet_parties():
		badges.add_child(UiKit.badge(PartyManager.data_of(pid), 56))
	box.add_child(badges)
	var line := UiKit.label(text, UiTheme.FS_HEAD, UiTheme.TEXT_MUTED, true)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	return center

# --- Bakanlık aşaması -----------------------------------------------------------------------
func _own_desks() -> Array:
	var desks := CardManager.cabinet_desks()
	return range(desks.size()).filter(func(i): return int(desks[i]["party"]) == _me())

func _draft() -> Control:
	var own := _own_desks()
	if own.is_empty():
		return _waiting(L.t("Bakanlar icraat seçiyor"))
	if not own.has(_picked):
		_picked = own[0]
	var row := UiKit.hbox(UiTheme.GAP_L)
	var list := UiKit.vbox(6)
	list.custom_minimum_size.x = SIDE
	for index in own:
		list.add_child(_ministry_row(index))
	list.add_child(UiKit.spacer())
	if own.any(func(i): return int(CardManager.cabinet_desk(i)["choice"]) == CardManager.CHOICE_NONE):
		var skip := UiKit.button(L.t("Kalanları pas geç"), _pass_rest, UiSkin.GHOST, "next")
		skip.set_meta("action_id", "cabinet_pass_all")
		list.add_child(skip)
	else:
		list.add_child(UiKit.note(L.t("Ortaklar bekleniyor. Seçimini değiştirebilirsin."), UiTheme.TEXT_DIM))
	row.add_child(list)
	row.add_child(UiKit.vrule(0))
	row.get_child(-1).size_flags_vertical = SIZE_FILL
	row.add_child(_options())
	return row

func _ministry_row(index: int) -> Button:
	var desk := CardManager.cabinet_desk(index)
	var row := UiKit.hbox(8)
	row.add_child(UiKit.icon(ActionParts.ministry_icon(desk["ministry"]), 18, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(ActionParts.ministry_name(desk["ministry"]), UiTheme.FS_BODY, UiTheme.TEXT, true))
	var choice := int(desk["choice"])
	if choice == CardManager.CHOICE_PASS:
		row.add_child(UiKit.icon("dash", 16, UiTheme.TEXT_DIM))
	elif choice >= 0:
		row.add_child(UiKit.icon("check", 16, UiTheme.OK))
	var button := UiKit.row_button(row, func():
		_picked = index
		_build(), 42, index == _picked)
	button.set_meta("cabinet_ministry", desk["ministry"])
	return button

func _options() -> Control:
	var desk := CardManager.cabinet_desk(_picked)
	var box := UiKit.vbox(UiTheme.GAP_M)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	var cards := UiKit.hbox(UiTheme.GAP_M)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	for i in (desk["options"] as Array).size():
		cards.add_child(_card(desk["options"][i], i, int(desk["choice"]) == i))
	box.add_child(cards)
	var passed := int(desk["choice"]) == CardManager.CHOICE_PASS
	var skip := UiKit.button(L.t("Pas geçildi") if passed else L.t("Pas geç"), _choose.bind(CardManager.CHOICE_PASS), &"", "dash")
	skip.disabled = passed
	skip.set_meta("action_id", "cabinet_pass")
	box.add_child(skip)
	return box

func _card(action: Dictionary, choice: int, chosen: bool) -> Control:
	var affordable := float(action["cost"]) <= CardManager.state_treasury()
	var box := UiKit.vbox(10)
	var name_label := UiKit.note(CabinetActions.title(action), UiTheme.TEXT, UiTheme.FS_HEAD)
	name_label.custom_minimum_size.y = 46
	box.add_child(name_label)
	box.add_child(UiKit.note(CabinetActions.text(action), UiTheme.TEXT_MUTED))
	var facts := UiKit.flow(5)
	facts.add_child(ActionParts.cost_chip(action, affordable))
	facts.add_child(ActionParts.time_chip(CardManager.action_rounds_left()))
	facts.add_child(UiKit.chip(CabinetActions.size_title(action)))
	box.add_child(facts)
	var lean := UiKit.flow(5)
	lean.add_child(ActionParts.lean_chip(action))
	box.add_child(lean)
	box.add_child(UiKit.section(L.t("Her tur"), L.t("memnuniyet")))
	box.add_child(ActionParts.effect_rows(action, float(CardManager.action_shares(_me()).get(_me(), 0.0))))
	box.add_child(UiKit.spacer())
	if not affordable:
		box.add_child(UiKit.note(L.t("Hazine yetmiyor"), UiTheme.BAD, UiTheme.FS_SMALL))
	var pick := UiKit.button(L.t("Seçildi") if chosen else L.t("Seç"), _choose.bind(choice), UiSkin.POSITIVE if chosen else UiSkin.PRIMARY, "check" if chosen else "")
	pick.disabled = chosen
	pick.set_meta("action_id", "cabinet_pick")
	box.add_child(pick)
	var card := UiKit.panel(UiSkin.bordered(UiTheme.ROW, UiTheme.OK if chosen else UiTheme.LINE, 2 if chosen else 1, UiTheme.PAD), box)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.custom_minimum_size.x = 1
	return card

## Seçimi iletir ve karar bekleyen sıradaki bakanlığa geçer.
func _choose(choice: int) -> void:
	AudioManager.play("click")
	var index := _picked
	for i in _own_desks():
		if i != index and int(CardManager.cabinet_desk(i)["choice"]) == CardManager.CHOICE_NONE:
			_picked = i
			break
	CardManager.choose_action(index, choice)

func _pass_rest() -> void:
	for i in _own_desks():
		if int(CardManager.cabinet_desk(i).get("choice", 0)) == CardManager.CHOICE_NONE:
			CardManager.choose_action(i, CardManager.CHOICE_PASS)

# --- Başbakan aşaması ve sonuç --------------------------------------------------------------
func _proposals(result: bool) -> Control:
	var list := UiKit.vbox(6)
	var desks := CardManager.cabinet_desks()
	for index in desks.size():
		if int(desks[index]["choice"]) >= 0:
			list.add_child(_proposal(index, desks[index], result))
	return UiKit.scroll(list)

func _proposal(index: int, desk: Dictionary, result: bool) -> Control:
	var action := CardManager.desk_action(desk)
	var owner_id := int(desk["party"])
	var peer := multiplayer.get_unique_id()
	var row := UiKit.hbox(UiTheme.GAP_M)
	row.add_child(UiKit.badge(PartyManager.data_of(owner_id), 34, owner_id == _me()))
	var middle := UiKit.vbox(5)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(UiKit.label("%s · %s" % [ActionParts.ministry_name(desk["ministry"]), UiKit.party_name(owner_id)], UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	var head := UiKit.hbox(8)
	head.add_child(UiKit.fill_label(CabinetActions.title(action), UiTheme.FS_HEAD, UiTheme.TEXT, true))
	head.add_child(ActionParts.lean_chip(action))
	head.add_child(ActionParts.time_chip(CardManager.action_rounds_left()))
	middle.add_child(head)
	middle.add_child(ActionParts.effects(action, float(CardManager.action_shares(owner_id).get(_me(), 0.0))))
	row.add_child(middle)
	var affordable := float(action["cost"]) <= CardManager.state_treasury()
	var decision := String(desk["decision"])
	var cost := UiKit.label(Economy.money_full(float(action["cost"])), UiTheme.FS_HEAD, UiTheme.TEXT if affordable or decision != "" else UiTheme.BAD, true)
	cost.custom_minimum_size.x = 80
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cost.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(cost)
	var side := UiKit.hbox(6)
	side.custom_minimum_size.x = 190
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_vertical = SIZE_SHRINK_CENTER
	if decision != "":
		var yes := decision == "approve"
		side.add_child(UiKit.chip(L.t("Kabul edildi") if yes else (L.t("Süre doldu") if decision == "timeout" else L.t("Reddedildi")),
			UiTheme.OK if yes else UiTheme.BAD, "check" if yes else "x"))
	elif CardManager.can_judge_action(peer, index):
		var accept := UiKit.button(L.t("Kabul"), CardManager.judge_action.bind(index, true), UiSkin.POSITIVE, "check")
		accept.disabled = not CardManager.can_accept_action(peer, index)
		accept.tooltip_text = L.t("Hazine yetmiyor") if not affordable else ""
		accept.set_meta("action_id", "cabinet_accept")
		side.add_child(accept)
		var reject := UiKit.button(L.t("Ret"), CardManager.judge_action.bind(index, false), UiSkin.DANGER, "x")
		reject.set_meta("action_id", "cabinet_reject")
		side.add_child(reject)
	elif not result:
		side.add_child(UiKit.icon("clock", 18, UiTheme.TEXT_DIM))
	row.add_child(side)
	return UiKit.card(row)

# --- Sonucu erken kapatma (tek insanlı oyun) ----------------------------------------------------
func _gui_input(event: InputEvent) -> void:
	if _stage == "reveal" and event is InputEventMouseButton and event.pressed:
		CardManager.skip_cabinet_reveal()

func _unhandled_input(event: InputEvent) -> void:
	if _stage == "reveal" and event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		CardManager.skip_cabinet_reveal()
