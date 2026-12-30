class_name CardView
extends GameView
## ELDEKİ KART: ne yaptığı ve nasıl oynandığı. Parti hedefliyse geçerli
## partiler listelenir; il hedefliyse haritadan il seçilir.

var index := -1
var _type := ""

func title() -> String:
	return CardPresets.card_title(_type) if _type != "" else L.t("Kart")

func open(arg: Dictionary) -> void:
	index = int(arg.get("index", -1))
	var hand := CardManager.my_inventory()
	_type = String(hand[index]) if index >= 0 and index < hand.size() else ""
	ctx.cancel_targeting()
	if _type != "" and _needs_province() and ctx.can_move() and not CardManager.is_pack(_type):
		ctx.begin_targeting({"kind": "card", "index": index, "type": _type})

func on_closed() -> void:
	ctx.cancel_targeting()

func _needs_province() -> bool:
	return _type == CardPresets.PROPAGANDA_CARD_TYPE or CardPresets.needs_province_target(_type)

## Kart hâlâ elde mi (sıra kaymış olabilir)?
func _alive() -> bool:
	var hand := CardManager.my_inventory()
	return _type != "" and index >= 0 and index < hand.size() and String(hand[index]) == _type

func build() -> void:
	if not _alive():
		closed.emit.call_deferred()
		return
	var me := ctx.me()
	var pack := CardManager.is_pack(_type)
	var art := CollectorCard.make(_type, Vector2(132, 176))
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(art)
	add_child(UiKit.note(CardPresets.pack_details(_type) if pack else CardPresets.card_description(_type), UiTheme.TEXT, UiTheme.FS_BODY))
	if pack:
		action(footer, L.t("PAKETİ AÇ"), CardManager.open_pack_block_reason(me, index), func():
			if ctx.first_send():
				CardManager.open_pack(index)
				closed.emit(), UiSkin.PRIMARY, "pack").set_meta("action_id", "open_pack")
		return
	if not ctx.can_move():
		footer.add_child(UiKit.note(L.t("Sıra sende değil."), UiTheme.TEXT_DIM))
		return
	if _needs_province():
		_build_province()
	elif CardPresets.needs_party_target(_type):
		_build_parties(ctx.valid_parties(_type), "")
	else:
		action(footer, L.t("OYNA"), "" if CardManager.can_play_card(me, _type) else unplayable_reason(_type), _play.bind(-1, ""),
			UiSkin.PRIMARY, "check").set_meta("action_id", "play_card")

func _build_province() -> void:
	var me := ctx.me()
	var province := ctx.province
	if province == "":
		footer.add_child(UiKit.note(L.t("Haritadan bir il seç."), UiTheme.ACCENT_TEXT) if not ctx.valid_provinces().is_empty()
			else UiKit.note(unplayable_reason(_type), UiTheme.TEXT_DIM))
		return
	add_child(UiKit.kv(L.t("Hedef il"), ElectionNightSim.province_name(province), UiTheme.ACCENT_TEXT, "pin"))
	if _type == CardPresets.PROPAGANDA_CARD_TYPE:
		_build_parties(CardManager.smear_targets(me, province), province)
		return
	action(footer, L.t("OYNA"), "" if CardManager.can_play_card(me, _type, -1, province) else unplayable_reason(_type),
		_play.bind(-1, province), UiSkin.PRIMARY, "check").set_meta("action_id", "play_card")

func _build_parties(targets: Array, province: String) -> void:
	section(L.t("Hedef parti"))
	if targets.is_empty():
		add_child(UiKit.note(L.t("%s'da teşkilatın yok: karalama teşkilat ister.") % ElectionNightSim.province_name(province)
			if province != "" and CardManager.organization_level(province, ctx.me()) < 1 and not PartyManager.is_independent(ctx.me())
			else L.t("Bu kart şu an oynanamaz."), UiTheme.TEXT_DIM))
		return
	for pid in targets:
		var button := UiKit.row_button(GameParts.party_line(int(pid), "", []), _play.bind(int(pid), province), 40)
		button.set_meta("target", int(pid))
		add_child(button)

func _play(pid: int, province: String) -> void:
	if not _alive() or not ctx.first_send():
		return
	ctx.cancel_targeting()
	CardManager.play_card(index, pid, province)
	closed.emit()

static func unplayable_reason(card_type: String) -> String:
	if card_type == CardPresets.EPIC_ORGANIZATION:
		var lock := TurnPhases.lock_reason(TurnPhases.ORGANIZATION, CardManager.round_number)
		return lock if lock != "" else L.t("Destansı Teşkilat için bu ilde 2. seviye teşkilatın olmalı.")
	if card_type == CardPresets.PROPAGANDA_CARD_TYPE:
		return L.t("Karalama için teşkilatın olan ve rakip bulunan bir il gerekir.")
	if CardPresets.is_law_card(card_type):
		return L.t("Yasa şu an meclise getirilemez (meclis yok ya da hükümet kuruluyor).")
	if CardPresets.is_censure_card(card_type):
		return L.t("Gensoruyu sadece muhalefet, hükümet görevdeyken verebilir.")
	return L.t("Bu kart şu an oynanamaz.")
