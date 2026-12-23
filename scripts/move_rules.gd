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
			return {"group_gains": CardManager.miting_group_gains(peer_id, province_id,
				params.get("focus", []), CardManager.miting_tier_mult(_tier(params)))}
	return {}
