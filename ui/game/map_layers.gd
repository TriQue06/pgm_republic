class_name MapLayers
extends RefCounted
## HARİTA KATMANLARI: her katmanın adı, simgesi, il renkleri ve renk anahtarı.

const IDS := ["parti", "guc", "teskilat", "ideoloji", "emek", "kusak", "inanc", "yonetim"]
const INFO := {
	"parti": ["flag", "Parti"], "guc": ["bolt", "Güç"], "teskilat": ["org", "Teşkilat"], "ideoloji": ["tri", "İdeoloji"],
	"emek": ["tool", "EMEK"], "kusak": ["cap", "KUŞAK"], "inanc": ["pray", "İNANÇ"], "yonetim": ["bank", "YÖNETİM"],
}
const STRENGTH := [Color("7E3438"), Color("A9574A"), Color("B79A56"), Color("5F9A6C"), Color("2F7D58")]
const STRENGTH_FULL := 40.0
const EVEN := Color("8A94A3")
const SPECTRUM_FULL := 25.0

static func title(id: String) -> String:
	return L.t(INFO[id][1])

static func colors(layer: String, me: int) -> Dictionary:
	var out := {}
	match layer:
		"parti":
			return _winners()
		"teskilat":
			for id in GameMap.province_ids():
				out[id] = _org_color(CardManager.organization_level(id, me), me)
		"guc":
			# Teşkilatlı illerde kesin tahmin (şimdi seçim olsa).
			var projection: Dictionary = CardManager.projection_all(me)
			var ramp := _ramp()
			var pid := CardManager.party_of(me)
			for id in GameMap.province_ids():
				out[id] = ramp.sample(clampf(float((projection[id] as Dictionary).get(pid, {}).get("percent", 0.0)) / STRENGTH_FULL, 0.0, 1.0)) \
					if projection.has(id) else UiTheme.MAP_BLANK
		"ideoloji":
			for id in GameMap.province_ids():
				out[id] = _ideology_color(CardManager.province_ideology(id))
		_:
			var pair: Array = VoterGroups.PAIRS[layer]
			for id in GameMap.province_ids():
				# Seçmen dağılımı yalnız teşkilatlı illerde görünür.
				out[id] = spectrum(float(VoterGroups.percent(CardManager.province_profile(id), String(pair[0]))), pair) \
					if CardManager.sees_province_groups(me, id) else UiTheme.MAP_BLANK
	return out

static func _winners() -> Dictionary:
	var out := {}
	for id in CardManager.last_province_results:
		var winner := winner_of(String(id))
		if winner != -1:
			out[id] = party_fill(winner)
	return out

## Haritada parti rengi zemine karışır: geniş alanlar bağırmaz, vekil
## noktaları (tam renk) üstünde seçilir.
static func party_fill(peer_id: int) -> Color:
	return UiKit.party_color(peer_id).lerp(UiTheme.LAND, 0.42)

## En çok vekil, eşitlikte en çok oy (-1: seçim yok).
static func winner_of(id: String) -> int:
	var entry: Dictionary = CardManager.last_province_results.get(id, {})
	var best := -1
	for pid in entry:
		if best == -1 or int(entry[pid]["seats"]) > int(entry[best]["seats"]) \
				or (int(entry[pid]["seats"]) == int(entry[best]["seats"]) and float(entry[pid]["percent"]) > float(entry[best]["percent"])):
			best = int(pid)
	return best

static func _org_color(level: int, me: int) -> Color:
	return UiTheme.MAP_BLANK.lerp(UiKit.party_color(me), float(level) / GameRules.ORG_EPIC_LEVEL)

static func _ideology_color(at: Vector2) -> Color:
	var leans := Ideology.leans(at)
	var total := 0.0
	var mix := Color(0, 0, 0)
	for id in leans:
		# Kareyle ağırlık: baskın yönelimin rengi okunur kalır.
		var weight := float(leans[id]) * float(leans[id])
		total += weight
		mix += Ideology.color(id) * weight
	if total <= 0.000001:
		return EVEN
	return EVEN.lerp(Color(mix / total, 1.0), sqrt(Ideology.commitment(at)))

## Çiftin ilk grubunun payı: %50 denge; fark büyüdükçe grubun rengi koyulaşır.
static func spectrum(first_percent: float, pair: Array) -> Color:
	var diff := first_percent - 50.0
	return EVEN.lerp(Color(VoterGroups.color(String(pair[0] if diff > 0.0 else pair[1])), 1.0), clampf(absf(diff) / SPECTRUM_FULL, 0.0, 1.0))

static func _ramp() -> Gradient:
	var out := Gradient.new()
	out.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	out.colors = PackedColorArray(STRENGTH)
	return out

## Renk anahtarı: [[metin, renk], ...]
static func legend(layer: String, me: int) -> Array:
	match layer:
		"parti":
			if CardManager.last_province_results.is_empty():
				return [[L.t("henüz seçim yok"), UiTheme.LAND]]
			var out := []
			for pid in CardManager.party_ids():
				if CardManager.last_vote_shares.has(pid):
					out.append([UiKit.party_name(int(pid)), UiKit.party_color(int(pid))])
			return out
		"guc":
			return [[L.t("oy oranım") + " " + L.pct(0.0, 0), STRENGTH[0]], [L.pct(20.0, 0), STRENGTH[2]], [L.pct(40.0, 0) + "+", STRENGTH[4]],
				[L.t("bilinmiyor"), UiTheme.MAP_BLANK]]
		"teskilat":
			var out := []
			for level in GameRules.ORG_EPIC_LEVEL + 1:
				out.append([str(level), _org_color(level, me)])
			return out
		"ideoloji":
			return Ideology.IDS.map(func(id): return [Ideology.title(id), Ideology.color(id)])
	var pair: Array = VoterGroups.PAIRS[layer]
	return [[VoterGroups.title(String(pair[0])), VoterGroups.color(String(pair[0]))], [L.t("dengeli"), EVEN],
		[VoterGroups.title(String(pair[1])), VoterGroups.color(String(pair[1]))], [L.t("bilinmiyor"), UiTheme.MAP_BLANK]]
