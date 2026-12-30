class_name CabinetActions
extends RefCounted
## İCRAAT ÜRETİMİ (0.0.410). Bir icraat = bakanlığın KONUSU × icraat TÜRÜ ×
## hedef GRUPLAR × BÜYÜKLÜK. Maliyet, etkiler ve ideolojik yön bu dördünden
## hesaplanır; adı ve açıklaması da aynı parçalardan gelir. Saf fonksiyonlar:
## durum tutmaz, rastgelelik dışarıdan verilir (yalnız host üretir).
##
## KURALLAR (combos + _levels):
##   - konu yalnız kendine uyan türlerle birleşir (AREAS "kinds"),
##   - hedef grup konuyla ilgilidir ve çıkarı türün yönelimiyle örtüşür
##     (tasarrufta tersi: kaybeden, liberal yönde çıkarı olmayan gruptur),
##   - karşıt iki grup birlikte kazanamaz; her icraatın kazananı ve kaybedeni vardır,
##   - toplam basamak CabinetBalance.NET_MIN..NET_MAX içindedir.
## Bir üçlüde yönelimler, konular ve büyüklükler farklıdır (options_for).
##
## ANLAMSAL KİMLİK "bakanlık:konu:tür"dür: hedefi, büyüklüğü ya da bedeli
## değişen icraat AYNI icraattır ve dönemde bir kez kabul edilir.

const KIND_TEXT := {
	"support": ["desteği", "Devlet doğrudan ödeme yapar."],
	"public": ["kamu yatırımı", "Devlet yeni tesis ve kadro kurar."],
	"solidarity": ["dayanışma ağı", "Belediyeler ve gönüllüler birlikte çalışır."],
	"incentive": ["teşviki", "Özel sektöre prim ve vergi kolaylığı."],
	"free": ["serbestleşmesi", "Kurallar ve izinler azalır."],
	"savings": ["tasarrufu", "Bütçe kısılır, hizmet azalır."],
	"localism": ["yetki devri", "Karar yerel yönetimlere geçer."],
	"inspection": ["denetimi", "Kurallar sıkılaşır, cezalar artar."],
	"protect": ["koruma programı", "Yerleşik düzen ve aileler korunur."],
	"mobilize": ["seferberliği", "Bütün kurumlar tek hedefe çalışır."],
}

