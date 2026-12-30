class_name CardView
extends GameView
## ELDEKİ KART: hedef partiyi seçme ya da kartın şu an neden
## kullanılamadığı. Kartlar elden tek dokunuşla kullanılır (GameContext.use_card).

var index := -1
var _type := ""

func title() -> String:
	return CardPresets.card_title(_type) if _type != "" else L.t("Kart")

func open(arg: Dictionary) -> void:
	index = int(arg.get("index", -1))
	var hand := CardManager.my_inventory()
	_type = String(hand[index]) if index >= 0 and index < hand.size() else ""
	ctx.cancel_targeting()
	ctx.select_province(String(arg.get("province", "")))

func on_closed() -> void:
	ctx.select_province("")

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
		footer.add_child(UiKit.note(CardManager.open_pack_block_reason(me, index), UiTheme.WARN))
	elif not ctx.can_move():
		footer.add_child(UiKit.note(L.t("Sıra sende değil."), UiTheme.TEXT_DIM))
	elif ctx.province != "":
		add_child(UiKit.kv(L.t("Hedef il"), ElectionNightSim.province_name(ctx.province), UiTheme.ACCENT_TEXT, "pin"))
		_build_parties(CardManager.smear_targets(me, ctx.province))
	elif CardPresets.needs_party_target(_type) and not ctx.valid_parties(_type).is_empty():
		_build_parties(ctx.valid_parties(_type))
	else:
		footer.add_child(UiKit.note(unplayable_reason(_type), UiTheme.TEXT_DIM))

func _build_parties(targets: Array) -> void:
	section(L.t("Hedef parti"))
	for pid in targets:
		var button := UiKit.row_button(GameParts.party_line(int(pid), "", []), _play.bind(int(pid), ctx.province), 40)
		button.set_meta("target", int(pid))
		add_child(button)

func _play(pid: int, province: String) -> void:
	ctx.play_card(index, _type, pid, province)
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
