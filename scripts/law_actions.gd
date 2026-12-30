class_name LawActions
extends RefCounted
## YASA ÜRETİMİ (0.0.411). Bir yasa = İDEOLOJİ × düzenleme TÜRÜ × KONU × bir ya
## da iki hedef GRUP × BÜYÜKLÜK. Ad, açıklama ve etkiler bu parçalardan gelir.
## Saf fonksiyonlar: durum tutmaz, rastgelelik dışarıdan verilir (yalnız host üretir).
##
## KURALLAR:
##   - her teklifte bir Sosyal, bir Muhafazakâr, bir Liberal Demokrat seçenek,
##   - her ideoloji sekiz grubun herhangi birini hedefleyebilir (hedef önce çekilir),
##   - karşıt iki grup birlikte hedef olamaz; hedeflerin karşıtları zarar görür,
##   - iki hedefli yasa aynı bütçeyi paylaştırır.
## ANLAMSAL KİMLİK "tür:konu"dur (tür ideolojiyi de belirler): hedefi ya da
## büyüklüğü değişen yasa AYNI yasadır. Geri alma yasasınınki "repeal:<kimlik>".

const REPEAL := "repeal"

## tür -> ideoloji, ad eki, açıklama; avoid: yasayla çelişecek hedef gruplar.
const KINDS := {
	"guarantee": {"lean": Ideology.SOCIAL, "title": "Güvencesi", "text": "Bu alandaki hakları devlet güvence altına alır.", "avoid": []},
	"service": {"lean": Ideology.SOCIAL, "title": "Kamu Hizmeti", "text": "Hizmeti herkese eşit ve ücretsiz olarak devlet verir.", "avoid": []},
	"fund": {"lean": Ideology.SOCIAL, "title": "Dayanışma Fonu", "text": "Ortak bir fon kurar, desteği ihtiyacı olana verir.", "avoid": []},
	"protect": {"lean": Ideology.CONSERVATIVE, "title": "Koruma", "text": "Yerleşik kurumları ve alışılmış düzeni korur.", "avoid": []},
	"charity": {"lean": Ideology.CONSERVATIVE, "title": "Vakıf Desteği", "text": "Desteği vakıflar ve aileler eliyle verir.", "avoid": []},
	"order": {"lean": Ideology.CONSERVATIVE, "title": "Düzen ve Denetim", "text": "Kuralları sıkılaştırır, merkezden denetler.", "avoid": ["ozerkci"]},
	"free": {"lean": Ideology.LIBERAL, "title": "Serbestlik", "text": "İzinleri ve yasakları azaltır, seçimi kişiye bırakır.", "avoid": []},
	"market": {"lean": Ideology.LIBERAL, "title": "Girişim", "text": "Alanı özel girişime ve rekabete açar.", "avoid": []},
	"local": {"lean": Ideology.LIBERAL, "title": "Yerel Yetki", "text": "Kararı yerel yönetimlere bırakır.", "avoid": ["milliyetci"]},
}
## konu -> ad, ilgili gruplar, bu konuda anlamsız türler.
const TOPICS := {
	"work": {"title": "Çalışma Hayatı", "groups": ["isci", "genc", "ilerici", "dindar", "ozerkci"], "skip": []},
	"shops": {"title": "Esnaf", "groups": ["isveren", "emekli", "dindar", "ozerkci", "milliyetci"], "skip": ["service"]},
	"pension": {"title": "Emeklilik", "groups": ["emekli", "isci", "isveren"], "skip": ["local"]},
	"school": {"title": "Eğitim", "groups": ["genc", "dindar", "ilerici", "milliyetci", "isci"], "skip": []},
	"housing": {"title": "Konut", "groups": ["genc", "isci", "dindar", "emekli", "isveren"], "skip": []},
	"health": {"title": "Sağlık", "groups": ["emekli", "isci", "ilerici", "ozerkci"], "skip": []},
	"faith": {"title": "İnanç Kurumları", "groups": ["dindar", "milliyetci", "isveren"], "skip": ["market"]},
	"equality": {"title": "Eşit Yurttaşlık", "groups": ["ilerici", "ozerkci", "genc", "isci", "emekli"], "skip": ["market", "service"]},
	"region": {"title": "Bölgesel Kalkınma", "groups": ["ozerkci", "isveren", "isci", "genc"], "skip": []},
	"defense": {"title": "Savunma Sanayii", "groups": ["milliyetci", "isveren", "genc", "isci"], "skip": ["service", "local"]},
	"industry": {"title": "Yerli Üretim", "groups": ["milliyetci", "isci", "isveren", "dindar"], "skip": ["service"]},
	"trade": {"title": "Ticaret", "groups": ["isveren", "genc", "ilerici", "ozerkci"], "skip": ["service"]},
	"heritage": {"title": "Kültür Mirası", "groups": ["ozerkci", "dindar", "emekli", "milliyetci"], "skip": []},
	"care": {"title": "Aile ve Bakım", "groups": ["emekli", "dindar", "ilerici", "milliyetci"], "skip": []},
	"tech": {"title": "Teknoloji", "groups": ["genc", "isveren", "milliyetci", "ilerici"], "skip": []},
	"media": {"title": "Basın ve Yayın", "groups": ["ilerici", "milliyetci", "genc", "ozerkci"], "skip": []},
}