## Bakanlık -> konu -> {"title", "groups": ilgili gruplar, "kinds": uyan türler}.
const AREAS := {
	"ministry_interior": {
		"neighborhood": {"title": "Mahalle güvenliği", "groups": ["emekli", "genc", "ozerkci", "dindar"], "kinds": ["public", "solidarity", "localism", "inspection", "mobilize", "savings"]},
		"border": {"title": "Sınır güvenliği", "groups": ["milliyetci", "ozerkci", "isci"], "kinds": ["public", "localism", "savings", "inspection", "protect", "mobilize"]},
		"municipal": {"title": "Belediye hizmetleri", "groups": ["ozerkci", "emekli", "genc", "dindar"], "kinds": ["support", "public", "solidarity", "localism", "inspection", "savings"]},
		"assembly": {"title": "Toplantı ve gösteri", "groups": ["genc", "ilerici", "isci", "milliyetci"], "kinds": ["solidarity", "free", "inspection"]},
		"migration": {"title": "Göç yönetimi", "groups": ["milliyetci", "ilerici", "isveren", "ozerkci"], "kinds": ["support", "solidarity", "localism", "free", "inspection", "mobilize"]},
		"fire": {"title": "İtfaiye ve arama kurtarma", "groups": ["emekli", "ozerkci", "isci", "milliyetci"], "kinds": ["support", "public", "solidarity", "localism", "mobilize", "savings"]},
	},
	"ministry_foreign": {
		"trade": {"title": "Dış ticaret", "groups": ["isveren", "isci", "milliyetci", "genc"], "kinds": ["support", "incentive", "free", "inspection", "protect", "mobilize"]},
		"diaspora": {"title": "Yurt dışındaki vatandaşlar", "groups": ["emekli", "milliyetci", "genc", "dindar"], "kinds": ["support", "solidarity", "savings", "protect"]},
		"exchange": {"title": "Öğrenci değişimi", "groups": ["genc", "ilerici", "dindar"], "kinds": ["support", "public", "incentive", "free", "inspection", "savings"]},
		"culture": {"title": "Kültürel tanıtım", "groups": ["ilerici", "dindar", "milliyetci", "genc"], "kinds": ["support", "public", "incentive", "free", "protect", "mobilize"]},
		"visa": {"title": "Vize işlemleri", "groups": ["genc", "isveren", "milliyetci", "ilerici"], "kinds": ["solidarity", "free", "incentive", "inspection"]},
		"aid": {"title": "Dış yardım", "groups": ["ilerici", "dindar", "milliyetci", "ozerkci"], "kinds": ["support", "solidarity", "localism", "savings", "mobilize", "inspection"]},
	},
	"ministry_finance": {
		"smallbiz": {"title": "Esnaf", "groups": ["isveren", "emekli", "genc", "ozerkci"], "kinds": ["support", "solidarity", "incentive", "localism", "protect", "inspection"]},
		"income": {"title": "Dar gelirli", "groups": ["isci", "emekli", "dindar"], "kinds": ["support", "solidarity", "savings", "protect"]},
		"credit": {"title": "Ucuz kredi", "groups": ["isveren", "genc", "ozerkci", "dindar"], "kinds": ["support", "public", "incentive", "free", "inspection", "savings"]},
		"customs": {"title": "Gümrük", "groups": ["isveren", "milliyetci", "isci", "genc"], "kinds": ["solidarity", "free", "incentive", "inspection", "protect", "savings"]},
		"housing": {"title": "Konut", "groups": ["genc", "isci", "emekli", "dindar"], "kinds": ["support", "public", "incentive", "free", "inspection", "mobilize"]},
		"tech": {"title": "Teknoloji girişimi", "groups": ["genc", "isveren", "ilerici", "milliyetci"], "kinds": ["support", "public", "incentive", "free", "mobilize", "inspection"]},
	},
	"ministry_justice": {
		"courts": {"title": "Mahkeme", "groups": ["isci", "isveren", "ilerici", "milliyetci"], "kinds": ["public", "solidarity", "free", "localism", "inspection", "mobilize", "savings"]},
		"rights": {"title": "İnsan hakları", "groups": ["ilerici", "ozerkci", "genc", "isci"], "kinds": ["support", "public", "solidarity", "localism"]},
		"prisons": {"title": "Cezaevi", "groups": ["milliyetci", "ilerici", "isci", "dindar"], "kinds": ["public", "solidarity", "localism", "savings", "inspection", "mobilize"]},
		"family_law": {"title": "Aile hukuku", "groups": ["dindar", "ilerici", "emekli", "genc"], "kinds": ["support", "solidarity", "free", "protect", "inspection"]},
		"legal_aid": {"title": "Ücretsiz avukatlık", "groups": ["isci", "emekli", "ilerici", "genc", "dindar"], "kinds": ["support", "public", "solidarity", "incentive", "savings", "protect"]},
		"consumer": {"title": "Tüketici hakları", "groups": ["emekli", "genc", "isci", "ozerkci"], "kinds": ["support", "solidarity", "localism", "incentive", "inspection", "protect"]},
	},
	"ministry_education": {
		"meals": {"title": "Okul yemeği", "groups": ["isci", "genc", "dindar", "ozerkci"], "kinds": ["support", "public", "solidarity", "localism", "inspection", "savings"]},
		"dorms": {"title": "Öğrenci yurdu", "groups": ["genc", "isci", "dindar"], "kinds": ["support", "public", "solidarity", "incentive", "inspection", "savings"]},
		"vocational": {"title": "Meslek lisesi", "groups": ["isci", "isveren", "genc", "milliyetci"], "kinds": ["support", "public", "incentive", "mobilize", "savings"]},
		"values": {"title": "Değerler eğitimi", "groups": ["dindar", "milliyetci", "ilerici", "ozerkci"], "kinds": ["solidarity", "free", "localism", "protect", "mobilize", "inspection"]},
		"science": {"title": "Bilim eğitimi", "groups": ["genc", "ilerici", "milliyetci", "isveren"], "kinds": ["support", "public", "incentive", "free", "mobilize"]},
		"teachers": {"title": "Öğretmen", "groups": ["isci", "ilerici", "emekli", "milliyetci"], "kinds": ["support", "solidarity", "savings", "inspection", "mobilize", "protect"]},
	},
	"ministry_health": {
		"hospitals": {"title": "Hastane", "groups": ["emekli", "isci", "isveren", "ozerkci"], "kinds": ["support", "public", "incentive", "localism", "inspection", "savings"]},
		"medicine": {"title": "İlaç", "groups": ["emekli", "isci", "isveren", "milliyetci"], "kinds": ["support", "solidarity", "free", "incentive", "inspection", "mobilize", "savings"]},
		"family_doctor": {"title": "Aile hekimliği", "groups": ["emekli", "dindar", "ozerkci", "genc"], "kinds": ["support", "public", "localism", "incentive", "protect", "savings"]},
		"mental": {"title": "Ruh sağlığı", "groups": ["genc", "ilerici", "emekli"], "kinds": ["support", "public", "solidarity", "incentive", "protect"]},
		"elderly": {"title": "Yaşlı bakımı", "groups": ["emekli", "dindar", "ozerkci", "isci"], "kinds": ["support", "public", "solidarity", "localism", "protect", "mobilize", "savings"]},
		"food_safety": {"title": "Sağlıklı gıda", "groups": ["ilerici", "genc", "emekli", "dindar"], "kinds": ["solidarity", "incentive", "support", "inspection", "mobilize"]},
	},
	"ministry_defense": {
		"industry": {"title": "Yerli savunma sanayii", "groups": ["milliyetci", "isveren", "isci", "genc"], "kinds": ["public", "incentive", "free", "mobilize", "protect", "savings"]},
		"service": {"title": "Askerlik hizmeti", "groups": ["genc", "milliyetci", "isci", "ilerici"], "kinds": ["support", "free", "mobilize", "savings"]},
		"veterans": {"title": "Gazi ve şehit aileleri", "groups": ["milliyetci", "dindar", "emekli"], "kinds": ["support", "solidarity", "savings", "protect", "mobilize"]},
		"bases": {"title": "Askeri üs", "groups": ["milliyetci", "ozerkci", "isci"], "kinds": ["public", "localism", "savings", "inspection", "mobilize"]},
		"cyber": {"title": "Siber güvenlik", "groups": ["genc", "isveren", "milliyetci", "ilerici"], "kinds": ["public", "support", "incentive", "free", "mobilize", "inspection"]},
		"peace": {"title": "Barış gücü", "groups": ["ilerici", "milliyetci", "ozerkci", "dindar"], "kinds": ["support", "solidarity", "localism", "savings", "mobilize", "inspection"]},
	},
	"ministry_agriculture": {
		"farmers": {"title": "Çiftçi", "groups": ["dindar", "isci", "ozerkci", "milliyetci"], "kinds": ["support", "solidarity", "localism", "incentive", "protect", "mobilize", "savings"]},
		"coops": {"title": "Köy kooperatifi", "groups": ["ozerkci", "isci", "dindar", "genc"], "kinds": ["support", "public", "solidarity", "localism", "protect", "inspection"]},
		"irrigation": {"title": "Sulama", "groups": ["dindar", "ozerkci", "isveren", "isci"], "kinds": ["support", "public", "incentive", "localism", "mobilize", "savings"]},
		"organic": {"title": "Organik tarım", "groups": ["ilerici", "genc", "dindar", "ozerkci"], "kinds": ["support", "solidarity", "incentive", "free", "inspection", "protect"]},
		"forests": {"title": "Orman", "groups": ["ilerici", "ozerkci", "milliyetci", "genc"], "kinds": ["public", "solidarity", "localism", "free", "mobilize", "inspection"]},
		"food_price": {"title": "Gıda fiyatı", "groups": ["emekli", "isci", "isveren", "dindar"], "kinds": ["support", "solidarity", "free", "savings", "inspection", "protect"]},
	},
	"ministry_labor": {
		"wages": {"title": "Asgari ücret", "groups": ["isci", "genc", "emekli"], "kinds": ["support", "solidarity", "savings", "inspection"]},
		"youth_jobs": {"title": "Genç istihdamı", "groups": ["genc", "isveren", "milliyetci"], "kinds": ["support", "public", "solidarity", "incentive", "free", "mobilize"], "jobs": true},
		"pensions": {"title": "Emeklilik", "groups": ["emekli", "isci", "dindar"], "kinds": ["support", "solidarity", "savings", "protect"]},
		"safety": {"title": "İş güvenliği", "groups": ["isci", "emekli", "isveren", "ilerici"], "kinds": ["support", "public", "solidarity", "incentive", "inspection", "mobilize"]},
		"flexible": {"title": "Esnek çalışma", "groups": ["isveren", "genc", "ilerici", "dindar"], "kinds": ["solidarity", "incentive", "free", "inspection", "protect"], "jobs": true},
		"unions": {"title": "Sendika", "groups": ["isci", "ilerici", "ozerkci", "milliyetci"], "kinds": ["support", "solidarity", "localism", "free", "inspection", "savings"]},
	},
}

