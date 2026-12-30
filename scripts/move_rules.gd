class_name MoveRules
extends RefCounted
## HAMLE DENETİMİ VE ÖN İZLEME: bir hamlenin neden yapılamadığını ve yapılırsa
## ne değiştireceğini durumu DEĞİŞTİRMEDEN söyler. Kuralın kendisi CardManager'ın
## can_* denetimlerindedir; burası onları okur, arayüz de yalnız burayı sorar.
##
## Hamle: TurnPhases.ORGANIZATION {"province"} ya da
##        TurnPhases.MITING {"province", "tier", "focus"}.
## YENİ HAMLE EKLEMEK: _allowed, cost, _reason ve _changes'e birer dal.

## {"ok", "reason", "cost", "funds_after", "changes"}
static func preview(kind: String, peer_id: int, params: Dictionary) -> Dictionary:
	var reason := block_reason(kind, peer_id, params)
	var price := cost(kind, peer_id, params)
	return {"ok": reason == "", "reason": reason, "cost": price,
		"funds_after": CardManager.funds_of(peer_id) - price,
		"changes": _changes(kind, peer_id, params)}

## "" = yapılabilir.
static func block_reason(kind: String, peer_id: int, params: Dictionary) -> String:
	if _allowed(kind, peer_id, params):
		return ""
	if not CardManager.can_choose_main_action(peer_id):
		return L.t("Sıra sende değil.")
	var lock := TurnPhases.lock_reason(kind, CardManager.round_number)
	return lock if lock != "" else _reason(kind, peer_id, params)

static func cost(kind: String, peer_id: int, params: Dictionary) -> float:
	match kind:
		TurnPhases.ORGANIZATION:
			return CardManager.org_cost_for(peer_id, _province(params))
		TurnPhases.MITING:
			return CardManager.miting_tier_cost(_tier(params))
	return 0.0

static func _province(params: Dictionary) -> String:
	return String(params.get("province", ""))

static func _tier(params: Dictionary) -> int:
	return int(params.get("tier", CardManager.DEFAULT_MITING_TIER))

static func _allowed(kind: String, peer_id: int, params: Dictionary) -> bool:
	match kind:
		TurnPhases.ORGANIZATION:
			return CardManager.can_build_organization(peer_id, _province(params))
		TurnPhases.MITING:
			return CardManager.can_miting(peer_id, _province(params), 0.0, _tier(params))
	return false

static func _reason(kind: String, peer_id: int, params: Dictionary) -> String:
	var price := cost(kind, peer_id, params)
	match kind:
		TurnPhases.ORGANIZATION:
			if CardManager.is_party_member(peer_id):
				return L.t("Teşkilatı partinin genel başkanı kurar.")
			if CardManager.organization_level(_province(params), peer_id) >= GameRules.ORG_MAX_LEVEL:
				return L.t("Bu ildeki teşkilatın zaten en üst seviyede.")
			if CardManager.funds_of(peer_id) < price:
				return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(price)
			return L.t("Şu an teşkilat kurulamaz.")
		TurnPhases.MITING:
			var reason := CardManager.funding_block_reason(peer_id, "miting", 0.0, price)
			return reason if reason != "" else L.t("Bu ilde miting için teşkilat gerekir.")
	return L.t("Şu an yapılamaz.")

static func _changes(kind: String, peer_id: int, params: Dictionary) -> Dictionary:
	var province_id := _province(params)
	if not CardManager.has_province(province_id):
		return {}
	match kind:
		TurnPhases.ORGANIZATION:
			var level := CardManager.organization_level(province_id, peer_id)
			var next := mini(level + 1, GameRules.ORG_MAX_LEVEL)
			return {"level_before": level, "level_after": next,
				"income_change": float(GameRules.ORG_INCOME[next]) - float(GameRules.ORG_INCOME[level]) if next > level else 0.0}
		TurnPhases.MITING:
			# Ham grup kazançları (azalan getiri ve kapma hariç).
			var focus: Array = params.get("focus", [])
			var mult := CardManager.miting_tier_mult(_tier(params))
			var out := ideology_change(peer_id, PoliticalMoves.focus_direction(focus), PoliticalMoves.party_step("miting") * mult)
			out["group_gains"] = CardManager.miting_group_gains(peer_id, province_id, focus, mult)
			out["groups"] = CardManager.miting_reach(peer_id, province_id, focus, mult)
			return out
	return {}

## Hamlenin partinin konumuna etkisi: en çok güçlenen yönelim, puanı (0..100)
## ve tutarlılıktaki değişim. {} = yön yok.
static func ideology_change(peer_id: int, direction: Vector2, step: float) -> Dictionary:
	if direction.is_zero_approx() or step <= 0.0:
		return {}
	var from := CardManager.ideology_of(peer_id)
	var to := VoterModel.party_shift(from, direction, step)
	var before := Ideology.leans(from)
	var after := Ideology.leans(to)
	var best := ""
	var gain := 0.0
	for id in Ideology.IDS:
		var change := (float(after[id]) - float(before[id])) * 100.0
		if best == "" or absf(change) > absf(gain):
			best = id
			gain = change
	return {"pole": best, "lean": gain, "from": from, "to": to,
		"consistency": (CardManager.consistency_after(peer_id, direction, step) - CardManager.consistency_of(peer_id)) * 100.0}

## Vergi yasası geçerse: partinin kayması ve grupların toplam memnuniyet değişimi.
static func law_changes(peer_id: int, law_type: String) -> Dictionary:
	var out := ideology_change(peer_id, PoliticalMoves.law_direction(law_type), PoliticalMoves.party_step("tax"))
	out["satisfaction"] = PoliticalMoves.law_social(law_type).map(func(item):
		var effect: Array = VoterBalance.SOCIAL[item["key"]]
		return {"group": item["group"], "amount": float(effect[0]) * int(effect[1])})
	return out

## OYUN ÖN İZLEMESİ (yasama toplantısı). choice: 1 / 0 / -1. "support",
## "ideology" ve "vitality" kesindir; "passed" yalnız yasa geçerse işler.
static func bill_preview(peer_id: int, law: Dictionary, choice: int, proposer: bool) -> Dictionary:
	var coef := LawActions.coefficient(choice, proposer)
	var step := LawActions.stance_ideology(law, coef)
	return {"support": _estimates(peer_id, LawActions.stance_support(law, coef)),
		"ideology": ideology_change(peer_id, step, step.length()),
		"vitality": float(LawBalance.VITALITY[LawActions.vitality_key(choice, proposer)]),
		"passed": {"support": _estimates(peer_id, LawActions.passed_support(law, coef)),
			"satisfaction": CardManager.bill_satisfaction(law)}}

static func _estimates(peer_id: int, support: Dictionary) -> Dictionary:
	var out := {}
	for group in support:
		out[group] = CardManager.support_estimate(peer_id, group, float(support[group]))
	return out
