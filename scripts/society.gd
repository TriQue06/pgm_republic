class_name Society
extends RefCounted
## TOPLUMUN DURUMU (0.0.406): partilerin ve seçmenlerin ideolojik konumu,
## grupların memnuniyeti, süren toplumsal etkiler ve protestolar. Yalnız veri
## ve kurallar: ağı, arayüzü ve seçmen sayılarını bilmez (CardManager verir).
## Oranlar, tutarlılık, katılım gibi hesaplanabilen değerler saklanmaz.

const GROUPS := 8

## parti -> ulusal konum.
var parties: Dictionary = {}
## (il * 8 + grup) * 2 -> x, y.
var voters := PackedFloat32Array()
## grup -> 0..100 (ülke geneli tek değer).
var satisfaction: Dictionary = {}
## Süren etkiler: [{"group", "amount" (tur başına), "rounds"}].
var effects: Array = []
## Son tur sonunda çıkan protestolar: [{"group", "province", "round"}].
var protests: Array = []
## Her değişiklikte artar (önbellek anahtarı; kaydedilmez).
var revision := 0

## Yeni oyun: bütün gruplar ideolojik olarak nötr.
func reset(provinces: int) -> void:
	parties = {}
	voters = PackedFloat32Array()
	voters.resize(provinces * GROUPS * 2)
	effects = []
	protests = []
	satisfaction = {}
	for group in VoterGroups.GROUP_IDS:
		satisfaction[group] = VoterBalance.SATISFACTION_START
	revision += 1

## Harita boyu değiştiyse ya da eski kayıtta yoksa eksikler nötr tamamlanır.
func ensure(provinces: int) -> void:
	if voters.size() != provinces * GROUPS * 2:
		voters = PackedFloat32Array()
		voters.resize(provinces * GROUPS * 2)
		revision += 1
	for group in VoterGroups.GROUP_IDS:
		if not satisfaction.has(group):
			satisfaction[group] = VoterBalance.SATISFACTION_START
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

# --- Memnuniyet -----------------------------------------------------------------------
func satisfaction_of(group: String) -> float:
	return float(satisfaction.get(group, VoterBalance.SATISFACTION_START))

## Gelecekteki yasa, ekonomi ve gündem etkileri de buradan girer.
func add_effect(group: String, amount: float, rounds: int) -> void:
	if VoterGroups.is_group(group) and is_finite(amount) and not is_zero_approx(amount) and rounds > 0:
		effects.append({"group": group, "amount": amount, "rounds": rounds})
		revision += 1

## Tur sonunda beklenen değişim.
func trend(group: String, crisis_group: String) -> float:
	return VoterModel.satisfaction_change(group, effects, group == crisis_group, satisfaction_of(group))

func advance_satisfaction(crisis_group: String) -> void:
	for group in VoterGroups.GROUP_IDS:
		satisfaction[group] = clampf(satisfaction_of(group) + trend(group, crisis_group), 0.0, 100.0)
	for effect in effects:
		effect["rounds"] = int(effect["rounds"]) - 1
	effects = effects.filter(func(e): return int(e["rounds"]) > 0)
	revision += 1

## ranked: grup -> yoğun olduğu iller (en yoğun önce).
func roll_protests(rng: RandomNumberGenerator, ranked: Dictionary, round_number: int) -> Array:
	protests = []
	for group in VoterGroups.GROUP_IDS:
		# Zar her grup için atılır: sonuç diğer grupların durumuna bağlı kalmaz.
		var roll := rng.randf()
		var pick := rng.randi()
		var provinces: Array = ranked.get(group, [])
		if provinces.is_empty() or roll >= VoterModel.protest_chance(satisfaction_of(group)):
			continue
		protests.append({"group": group, "round": round_number,
			"province": String(provinces[pick % mini(provinces.size(), VoterBalance.PROTEST_PROVINCES)])})
	return protests

# --- Ağ ve kayıt --------------------------------------------------------------------------
func rekey(old_id: int, new_id: int) -> void:
	if parties.has(old_id):
		parties[new_id] = parties[old_id]
		parties.erase(old_id)
		revision += 1

func pack() -> Dictionary:
	return {"parties": parties.duplicate(), "voters": voters, "satisfaction": satisfaction.duplicate(),
		"effects": effects.duplicate(true), "protests": protests.duplicate(true)}

func unpack(data: Dictionary) -> void:
	parties = {}
	for pid in data.get("parties", {}):
		parties[int(pid)] = Ideology.clamp_point(data["parties"][pid])
	voters = PackedFloat32Array(data.get("voters", []))
	satisfaction = {}
	for group in data.get("satisfaction", {}):
		if VoterGroups.is_group(String(group)):
			satisfaction[String(group)] = clampf(float(data["satisfaction"][group]), 0.0, 100.0)
	effects = (data.get("effects", []) as Array).duplicate(true)
	protests = (data.get("protests", []) as Array).duplicate(true)
	revision += 1