static func ministries() -> Array:
	return AREAS.keys()

# --- Kimlik ve metin ----------------------------------------------------------------------
static func key_of(ministry: String, area: String, kind: String) -> String:
	return "%s:%s:%s" % [ministry, area, kind]

## Anlamsal kimlik -> {"ministry", "area", "kind"} (geçersizse {}).
static func parts(key: String) -> Dictionary:
	var bits := key.split(":")
	if bits.size() != 3 or not (AREAS.get(bits[0], {}) as Dictionary).has(bits[1]) or not CabinetBalance.KINDS.has(bits[2]):
		return {}
	return {"ministry": bits[0], "area": bits[1], "kind": bits[2]}

static func ministry_of(action: Dictionary) -> String:
	return String(parts(String(action.get("kind", ""))).get("ministry", ""))

static func title(action: Dictionary) -> String:
	var p := parts(String(action.get("kind", "")))
	if p.is_empty():
		return "?"
	return "%s %s" % [L.t(String(AREAS[p["ministry"]][p["area"]]["title"])), L.t(String(KIND_TEXT[p["kind"]][0]))]

static func text(action: Dictionary) -> String:
	var p := parts(String(action.get("kind", "")))
	return "" if p.is_empty() else L.t(String(KIND_TEXT[p["kind"]][1]))

