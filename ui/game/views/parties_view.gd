class_name PartiesView
extends GameView
## PARTİLER: vekil, oy ve puan; satıra dokununca parti görünümü açılır.

var _tab := "seats"

func title() -> String:
	return L.t("Partiler")

func build() -> void:
	add_child(UiKit.segmented([["seats", L.t("Partiler")], ["score", L.t("Puan")]], _tab, func(id: String):
		_tab = id
		rebuild()))
	if _tab == "score":
		_build_scores()
		return
	var ids := CardManager.party_ids()
	ids.sort_custom(func(a, b): return int(CardManager.last_seats.get(a, 0)) > int(CardManager.last_seats.get(b, 0)))
	add_child(GameParts.party_header([L.t("Vekil"), L.t("Oy"), L.t("Puan")]))
	for pid in ids:
		var id := int(pid)
		var seats := str(int(CardManager.last_seats[id])) if CardManager.last_seats.has(id) else "–"
		var line := GameParts.party_line(id, GameParts.role_text(id), [seats, GameParts.percent(float(CardManager.last_vote_shares.get(id, -1.0))),
			str(GovernmentManager.score_of(id))], id == ctx.party())
		var button := UiKit.row_button(line, func(): ctx.open(&"party", {"id": id}), 44, id == CardManager.party_of(CardManager.current_turn_peer_id()))
		button.set_meta("party", id)
		add_child(button)
		var tags := party_tags(id)
		if tags.get_child_count() > 0:
			add_child(tags)

## Durum etiketleri: başkan, adaylık, popülizm, bot / uzakta.
static func party_tags(pid: int) -> HFlowContainer:
	var tags := UiKit.flow()
	if CardManager.president == pid:
		tags.add_child(UiKit.chip(L.t("Başkan"), UiTheme.WARN, "crown"))
	var candidacy := candidacy_text(pid)
	if candidacy != "":
		tags.add_child(UiKit.chip(candidacy, UiTheme.ACCENT_TEXT, "ballot"))
	if CardManager.populism_active(pid):
		tags.add_child(UiKit.chip(L.t("Popülizm"), UiTheme.WARN, "mega"))
	if MultiplayerManager.is_away(pid):
		tags.add_child(UiKit.chip(L.t("UZAKTA"), UiTheme.TEXT_MUTED, "clock"))
	elif MultiplayerManager.is_bot(pid):
		tags.add_child(UiKit.chip(L.t("BOT"), UiTheme.TEXT_MUTED))
	return tags

## Başkanlık sandığındaki yeri ("" yok).
static func candidacy_text(pid: int) -> String:
	if not CardManager.presidential_ballot() or not CardManager._group_profiles().has(pid):
		return ""
	if not CardManager.election_this_round() and not CardManager.early_election_pending \
			and CardManager.protocol_owner_of(pid) == -1 and CardManager.finalists.is_empty():
		return ""
	if CardManager.finalists.has(pid):
		return L.t("2. turda")
	var choice := CardManager.endorsement(pid)
	if choice == pid:
		return L.t("Aday")
	if choice == -1:
		return L.t("Tarafsız")
	return L.t("Destekliyor: %s") % UiKit.party_name(choice)

func _build_scores() -> void:
	var ids: Array = CardManager.turn_order.duplicate() if not CardManager.turn_order.is_empty() else MultiplayerManager.players.keys()
	ids.sort_custom(func(a, b): return GovernmentManager.score_of(int(a)) > GovernmentManager.score_of(int(b)))
	for peer_id in ids:
		var id := int(peer_id)
		var pid := CardManager.party_of(id)
		var line := GameParts.party_line(pid, PoliticianPresets.display_name(id) + (L.t(" · üye") if CardManager.is_party_member(id) else ""),
			[str(GovernmentManager.score_of(id))], id == ctx.me())
		add_child(UiKit.row_button(line, func(): ctx.open(&"party", {"id": pid}), 44, id == ctx.me()))
