class_name ActionsView
extends GameView
## İCRAATLAR: hükümetin üçgendeki yeri, etkin icraatlar (parti, bedel, her tur
## etkisi, kalan tur) ve geçmiş dönemlerin icraatları.

func title() -> String:
	return L.t("İcraatlar")

func has_back() -> bool:
	return true

func go_back() -> void:
	ctx.open(&"government")

func build() -> void:
	if GovernmentManager.has_government():
		section(L.t("Hükümetin ideolojisi"))
		add_child(triangle(ctx.party()))
	var active := CardManager.country.active_actions()
	section(L.t("Etkin"), str(active.size()))
	active.reverse()
	for action in active:
		add_child(_active(action))
	if active.is_empty():
		add_child(UiKit.empty(L.t("Etkin icraat yok")))
	var past := CardManager.country.record_list(CountryState.ACTIONS).filter(func(a): return a["status"] != CountryState.ACTIVE)
	section(L.t("Geçmiş"), str(past.size()))
	past.reverse()
	for action in past:
		add_child(_past(action))
	if past.is_empty():
		add_child(UiKit.empty(L.t("Geçmiş icraat yok")))

## Hükümet (çanta simgesi) ve ortakları.
static func triangle(own: int, height: float = 170.0) -> IdeologyTriangle:
	var out := IdeologyTriangle.make(Vector2(0, height))
	out.add_icon("gov", CardManager.government_ideology(), 24)
	for pid in GovernmentManager.government_party_ids():
		out.add_party(PartyManager.data_of(int(pid)), CardManager.ideology_of(int(pid)), 20, int(pid) == own)
	return out

func _active(action: Dictionary) -> Control:
	var box := UiKit.vbox(6)
	box.add_child(_head(action, Economy.money_full(float(action["cost"]))))
	box.add_child(ActionParts.effects(action, float((action["shares"] as Dictionary).get(ctx.party(), 0.0))))
	var foot := UiKit.flow(5)
	foot.add_child(ActionParts.lean_chip(action))
	foot.add_child(ActionParts.time_chip(CardManager.action_rounds_left()))
	box.add_child(foot)
	return UiKit.card(box)

func _past(action: Dictionary) -> Control:
	return UiKit.card(_head(action, L.t("%d. tur") % int(action["round"])))

func _head(action: Dictionary, value: String) -> Control:
	var row := UiKit.hbox(8)
	row.add_child(UiKit.badge(PartyManager.data_of(int(action["party"])), 22, int(action["party"]) == ctx.party()))
	var names := UiKit.vbox(-2)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_child(UiKit.fill_label(CabinetActions.title(action), UiTheme.FS_BODY, UiTheme.TEXT, true))
	names.add_child(UiKit.fill_label(ActionParts.ministry_name(CabinetActions.ministry_of(action)), UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	row.add_child(names)
	row.add_child(UiKit.label(value, UiTheme.FS_SMALL, UiTheme.TEXT_MUTED, true))
	return row