static func size_title(action: Dictionary) -> String:
	return L.t(String(CabinetBalance.SIZES[clampi(int(action.get("size", 1)), 0, 2)]["title"]))

static func lean(action: Dictionary) -> String:
	return Ideology.dominant(Ideology.clamp_point(action.get("ideology", Vector2.ZERO)), 0.02)

## Gösterge etkisi: tur başına yüzde puan.
static func param_amount(action: Dictionary, param: String) -> float:
	var sum := 0.0
	for effect in action.get("effects", []):
		if effect["param"] == param:
			sum += float(effect["amount"])
	return sum

## grup -> tur başına memnuniyet.
static func satisfaction(action: Dictionary) -> Dictionary:
	var out := {}
	for effect in action.get("effects", []):
		if effect["param"] == CountryState.SATISFACTION:
			out[effect["group"]] = float(effect["amount"])
	return out

## Hükümet partilerine tur başına toplam destek (bütün gruplar).
static func support_total(action: Dictionary) -> float:
	var sum := 0.0
	for value in (action.get("support", {}) as Dictionary).values():
		sum += float(value)
	return sum

# --- Üretim -----------------------------------------------------------------------------------
## Grubun çıkarı bu yönelimde karşılık bulur mu?
static func _fits(group: String, pole: String) -> bool:
	return (PoliticalMoves.GROUP_INTERESTS[group] as Dictionary).has(pole)

