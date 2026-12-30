class_name PoliticalMoves
extends RefCounted
## SİYASİ HAMLELERİN İDEOLOJİK ANLAMI (0.0.406). Yeni bir yasa, gündem ya da
## karar eklemek için: yönünü buradan üretin (direction / group_direction),
## etkisini CardManager.apply_ideology_move ve add_social_effect ile yazın.

## Grupların talepleri hangi yönelimde karşılık bulur (yönelim -> ağırlık).
## Üç yönelimin toplamları birbirine yakındır: hiçbiri baştan avantajlı değil.
const GROUP_INTERESTS := {
	"isci": {Ideology.SOCIAL: 1.0},
	"isveren": {Ideology.LIBERAL: 0.9, Ideology.CONSERVATIVE: 0.1},
	"genc": {Ideology.SOCIAL: 0.5, Ideology.LIBERAL: 0.5},
	"emekli": {Ideology.CONSERVATIVE: 0.6, Ideology.SOCIAL: 0.4},
	"dindar": {Ideology.CONSERVATIVE: 1.0},
	"ilerici": {Ideology.LIBERAL: 0.55, Ideology.SOCIAL: 0.45},
	"ozerkci": {Ideology.LIBERAL: 0.6, Ideology.SOCIAL: 0.4},
	"milliyetci": {Ideology.CONSERVATIVE: 1.0},
}
static var _group_dirs: Dictionary = {}

static func direction(weights: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for id in weights:
		sum += Ideology.POLES[id] * float(weights[id])
	return sum

static func group_direction(group: String) -> Vector2:
	if _group_dirs.is_empty():
		for id in GROUP_INTERESTS:
			_group_dirs[id] = direction(GROUP_INTERESTS[id])
	return _group_dirs.get(group, Vector2.ZERO)

## Mitingde seslenilen grupların ortak yönü.
static func focus_direction(groups: Array) -> Vector2:
	var sum := Vector2.ZERO
	for group in groups:
		sum += group_direction(String(group))
	return sum

## Vergi: yüksek vergi sosyal, düşük vergi liberal yöndür (normal: yön yok).
static func tax_direction(level: int) -> Vector2:
	if level == Economy.TAX_HIGH:
		return Ideology.POLES[Ideology.SOCIAL]
	if level <= Economy.TAX_LOW:
		return Ideology.POLES[Ideology.LIBERAL]
	return Vector2.ZERO

## Yasanın yönü (grup yasası ya da vergi).
static func law_direction(law_type: String) -> Vector2:
	if CardPresets.is_tax_law(law_type):
		return tax_direction(CardPresets.tax_law_level(law_type))
	return group_direction(String(CardPresets.law_data(law_type).get("group", "")))

static func party_step(kind: String) -> float:
	return float(VoterBalance.MOVES[kind]["party"])

static func voter_step(kind: String) -> float:
	return float(VoterBalance.MOVES[kind]["voters"])

## Geçen yasanın gruplara memnuniyet etkisi: [{"group", "key"}] (bkz. VoterBalance.SOCIAL).
static func law_social(law_type: String) -> Array:
	if CardPresets.is_tax_law(law_type):
		match CardPresets.tax_law_level(law_type):
			Economy.TAX_HIGH:
				return [{"group": "isci", "key": "tax_high"}, {"group": "emekli", "key": "tax_high"}, {"group": "isveren", "key": "tax_against"}]
			Economy.TAX_VERY_LOW, Economy.TAX_LOW:
				return [{"group": "isveren", "key": "tax_low"}, {"group": "genc", "key": "tax_low"}, {"group": "isci", "key": "tax_against"}]
		return []
	var law := CardPresets.law_data(law_type)
	if law.is_empty():
		return []
	return [{"group": String(law["group"]), "key": "law"}, {"group": String(law["opposite"]), "key": "law_opposite"}]

## Eğilimi seçilmemiş (eski kayıt, eski istemci) partinin yönelimi.
static func default_leaning(core: Array) -> String:
	var id := Ideology.dominant(Ideology.clamp_point(focus_direction(core)), 0.02)
	return id if id != "" else Ideology.LIBERAL

## Yönelime uygun iki çekirdek grup: en uyumlu dört gruptan rastgele ikisi.
static func random_core_for(leaning: String) -> Array:
	var pole: Vector2 = Ideology.POLES.get(leaning, Vector2.ZERO)
	var ranked: Array = VoterGroups.GROUP_IDS.duplicate()
	ranked.sort_custom(func(a, b): return group_direction(a).dot(pole) > group_direction(b).dot(pole))
	var pool := ranked.slice(0, 4)
	pool.shuffle()
	return pool.slice(0, VoterGroups.CORE_COUNT)

## Grup etkilerinin ({grup: puan}) ortak yönü (kabine dosyaları).
static func effects_direction(effects: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for group in effects:
		sum += group_direction(String(group)) * float(effects[group])
	return sum
