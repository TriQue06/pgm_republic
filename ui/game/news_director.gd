class_name NewsDirector
extends Node
## MANŞETLER: büyük olayları (EventFx) sıraya koyar. Ne zaman manşet olacağı
## burada, sayfanın görünümü EventFx'tedir.

var fx: EventFx

func _ready() -> void:
	fx = EventFx.new()
	get_parent().add_child.call_deferred(fx)
	CardManager.event_presented.connect(_on_event)
	GovernmentManager.proposal_resolved.connect(_on_proposal)
	GovernmentManager.coalition_changed.connect(_on_coalition)
	tree_exiting.connect(fx.skip_all)

func is_playing() -> bool:
	return is_instance_valid(fx) and fx.is_playing()

func _on_event(event: Dictionary, version: int) -> void:
	if String(event.get("type", "")) != "played":
		return
	var key := "cm|%s|played" % str(event.get("news_id", version))
	var message := String(event.get("message", ""))
	var card := String(event.get("card", ""))
	var target := int(event.get("target", -1))
	match card:
		CardPresets.REPUTATION_CARD_TYPE:
			fx.present(key, {"headline": L.t("SİYASETİ SARSAN KASET!"), "subtitle": message, "art": CardPresets.get_card_texture(card),
				"party": target, "accent": UiTheme.BAD, "style": "scandal", "status": L.t("İTİBAR SUİKASTI")})
		CardPresets.REBELLION_CARD_TYPE:
			fx.present(key, {"headline": L.t("PARTİDE ÇATLAK BÜYÜYOR!"), "subtitle": message, "art": CardPresets.get_card_texture(card),
				"party": target, "accent": UiKit.party_color(target), "style": "conflict", "status": L.t("İÇ KARIŞIKLIK")})
		CardPresets.STEAL_STRONG_CARD_TYPE:
			if bool(event.get("seats_changed", false)):
				fx.present(key, {"headline": L.t("MECLİSTE DENGELER DEĞİŞTİ!"), "subtitle": message, "art": CardPresets.get_card_texture(card),
					"party": int(event.get("peer_id", -1)), "accent": UiTheme.WARN, "status": L.t("VEKİL TRANSFERİ")})

func _on_proposal(accepted: bool, kind: String, proposer: int) -> void:
	var reason := GovernmentManager.last_resolution_reason
	var key := "gm|%s|%d|%d|%d|%d" % [kind, proposer, int(accepted), CardManager.round_number, reason.hash()]
	var data := {"subtitle": reason, "party": proposer}
	match kind:
		GovernmentManager.KIND_CENSURE:
			if accepted:
				data.merge({"headline": L.t("HÜKÜMET GENSORUYLA DÜŞTÜ!"), "accent": UiTheme.BAD, "stamp": L.t("DÜŞTÜ"),
					"sound": "vote_no", "status": L.t("GENSORU KABUL")})
			else:
				data.merge({"headline": L.t("HÜKÜMET GENSORUYU ATLATTI"), "party": GovernmentManager.main_gov_peer_id, "accent": UiTheme.OK,
					"stamp": L.t("AYAKTA"), "sound": "vote_yes", "status": L.t("GENSORU REDDEDİLDİ")}, true)
		GovernmentManager.KIND_EARLY:
			if accepted:
				data.merge({"headline": L.t("ÜLKE YENİDEN SANDIĞA GİDİYOR!"), "art": CardPresets.get_card_texture(CardPresets.EARLY_ELECTION_CARD_TYPE),
					"accent": UiTheme.WARN, "stamp": L.t("ERKEN SEÇİM")})
		GovernmentManager.KIND_GOVERNMENT:
			if accepted:
				data.merge({"headline": L.t("YENİ HÜKÜMET GÜVENOYU ALDI!"), "accent": UiTheme.OK, "stamp": L.t("GÜVENOYU"), "sound": "law_passed"})
		GovernmentManager.KIND_CONSTITUTION:
			if accepted:
				data.merge({"headline": L.t("ANAYASA DEĞİŞTİ!"), "accent": UiTheme.ACCENT, "stamp": L.t("KABUL"), "sound": "law_passed"})
	if data.has("headline"):
		fx.present(key, data)

## Aynı sinyal "ortaklar anlaştı" için de gelir; yalnız çekilme manşet olur.
func _on_coalition(text: String) -> void:
	if is_withdrawal_text(text):
		fx.present("co|%d|%d" % [CardManager.round_number, text.hash()], {"headline": L.t("KOALİSYONDA YOLUN SONU!"), "subtitle": text,
			"party": GovernmentManager.main_gov_peer_id, "accent": UiTheme.BAD, "style": "conflict", "status": L.t("KOALİSYON")})

## Çekilme metni host'un dilinde gelir: bütün dillerdeki kalıpla karşılaştırılır.
static func is_withdrawal_text(text: String) -> bool:
	var template := "%s koalisyondan çekildi: %s.%s%s%s"
	var fragments: Array = [template.split("%s")[1]]
	for locale in L.LOCALES:
		var translation := TranslationServer.get_translation_object(locale)
		if translation != null:
			var parts := String(translation.get_message(template)).split("%s")
			if parts.size() > 1:
				fragments.append(parts[1])
	return fragments.any(func(fragment): return String(fragment).strip_edges() != "" and text.contains(String(fragment)))
