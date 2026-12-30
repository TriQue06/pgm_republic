class_name LawParts
extends RefCounted
## YASANIN ORTAK GÖSTERİMİ: yasama ekranı ve yasalar sayfası aynı parçaları
## kullanır. Hesap LawActions ve MoveRules'tadır.

const CHOICE_ICONS := {1: "check", 0: "dash", -1: "x"}

static func choice_title(choice: int) -> String:
	return L.t("Kabul") if choice > 0 else (L.t("Ret") if choice < 0 else L.t("Çekimser"))

static func lean_chip(law: Dictionary) -> Control:
	var pole := LawActions.lean(law)
	return UiKit.chip(Ideology.title(pole), UiSkin.readable(Ideology.color(pole)), "tri")

## Geri alma yasasının etiketi (normal yasada null).
static func repeal_chip(law: Dictionary) -> Control:
	return UiKit.chip(L.t("Geri alma"), UiSkin.readable(UiTheme.BAD), "undo") if LawActions.is_repeal(law) else null

## Kart çerçevesi: üst çizgi ideolojinin renginde; geri almada kırmızı kontur.
static func frame(law: Dictionary, content: Control, pad: float = UiTheme.PAD) -> PanelContainer:
	var repeal := LawActions.is_repeal(law)
	var style := UiSkin.bordered(UiTheme.ROW, UiTheme.BAD if repeal else UiTheme.LINE, 2 if repeal else 1, pad)
	var box := UiKit.vbox(10)
	var strip := ColorRect.new()
	strip.color = Ideology.color(LawActions.lean(law))
	strip.custom_minimum_size.y = 4
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(strip)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(content)
	return UiKit.panel(style, box)

## Hedef ve olumsuz etkilenen gruplar: simge + ad.
static func groups(law: Dictionary, names: bool = true) -> HFlowContainer:
	var row := UiKit.flow(5)
	for group in LawActions.targets(law) + LawActions.hurt(law):
		var up := float(LawActions.weights(law)[group]) > 0.0
		var chip := EffectChips.chip(VoterGroupIcon.make(group, 16.0, true), (VoterGroups.title(group) + " " if names else "") + ("▲" if up else "▼"), 1.0 if up else -1.0)
		tip(chip, "%s · %s" % [VoterGroups.title(group), L.t("hedef grup") if up else L.t("olumsuz etkilenir")])
		row.add_child(chip)
	return row

static func tip(control: Control, text: String) -> void:
	control.tooltip_text = text
	control.mouse_filter = Control.MOUSE_FILTER_PASS

## Tek satır: simge, ad, renkli değer.
static func line(icon: Control, text: String, value: String, tone: float, hint: String = "") -> HBoxContainer:
	var row := UiKit.hbox(6)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	row.add_child(UiKit.fill_label(text, UiTheme.FS_SMALL, UiTheme.TEXT_MUTED))
	row.add_child(UiKit.label(value, UiTheme.FS_SMALL, UiTheme.TEXT if is_zero_approx(tone) else UiSkin.readable(UiTheme.OK if tone > 0.0 else UiTheme.BAD), true))
	if hint != "":
		tip(row, hint)
	return row

## Grup -> puan satırları (artanlar önce).
static func group_lines(values: Dictionary, digits: int, hint: String) -> VBoxContainer:
	var out := UiKit.vbox(4)
	for group in _sorted(values):
		out.add_child(line(VoterGroupIcon.make(group, 16.0, true), VoterGroups.title(group), EffectChips.signed(float(values[group]), digits), snappedf(float(values[group]), 0.01), hint))
	return out

static func vitality_line(amount: float) -> HBoxContainer:
	return line(UiKit.icon("bolt", 14, UiTheme.TEXT_MUTED), L.t("Canlılık"), EffectChips.signed(amount, 0), amount, L.t("Partinin canlılığı; düşükse yeni seçmenini yavaşça kaybeder"))

## Partinin üçgendeki hareketi (ok) ve tutarlılık farkı.
static func ideology(peer_id: int, move: Dictionary) -> HBoxContainer:
	var row := UiKit.hbox(8)
	var triangle := IdeologyTriangle.make(Vector2(78, 62), false)
	triangle.add_party(PartyManager.data_of(CardManager.party_of(peer_id)), move["from"], 16.0, true)
	triangle.arrow = [move["from"], move["to"]]
	row.add_child(triangle)
	var facts := UiKit.vbox(4)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	facts.add_child(UiKit.fill_label(Ideology.title(move["pole"]) + (" ▲" if float(move["lean"]) > 0.0 else " ▼"), UiTheme.FS_SMALL,
		UiSkin.readable(Ideology.color(move["pole"])), true))
	var steady := float(move["consistency"])
	facts.add_child(line(UiKit.icon("shield", 14, UiTheme.TEXT_MUTED), L.t("Tutarlılık"), EffectChips.signed(steady, 1), snappedf(steady, 0.1)))
	row.add_child(facts)
	return row

