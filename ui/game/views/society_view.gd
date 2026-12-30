class_name SocietyView
extends GameView
## TOPLUM: partilerin ve grupların ideolojik yeri, grupların memnuniyeti.
## Gruba dokunmak onu oyuncunun hedefi yapar (yalnız bu cihazda; TargetHelper).

func title() -> String:
	return L.t("Toplum")

func build() -> void:
	section(L.t("İdeoloji"))
	var triangle := IdeologyTriangle.make(Vector2(0, 210))
	for group in VoterGroups.GROUP_IDS:
		triangle.add_group(String(group), CardManager.voter_ideology(String(group)), 16)
	for pid in CardManager.party_ids():
		if not PartyManager.is_independent(int(pid)):
			triangle.add_party(PartyManager.data_of(int(pid)), CardManager.ideology_of(int(pid)), 24, int(pid) == ctx.party())
	add_child(triangle)
	var turnout := CardManager.last_turnout
	section(L.t("Memnuniyet"), L.t("katılım %s") % L.pct(turnout, 0) if turnout > 0.0 else "")
	var values := {}
	var deltas := {}
	for group in VoterGroups.GROUP_IDS:
		values[group] = CardManager.satisfaction_of(String(group))
		deltas[group] = CardManager.satisfaction_trend(String(group))
	add_child(GameParts.groups(values, {"percent": false, "scale": 100.0, "deltas": deltas, "selected": TargetHelper.groups, "targets": TargetHelper.groups,
		"alerts": CardManager.society.protests.map(func(p): return String(p["group"])), "pick": func(group: String):
			TargetHelper.toggle(group)
			rebuild()}))
	add_child(UiKit.note(L.t("Gruba dokun: hedeflerine ekle. Miting ve yasalarda işaretlenir."), UiTheme.TEXT_DIM, UiTheme.FS_TINY))
	if not TargetHelper.groups.is_empty():
		add_child(UiKit.button(L.t("Hedefleri temizle"), func():
			TargetHelper.clear()
			rebuild(), UiSkin.GHOST, "x"))
