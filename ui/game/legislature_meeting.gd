class_name LegislatureMeeting
extends Control
## YASAMA TOPLANTISI EKRANI (0.0.411). Durum CardManager.legislature'da; oylar
## GovernmentManager'da. Her değişimde sync() yeniden kurar; ekran yalnız
## gösterir ve kararı iletir.
##   draft  : sırası gelen parti üç yasadan birini seçer ya da pas geçer.
##   vote   : Kabul / Çekimser / Ret; her birinin oyuncuya etkisi yan yana.
##   result : vekil sayıları, partilerin oyları, değişenler.

const BOARD := Vector2(1120, 640)

var _stage := ""
var _signature := ""
var _timer: Label
var _deadline_ms := 0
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
	GovernmentManager.proposal_changed.connect(sync)
	UiMotion.fade_in(self, 0.2)
	sync()

func _fit() -> void:
	_board.custom_minimum_size = BOARD.min(size - Vector2(40, 40)).max(Vector2(600, 400))

func _process(_delta: float) -> void:
	if is_instance_valid(_timer):
		_timer.text = GameRules.format_seconds(GovernmentManager.phase_seconds_left() if _stage == "vote"
			else float(_deadline_ms - Time.get_ticks_msec()) / 1000.0)

func sync() -> void:
	if _closing or not is_inside_tree():
		return
	_stage = CardManager.legislature_stage()
	if _stage == "":
		close()
		return
	_deadline_ms = Time.get_ticks_msec() + int(CardManager.legislature_seconds_left() * 1000.0)
	# Yalnız süre değiştiyse ekran yeniden kurulmaz: basılan düğme kaybolmaz.
	var signature := str([_stage, CardManager.legislature_party(), (CardManager.legislature["done"] as Array).size(), GovernmentManager.votes])
	if signature != _signature:
		_signature = signature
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
	_timer = null
	var box := UiKit.vbox(UiTheme.GAP_M)
	_board.add_child(box)
	box.add_child(_header())
	box.add_child(UiKit.rule())
	var body: Control
	match _stage:
		"draft":
			body = _draft() if CardManager.can_choose_bill(multiplayer.get_unique_id()) else _waiting()
		"vote":
			body = _vote()
		_:
			body = _result()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(body)

# --- Üst şerit: sıradaki partiler ve süre ------------------------------------------------------
func _header() -> Control:
	var row := UiKit.hbox(UiTheme.GAP_M)
	row.add_child(UiKit.icon("parl", 24))
	row.add_child(UiKit.label(L.t("Yasama Toplantısı"), UiTheme.FS_TITLE, UiTheme.TEXT, true))
	row.add_child(UiKit.spacer())
	var line := UiKit.hbox(8)
	line.set_meta("legislature_order", true)
	var now := CardManager.legislature_party()
	for entry in CardManager.legislature["done"]:
		if int(entry["party"]) != now or _stage != "result":
			var icon := "dash" if entry["kind"] == "" else ("check" if entry["passed"] else "x")
			line.add_child(_order(int(entry["party"]), icon, UiTheme.TEXT_DIM if entry["kind"] == "" else (UiTheme.OK if entry["passed"] else UiTheme.BAD)))
	line.add_child(UiKit.badge(PartyManager.data_of(now), 34, now == _me()))
	for pid in CardManager.legislature["queue"]:
		line.add_child(_order(int(pid), "", UiTheme.TEXT_DIM))
	row.add_child(line)
	if _stage != "result":
		row.add_child(UiKit.vrule(24))
		row.add_child(UiKit.icon("clock", 16, UiTheme.TEXT_MUTED))
		_timer = UiKit.label("", UiTheme.FS_HEAD, UiTheme.TEXT, true)
		_timer.custom_minimum_size.x = 40
		row.add_child(_timer)
		_process(0.0)
	return row

func _order(pid: int, icon: String, color: Color) -> Control:
	var row := UiKit.hbox(2)
	var badge := UiKit.badge(PartyManager.data_of(pid), 22)
	badge.modulate.a = 0.75
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(badge)
	if icon != "":
		row.add_child(UiKit.icon(icon, 13, color))
	return row

