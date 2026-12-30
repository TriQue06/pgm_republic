class_name GameContext
extends RefCounted
## OYUN EKRANI BAĞLAMI: parçalar (üst bar, harita, paneller) birbirini tanımaz;
## seçim, hedefleme ve "şu görünümü aç" isteği buradan geçer. Oyun durumu
## burada tutulmaz: CardManager ve GovernmentManager'dan okunur.

signal selection_changed
signal targeting_changed
signal view_requested(id: StringName, arg: Dictionary)
signal overlay_requested(id: StringName)

## Haritada seçili il ("" yok).
var province := ""
## Haritadan il bekleyen kart: {} ya da {"index": el sırası, "type": kart}.
var targeting := {}
## Aynı durum sürümünde ikinci kez gönderilmez (çift tık, çift ücret yok).
var _sent_version := -1

func me() -> int:
	return (Engine.get_main_loop() as SceneTree).root.multiplayer.get_unique_id()

func party() -> int:
	return CardManager.party_of(me())

func can_move() -> bool:
	return CardManager.can_act() and not CardManager.game_finished

## Kısa uyarı: ekranda belirir, olay günlüğüne de düşer.
func toast(text: String) -> void:
	CardManager.log_event(text, -1, "", "hint")

func open(id: StringName, arg: Dictionary = {}) -> void:
	view_requested.emit(id, arg)

func select_province(id: String) -> void:
	if province != id:
		province = id
		selection_changed.emit()

func begin_targeting(data: Dictionary) -> void:
	targeting = data
	targeting_changed.emit()

func cancel_targeting() -> void:
	if not targeting.is_empty():
		targeting = {}
		targeting_changed.emit()

## Hedeflenen kartın türü ("" yok).
func target_card() -> String:
	return String(targeting.get("type", ""))

func first_send() -> bool:
	if _sent_version == CardManager.state_version:
		return false
	_sent_version = CardManager.state_version
	return true

## Hedefleme için geçerli iller.
func valid_provinces() -> Array:
	return card_provinces(target_card()) if not targeting.is_empty() else []

func card_provinces(type: String) -> Array:
	if type == CardPresets.PROPAGANDA_CARD_TYPE:
		return GameMap.province_ids().filter(func(id): return not CardManager.smear_targets(me(), String(id)).is_empty())
	return GameMap.province_ids().filter(func(id): return CardManager.can_play_card(me(), type, -1, String(id)))

# --- Kart kullanma ------------------------------------------------------------------

## Eldeki karta TEK DOKUNUŞ: paket açılır, hedefsiz kart oynanır, il isteyen
## kart haritadan il bekler, parti isteyen kart partileri listeler. Şu an
## kullanılamıyorsa kartın sayfası nedenini yazar.
func use_card(index: int) -> void:
	var hand := CardManager.my_inventory()
	if index < 0 or index >= hand.size():
		return
	var type := String(hand[index])
	var again: bool = targeting.get("index", -1) == index
	cancel_targeting()
	if again:
		return
	if CardManager.is_pack(type):
		if CardManager.open_pack_block_reason(me(), index) == "":
			if first_send():
				CardManager.open_pack(index)
			return
	elif can_move():
		if CardPresets.needs_province_target(type):
			if not card_provinces(type).is_empty():
				begin_targeting({"index": index, "type": type})
				return
		elif not CardPresets.needs_party_target(type) and CardManager.can_play_card(me(), type):
			play_card(index, type)
			return
	open(&"card", {"index": index})

## Hedeflenen kart bu ilde kullanılır; karalamada birden çok rakip varsa sorulur.
func use_on_province(id: String) -> void:
	var index := int(targeting["index"])
	var type := target_card()
	if type != CardPresets.PROPAGANDA_CARD_TYPE:
		play_card(index, type, -1, id)
		return
	var rivals := CardManager.smear_targets(me(), id)
	if rivals.size() == 1:
		play_card(index, type, int(rivals[0]), id)
	else:
		open(&"card", {"index": index, "province": id})

func play_card(index: int, type: String, pid: int = -1, id: String = "") -> void:
	var hand := CardManager.my_inventory()
	if index >= hand.size() or String(hand[index]) != type or not first_send():
		return
	cancel_targeting()
	CardManager.play_card(index, pid, id)

## Bu kartın oynanabileceği partiler.
func valid_parties(card: String) -> Array:
	return CardManager.party_ids().filter(func(pid): return CardManager.can_play_card(me(), card, int(pid)))
