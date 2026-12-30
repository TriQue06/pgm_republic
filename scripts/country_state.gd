class_name CountryState
extends RefCounted
## ÜLKENİN DURUMU (0.0.409): ekonomik göstergeler, devlet bütçesi (hazine ve
## vergi), grup memnuniyetleri, süren etkiler ve ülkenin sicili (yasalar,
## vaatler, icraatlar). Ülke parametrelerinin TEK sahibi budur; ağı, arayüzü ve
## seçmen sayılarını bilmez (CardManager.country host'ta yazar, herkese gider).
##
## YENİ PARAMETRE: INDICATORS'a satır ekleyin; kayıt, ağ, sınır ve etki
## (apply / süreli etki) kendiliğinden çalışır.
## YASA / KARAR ETKİSİ: apply({"param", "amount", "rounds", "group"}).
## rounds 0 ise hemen, değilse her tur sonunda amount kadar. Parametrelerin
## birbirini etkilediği formül YOKTUR.
## Hükümet onayı saklanmaz, memnuniyetlerden hesaplanır (approval).

const INFLATION := "inflation"
const UNEMPLOYMENT := "unemployment"
const SATISFACTION := "satisfaction"
const TREASURY := "treasury"

## Yüzde göstergeleri: başlangıç ve sınırlar.
const INDICATORS := {
	INFLATION: {"start": 5.0, "min": 0.0, "max": 100.0},
	UNEMPLOYMENT: {"start": 5.0, "min": 0.0, "max": 100.0},
}

const LAWS := "laws"
const PROMISES := "promises"
const ACTIONS := "actions"
## İcraatın durumu: etkileri sürer / kabul edildiği seçim dönemi bitti.
const ACTIVE := "active"
const ENDED := "ended"
const REPEALED := "repealed"
const REJECTED := "rejected"
const DONE := "done"
## SİCİL KAYITLARI: alanlar ve varsayılanları. "effects" apply() biçimindedir.
## Vaatler şimdilik yalnız veri yapısıdır.
## YASA (0.0.411, bkz. LawActions): "kind" anlamsal kimlik, "support" grup ->
## bütçe payı (hedef +, karşıt −), "effects" kabulde bir kez işleyen memnuniyet,
## "repeals" kaldırdığı yasanın kimliği (0: normal yasa), "votes" parti -> oy,
## "tally" kabul / ret / çekimser vekil. "status": active (yürürlükte),
## repealed (kaldırıldı, "ended" turunda), rejected, done (geri alma işledi).
## İCRAAT (0.0.410, bkz. CabinetActions): "kind" anlamsal kimlik ("bakanlık:konu:tür"),
## "term" seçim dönemi, "effects" tur başına ülke etkileri, "support" grup ->
## koalisyonun tur başına toplam desteği, "shares" kabul anındaki siyasi paylar.
const RECORDS := {
	LAWS: {"id": 0, "kind": "", "party": -1, "round": 0, "size": 1, "ideology": Vector2.ZERO, "support": {}, "effects": [],
		"repeals": 0, "votes": {}, "tally": [0, 0, 0], "status": ACTIVE, "ended": 0},
	PROMISES: {"id": 0, "kind": "", "party": -1, "round": 0, "due": 0, "status": "open", "effects": []},
	ACTIONS: {"id": 0, "kind": "", "party": -1, "round": 0, "term": 0, "size": 1, "cost": 0.0, "ideology": Vector2.ZERO,
		"effects": [], "support": {}, "shares": {}, "status": ACTIVE},
}

## gösterge -> yüzde.
var indicators: Dictionary = {}
## Devlet bütçesi: vergi kademesi, hazine, gelir, kota (alanlar: Economy.start_state).
var economy: Dictionary = {}
## grup -> 0..100 (ülke geneli tek değer).
var satisfaction: Dictionary = {}
## Süren etkiler: [{"param", "group", "amount" (tur başına), "rounds"}].
var effects: Array = []
## LAWS / PROMISES / ACTIONS -> kayıt listesi.
var records: Dictionary = {}
var next_record_id := 1
## Memnuniyet her değiştiğinde artar (önbellek anahtarı; kaydedilmez).
var revision := 0

func _init() -> void:
	reset()

func reset() -> void:
	indicators = {}
	for id in INDICATORS:
		indicators[id] = float(INDICATORS[id]["start"])
	economy = Economy.start_state()
	satisfaction = {}
	for group in VoterGroups.GROUP_IDS:
		satisfaction[group] = VoterBalance.SATISFACTION_START
	effects = []
	records = {}
	for list in RECORDS:
		records[list] = []
	next_record_id = 1
	revision += 1

# --- Parametreler -----------------------------------------------------------------
func indicator(id: String) -> float:
	return float(indicators.get(id, 0.0))