# --- Kimlik ve metin ----------------------------------------------------------------------
static func key_of(kind: String, topic: String) -> String:
	return "%s:%s" % [kind, topic]

static func parts(key: String) -> Dictionary:
	var bits := key.split(":")
	if bits.size() != 2 or not KINDS.has(bits[0]) or not TOPICS.has(bits[1]):
		return {}
	return {"kind": bits[0], "topic": bits[1]}

static func is_repeal(law: Dictionary) -> bool:
	return int(law.get("repeals", 0)) > 0

## Geri alma yasası orijinalin parçalarını taşır: "repeal:tür:konu".
static func _named(law: Dictionary) -> Dictionary:
	return parts(String(law.get("kind", "")).trim_prefix(REPEAL + ":"))

static func title(law: Dictionary) -> String:
	var p := _named(law)
	if p.is_empty():
		return "?"
	var name := L.t("%s %s Yasası") % [L.t(String(TOPICS[p["topic"]]["title"])), L.t(String(KINDS[p["kind"]]["title"]))]
	return L.t("Geri alma: %s") % name if is_repeal(law) else name

static func text(law: Dictionary) -> String:
	var p := _named(law)
	if p.is_empty():
		return ""
	return L.t("Yürürlükteki yasayı kaldırır, etkilerini tersine çevirir.") if is_repeal(law) else L.t(String(KINDS[p["kind"]]["text"]))

static func size_title(law: Dictionary) -> String:
	return L.t(String(LawBalance.SIZES[clampi(int(law.get("size", 1)), 0, 2)]["title"]))

static func power(law: Dictionary) -> float:
	return float(LawBalance.SIZES[clampi(int(law.get("size", 1)), 0, 2)]["effect"])

static func lean(law: Dictionary) -> String:
	return Ideology.dominant(Ideology.clamp_point(law.get("ideology", Vector2.ZERO)), 0.02)

## grup -> bütçe payı (hedefler +, karşıtları −). Bütün etkiler buradan ölçeklenir.
static func weights(law: Dictionary) -> Dictionary:
	return law.get("support", {})

static func targets(law: Dictionary) -> Array:
	return weights(law).keys().filter(func(g): return float(weights(law)[g]) > 0.0)

static func hurt(law: Dictionary) -> Array:
	return weights(law).keys().filter(func(g): return float(weights(law)[g]) < 0.0)

# --- Üretim -----------------------------------------------------------------------------------
## İdeolojinin bu hedeflere uyan [tür, konu] birleşimleri (used: yürürlüktekiler).
static func combos(pole: String, groups: Array, used: Array = []) -> Array:
	var out: Array = []
	for kind in KINDS:
		if KINDS[kind]["lean"] != pole or groups.any(func(g): return (KINDS[kind]["avoid"] as Array).has(g)):
			continue
		for topic in TOPICS:
			var info: Dictionary = TOPICS[topic]
			if not (info["skip"] as Array).has(kind) and groups.all(func(g): return (info["groups"] as Array).has(g)) \
					and not used.has(key_of(kind, topic)):
				out.append([kind, topic])
	return out

static func valid_targets(groups: Array) -> bool:
	return groups.size() in [1, 2] and groups.all(func(g): return VoterGroups.is_group(String(g))) \
		and (groups.size() == 1 or (groups[0] != groups[1] and VoterGroups.opposite(groups[0]) != groups[1]))

## Parçalardan yasa: aynı girdiler her zaman aynı yasayı verir.
static func build(kind: String, topic: String, groups: Array, size: int) -> Dictionary:
	if parts(key_of(kind, topic)).is_empty() or not valid_targets(groups):
		return {}
	var budget := float(LawBalance.SIZES[size]["effect"])
	var support := {}
	for i in groups.size():
		var share := snappedf(budget * (1.0 if groups.size() == 1 else float(LawBalance.SPLIT[i])), 0.001)
		support[groups[i]] = share
		support[VoterGroups.opposite(groups[i])] = -share
	return {"kind": key_of(kind, topic), "size": size, "repeals": 0,
		"ideology": Ideology.POLES[KINDS[kind]["lean"]] * budget, "support": support, "effects": _effects(support)}