# --- Yasa seçimi ----------------------------------------------------------------------------------
func _waiting() -> Control:
	var center := CenterContainer.new()
	var box := UiKit.vbox(UiTheme.GAP_M)
	center.add_child(box)
	var badge := CenterContainer.new()
	badge.add_child(UiKit.badge(PartyManager.data_of(CardManager.legislature_party()), 64))
	box.add_child(badge)
	var text := UiKit.label(L.t("%s yasa seçiyor") % UiKit.party_name(CardManager.legislature_party()), UiTheme.FS_HEAD, UiTheme.TEXT_MUTED, true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(text)
	return center

func _draft() -> Control:
	var box := UiKit.vbox(UiTheme.GAP_M)
	var cards := UiKit.hbox(UiTheme.GAP_M)
	var options := CardManager.legislature_options()
	for i in options.size():
		cards.add_child(_card(options[i], i))
	var area := UiKit.scroll(cards)
	area.size_flags_vertical = SIZE_EXPAND_FILL
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(area)
	var cost := EffectChips.signed(float(LawBalance.VITALITY["skip"]), 0)
	var skip := UiKit.button("%s · %s %s" % [L.t("Pas geç"), L.t("Canlılık"), cost], CardManager.choose_bill.bind(CardManager.CHOICE_PASS), &"", "dash")
	skip.set_meta("action_id", "bill_pass")
	box.add_child(skip)
	return box

func _card(law: Dictionary, index: int) -> Control:
	var peer := multiplayer.get_unique_id()
	var box := UiKit.vbox(8)
	var tags := UiKit.flow(5)
	tags.add_child(LawParts.lean_chip(law))
	tags.add_child(UiKit.chip(LawActions.size_title(law)))
	if LawActions.is_repeal(law):
		tags.add_child(LawParts.repeal_chip(law))
	box.add_child(tags)
	var name_label := UiKit.note(LawActions.title(law), UiTheme.TEXT, UiTheme.FS_HEAD)
	name_label.custom_minimum_size.y = 44
	box.add_child(name_label)
	box.add_child(UiKit.note(LawActions.text(law), UiTheme.TEXT_MUTED))
	box.add_child(UiKit.rule())
	box.add_child(LawParts.table(peer, law))
	var move: Dictionary = MoveRules.bill_preview(peer, law, 1, true)["ideology"]
	if not move.is_empty():
		box.add_child(LawParts.ideology(peer, move))
	box.add_child(LawParts.vitality_line(float(LawBalance.VITALITY["propose"])))
	box.add_child(UiKit.spacer())
	var pick := UiKit.button(L.t("Yasayı teklif et"), CardManager.choose_bill.bind(index), UiSkin.PRIMARY, "parl")
	pick.set_meta("action_id", "bill_pick")
	box.add_child(pick)
	var card := LawParts.frame(law, box)
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.custom_minimum_size.x = 1
	return card

# --- Oylama -------------------------------------------------------------------------------------------
## Yasanın kendisi: teklif eden, ad, açıklama, gruplar.
func _banner(law: Dictionary) -> Control:
	var row := UiKit.hbox(UiTheme.GAP_M)
	var owner_id := CardManager.legislature_party()
	row.add_child(UiKit.badge(PartyManager.data_of(owner_id), 44, owner_id == _me()))
	var names := UiKit.vbox(4)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_child(UiKit.fill_label(LawActions.title(law), UiTheme.FS_TITLE, UiTheme.TEXT, true))
	names.add_child(UiKit.fill_label("%s · %s" % [L.t("%s getirdi") % UiKit.party_name(owner_id), LawActions.text(law)], UiTheme.FS_SMALL, UiTheme.TEXT_MUTED))
	var tags := UiKit.flow(5)
	tags.add_child(LawParts.lean_chip(law))
	if LawActions.is_repeal(law):
		tags.add_child(LawParts.repeal_chip(law))
	for chip in LawParts.groups(law).get_children():
		chip.get_parent().remove_child(chip)
		tags.add_child(chip)
	names.add_child(tags)
	row.add_child(names)
	# Sonuçta gerçekleşen değerler, oylamada tahmin gösterilir.
	var mood: Dictionary = CardManager.legislature["result"].get("satisfaction", {}) if _stage == "result" else CardManager.bill_satisfaction(law)
	if not mood.is_empty():
		var side := UiKit.vbox(4)
		side.size_flags_vertical = SIZE_SHRINK_CENTER
		var caption := UiKit.hbox(4)
		var tone := UiTheme.TEXT_MUTED if _stage == "result" else UiTheme.WARN
		caption.add_child(UiKit.icon("smile", 14, tone))
		caption.add_child(UiKit.label(L.t("Memnuniyet") if _stage == "result" else L.t("Memnuniyet · yasa geçerse"), UiTheme.FS_TINY, tone, true))
		side.add_child(caption)
		side.custom_minimum_size.x = 190
		side.add_child(LawParts.national(mood))
		row.add_child(side)
	return LawParts.frame(law, row)

func _vote() -> Control:
	var law := CardManager.legislature_law()
	var peer := multiplayer.get_unique_id()
	var box := UiKit.vbox(UiTheme.GAP_M)
	box.add_child(_banner(law))
	var columns := UiKit.hbox(UiTheme.GAP_M)
	columns.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	if GovernmentManager.eligible_voter_ids().has(peer):
		var owner_here := CardManager.legislature_party() == _me()
		for choice in ([1] if owner_here else [1, 0, -1]):
			columns.add_child(_choice(law, choice, owner_here))
	var area := UiKit.scroll(columns)
	area.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(area)
	box.add_child(_party_votes(GovernmentManager.votes, GovernmentManager.eligible_voter_ids()))
	return box

func _choice(law: Dictionary, choice: int, proposer: bool) -> Control:
	var peer := multiplayer.get_unique_id()
	var voted := GovernmentManager.has_voted(peer)
	var mine := voted and GovernmentManager.normalize_vote(GovernmentManager.votes[peer]) == choice
	var color: Color = GameParts.VOTE_COLORS[choice]
	var box := UiKit.vbox(8)
	var text := L.t("Teklifin: kabul sayılır") if proposer else LawParts.choice_title(choice)
	if voted and not proposer and mine:
		text = L.t("Oyun: %s") % text
	var button := UiKit.button(text, GovernmentManager.cast_vote.bind(choice), {1: UiSkin.POSITIVE, -1: UiSkin.DANGER}.get(choice, &""), LawParts.CHOICE_ICONS[choice])
	button.custom_minimum_size.y = 42
	button.disabled = voted
	button.set_meta("vote", choice)
	box.add_child(button)
	box.add_child(LawParts.impact(peer, law, choice, proposer))
	var card := UiKit.panel(UiSkin.bordered(UiTheme.ROW, color if mine else UiTheme.LINE, 2 if mine else 1, UiTheme.PAD), box)
	card.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER if proposer else SIZE_EXPAND_FILL
	card.size_flags_vertical = SIZE_EXPAND_FILL
	card.custom_minimum_size.x = 380 if proposer else 1
	if voted and not mine:
		card.modulate.a = 0.45
	return card

## Partilerin oyları: logo, vekil sayısı, oy simgesi (oy vermeyen: saat).
func _party_votes(votes: Dictionary, parties: Array) -> Control:
	var row := UiKit.flow(8)
	row.set_meta("party_votes", true)
	for id in parties:
		var pid := CardManager.party_of(int(id))
		var cell := UiKit.hbox(5)
		cell.add_child(UiKit.badge(PartyManager.data_of(pid), 24, pid == _me()))
		cell.add_child(UiKit.label(str(GovernmentManager.seats_of(pid)), UiTheme.FS_SMALL, UiTheme.TEXT, true))
		if votes.has(id):
			var choice := GovernmentManager.normalize_vote(votes[id])
			cell.add_child(UiKit.icon(LawParts.CHOICE_ICONS[choice], 16, UiSkin.readable(GameParts.VOTE_COLORS[choice])))
			LawParts.tip(cell, "%s · %s" % [UiKit.party_name(pid), LawParts.choice_title(choice)])
		else:
			cell.add_child(UiKit.icon("clock", 14, UiTheme.TEXT_DIM))
		row.add_child(UiKit.card(cell))
	return row

# --- Sonuç ------------------------------------------------------------------------------------------------
func _result() -> Control:
	var law := CardManager.legislature_law()
	var result: Dictionary = CardManager.legislature["result"]
	var passed := bool(result["passed"])
	var votes: Dictionary = result["votes"]
	var box := UiKit.vbox(UiTheme.GAP_M)
	box.add_child(_banner(law))
	var stamp := UiKit.label(L.t("KABUL EDİLDİ") if passed else L.t("REDDEDİLDİ"), UiTheme.FS_HUGE, UiSkin.readable(UiTheme.OK if passed else UiTheme.BAD), true)
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(stamp)
	var counts := UiKit.hbox(UiTheme.GAP_L)
	counts.alignment = BoxContainer.ALIGNMENT_CENTER
	counts.set_meta("bill_tally", true)
	for i in 3:
		var choice: int = [1, -1, 0][i]
		var cell := UiKit.hbox(6)
		cell.add_child(UiKit.icon(LawParts.CHOICE_ICONS[choice], 18, UiSkin.readable(GameParts.VOTE_COLORS[choice])))
		cell.add_child(UiKit.label("%s %d" % [LawParts.choice_title(choice), int(result["tally"][i])], UiTheme.FS_HEAD, UiTheme.TEXT, true))
		counts.add_child(cell)
	box.add_child(counts)
	var total := float(maxi(1, int(result["tally"][0]) + int(result["tally"][1]) + int(result["tally"][2])))
	box.add_child(UiKit.meter([[int(result["tally"][0]) / total, UiTheme.OK], [int(result["tally"][2]) / total, UiTheme.NEUTRAL], [int(result["tally"][1]) / total, UiTheme.BAD]], 10.0))
	box.add_child(_party_votes(votes, votes.keys()))
	if votes.has(_me()):
		var choice := int(votes[_me()])
		var facts := UiKit.flow(5)
		box.add_child(UiKit.section(L.t("Partinde değişen")))
		facts.add_child(UiKit.chip(L.t("Oyun: %s") % LawParts.choice_title(choice), UiSkin.readable(GameParts.VOTE_COLORS[choice]), LawParts.CHOICE_ICONS[choice]))
		var coef := LawActions.coefficient(choice, _me() == CardManager.legislature_party())
		var gains := LawActions.stance_support(law, coef)
		var extra := LawActions.passed_support(law, coef) if passed else {}
		for group in gains:
			var value := float(gains[group]) + float(extra.get(group, 0.0))
			facts.add_child(EffectChips.chip(VoterGroupIcon.make(group, 16.0, true), "▲" if value > 0.0 else "▼", value))
		if not is_zero_approx(coef):
			facts.add_child(UiKit.chip(Ideology.title(LawActions.lean(law)) + (" ▲" if coef > 0.0 else " ▼"), UiSkin.readable(Ideology.color(LawActions.lean(law))), "tri"))
		var energy := float((result["vitality"] as Dictionary).get(_me(), 0.0))
		if not is_zero_approx(energy):
			var chip := EffectChips.chip(UiKit.icon("bolt", 14, UiTheme.TEXT_MUTED), EffectChips.signed(energy, 0), energy)
			LawParts.tip(chip, L.t("Canlılık"))
			facts.add_child(chip)
		box.add_child(facts)
	if not passed:
		box.add_child(UiKit.note(L.t("Yasa yürürlüğe girmedi; oylar yine de siyasi tutum sayıldı."), UiTheme.TEXT_DIM))
	return UiKit.scroll(box)

# --- Sonucu erken kapatma (tek insanlı oyun) -----------------------------------------------------------------
func _gui_input(event: InputEvent) -> void:
	if _stage == "result" and event is InputEventMouseButton and event.pressed:
		CardManager.skip_bill_result()

func _unhandled_input(event: InputEvent) -> void:
	if _stage == "result" and event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		CardManager.skip_bill_result()
