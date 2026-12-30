class_name ProvinceView
extends GameView
## İL: hamleler (teşkilat, miting, yatırım) ve ilin siyasi bilgisi.

const MITING := "miting"
const INVEST := "invest"
const MITING_TIER_NAMES := ["KÜÇÜK", "BÜYÜK"]
const INVEST_TIER_NAMES := ["KÜÇÜK", "ORTA", "BÜYÜK"]

var province := ""
var page := ""
var _tier := CardManager.DEFAULT_MITING_TIER
var _focus: Array = []
var _focus_ready := false
var _invest_tier := CardManager.DEFAULT_TIER
var _share := -1.0

func title() -> String:
	var province_title := ElectionNightSim.province_name(province)
	match page:
		MITING:
			return "%s · %s" % [province_title, L.t("Miting")]
		INVEST:
			return "%s · %s" % [province_title, L.t("Yatırım")]
	return province_title

func open(arg: Dictionary) -> void:
	var id := String(arg.get("id", province))
	if id != province:
		_tier = CardManager.DEFAULT_MITING_TIER
		_focus = []
		_focus_ready = false
		_invest_tier = CardManager.DEFAULT_TIER
		_share = -1.0
	province = id
	page = String(arg.get("page", ""))
	ctx.select_province(id)

func has_back() -> bool:
	return page != ""

func go_back() -> void:
	page = ""
	rebuild()

func on_closed() -> void:
	ctx.select_province("")

func build() -> void:
	if province == "":
		return
	if page != "" and not _page_open(page):
		page = ""
	match page:
		MITING:
			_build_miting()
		INVEST:
			_build_invest()
		_:
			_build_moves()
			_build_info()

func _page_open(id: String) -> bool:
	var me := ctx.me()
	if id == MITING:
		return (PartyManager.is_independent(me) or CardManager.organization_level(province, me) > 0) \
			and TurnPhases.is_allowed(TurnPhases.MITING, CardManager.round_number)
	return _can_see_invest()

func _can_see_invest() -> bool:
	return CardManager.is_government_party(ctx.me()) and not CardManager.is_party_member(ctx.me())

func _open_page(id: String) -> void:
	page = id
	rebuild()

# --- Hamleler ----------------------------------------------------------------------

func _build_moves() -> void:
	var me := ctx.me()
	section(L.t("Hamleler"))
	if not PartyManager.is_independent(me):
		_org_row(me)
	var level := CardManager.organization_level(province, me)
	var miting_why := TurnPhases.lock_label(TurnPhases.MITING, CardManager.round_number)
	if miting_why == "" and level < 1 and not PartyManager.is_independent(me):
		miting_why = L.t("Teşkilat gerekir")
	_move_row("mega", L.t("Miting"), miting_why, L.t("Aç"), miting_why == "", _open_page.bind(MITING), "open_miting")
	if _can_see_invest():
		_move_row("invest", L.t("Yatırım"), "", L.t("Aç"), true, _open_page.bind(INVEST), "open_invest")

func _move_row(icon: String, text: String, sub: String, button_text: String, enabled: bool, on_press: Callable, id: String, extra: Control = null) -> void:
	var row := UiKit.hbox()
	row.add_child(UiKit.icon(icon, 18, UiTheme.TEXT_MUTED))
	var names := UiKit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiKit.fill_label(text, UiTheme.FS_BODY, UiTheme.TEXT, true))
	if sub != "":
		names.add_child(UiKit.fill_label(sub, UiTheme.FS_TINY, UiTheme.TEXT_DIM))
	if extra != null:
		names.add_child(extra)
	row.add_child(names)
	if button_text != "":
		var button := UiKit.button(button_text, on_press, UiSkin.PRIMARY)
		button.disabled = not enabled
		button.set_meta("action_id", id)
		row.add_child(button)
	add_child(UiKit.card(row))

func _org_row(me: int) -> void:
	var level := CardManager.organization_level(province, me)
	var move := MoveRules.preview(TurnPhases.ORGANIZATION, me, {"province": province})
	var full := level >= GameRules.ORG_MAX_LEVEL
	var why := "" if full or bool(move["ok"]) else String(move["reason"])
	_move_row("org", L.t("Teşkilat"), "", "" if full else GameRules.cost_text(float(move["cost"])), bool(move["ok"]), func():
		if not ctx.first_send():
			return
		ctx.cancel_targeting()
		CardManager.build_organization(province)
		ctx.toast(L.t("%s teşkilatı: %s") % [ElectionNightSim.province_name(province), L.t("%d. seviye") % (level + 1)]),
		"build_org", GameParts.org_pips(level))
	if why != "":
		add_child(UiKit.note(why, UiTheme.TEXT_DIM, UiTheme.FS_TINY))

