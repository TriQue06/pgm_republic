class_name GovernmentView
extends GameView
## HÜKÜMET: kabine, toplumun onayı, hazine ve yürürlükteki seçim kuralları.
## Oylanan bir hükümet teklifi varsa kabine yerine teklif görünür.

func title() -> String:
	return L.t("Hükümet")

func build() -> void:
	var proposal := GovernmentManager.is_voting() and GovernmentManager.proposal_kind == GovernmentManager.KIND_GOVERNMENT
	if proposal:
		section(L.t("%s teklifi") % UiKit.party_name(GovernmentManager.proposal_peer_id),
			L.t("KOALİSYON GÖRÜŞMESİ") if GovernmentManager.is_coalition_stage() else L.t("OYLANAN HÜKÜMET"))
		_cabinet(GovernmentManager.proposal_assignments)
	elif GovernmentManager.has_government():
		section(L.t("Kabine"), "%d / %d" % [GovernmentManager.government_seats(), GovernmentManager.total_seats()])
		_cabinet(GovernmentManager.government)
	else:
		add_child(UiKit.empty(L.t("Hükümet yok")))
	if CardManager.has_approval() and not proposal:
		var row := UiKit.kv(L.t("Hükümet onayı"), L.pct(CardManager.approval_value(), 0), UiTheme.TEXT, "heart")
		row.add_child(GameParts.delta(CardManager.approval_delta(), 1))
		add_child(row)
		add_child(UiKit.meter([[CardManager.approval_value() / 100.0, UiTheme.ACCENT]], 5.0, 0.5))
	if GovernmentManager.has_government() and not proposal:
		section(L.t("Hükümetin ideolojisi"))
		add_child(ActionsView.triangle(ctx.party(), 150.0))
	if not proposal:
		add_child(actions_button(ctx))
	_treasury()
	_rules()
	if not proposal:
		_leave()

## Etkin icraat sayısı; dokununca icraat sayfası.
static func actions_button(context: GameContext) -> Button:
	var row := UiKit.hbox(8)
	row.add_child(UiKit.icon("gov", 18, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(L.t("İcraatlar"), UiTheme.FS_BODY, UiTheme.TEXT, true))
	row.add_child(UiKit.label(str(CardManager.country.active_actions().size()), UiTheme.FS_BODY, UiTheme.TEXT, true))
	row.add_child(UiKit.icon("chevR", 16, UiTheme.TEXT_MUTED))
	var button := UiKit.row_button(row, func(): context.open(&"actions"), 38)
	button.set_meta("action_id", "open_actions")
	return button

func _cabinet(government: Dictionary) -> void:
	var ids: Array = []
	for post_id in government:
		var pid := int(government[post_id])
		if pid != -1 and not ids.has(pid):
			ids.append(pid)
	var head := int(government.get(GovernmentPresets.POST_PM, -1))
	ids.sort_custom(func(a, b): return a == head or (b != head and GovernmentManager.seats_of(a) > GovernmentManager.seats_of(b)))
	var seats := 0
	for pid in ids:
		seats += GovernmentManager.seats_of(pid)
		add_child(UiKit.card(GameParts.party_line(pid, GameParts.posts_text(pid, government), [str(GovernmentManager.seats_of(pid))], pid == ctx.party())))
	var total := maxi(1, GovernmentManager.total_seats())
	if seats * 2 <= total:
		add_child(UiKit.chip(L.t("AZINLIK HÜKÜMETİ"), UiTheme.WARN, "info"))

func _treasury() -> void:
	section(L.t("Hazine"), L.t("vergi: %s") % Economy.tax_title(CardManager.tax_level()))
	add_child(UiKit.kv(L.t("Bakiye"), Economy.money_full(CardManager.state_treasury()), UiTheme.TEXT, "coin"))
	var income := UiKit.kv(L.t("Tur sonu geliri"), "+" + Economy.money_full(CardManager.expected_revenue()), UiTheme.OK, "refresh")
	income.add_child(GameParts.voter_face(CardManager.tax_turn_effect() if GovernmentManager.has_government() else 0.0))
	add_child(income)
	if not GovernmentManager.has_government():
		return
	# Partilerin bu dönem harcayabileceği pay: kalan / dönem başı.
	var base := CardManager.quota_base()
	for pid in GovernmentManager.government_party_ids():
		var full := base * CardManager.quota_share(int(pid))
		var left := CardManager.state_quota(int(pid))
		var row := UiKit.hbox()
		row.add_child(UiKit.badge(PartyManager.data_of(int(pid)), 18, int(pid) == ctx.party()))
		row.add_child(UiKit.meter([[left / full if full > 0.0 else 0.0, UiKit.party_color(int(pid))]], 6.0))
		var amount := UiKit.label("%s / %s" % [GameRules.amount(left), GameRules.amount(full)], UiTheme.FS_SMALL, UiTheme.TEXT_MUTED)
		amount.custom_minimum_size.x = 96
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(amount)
		add_child(row)

func _rules() -> void:
	section(L.t("Seçim kuralları"))
	add_child(UiKit.kv(L.t("Sonraki seçim"), GameParts.election_text(), UiTheme.TEXT, "ballot"))
	add_child(UiKit.kv(L.t("Seçim barajı"), L.pct(MultiplayerManager.election_threshold, 1), UiTheme.TEXT, "shield"))
	add_child(UiKit.kv(L.t("Sayım"), ElectionModel.method_title(MultiplayerManager.seat_method), UiTheme.TEXT, "chart"))
	add_child(UiKit.kv(L.t("Hükümet sistemi"), ParliamentView.article_text("presidential", int(CardManager.presidential_system())), UiTheme.TEXT, "crown"))

## Ortak çekilir, başbakan dağıtır; ikisi de iki basışta onaylanır.
func _leave() -> void:
	var me := ctx.me()
	var presidential := CardManager.president != -1
	var text := ""
	var warning := ""
	var send := Callable()
	if GovernmentManager.can_withdraw(me):
		text = L.t("Hükümetten Ayrıl") if presidential else L.t("Koalisyondan Çekil")
		warning = L.t("Bakanlıkların başkanın partisine geçer. Başkanlık protokolün etkilenmez; o sonraki seçim içindir.") if presidential \
			else L.t("Görevlerin başbakanın partisine geçer. Ortağın yalnız kalıp düşerse −%d puan alır.") % GovernmentPresets.ABANDONED_FALL_PENALTY
		send = GovernmentManager.withdraw_from_coalition
	elif GovernmentManager.can_dissolve_government(me):
		text = L.t("Başkanlıktan İstifa Et") if presidential else (L.t("Koalisyonu Dağıt") if GovernmentManager.government_party_ids().size() > 1 else L.t("Hükümetten Ayrıl"))
		warning = L.t("Hükümet tamamen dağılır, tur sonunda seçime gidilir.") if presidential else L.t("Hükümet düşer ve yeni hükümet kurulur.")
		send = GovernmentManager.dissolve_government
	if text == "":
		return
	footer.add_child(UiKit.note(warning, UiTheme.TEXT_DIM, UiTheme.FS_TINY))
	var button := UiKit.confirm_button(text, send)
	button.set_meta("action_id", "leave_government")
	footer.add_child(button)
