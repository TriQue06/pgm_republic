class_name TargetHelper
extends RefCounted
## HEDEF YARDIMCISI: oyuncunun hedeflediği seçmen grupları. Yalnız bu
## istemcide tutulur (oyun kuralını değiştirmez, ağa gitmez). Arayüz bu
## grupları hedef simgesiyle işaretler.

## Haritada ve mitingde "grup ağırlıklı il" eşiği (karşıt çift içinde yüzde).
const THRESHOLD := 50

static var groups: Array = []
## Her değişiklikte artar: ekranlar kendini tazelemek için karşılaştırır.
static var revision := 0

static func has(group: String) -> bool:
	return groups.has(group)

static func toggle(group: String) -> void:
	if groups.has(group):
		groups.erase(group)
	else:
		groups.append(group)
	revision += 1

## Hangi oyun için hedefler kuruldu (oyun ekranı her seçimden sonra yeniden açılır).
static var _game_key := ""

## Oyun ekranı açılışı: yeni oyunsa hedefler çekirdek gruplarla başlar, aynı
## oyunsa oyuncunun seçimi korunur.
static func start_game(key: String, core: Array) -> void:
	if key == _game_key:
		revision += 1
		return
	_game_key = key
	reset(core)

## Hedefler partinin çekirdek grupları (parti kurma ekranı).
static func reset(core: Array) -> void:
	groups = []
	for group in core:
		if VoterGroups.is_group(String(group)) and not groups.has(String(group)):
			groups.append(String(group))
	revision += 1

static func clear() -> void:
	groups = []
	revision += 1

## İlde hedef grup ağırlıklı mı (karşıt çiftinde %50'nin üstünde)?
static func strong_in(profile: Dictionary, group: String) -> bool:
	return has(group) and VoterGroups.percent(profile, group) > THRESHOLD
