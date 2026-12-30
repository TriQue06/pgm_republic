class_name Society
extends RefCounted
## TOPLUMUN DURUMU (0.0.406): partilerin ve seçmenlerin ideolojik konumu
## ve protestolar (memnuniyet ülkenin durumudur: CountryState). Yalnız veri
## ve kurallar: ağı, arayüzü ve seçmen sayılarını bilmez (CardManager verir).
## Oranlar, tutarlılık, katılım gibi hesaplanabilen değerler saklanmaz.

const GROUPS := 8

## parti -> ulusal konum.
var parties: Dictionary = {}
## HÜKÜMETİN konumu (0.0.410): kuruluşta ortakların bakanlık ağırlıklı ortası,
## sonra kabul edilen icraatlarla kayar. Hükümet yokken anlamsızdır.
var government := Vector2.ZERO
## PARTİ CANLILIĞI (0.0.411): parti -> 0..100. Tutarlılık, sadakat ve ideolojiden
## bağımsızdır; faaliyetler LawBalance.VITALITY'dedir. Düşükse seçmen sızar.
var vitality: Dictionary = {}
## parti -> son değişimler, yeniden eskiye: [[tur, faaliyet, miktar]].
var vitality_log: Dictionary = {}
## (il * 8 + grup) * 2 -> x, y.
var voters := PackedFloat32Array()
## Son tur sonunda çıkan protestolar: [{"group", "province", "round"}].
var protests: Array = []
## Her değişiklikte artar (önbellek anahtarı; kaydedilmez).
var revision := 0

## Yeni oyun: bütün gruplar ideolojik olarak nötr.
func reset(provinces: int) -> void:
	parties = {}
	government = Vector2.ZERO
	vitality = {}
	vitality_log = {}
	voters = PackedFloat32Array()
	voters.resize(provinces * GROUPS * 2)
	protests = []
	revision += 1

## Harita boyu değiştiyse ya da eski kayıtta yoksa eksikler nötr tamamlanır.
func ensure(provinces: int) -> void:
	if voters.size() != provinces * GROUPS * 2:
		voters = PackedFloat32Array()
		voters.resize(provinces * GROUPS * 2)
		revision += 1

# --- Konumlar ---------------------------------------------------------------------
func party(pid: int) -> Vector2:
	return parties.get(pid, Vector2.ZERO)

func set_party(pid: int, p: Vector2) -> void:
	parties[pid] = Ideology.clamp_point(p)
	revision += 1

func shift_party(pid: int, direction: Vector2, step: float) -> void:
	if step > 0.0 and not direction.is_zero_approx():
		set_party(pid, VoterModel.party_shift(party(pid), direction, step))

func vitality_of(pid: int) -> float:
	return float(vitality.get(pid, LawBalance.VITALITY_START))

## Bir faaliyetin canlılığa etkisi (yeni faaliyet: LawBalance.VITALITY'ye satır).
func add_vitality(pid: int, activity: String, round_number: int) -> void:
	var amount := float(LawBalance.VITALITY.get(activity, 0.0))
	if not parties.has(pid) or is_zero_approx(amount):
		return
	vitality[pid] = clampf(vitality_of(pid) + amount, LawBalance.VITALITY_MIN, LawBalance.VITALITY_MAX)
	var log: Array = vitality_log.get_or_add(pid, [])
	log.push_front([round_number, activity, amount])
	if log.size() > LawBalance.VITALITY_LOG:
		log.resize(LawBalance.VITALITY_LOG)

## Ortakların konumunun ağırlıklı ortası (counts: parti -> bakanlık sayısı).
func center_of(counts: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	var total := 0.0
	for pid in counts:
		sum += party(int(pid)) * float(counts[pid])
		total += float(counts[pid])
	return Ideology.clamp_point(sum / total) if total > 0.0 else Vector2.ZERO

## Kabul edilen icraat hükümeti kendi yönüne iter (partilerle aynı direnç).
func shift_government(way: Vector2) -> void:
	government = VoterModel.party_shift(government, way, CabinetBalance.GOVERNMENT_STEP * way.length())

## Hükümet bir turda ortaklarını kendine çeker (kendisi yerinde durur).
func pull_partners(pids: Array) -> void:
	for pid in pids:
		if parties.has(pid):
			set_party(pid, Ideology.approach(party(pid), government, CabinetBalance.GOVERNMENT_PULL, VoterBalance.PARTY_RESIST))

func cell(pi: int, gi: int) -> Vector2:
	var i := (pi * GROUPS + gi) * 2
	return Vector2(voters[i], voters[i + 1]) if i >= 0 and i + 1 < voters.size() else Vector2.ZERO

## Seçmen hücresini hedefe yaklaştırır (merkezden uzaklaştıkça direnir).
func persuade(pi: int, gi: int, target: Vector2, step: float) -> void:
	var i := (pi * GROUPS + gi) * 2
	if i < 0 or i + 1 >= voters.size() or step <= 0.0:
		return
	var p := Ideology.approach(cell(pi, gi), target, step, VoterBalance.VOTER_RESIST)
	voters[i] = p.x
	voters[i + 1] = p.y
	revision += 1

# --- Protestolar ----------------------------------------------------------------------
## ranked: grup -> yoğun olduğu iller (en yoğun önce).
func roll_protests(country: CountryState, rng: RandomNumberGenerator, ranked: Dictionary, round_number: int) -> Array:
	protests = []
	for group in VoterGroups.GROUP_IDS:
		# Zar her grup için atılır: sonuç diğer grupların durumuna bağlı kalmaz.
		var roll := rng.randf()
		var pick := rng.randi()
		var provinces: Array = ranked.get(group, [])
		if provinces.is_empty() or roll >= VoterModel.protest_chance(country.satisfaction_of(group)):
			continue
		protests.append({"group": group, "round": round_number,
			"province": String(provinces[pick % mini(provinces.size(), VoterBalance.PROTEST_PROVINCES)])})
	return protests

# --- Ağ ve kayıt --------------------------------------------------------------------------
func rekey(old_id: int, new_id: int) -> void:
	for table in [parties, vitality, vitality_log]:
		if table.has(old_id):
			table[new_id] = table[old_id]
			table.erase(old_id)
	revision += 1

func pack() -> Dictionary:
	return {"parties": parties.duplicate(), "government": government, "vitality": vitality.duplicate(), "vitality_log": vitality_log.duplicate(true), "voters": voters, "protests": protests.duplicate(true)}

func unpack(data: Dictionary) -> void:
	parties = {}
	for pid in data.get("parties", {}):
		parties[int(pid)] = Ideology.clamp_point(data["parties"][pid])
	government = Ideology.clamp_point(data.get("government", Vector2.ZERO))
	vitality = {}
	for pid in data.get("vitality", {}):
		var value := float(data["vitality"][pid])
		if is_finite(value):
			vitality[int(pid)] = clampf(value, LawBalance.VITALITY_MIN, LawBalance.VITALITY_MAX)
	vitality_log = (data.get("vitality_log", {}) as Dictionary).duplicate(true)
	voters = PackedFloat32Array(data.get("voters", []))
	protests = (data.get("protests", []) as Array).duplicate(true)
	revision += 1