func _build_miting() -> void:
	var me := ctx.me()
	var slots := CardManager.miting_focus_slots(me, province)
	var profile := CardManager.province_profile(province)
	var ranked := VoterGroups.groups_by_population(profile)
	if not _focus_ready:
		_focus = CardManager.miting_preset_focus(me, province, false)
		_focus_ready = true
	section(L.t("Miting boyu"))
	var tiers: Array = []
	for t in CardManager.MITING_TIERS.size():
		tiers.append([t, "%s · %s" % [L.t(MITING_TIER_NAMES[t]), GameRules.cost_text(CardManager.miting_tier_cost(t))]])
	add_child(UiKit.segmented(tiers, _tier, func(t: int):
		_tier = t
		rebuild()))
	section(L.t("Hedef grup"), "%d / %d" % [_focus.size(), slots])
	var presets := UiKit.hbox(4)
	for reinforce in [false, true]:
		var preset := CardManager.miting_preset_focus(me, province, reinforce)
		var active := _focus.size() == slots and preset.all(func(group): return _focus.has(group))
		var button := UiKit.button(L.t("Tabanını sağlamlaştır") if reinforce else L.t("Yeni seçmen kazan"), func():
			_focus = preset.duplicate()
			rebuild(), UiSkin.PRIMARY if active else &"")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.add_theme_font_size_override("font_size", UiTheme.FS_TINY)
		presets.add_child(button)
	add_child(presets)
	var shares := {}
	for group in VoterGroups.GROUP_IDS:
		shares[group] = VoterGroups.share(profile, group) * 100.0
	add_child(GameParts.groups(shares, {"selected": _focus, "targets": TargetHelper.groups, "pick": func(group: String):
		VoterGroups.select_focus(_focus, ranked, group, slots)
		rebuild()}))
	var move := MoveRules.preview(TurnPhases.MITING, me, {"province": province, "tier": _tier, "focus": _focus})
	if not _focus.is_empty():
		section(L.t("Beklenen etki"))
		add_child(EffectChips.row(move["changes"]))
	var reason := String(move["reason"])
	if reason == "" and _focus.size() != slots:
		reason = L.t("Mitingi düzenlemek için %d seçmen grubu seç.") % slots
	action(footer, "%s · %s" % [L.t("MİTİNG YAP"), GameRules.cost_text(float(move["cost"]))], reason, func():
		if ctx.first_send():
			ctx.cancel_targeting()
			CardManager.miting(province, 0.0, _focus.duplicate(), _tier, -1)).set_meta("action_id", "do_miting")

func _build_invest() -> void:
	var me := ctx.me()
	section(L.t("Yatırım boyu"))
	var tiers: Array = []
	for t in CardManager.INVEST_TIERS.size():
		tiers.append([t, "%s · %s" % [L.t(INVEST_TIER_NAMES[t]), Economy.money_full(CardManager.invest_tier_cost(t))]])
	add_child(UiKit.segmented(tiers, _invest_tier, func(t: int):
		_invest_tier = t
		rebuild()))
	var req := CardManager.invest_request(province) if CardManager.sees_invest_requests(me) else {}
	if not req.is_empty():
		var paid := float(req.get("paid", 0.0))
		var want := Economy.money_full(float(req["amount"]))
		var done := bool(req.get("done", false))
		add_child(UiKit.kv(L.t("İlin isteği"), L.t("karşılandı") if done else (want if paid <= 0.0 else "%s / %s" % [Economy.money_full(paid), want]),
			UiTheme.OK if done else UiTheme.TEXT, "invest"))
	var amount := CardManager.invest_tier_cost(_invest_tier)
	var limits := CardManager.funding_range(me, "invest", amount)
	var lo := float(limits["min"])
	var hi := float(limits["max"])
	var share := clampf(float(limits["default"]) if _share < 0.0 else _share, minf(lo, hi), hi)
	section(L.t("Kimden ödenir"))
	var party_row := UiKit.kv(L.t("Parti kasası"), "", UiTheme.TEXT, "wallet")
	var state_row := UiKit.kv(L.t("Devlet hazinesi"), "", UiTheme.TEXT, "coin")
	add_child(party_row)
	add_child(state_row)
	var show_split := func(value: float):
		var split := Economy.split_cost(amount, value)
		(party_row.get_child(-1) as Label).text = Economy.money_full(float(split["party"]))
		(state_row.get_child(-1) as Label).text = Economy.money_full(float(split["state"]))
	show_split.call(share)
	var slider := FundingSlider.new()
	slider.setup(share, lo, hi)
	add_child(slider)
	var button := action(footer, "%s · %s" % [L.t("YATIRIM YAP"), Economy.money_full(amount)], _invest_reason(share, amount, lo, hi), func():
		if CardManager.can_invest(me, province, slider.share, _invest_tier) and ctx.first_send():
			ctx.cancel_targeting()
			CardManager.invest(province, slider.share, _invest_tier))
	button.set_meta("action_id", "do_invest")
	slider.share_changed.connect(func(value: float):
		_share = value
		show_split.call(value))

