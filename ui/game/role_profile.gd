class_name RoleProfile
extends RefCounted
## ROLE GÖRE ARAYÜZ: hangi bölüm, sekme ve hamleler hangi sırayla görünür.
## İktidar ve muhalefet arayüzleri ayrışacağı zaman yalnız buradaki listeler
## (ya da rolün kendi görünümü) değişir; ekran kodu rol bilmez.

const GOVERNMENT := &"government"
const OPPOSITION := &"opposition"

## Sağ sütunun sabit bölümleri.
const SECTIONS := {
	&"country": ["chart", "Ülkenin durumu"],
	&"parliament": ["parl", "Meclis"],
	&"government": ["gov", "Hükümet"],
}

## Bölümlerin altındaki sekmeler.
const NAV := {
	&"society": ["people", "Toplum"],
	&"log": ["news", "Olaylar"],
}

const NAV_ORDER := {
	GOVERNMENT: [&"society", &"log"],
	OPPOSITION: [&"society", &"log"],
}

## Alt bardaki düğmeler. Teşkilat, miting ve yatırım ilin kendi sayfasındadır.
const MOVES := {
	GOVERNMENT: [&"market", &"parliament", &"aid", &"presidency"],
	OPPOSITION: [&"market", &"parliament", &"aid", &"presidency"],
}

static func current(peer_id: int) -> StringName:
	return GOVERNMENT if CardManager.is_government_party(peer_id) else OPPOSITION

static func nav_items(peer_id: int) -> Array:
	return (NAV_ORDER[current(peer_id)] as Array).filter(func(id): return is_open(id))

static func moves(peer_id: int) -> Array:
	return (MOVES[current(peer_id)] as Array).filter(func(id):
		if id == &"aid":
			return CardManager.has_disaster()
		return is_open(id))

## Kurallara bağlı başlıklar (başkanlık yalnız başkanlık sisteminde).
static func is_open(id: StringName) -> bool:
	return id != &"presidency" or (CardManager.presidential_system() and not CardManager.game_finished)