## Yürürlükteki yasanın geri alması; pole orijinalin ideolojisinden farklı olmalı.
static func build_repeal(law: Dictionary, pole: String) -> Dictionary:
	if is_repeal(law) or int(law.get("id", 0)) <= 0 or pole == lean(law) or not Ideology.is_id(pole):
		return {}
	var support := {}
	for group in weights(law):
		support[group] = -float(weights(law)[group])
	return {"kind": "%s:%s" % [REPEAL, law["kind"]], "size": int(law["size"]), "repeals": int(law["id"]),
		"ideology": Ideology.POLES[pole] * power(law), "support": support, "effects": _effects(support)}

## Üç seçenek: her ideolojiden bir tane, karışık sırada. active: yürürlükteki
## yasa kayıtları. Bir teklifte en çok bir geri alma yasası çıkar.
static func options_for(active: Array, rng: RandomNumberGenerator) -> Array:
	var used := active.map(func(law): return String(law["kind"]))
	var poles := CabinetActions._shuffled(Ideology.IDS, rng)
	var out: Array = []
	var repealed := false
	for pole in poles:
		var old := active.filter(func(law): return lean(law) != pole)
		if not repealed and not old.is_empty() and rng.randf() < LawBalance.REPEAL_CHANCE:
			out.append(build_repeal(old[rng.randi_range(0, old.size() - 1)], pole))
			repealed = true
			continue
		var law := _new_law(pole, used, rng)
		if law.is_empty() and not old.is_empty():
			law = build_repeal(old[rng.randi_range(0, old.size() - 1)], pole)
			repealed = true
		if not law.is_empty():
			out.append(law)
	return out

static func _new_law(pole: String, used: Array, rng: RandomNumberGenerator) -> Dictionary:
	for main in CabinetActions._shuffled(VoterGroups.GROUP_IDS, rng):
		var groups: Array = [main]
		if rng.randf() < LawBalance.SECOND_CHANCE:
			var mates := VoterGroups.GROUP_IDS.filter(func(g): return valid_targets([main, g]) and not combos(pole, [main, g], used).is_empty())
			if not mates.is_empty():
				groups.append(mates[rng.randi_range(0, mates.size() - 1)])
		var fit := combos(pole, groups, used)
		if not fit.is_empty():
			var pick: Array = fit[rng.randi_range(0, fit.size() - 1)]
			return build(pick[0], pick[1], groups, rng.randi_range(0, LawBalance.SIZES.size() - 1))
	return {}

## Yasa geçerse ülkeye bir kez işleyen memnuniyet etkileri.
static func _effects(support: Dictionary) -> Array:
	return support.keys().map(func(g): return {"param": CountryState.SATISFACTION, "group": g,
		"amount": snappedf(float(support[g]) * LawBalance.SATISFACTION, 0.01)})

# --- Siyasi tutum -------------------------------------------------------------------------------
## Oyun etki katsayısı (choice: 1 kabul, 0 çekimser, -1 ret). Teklif sahibinin
## katsayısı teklifi ve kabulü birlikte kapsar.
static func coefficient(choice: int, proposer: bool) -> float:
	if proposer:
		return LawBalance.PROPOSER
	return LawBalance.YES if choice > 0 else (LawBalance.NO if choice < 0 else LawBalance.ABSTAIN)

## Oyun kesin etkisi, yasa geçse de geçmese de: grup -> destek (puan).
static func stance_support(law: Dictionary, coef: float) -> Dictionary:
	return _scaled(law, coef * LawBalance.SUPPORT)

## Yasa geçerse destekleyen partiye ek destek (ret ve çekimser: {}).
static func passed_support(law: Dictionary, coef: float) -> Dictionary:
	return _scaled(law, coef * LawBalance.PASSED_SUPPORT) if coef > 0.0 else {}

static func _scaled(law: Dictionary, factor: float) -> Dictionary:
	var out := {}
	if not is_zero_approx(factor):
		for group in weights(law):
			out[group] = float(weights(law)[group]) * factor
	return out

## Partinin ideolojik adımı: uzunluğu adım, yönü yasanın (rette tersi).
static func stance_ideology(law: Dictionary, coef: float) -> Vector2:
	return (law.get("ideology", Vector2.ZERO) as Vector2) * coef * LawBalance.IDEOLOGY

## Oyun canlılık anahtarı (bkz. LawBalance.VITALITY).
static func vitality_key(choice: int, proposer: bool) -> String:
	if proposer:
		return "propose"
	return "vote_yes" if choice > 0 else ("vote_no" if choice < 0 else "abstain")