func _invest_reason(share: float, amount: float, lo: float, hi: float) -> String:
	var me := ctx.me()
	if CardManager.can_invest(me, province, share, _invest_tier):
		return ""
	if not CardManager.can_act():
		return L.t("Sıra sende değil.")
	if lo > hi:
		return L.t("Hazine kotan ve kasan birlikte yetmiyor.")
	var reason := CardManager.funding_block_reason(me, "invest", share, amount)
	return reason if reason != "" else L.t("Şu an yapılamaz.")

# --- Bilgi --------------------------------------------------------------------------

func _build_info() -> void:
	var me := ctx.me()
	var results: Dictionary = CardManager.last_province_results.get(province, {})
	section(L.t("Sandık"), L.t("%d milletvekili") % CardManager.province_seat_count(province))
	_ballot(me, results)
	if not CardManager.sees_province_strength(me, province):
		add_child(_locked(L.t("Anket ve güç için 1. seviye teşkilat gerekli")))
	elif PartyManager.parties.has(ctx.party()):
		add_child(UiKit.kv(L.t("Sana bağlı seçmen"), L.pct(CardManager.attached_share(me, province), 0), UiTheme.TEXT, "people"))
	section(L.t("Seçmen grupları"))
	if CardManager.sees_province_groups(me, province):
		var profile := CardManager.province_profile(province)
		var shares := {}
		for group in VoterGroups.GROUP_IDS:
			shares[group] = VoterGroups.share(profile, group) * 100.0
		add_child(GameParts.groups(shares, {"targets": TargetHelper.groups}))
	else:
		add_child(_locked(L.t("1. seviye teşkilat gerekli")))
	section(L.t("İdeoloji"))
	var triangle := IdeologyTriangle.make(Vector2(0, 170))
	for group in VoterGroups.GROUP_IDS:
		triangle.add_group(String(group), CardManager.voter_ideology(String(group), province), 18)
	if CardManager.society.parties.has(ctx.party()):
		triangle.add_party(PartyManager.data_of(me), CardManager.ideology_of(me), 24, true)
	add_child(triangle)
	_events()

func _locked(text: String) -> Control:
	var row := UiKit.hbox()
	row.add_child(UiKit.icon("lock", 14, UiTheme.TEXT_DIM))
	row.add_child(UiKit.note(text, UiTheme.TEXT_DIM))
	return UiKit.card(row)

func _ballot(me: int, results: Dictionary) -> void:
	var poll := CardManager.province_card_poll(me, province)
	var ids: Array = CardManager.party_ids().filter(func(pid): return poll.has(pid) or results.has(pid))
	if ids.is_empty():
		add_child(UiKit.empty(L.t("henüz seçim yok")))
		return
	var source: Dictionary = poll if not poll.is_empty() else results
	ids.sort_custom(func(a, b): return float(source.get(a, {}).get("percent", 0.0)) > float(source.get(b, {}).get("percent", 0.0)))
	add_child(GameParts.party_header([L.t("Seçim"), L.t("Anket"), L.t("Vekil")]))
	for pid in ids:
		var last := float(results.get(pid, {}).get("percent", -1.0))
		var now := float(poll.get(pid, {}).get("percent", -1.0))
		var seats := int((poll if poll.has(pid) else results).get(pid, {}).get("seats", 0))
		var box := UiKit.vbox(3)
		box.add_child(GameParts.party_line(int(pid), "", [GameParts.percent(last), GameParts.percent(now), str(seats)], int(pid) == ctx.party()))
		box.add_child(UiKit.meter([[maxf(now, last) / 100.0, UiKit.party_color(int(pid))]], 3.0, last / 100.0 if now >= 0.0 and last >= 0.0 else -1.0))
		add_child(box)

func _events() -> void:
	var events: Array = CardManager.province_events.get(province, [])
	if events.is_empty():
		return
	section(L.t("Son olaylar"))
	for i in range(events.size() - 1, maxi(-1, events.size() - 6), -1):
		var event: Dictionary = events[i]
		var row := UiKit.hbox()
		var pid := int(event.get("peer_id", event.get("peer", -1)))
		if pid != -1:
			row.add_child(UiKit.badge(PartyManager.data_of(pid), 18))
		row.add_child(UiKit.note(String(event.get("text", "")), UiTheme.TEXT))
		add_child(row)
