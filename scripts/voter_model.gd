class_name VoterModel
extends RefCounted
## SEÇMEN SİMÜLASYONU (0.0.406): saf hesaplar. Durum CardManager'da yaşar,
## katsayılar VoterBalance'tadır. Arayüz, botlar ve host aynı fonksiyonları
## kullanır.

# --- Parti ----------------------------------------------------------------------
## Partinin tutarlılığı (CONSISTENCY_MIN..1): son turlardaki en büyük yer
## değiştirmeden hesaplanır, ayrıca saklanmaz. path: [[adım, x, y, tur], ...].
static func consistency(path: Array, position: Vector2, round_number: int) -> float:
	var moved := 0.0
	var from := round_number - VoterBalance.CONSISTENCY_WINDOW
	for i in range(path.size() - 1, -1, -1):
		var point: Array = path[i]
		if point.size() < 4:
			break
		moved = maxf(moved, position.distance_to(Vector2(float(point[1]), float(point[2]))))
		# Pencereden hemen önceki kayıt, pencerenin başlangıç konumudur.
		if int(point[3]) < from:
			break
	return clampf(1.0 - (moved - VoterBalance.CONSISTENCY_FREE) / VoterBalance.CONSISTENCY_SPAN * (1.0 - VoterBalance.CONSISTENCY_MIN), VoterBalance.CONSISTENCY_MIN, 1.0)

## Partinin kayması: kendi yönünde uçlaştıkça yavaşlar, merkeze dönüş yavaşlamaz.
static func party_shift(position: Vector2, direction: Vector2, step: float) -> Vector2:
	if direction.is_zero_approx():
		return position
	var outward := maxf(0.0, position.dot(direction.normalized()))
	return Ideology.shift(position, direction, step / (1.0 + VoterBalance.PARTY_RESIST * outward))

# --- Çekicilik ------------------------------------------------------------------
## İDEOLOJİK YAKINLIK (0..1). Merkezdeki seçmen ideolojiye bakmaz (0,5);
## bağlılığı arttıkça gerçek yakınlık belirler.
static func affinity(party: Vector2, voter: Vector2) -> float:
	return lerpf(0.5, Ideology.closeness(party, voter), Ideology.commitment(voter))

## GRUP ÇIKARI (0..1): partinin konumu grubun talepleriyle ne kadar örtüşüyor.
static func interest(party: Vector2, group: String, core: Array = []) -> float:
	return clampf(0.5 + 0.5 * party.dot(PoliticalMoves.group_direction(group)) + (VoterBalance.CORE_INTEREST if core.has(group) else 0.0), 0.0, 1.0)

## Çekicilik (0,5 nötr). government: hükümet partisi grubun memnuniyetinden de
## sorumludur.
static func attraction(affinity_value: float, interest_value: float, satisfaction: float, government: bool) -> float:
	var value := VoterBalance.WEIGHT_IDEOLOGY * affinity_value + VoterBalance.WEIGHT_INTEREST * interest_value
	if government:
		value += (satisfaction - 50.0) / 50.0 * VoterBalance.GOVERNMENT_SATISFACTION
	return value

## Aktif hamlenin (miting, yasa...) bu seçmendeki kazanç çarpanı.
static func active_mult(affinity_value: float, consistency_value: float) -> float:
	return (1.0 + (affinity_value - 0.5) * 2.0 * VoterBalance.ACTIVE_AFFINITY) * consistency_value

# --- Pasif hareket ----------------------------------------------------------------
## Bir (il, grup) hücresinin tur sonu hareketi. cells: parti -> [1., 2., 3.
## seviye]; pull: parti -> çekicilik; trust: parti -> tutarlılık; idle: parti ->
## canlılık sızıntısı (bkz. vitality_leak, yalnız 1. seviye). Dönüş aynı
## biçimdedir; bağlı seçmen + kararsız toplamı değişmez.
static func passive_step(cells: Dictionary, undecided: float, pull: Dictionary, trust: Dictionary, satisfaction: float = 50.0, idle: Dictionary = {}) -> Dictionary:
	var out := {}
	if cells.is_empty():
		return out
	var mean := 0.0
	for pid in cells:
		mean += float(pull[pid])
	mean /= cells.size()
	var free := maxf(0.0, undecided)
	var leak := clampf((50.0 - satisfaction) / 50.0, 0.0, 1.0) * VoterBalance.PASSIVE_DISCONTENT
	var gains := {}
	var gain_total := 0.0
	for pid in cells:
		var c: Array = (cells[pid] as Array).duplicate()
		var t := float(trust[pid])
		var edge := float(pull[pid]) - mean
		var warm := maxf(0.0, float(pull[pid]) - 0.5) * 2.0 * t
		# Sadakat: yakın partide yavaşça büyür, tutarsız partide çözülür.
		var up1: float = c[0] * VoterBalance.LOYALTY_GROWTH[0] * warm
		var up2: float = c[1] * VoterBalance.LOYALTY_GROWTH[1] * warm
		var broken := (1.0 - t) * VoterBalance.LOYALTY_BREAK
		var down1: float = c[0] * broken
		var down2: float = c[1] * broken
		var down3: float = c[2] * broken * 0.5
		if edge < -VoterBalance.PASSIVE_DEADZONE:
			down1 += c[0] * minf(0.5, -edge * VoterBalance.PASSIVE_LOSS)
		down1 = minf(c[0] - up1, down1 + c[0] * (leak + float(idle.get(pid, 0.0))))
		c = [c[0] - up1 - down1 + down2, c[1] + up1 - up2 - down2 + down3, c[2] + up2 - down3]
		free += down1
		if edge > VoterBalance.PASSIVE_DEADZONE:
			gains[pid] = edge * VoterBalance.PASSIVE_GAIN * t
			gain_total += float(gains[pid])
		out[pid] = c
	if gain_total > 0.0:
		var scale := free * minf(1.0, 1.0 / gain_total)
		for pid in gains:
			(out[pid] as Array)[0] += scale * float(gains[pid])
	return out

