class_name MarketView
extends GameView
## KART PAZARI: paketler ve nadirlik sırasında kartlar.

func title() -> String:
	return L.t("Kart pazarı")

func build() -> void:
	var me := ctx.me()
	var row := UiKit.kv(L.t("Kasa"), Economy.money_full(CardManager.funds_of(me)), UiTheme.TEXT, "wallet")
	add_child(row)
	add_child(UiKit.kv(L.t("Elindeki kartlar"), "%d / %d" % [CardManager.card_count(me), CardManager.MAX_HAND_SIZE], UiTheme.TEXT, "cards"))
	var reason := CardManager.buy_block_reason(me)
	if reason != "":
		add_child(UiKit.note(reason, UiTheme.WARN))
	section(L.t("Paketler"), "%d / %d" % [CardManager.pack_count(me), CardManager.MAX_PACKS])
	for id in CardPresets.PACK_ORDER:
		_item(String(id), L.t(String(CardPresets.PACKS[id]["title"])), CardPresets.PACKS[id]["color"])
	var on_sale := CardManager.shop_cards(me)
	for tier in CardPresets.RARITY_POOLS.size():
		section(L.t(CardPresets.RARITY_NAMES[tier]))
		for type in CardPresets.RARITY_POOLS[tier]:
			_item(String(type), CardPresets.card_title(String(type)), CardPresets.RARITY_COLORS[tier], on_sale.has(type))

func _item(type: String, item_title: String, color: Color, sold: bool = true) -> void:
	var me := ctx.me()
	var row := UiKit.hbox()
	var stripe := ColorRect.new()
	stripe.color = color
	stripe.custom_minimum_size.x = 3
	row.add_child(stripe)
	var art := CollectorCard.make(type, Vector2(36, 48))
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var names := UiKit.vbox(1)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_child(UiKit.fill_label(item_title, UiTheme.FS_BODY, UiTheme.TEXT, true))
	if CardManager.is_pack(type):
		_odds(names, type)
	else:
		names.add_child(UiKit.note(CardPresets.card_description(type).split("\n")[0], UiTheme.TEXT_MUTED, UiTheme.FS_TINY))
	row.add_child(names)
	if sold:
		var buy := UiKit.button(GameRules.cost_text(CardManager.shop_price(type)), func():
			if ctx.first_send():
				CardManager.buy_card(type), UiSkin.PRIMARY)
		buy.disabled = not CardManager.can_buy_card(me, type)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.tooltip_text = CardManager.buy_block_reason(me, type)
		buy.set_meta("buy", type)
		row.add_child(buy)
	else:
		row.add_child(UiKit.chip(L.t("Paketten"), UiTheme.TEXT_DIM, "pack"))
	add_child(UiKit.card(row))

## Paketteki her kartın nadirlik olasılığı: nadirlik renklerinde birer çubuk
## (yazılı hali ipucunda).
static func _odds(box: VBoxContainer, pack_id: String) -> void:
	var pack: Dictionary = CardPresets.PACKS[pack_id]
	var lines := UiKit.vbox(4)
	lines.mouse_filter = Control.MOUSE_FILTER_PASS
	lines.tooltip_text = CardPresets.pack_details(pack_id)
	var slots: Array = (pack["slots"] as Array).duplicate()
	if pack.has("bonus"):
		slots.append(pack["bonus"])
	for i in slots.size():
		var total := 0.0
		for weight in slots[i]:
			total += float(weight)
		var parts := []
		for tier in (slots[i] as Array).size():
			parts.append([float(slots[i][tier]) / total, CardPresets.RARITY_COLORS[tier]])
		var line := UiKit.hbox(6)
		line.add_child(UiKit.meter(parts, 7.0))
		var name_label := UiKit.muted(L.t("bonus") if i >= (pack["slots"] as Array).size() else str(i + 1), UiTheme.FS_TINY)
		name_label.custom_minimum_size.x = 34
		line.add_child(name_label)
		lines.add_child(line)
	box.add_child(lines)
