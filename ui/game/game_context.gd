class_name GameContext
extends RefCounted
## OYUN EKRANI BAĞLAMI: parçalar (üst bar, harita, paneller) birbirini tanımaz;
## seçim, hedefleme ve "şu görünümü aç" isteği buradan geçer. Oyun durumu
## burada tutulmaz: CardManager ve GovernmentManager'dan okunur.

signal selection_changed
signal targeting_changed
signal view_requested(id: StringName, arg: Dictionary)
signal overlay_requested(id: StringName)

const MOVE_MITING := &"miting"
const MOVE_ORG := &"organization"
const MOVE_INVEST := &"invest"

## Haritada seçili il ("" yok).
var province := ""
## Haritadan / partilerden hedef bekleyen işlem: {} ya da
## {"kind": "move", "move": MOVE_*} / {"kind": "card", "index": el sırası, "type": kart}.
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
	if targeting.is_empty():
		return []
	if targeting["kind"] == "move":
		return move_provinces(targeting["move"])
	var type := target_card()
	if type == CardPresets.PROPAGANDA_CARD_TYPE:
		return GameMap.province_ids().filter(func(id): return not CardManager.smear_targets(me(), String(id)).is_empty())
	if CardPresets.needs_province_target(type):
		return GameMap.province_ids().filter(func(id): return CardManager.can_play_card(me(), type, -1, String(id)))
	return []

func move_provinces(move: StringName) -> Array:
	var pid := me()
	return GameMap.province_ids().filter(func(id):
		match move:
			MOVE_ORG:
				return CardManager.can_build_organization(pid, String(id))
			MOVE_MITING:
				return CardManager.can_miting(pid, String(id), 0.0, 0)
			MOVE_INVEST:
				return CardManager.can_invest(pid, String(id))
		return false)

## Bu kartın oynanabileceği partiler.
func valid_parties(card: String) -> Array:
	return CardManager.party_ids().filter(func(pid): return CardManager.can_play_card(me(), card, int(pid)))