## Düşük canlılıkta yeni seçmenin tur başına kararsızlaşan oranı.
static func vitality_leak(vitality: float) -> float:
	return clampf((LawBalance.VITALITY_SAFE - vitality) / LawBalance.VITALITY_SAFE, 0.0, 1.0) * LawBalance.VITALITY_LEAK

## Seviye dağılımından sadakat (0..1).
static func loyalty(levels: Array) -> float:
	var total := 0.0
	var sum := 0.0
	for i in levels.size():
		total += float(levels[i])
		sum += float(levels[i]) * float(VoterBalance.LOYALTY_LEVELS[i])
	return sum / total if total > 0.0 else 0.0

# --- Katılım --------------------------------------------------------------------
## Kampanyanın katılıma katkısı. activity: partinin mitinglerle ulaştığı
## seçmen puanı (miting_fatigue), org: ildeki teşkilat seviyesi.
static func campaign_turnout(activity: float, org: int) -> float:
	return VoterBalance.TURNOUT_CAMPAIGN * activity / (activity + VoterBalance.TURNOUT_CAMPAIGN_HALF) + VoterBalance.TURNOUT_ORG * org

static func condition_turnout(satisfaction: float, disaster: bool) -> float:
	return (satisfaction - 50.0) / 50.0 * VoterBalance.TURNOUT_SATISFACTION + (VoterBalance.TURNOUT_DISASTER if disaster else 0.0)

## Sadakat seviyesinin (0, 1, 2) sandığa gitme oranı.
static func attached_turnout(level: int, campaign: float, conditions: float) -> float:
	return clampf(VoterBalance.TURNOUT_ATTACHED + VoterBalance.TURNOUT_LOYALTY * float(VoterBalance.LOYALTY_LEVELS[level]) + campaign + conditions, VoterBalance.TURNOUT_MIN, VoterBalance.TURNOUT_MAX)

static func undecided_turnout(campaign: float, conditions: float) -> float:
	return clampf(VoterBalance.TURNOUT_UNDECIDED + campaign + conditions, VoterBalance.TURNOUT_MIN, VoterBalance.TURNOUT_MAX)

## Sandığa giden kararsızların partiler arasındaki ağırlığı.
static func undecided_weight(pull: float) -> float:
	return maxf(0.05, 1.0 + (pull - 0.5) * 2.0 * VoterBalance.UNDECIDED_SPLIT)

# --- Memnuniyet ve protesto ----------------------------------------------------------
## Grubun bu tur sonundaki değişimi: süren etkiler + karşılanmayan talep.
## steady: süren hükümet icraatlarının toplamı; karşılanmayan talebi tek başına kapatmaz.
static func satisfaction_change(group: String, effects: Array, crisis: bool, value: float = 50.0, steady: float = 0.0) -> float:
	var change := steady
	var answered := false
	for effect in effects:
		if String(effect["group"]) == group:
			change += float(effect["amount"])
			answered = answered or float(effect["amount"]) > 0.0
	if not answered:
		change += VoterBalance.UNMET_CRISIS if crisis else VoterBalance.UNMET_DEMAND
	return change * ((100.0 - value) if change > 0.0 else value) / 50.0

static func protest_chance(satisfaction: float) -> float:
	return clampf((VoterBalance.PROTEST_THRESHOLD - satisfaction) / VoterBalance.PROTEST_THRESHOLD, 0.0, 1.0) * VoterBalance.PROTEST_CHANCE

static func protest_approval(satisfaction: float) -> float:
	return lerpf(VoterBalance.PROTEST_APPROVAL_MIN, VoterBalance.PROTEST_APPROVAL_MAX, clampf((VoterBalance.PROTEST_THRESHOLD - satisfaction) / VoterBalance.PROTEST_THRESHOLD, 0.0, 1.0))
