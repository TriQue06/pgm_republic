class_name LawsView
extends GameView
## YASALAR: yürürlüktekiler ve geçmiş kararlar (reddedilen, kaldırılan, geri
## alma). Kaldırılan yasa yürürlüktekilerle karışmaz.

func title() -> String:
	return L.t("Yasalar")

func has_back() -> bool:
	return true

func go_back() -> void:
	ctx.open(&"parliament")

func build() -> void:
	var active := CardManager.country.active_laws()
	section(L.t("Yürürlükte"), str(active.size()))
	active.reverse()
	for law in active:
		add_child(_law(law, true))
	if active.is_empty():
		add_child(UiKit.empty(L.t("Yürürlükte yasa yok")))
	var past := CardManager.country.record_list(CountryState.LAWS).filter(func(law): return law["status"] != CountryState.ACTIVE)
	section(L.t("Geçmiş kararlar"), str(past.size()))
	past.reverse()
	for law in past:
		add_child(_law(law, false))
	if past.is_empty():
		add_child(UiKit.empty(L.t("Geçmiş karar yok")))

func _law(law: Dictionary, active: bool) -> Control:
	var box := UiKit.vbox(6)
	var head := UiKit.hbox(8)
	head.add_child(UiKit.badge(PartyManager.data_of(int(law["party"])), 22, int(law["party"]) == ctx.party()))
	var names := UiKit.vbox(-2)
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_child(UiKit.fill_label(LawActions.title(law), UiTheme.FS_BODY, UiTheme.TEXT if active else UiTheme.TEXT_MUTED, true))
	names.add_child(UiKit.fill_label("%s · %s · %d–%d" % [UiKit.party_name(int(law["party"])), L.t("%d. tur") % int(law["round"]),
		int(law["tally"][0]), int(law["tally"][1])], UiTheme.FS_TINY, UiTheme.TEXT_MUTED))
	head.add_child(names)
	box.add_child(head)
	var tags := UiKit.flow(5)
	tags.add_child(_status(law))
	tags.add_child(LawParts.lean_chip(law))
	box.add_child(tags)
	box.add_child(LawParts.groups(law, false))
	if active:
		return LawParts.frame(law, box, 8.0)
	var card := UiKit.card(box)
	card.modulate.a = 0.75
	return card

static func _status(law: Dictionary) -> Control:
	match String(law["status"]):
		CountryState.ACTIVE:
			return UiKit.chip(L.t("Yürürlükte"), UiSkin.readable(UiTheme.OK), "check")
		CountryState.REPEALED:
			return UiKit.chip(L.t("Kaldırıldı · %d. tur") % int(law["ended"]), UiSkin.readable(UiTheme.BAD), "undo")
		CountryState.DONE:
			return UiKit.chip(L.t("Geri alma uygulandı"), UiTheme.TEXT_MUTED, "undo")
	return UiKit.chip(L.t("Reddedildi"), UiSkin.readable(UiTheme.BAD), "x")

## Yürürlükteki yasa sayısı; dokununca bu sayfa.
static func button(context: GameContext) -> Button:
	var row := UiKit.hbox(8)
	row.add_child(UiKit.icon("parl", 18, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.fill_label(L.t("Yasalar"), UiTheme.FS_BODY, UiTheme.TEXT, true))
	row.add_child(UiKit.label(str(CardManager.country.active_laws().size()), UiTheme.FS_BODY, UiTheme.TEXT, true))
	row.add_child(UiKit.icon("chevR", 16, UiTheme.TEXT_MUTED))
	var out := UiKit.row_button(row, func(): context.open(&"laws"), 38)
	out.set_meta("action_id", "open_laws")
	return out