func satisfaction_of(group: String) -> float:
	return float(satisfaction.get(group, VoterBalance.SATISFACTION_START))

func treasury() -> float:
	return float(economy.get("treasury", 0.0))

func tax_level() -> int:
	return int(economy.get("tax", Economy.START_TAX))

## Hükümet onayı: memnuniyetlerin nüfus ağırlıklı ortalaması (weights: grup -> seçmen).
func approval(weights: Dictionary) -> float:
	var sum := 0.0
	var total := 0.0
	for group in VoterGroups.GROUP_IDS:
		var weight := maxf(0.0, float(weights.get(group, 0.0)))
		sum += satisfaction_of(group) * weight
		total += weight
	if total > 0.0:
		return clampf(sum / total, 0.0, 100.0)
	for group in VoterGroups.GROUP_IDS:
		sum += satisfaction_of(group)
	return clampf(sum / float(VoterGroups.GROUP_IDS.size()), 0.0, 100.0)

# --- Etkiler ----------------------------------------------------------------------
static func is_valid_effect(effect: Dictionary) -> bool:
	var param := String(effect.get("param", ""))
	if param == SATISFACTION:
		if not VoterGroups.is_group(String(effect.get("group", ""))):
			return false
	elif param != TREASURY and not INDICATORS.has(param):
		return false
	return is_finite(float(effect.get("amount", 0.0))) and int(effect.get("rounds", 0)) >= 0

## Ülke parametresini değiştirmenin tek yolu. Dönüş: etki geçerli miydi.
func apply(effect: Dictionary) -> bool:
	if not is_valid_effect(effect):
		return false
	var amount := float(effect.get("amount", 0.0))
	if is_zero_approx(amount):
		return true
	var rounds := int(effect.get("rounds", 0))
	if rounds > 0:
		effects.append({"param": String(effect["param"]), "group": String(effect.get("group", "")), "amount": amount, "rounds": rounds})
		revision += 1
	else:
		_change(String(effect["param"]), String(effect.get("group", "")), amount)
	return true

func _change(param: String, group: String, amount: float) -> void:
	match param:
		SATISFACTION:
			satisfaction[group] = clampf(satisfaction_of(group) + amount, 0.0, 100.0)
			revision += 1
		TREASURY:
			economy["treasury"] = maxf(0.0, treasury() + amount)
		_:
			var info: Dictionary = INDICATORS[param]
			indicators[param] = clampf(indicator(param) + amount, float(info["min"]), float(info["max"]))

## Grubun tur sonunda beklenen değişimi.
func satisfaction_trend(group: String, crisis_group: String) -> float:
	var own := effects.filter(func(e): return e["param"] == SATISFACTION)
	return VoterModel.satisfaction_change(group, own, group == crisis_group, satisfaction_of(group), action_rate(SATISFACTION, group))

## TUR SONU (turda bir kez): etkin icraatlar ve süren etkiler işler.
func advance(crisis_group: String) -> void:
	for group in VoterGroups.GROUP_IDS:
		_change(SATISFACTION, group, satisfaction_trend(group, crisis_group))
	for id in INDICATORS:
		_change(id, "", action_rate(id))
	for effect in effects:
		if effect["param"] != SATISFACTION:
			_change(effect["param"], "", float(effect["amount"]))
		effect["rounds"] = int(effect["rounds"]) - 1
	effects = effects.filter(func(e): return int(e["rounds"]) > 0)
	revision += 1

# --- Hükümet icraatları -------------------------------------------------------------------
func active_actions() -> Array:
	return record_list(ACTIONS).filter(func(a): return a["status"] == ACTIVE)

## Etkin icraatların anlamsal kimlikleri (dönem içinde yeniden kabul edilemez).
func used_actions() -> Array:
	return active_actions().map(func(a): return a["kind"])

## Etkin icraatların bir parametreye tur başına toplam etkisi.
func action_rate(param: String, group: String = "") -> float:
	var sum := 0.0
	for action in record_list(ACTIONS):
		if action["status"] == ACTIVE:
			for effect in action["effects"]:
				if effect["param"] == param and String(effect.get("group", "")) == group:
					sum += float(effect["amount"])
	return sum

# --- Yasalar ------------------------------------------------------------------------------
## Yürürlükteki yasalar: seçim ve hükümet değişikliği kaldırmaz.
func active_laws() -> Array:
	return record_list(LAWS).filter(func(law): return law["status"] == ACTIVE)

func law_by_id(id: int) -> Dictionary:
	for law in record_list(LAWS):
		if int(law["id"]) == id:
			return law
	return {}