## Konu ve türe uyan hedef gruplar.
static func targets(ministry: String, area: String, kind: String) -> Array:
	var info: Dictionary = CabinetBalance.KINDS[kind]
	var cut := int(info["main"]) < 0
	return (AREAS[ministry][area]["groups"] as Array).filter(func(g): return _fits(g, info["lean"]) != cut)

## grup -> basamak; kurallara uymayan birleşim {}.
static func levels(kind: String, main: String, second: String = "") -> Dictionary:
	var info: Dictionary = CabinetBalance.KINDS[kind]
	var out := {main: int(info["main"])}
	if second != "" and second != main and second != VoterGroups.opposite(main) and int(info["second"]) != 0:
		out[second] = int(info["second"])
	for group in info["bonus"]:
		out[group] = int(out.get(group, 0)) + int(info["bonus"][group])
	if int(info["loss"]) < 0:
		var hurt := String(info["hurt"])
		if hurt == "" or out.has(hurt):
			hurt = VoterGroups.opposite(main)
		if out.has(hurt):
			return {}
		out[hurt] = int(info["loss"])
	return out if _valid_levels(out) else {}

static func _valid_levels(out: Dictionary) -> bool:
	var up := 0
	var down := 0
	for group in out:
		var value := int(out[group])
		up += maxi(0, value)
		down += maxi(0, -value)
		if value > 0 and int(out.get(VoterGroups.opposite(group), 0)) > 0:
			return false
	return up > 0 and down > 0 and up - down >= CabinetBalance.NET_MIN and up - down <= CabinetBalance.NET_MAX

## Bakanlığın bütün geçerli birleşimleri: [{"area", "kind", "mains"}].
static func combos(ministry: String) -> Array:
	var out: Array = []
	for area in AREAS.get(ministry, {}):
		for kind in AREAS[ministry][area]["kinds"]:
			var mains := targets(ministry, area, kind).filter(func(g): return not levels(kind, g).is_empty())
			if not mains.is_empty():
				out.append({"area": area, "kind": kind, "mains": mains})
	return out

## Parçalardan icraat: aynı girdiler her zaman aynı icraatı verir.
static func build(ministry: String, area: String, kind: String, main: String, second: String, size: int) -> Dictionary:
	var info: Dictionary = CabinetBalance.KINDS[kind]
	var step := levels(kind, main, second)
	if step.is_empty():
		step = levels(kind, main)
	if step.is_empty():
		return {}
	var scale: Dictionary = CabinetBalance.SIZES[size]
	var power := float(scale["effect"])
	var effects: Array = []
	var support := {}
	for group in step:
		effects.append({"param": CountryState.SATISFACTION, "group": group, "amount": snappedf(float(step[group]) * CabinetBalance.SATISFACTION_STEP * power, 0.01)})
		support[group] = snappedf(float(step[group]) * CabinetBalance.SUPPORT_STEP * power, 0.01)
	var jobs := -1 if bool(AREAS[ministry][area].get("jobs", false)) else 0
	for row in [[CountryState.INFLATION, int(info["inflation"]), CabinetBalance.INFLATION_STEP],
			[CountryState.UNEMPLOYMENT, int(info["unemployment"]) + jobs, CabinetBalance.UNEMPLOYMENT_STEP]]:
		if row[1] != 0:
			effects.append({"param": row[0], "group": "", "amount": snappedf(float(row[1]) * float(row[2]) * power, 0.01)})
	var pull := PoliticalMoves.effects_direction(step).normalized()
	var way: Vector2 = Ideology.POLES[info["lean"]] * CabinetBalance.KIND_LEAN + pull * (1.0 - CabinetBalance.KIND_LEAN)
	return {"kind": key_of(ministry, area, kind), "size": size,
		"cost": maxf(CabinetBalance.COST_ROUND, snappedf(float(info["cost"]) * float(scale["cost"]), CabinetBalance.COST_ROUND)),
		"ideology": way.normalized() * power, "effects": effects, "support": support}