## OYUN ETKİSİ: önce kesin olanlar (oyun verildiği an), altında yasa geçerse
## eklenecekler (kesik zeminde, soluk başlıkla).
static func impact(peer_id: int, law: Dictionary, choice: int, proposer: bool) -> VBoxContainer:
	var preview := MoveRules.bill_preview(peer_id, law, choice, proposer)
	var out := UiKit.vbox(6)
	if not (preview["ideology"] as Dictionary).is_empty():
		out.add_child(ideology(peer_id, preview["ideology"]))
	if not (preview["support"] as Dictionary).is_empty():
		out.add_child(group_lines(preview["support"], 2, L.t("Partinin bu gruptaki oy desteği (yüzde puan)")))
	elif choice == 0:
		out.add_child(UiKit.note(L.t("İdeoloji ve oy desteği değişmez."), UiTheme.TEXT_DIM))
	out.add_child(vitality_line(float(preview["vitality"])))
	var extra: Dictionary = preview["passed"]["support"]
	if not extra.is_empty():
		var box := UiKit.vbox(4)
		box.add_child(UiKit.label(L.t("Yasa geçerse ayrıca"), UiTheme.FS_TINY, UiTheme.WARN, true))
		box.add_child(group_lines(extra, 2, L.t("Yalnız yasa kabul edilirse")))
		out.add_child(UiKit.panel(UiSkin.flat(UiTheme.PANEL, UiTheme.RADIUS, 8), box))
	return out

## Yasa geçerse bütün ülkede olacaklar (grup simgesi + memnuniyet farkı).
static func national(mood: Dictionary) -> HFlowContainer:
	var row := UiKit.flow(5)
	for group in _sorted(mood):
		var chip := EffectChips.chip(VoterGroupIcon.make(group, 16.0, true), EffectChips.signed(mood[group], 1), mood[group])
		tip(chip, L.t("%s memnuniyeti") % VoterGroups.title(group))
		row.add_child(chip)
	return row

## SEÇİM KARTININ TABLOSU: grup | teklifin (kesin) | geçerse ek destek |
## geçerse memnuniyet. Hedefler üstte, olumsuz etkilenenler altta.
static func table(peer_id: int, law: Dictionary) -> VBoxContainer:
	var preview := MoveRules.bill_preview(peer_id, law, 1, true)
	var out := UiKit.vbox(5)
	var head := UiKit.hbox(4)
	head.add_child(UiKit.spacer())
	for cell in [["", L.t("Teklif"), UiTheme.TEXT_MUTED, L.t("Partinin bu gruptaki oy desteği (yüzde puan)")],
			["", L.t("Geçerse"), UiTheme.WARN, L.t("Yalnız yasa kabul edilirse eklenen oy desteği")],
			["smile", L.t("Geçerse"), UiTheme.WARN, L.t("Yasa geçerse grubun memnuniyeti")]]:
		var box := UiKit.hbox(3)
		box.alignment = BoxContainer.ALIGNMENT_END
		box.custom_minimum_size.x = COLUMN
		if cell[0] != "":
			box.add_child(UiKit.icon(cell[0], 13, cell[2]))
		box.add_child(UiKit.label(cell[1], UiTheme.FS_TINY, cell[2], true))
		tip(box, cell[3])
		head.add_child(box)
	out.add_child(head)
	var mood: Dictionary = preview["passed"]["satisfaction"]
	for group in targets_first(law):
		var up := float(LawActions.weights(law)[group]) > 0.0
		var row := UiKit.hbox(4)
		row.add_child(VoterGroupIcon.make(group, 16.0, true))
		row.add_child(UiKit.fill_label(VoterGroups.title(group) + (" ▲" if up else " ▼"), UiTheme.FS_SMALL, UiSkin.readable(UiTheme.OK if up else UiTheme.BAD), true))
		for cell in [[preview["support"].get(group, 0.0), 2], [preview["passed"]["support"].get(group, 0.0), 2], [mood.get(group, 0.0), 1]]:
			var tone := snappedf(float(cell[0]), 0.01)
			var value := UiKit.label(EffectChips.signed(float(cell[0]), cell[1]), UiTheme.FS_SMALL,
				UiTheme.TEXT_DIM if is_zero_approx(tone) else UiSkin.readable(UiTheme.OK if tone > 0.0 else UiTheme.BAD), true)
			value.custom_minimum_size.x = COLUMN
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(value)
		out.add_child(row)
	return out

const COLUMN := 62.0

static func targets_first(law: Dictionary) -> Array:
	return LawActions.targets(law) + LawActions.hurt(law)

static func _sorted(values: Dictionary) -> Array:
	var ids := values.keys()
	ids.sort_custom(func(a, b): return float(values[a]) > float(values[b]))
	return ids
