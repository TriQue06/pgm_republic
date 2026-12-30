class_name PartyView
extends GameView
## PARTİ: sandık, ideoloji, seçmen grupları; kendi partinde üye işlemleri.

const VITALITY_ICONS := {"propose": "parl", "abstain": "dash", "skip": "next"}

var peer_id := -1

func title() -> String:
	return L.t("Bağımsız") if PartyManager.is_independent(peer_id) else UiKit.party_name(peer_id)

func open(arg: Dictionary) -> void:
	peer_id = int(arg.get("id", ctx.party()))

func has_back() -> bool:
	return true

func go_back() -> void:
	ctx.open(&"parties")

func build() -> void:
	var me := ctx.me()
	var pid := CardManager.party_of(peer_id)
	var own := pid == ctx.party()
	var independent := PartyManager.is_independent(peer_id)
	var head := UiKit.hbox(UiTheme.GAP_M)
	head.add_child(UiKit.badge(PartyManager.data_of(peer_id), 52, own))
	var names := UiKit.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiKit.fill_label(PoliticianPresets.display_name(pid if not independent else peer_id), UiTheme.FS_HEAD, UiTheme.TEXT, true))
	names.add_child(UiKit.fill_label(GameParts.role_text(peer_id), UiTheme.FS_SMALL, UiTheme.TEXT_MUTED))
	head.add_child(names)
	add_child(head)
	var tags := PartiesView.party_tags(pid)
	if tags.get_child_count() > 0:
		add_child(tags)

	section(L.t("Sandık"), L.t("ülke geneli"))
	var seated: bool = CardManager.last_vote_shares.has(pid)
	add_child(UiKit.kv(L.t("Son seçim"), "%s · %s" % [L.pct(float(CardManager.last_vote_shares[pid]), 1), L.t("%d vekil") % int(CardManager.last_seats.get(pid, 0))]
		if seated else L.t("henüz seçim yok"), UiTheme.TEXT, "ballot"))
	var poll: Dictionary = CardManager.my_poll(me).get("parties", {})
	add_child(UiKit.kv(L.t("Son anket"), "%s · %s" % [L.pct(float(poll[pid].get("percent", 0.0)), 1), L.t("~%d vekil") % int(poll[pid].get("seats", 0))]
		if poll.has(pid) else L.t("bu dönem anket yok"), UiTheme.TEXT if poll.has(pid) else UiTheme.TEXT_DIM, "chart"))
	add_child(UiKit.kv(L.t("Puan"), str(GovernmentManager.score_of(peer_id)), UiTheme.TEXT, "target"))

	if not independent:
		_ideology(pid, own)
	section(L.t("Seçmen grupları"), L.t("koyu: yeni seçmen") if own else L.t("son anket"))
	var votes := CardManager.visible_group_votes(me, pid)
	if votes.is_empty():
		add_child(UiKit.empty(L.t("bu dönem anket yok")))
	else:
		add_child(GameParts.groups(votes, {"splits": _splits(pid) if own else {}}))
	if own and CardManager.is_party_member(me):
		var leave := UiKit.confirm_button(L.t("Partiden istifa et"), func():
			CardManager.resign_from_party())
		leave.disabled = not CardManager.can_resign(me)
		leave.set_meta("action_id", "resign")
		footer.add_child(leave)

func _splits(pid: int) -> Dictionary:
	var out := {}
	var levels := CardManager.group_level_shares(pid)
	for group in levels:
		var parts: Array = levels[group]
		var total := 0.0
		for value in parts:
			total += float(value)
		if parts.size() == 3 and total > 0.0:
			out[group] = parts.map(func(value): return float(value) / total)
	return out

func _ideology(pid: int, own: bool) -> void:
	section(L.t("İdeoloji"))
	var at := CardManager.ideology_of(peer_id)
	var triangle := IdeologyTriangle.make(Vector2(0, 160))
	triangle.add_party(PartyManager.data_of(peer_id), at, 26, own)
	add_child(triangle)
	var pole := Ideology.dominant(at)
	if pole != "":
		add_child(UiKit.kv(Ideology.title(pole), L.pct(float(Ideology.leans(at)[pole]) * 100.0, 0), UiSkin.readable(Ideology.color(pole)), "tri"))
	add_child(UiKit.kv(L.t("Tutarlılık"), L.pct(CardManager.consistency_of(peer_id) * 100.0, 0), UiTheme.TEXT, "shield"))
	_vitality(pid)
	var loyalty := CardManager.visible_loyalty(ctx.me(), pid)
	if loyalty >= 0.0:
		add_child(UiKit.kv(L.t("Sadakat"), L.pct(loyalty, 0), UiTheme.TEXT, "heart"))
	var strength := CardManager.known_strength(ctx.me(), pid) if own else -1.0
	if strength >= 0.0:
		add_child(UiKit.kv(L.t("Seçmen gücü"), L.pct(strength, 1), UiTheme.TEXT, "people"))

## Canlılık: değer, seçmen sızıntısı ve son değişimler.
func _vitality(pid: int) -> void:
	var value := CardManager.society.vitality_of(pid)
	var leak := VoterModel.vitality_leak(value)
	var row := UiKit.kv(L.t("Canlılık"), str(roundi(value)), UiTheme.BAD if leak > 0.0 else UiTheme.TEXT, "bolt")
	row.set_meta("vitality", true)
	add_child(row)
	add_child(UiKit.meter([[value / 100.0, UiTheme.BAD if leak > 0.0 else UiTheme.ACCENT]], 5.0, LawBalance.VITALITY_SAFE / 100.0))
	if leak > 0.0:
		add_child(UiKit.note(L.t("Düşük canlılık: her tur yeni seçmeninin %s kadarı kararsızlaşır.") % L.pct(leak * 100.0, 1), UiTheme.BAD, UiTheme.FS_TINY))
	var log := UiKit.flow(5)
	for entry in CardManager.society.vitality_log.get(pid, []):
		var chip := EffectChips.chip(UiKit.icon(VITALITY_ICONS.get(entry[1], "bolt"), 13, UiTheme.TEXT_MUTED), EffectChips.signed(float(entry[2]), 0), float(entry[2]))
		LawParts.tip(chip, "%s · %s" % [L.t("%d. tur") % int(entry[0]), {"propose": L.t("Yasa teklif etti"), "abstain": L.t("Çekimser kaldı"),
			"skip": L.t("Teklif hakkını kullanmadı")}.get(entry[1], "")])
		log.add_child(chip)
	if log.get_child_count() > 0:
		add_child(log)