## Bakanlığın toplantıdaki seçenekleri. used: bu dönem kabul edilmiş kimlikler.
## Üçlü: üç ayrı yönelim, üç ayrı konu, üç ayrı büyüklük. Havuz daralırsa önce
## konu, sonra yönelim koşulu gevşer; hepsi hazineyi aşıyorsa en ucuzu küçültülür.
static func options_for(ministry: String, used: Array, treasury: float, rng: RandomNumberGenerator) -> Array:
	var pool := combos(ministry).filter(func(c): return not used.has(key_of(ministry, c["area"], c["kind"])))
	var leans := _shuffled(Ideology.IDS, rng)
	var sizes := _shuffled([0, 1, 2], rng)
	var out: Array = []
	var areas: Array = []
	for slot in CabinetBalance.OPTIONS:
		var pick := {}
		for rule in 4:
			var fit := pool.filter(func(c):
				return (rule >= 2 or CabinetBalance.KINDS[c["kind"]]["lean"] == leans[slot]) and (rule % 2 == 1 or not areas.has(c["area"])))
			if not fit.is_empty():
				pick = _weighted(fit, rng)
				break
		if pick.is_empty():
			break
		pool.erase(pick)
		areas.append(pick["area"])
		var mains: Array = pick["mains"]
		var main := String(mains[rng.randi_range(0, mains.size() - 1)])
		var others := targets(ministry, pick["area"], pick["kind"]).filter(func(g): return not levels(pick["kind"], main, g).is_empty() and g != main)
		var second := String(others[rng.randi_range(0, others.size() - 1)]) if not others.is_empty() else ""
		out.append([pick, main, second, int(sizes[slot])])
	var actions := out.map(func(o): return build(ministry, o[0]["area"], o[0]["kind"], o[1], o[2], o[3]))
	if not actions.is_empty() and actions.all(func(a): return float(a["cost"]) > treasury):
		var cheap := 0
		for i in actions.size():
			if float(CabinetBalance.KINDS[out[i][0]["kind"]]["cost"]) < float(CabinetBalance.KINDS[out[cheap][0]["kind"]]["cost"]):
				cheap = i
		actions[cheap] = build(ministry, out[cheap][0]["area"], out[cheap][0]["kind"], out[cheap][1], out[cheap][2], 0)
	return actions

static func _shuffled(list: Array, rng: RandomNumberGenerator) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out

static func _weighted(list: Array, rng: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for c in list:
		total += float(CabinetBalance.KINDS[c["kind"]]["weight"])
	var roll := rng.randf() * total
	for c in list:
		roll -= float(CabinetBalance.KINDS[c["kind"]]["weight"])
		if roll <= 0.0:
			return c
	return list[-1]

# --- Siyasi pay ----------------------------------------------------------------------------------
## parti -> pay (toplam 1). counts: parti -> bakanlık sayısı.
static func shares(counts: Dictionary, owner: int) -> Dictionary:
	var out := {}
	var total := 0.0
	for pid in counts:
		out[pid] = float(counts[pid]) * (CabinetBalance.OWNER_WEIGHT if int(pid) == owner else 1.0)
		total += float(out[pid])
	for pid in out:
		out[pid] = float(out[pid]) / total if total > 0.0 else 1.0 / float(out.size())
	return out
