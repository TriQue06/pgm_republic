class_name RoleProfile
extends RefCounted
## ROLE GÖRE ARAYÜZ: hangi gezinme başlıkları ve hamleler, hangi sırayla
## görünür. İktidar ve muhalefet arayüzleri ayrışacağı zaman yalnız buradaki
## listeler (ya da rolün kendi görünümü) değişir; ekran kodu rol bilmez.

const GOVERNMENT := &"government"
const OPPOSITION := &"opposition"

const NAV := {
	&"parties": ["flag", "Partiler"],
	&"parliament": ["parl", "Meclis"],
	&"government": ["gov", "Hükümet"],
	&"country": ["chart", "Ülke"],
	&"society": ["people", "Toplum"],
	&"market": ["cards", "Kart pazarı"],
	&"presidency": ["crown", "Başkanlık"],
	&"log": ["news", "Olaylar"],
}

const NAV_ORDER := {
	GOVERNMENT: [&"parties", &"parliament", &"government", &"country", &"society", &"market", &"presidency", &"log"],
	OPPOSITION: [&"parties", &"parliament", &"government", &"country", &"society", &"market", &"presidency", &"log"],
}

const MOVES := {
	GOVERNMENT: [&"organization", &"miting", &"invest", &"parliament", &"aid", &"presidency"],
	OPPOSITION: [&"organization", &"miting", &"parliament", &"aid", &"presidency"],
}

static func current(peer_id: int) -> StringName:
	return GOVERNMENT if CardManager.is_government_party(peer_id) else OPPOSITION

static func nav_items(peer_id: int) -> Array:
	return (NAV_ORDER[current(peer_id)] as Array).filter(func(id): return is_open(id))

static func moves(peer_id: int) -> Array:
	return (MOVES[current(peer_id)] as Array).filter(func(id):
		if id == &"organization" and PartyManager.is_independent(peer_id):
			return false
		if id == &"aid":
			return CardManager.has_disaster()
		return is_open(id))

## Kurallara bağlı başlıklar (başkanlık yalnız başkanlık sisteminde).
static func is_open(id: StringName) -> bool:
	return id != &"presidency" or (CardManager.presidential_system() and not CardManager.game_finished)
