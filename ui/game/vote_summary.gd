class_name VoteSummary
extends RefCounted
## OYLANAN TEKLİF: başlık, ne değişeceği ve oyuncunun durumu (metin üretir).

## {"title", "text", "yes_target", "no_target"}: hedef grup varsa hangi oy yarar.
static func current() -> Dictionary:
	var out := {"title": "", "text": "", "yes_target": "", "no_target": ""}
	match GovernmentManager.proposal_kind:
		GovernmentManager.KIND_LAW:
			var type := GovernmentManager.proposal_law
			if CardPresets.is_tax_law(type):
				out["title"] = L.t("Vergi yasası")
				out["text"] = "%s → %s" % [Economy.tax_title(CardManager.tax_level()), Economy.tax_title(CardPresets.tax_law_level(type))]
			else:
				var law := CardPresets.law_data(type)
				var group := String(law.get("group", ""))
				out["title"] = L.t(String(law.get("title", "Grup yasası")))
				out["text"] = String(law.get("group_title", ""))
				if VoterGroups.is_group(group):
					out["yes_target"] = group if TargetHelper.has(group) else ""
					var rival := VoterGroups.opposite(group)
					out["no_target"] = rival if TargetHelper.has(rival) else ""
		GovernmentManager.KIND_GOVERNMENT:
			out["title"] = L.t("Hükümet teklifi")
			out["text"] = GameParts.posts_text(CardManager.party_of(_me()), GovernmentManager.proposal_assignments)
		GovernmentManager.KIND_CENSURE:
			out["title"] = L.t("Gensoru")
			out["text"] = L.t("hükümet düşsün mü?")
		GovernmentManager.KIND_EARLY:
			out["title"] = L.t("Erken seçim")
			out["text"] = L.t("sandık bu dönemin sonunda")
		GovernmentManager.KIND_CONSTITUTION:
			out["title"] = L.t("Anayasa değişikliği")
			out["text"] = _constitution_text(GovernmentManager.proposal_assignments)
	return out

static func _me() -> int:
	return (Engine.get_main_loop() as SceneTree).root.multiplayer.get_unique_id()

static func _constitution_text(payload: Dictionary) -> String:
	var rules := ParliamentView.current_rules()
	var parts: PackedStringArray = []
	for key in ParliamentView.changed_articles(payload):
		parts.append("%s %s → %s" % [L.t(ParliamentView.ARTICLES[key]), ParliamentView.article_text(key, rules[key]), ParliamentView.article_text(key, payload[key])])
	return " · ".join(parts)

static func status(me: int) -> String:
	var eligible := GovernmentManager.eligible_voter_ids()
	var voted := eligible.filter(func(id): return GovernmentManager.has_voted(int(id))).size()
	var count := L.t("%d/%d oy verildi") % [voted, eligible.size()]
	if GovernmentManager.is_resolving():
		return L.t("Sonuç açıklanıyor")
	if GovernmentManager.has_voted(me):
		return "%s · %s" % [L.t("Oyun: %s") % GovernmentManager.vote_text(GovernmentManager.my_vote()), count]
	if GovernmentManager.is_coalition_stage():
		if eligible.has(me):
			return L.t("Ortak olarak önerildin") + " · " + count
		return L.t("Ortakların cevabı bekleniyor") + " · " + count
	if not eligible.has(me):
		return L.t("Bu oylamada oyun yok") + " · " + count
	return L.t("%s getirdi") % UiKit.party_name(GovernmentManager.proposal_peer_id) + " · " + count