## Sonuçlanan yasayı sicile yazar; kabul edilen geri alma, orijinali kaldırır.
func enact(law: Dictionary, party: int, round_number: int, votes: Dictionary, tally: Array, passed: bool) -> Dictionary:
	var data := law.duplicate(true)
	var repeals := int(law.get("repeals", 0))
	data.merge({"party": party, "round": round_number, "votes": votes.duplicate(), "tally": tally.duplicate(),
		"status": (DONE if repeals > 0 else ACTIVE) if passed else REJECTED}, true)
	if passed and repeals > 0:
		var old := law_by_id(repeals)
		if not old.is_empty():
			old["status"] = REPEALED
			old["ended"] = round_number
	return add_record(LAWS, data)

func satisfaction_step(group: String, amount: float) -> float:
	return amount * ((100.0 - satisfaction_of(group)) if amount > 0.0 else satisfaction_of(group)) / 50.0

## Seçim yapıldı: icraatların tur etkisi biter, yaptıkları değişim kalır.
func end_term() -> void:
	for action in active_actions():
		action["status"] = ENDED
	revision += 1

# --- Sicil: yasalar, vaatler, icraatlar -----------------------------------------------
func record_list(list: String) -> Array:
	return records.get(list, [])

## Listeye kayıt ekler (id'yi kendisi verir). Dönüş: kayıt, geçersizse {}.
func add_record(list: String, data: Dictionary) -> Dictionary:
	if not RECORDS.has(list):
		return {}
	var record := _normal_record(list, data)
	record["id"] = next_record_id
	next_record_id += 1
	records[list].append(record)
	revision += 1
	return record

func remove_record(list: String, id: int) -> void:
	if RECORDS.has(list):
		records[list] = record_list(list).filter(func(r): return int(r["id"]) != id)

static func _normal_record(list: String, data: Dictionary) -> Dictionary:
	var out: Dictionary = (RECORDS[list] as Dictionary).duplicate(true)
	for key in out:
		if data.has(key) and typeof(data[key]) == typeof(out[key]):
			out[key] = data[key].duplicate(true) if data[key] is Array or data[key] is Dictionary else data[key]
	out["effects"] = _valid_effects(out["effects"])
	return out

static func _valid_effects(list: Array) -> Array:
	return list.filter(func(e): return e is Dictionary and is_valid_effect(e))

# --- Ağ ve kayıt ----------------------------------------------------------------------
func rekey(old_id: int, new_id: int) -> void:
	for list in records:
		for record in records[list]:
			if int(record["party"]) == old_id:
				record["party"] = new_id
			for table in [record.get("shares", {}), record.get("votes", {})]:
				if table.has(old_id):
					table[new_id] = table[old_id]
					table.erase(old_id)

func pack() -> Dictionary:
	return {"indicators": indicators.duplicate(), "economy": economy.duplicate(true), "satisfaction": satisfaction.duplicate(),
		"effects": effects.duplicate(true), "records": records.duplicate(true), "next_record_id": next_record_id}

## Eksik ya da geçersiz alanlar başlangıç değeriyle tamamlanır.
func unpack(data: Dictionary) -> void:
	reset()
	var saved: Dictionary = data.get("indicators", {})
	for id in INDICATORS:
		if saved.has(id) and is_finite(float(saved[id])):
			indicators[id] = clampf(float(saved[id]), float(INDICATORS[id]["min"]), float(INDICATORS[id]["max"]))
	economy = Economy.normalized((data.get("economy", {}) as Dictionary).duplicate(true))
	saved = data.get("satisfaction", {})
	for group in VoterGroups.GROUP_IDS:
		if saved.has(group) and is_finite(float(saved[group])):
			satisfaction[group] = clampf(float(saved[group]), 0.0, 100.0)
	effects = _valid_effects(data.get("effects", [])).duplicate(true)
	saved = data.get("records", {})
	for list in RECORDS:
		for record in saved.get(list, []):
			records[list].append(_normal_record(list, record))
	next_record_id = maxi(1, int(data.get("next_record_id", 1)))

## 0.0.409 öncesi durum: bütçe "economy"de (üç kademeli vergi), memnuniyet ve
## etkileri "society"deydi. Kademeler Çok Düşük'ün altına bir kaydı.
static func from_legacy(state: Dictionary) -> Dictionary:
	var old: Dictionary = (state.get("economy", {}) as Dictionary).duplicate(true)
	for key in ["tax", "tax_from"]:
		if old.has(key):
			old[key] = int(old[key]) + 1
	var old_society: Dictionary = state.get("society", {})
	var old_effects: Array = []
	for effect in old_society.get("effects", []):
		var entry: Dictionary = (effect as Dictionary).duplicate()
		entry["param"] = SATISFACTION
		old_effects.append(entry)
	return {"economy": old, "satisfaction": old_society.get("satisfaction", {}), "effects": old_effects}
