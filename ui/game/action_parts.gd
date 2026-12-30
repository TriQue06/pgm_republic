class_name ActionParts
extends RefCounted
## İCRAATIN ORTAK GÖSTERİMİ: kabine ekranı ve icraat sayfası aynı parçaları
## kullanır. Metin yerine simge + sayı; hesap CabinetActions'tadır.

## Gösterge -> simge.
const PARAM_ICONS := {CountryState.INFLATION: "up", CountryState.UNEMPLOYMENT: "tool"}
const PARAM_TITLES := {CountryState.INFLATION: "Enflasyon", CountryState.UNEMPLOYMENT: "İşsizlik"}

## Hükümetin başı: başkanlık sisteminde Başkan, yoksa Başbakan.
static func head_title() -> String:
	return L.t("Başkan") if CardManager.president != -1 else L.t("Başbakan")

## Her tur işleyen etkiler, iyiden kötüye: grupların memnuniyeti, enflasyon,
## işsizlik, partinin oy desteği. share: partinin siyasi payı (0 ise oy yok).
## -> [{"icon", "name", "value", "tone", "tip"}]
static func _effect_list(action: Dictionary, share: float) -> Array:
	var out: Array = []
	var mood := CabinetActions.satisfaction(action)
	var groups: Array = mood.keys()
	groups.sort_custom(func(a, b): return mood[a] > mood[b])
	for group in groups:
		out.append({"icon": VoterGroupIcon.make(group, 16.0, true), "name": VoterGroups.title(group),
			"value": EffectChips.signed(mood[group], 1), "tone": mood[group], "tip": L.t("memnuniyet, her tur")})
	for param in PARAM_ICONS:
		var amount := CabinetActions.param_amount(action, param)
		if not is_zero_approx(amount):
			out.append({"icon": UiKit.icon(PARAM_ICONS[param], 14, UiTheme.TEXT_MUTED), "name": L.t(PARAM_TITLES[param]),
				"value": ("+" if amount > 0.0 else "−") + L.pct(absf(amount), 2), "tone": -amount, "tip": L.t("her tur")})
	if share > 0.0:
		var votes := CabinetActions.support_total(action) * share
		out.append({"icon": UiKit.icon("ballot", 14, UiTheme.TEXT_MUTED), "name": L.t("Partinin desteği"),
			"value": EffectChips.signed(votes, 2), "tone": votes, "tip": L.t("siyasi pay %s") % L.pct(share * 100.0, 0)})
	return out

## Sıkışık gösterim: simge + sayı çipleri (ad, üstünde durunca).
static func effects(action: Dictionary, share: float = 0.0) -> HFlowContainer:
	var row := UiKit.flow(5)
	for item in _effect_list(action, share):
		var chip := EffectChips.chip(item["icon"], item["value"], item["tone"])
		_tip(chip, "%s · %s" % [item["name"], item["tip"]])
		row.add_child(chip)
	return row

## Geniş gösterim: her etki kendi satırında, adıyla.
static func effect_rows(action: Dictionary, share: float) -> VBoxContainer:
	var out := UiKit.vbox(8)
	for item in _effect_list(action, share):
		var row := UiKit.hbox(8)
		(item["icon"] as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(item["icon"])
		row.add_child(UiKit.fill_label(item["name"], UiTheme.FS_BODY, UiTheme.TEXT_MUTED))
		var tone := float(item["tone"])
		row.add_child(UiKit.label(item["value"], UiTheme.FS_BODY, UiTheme.TEXT if is_zero_approx(tone) else UiSkin.readable(UiTheme.OK if tone > 0.0 else UiTheme.BAD), true))
		_tip(row, item["tip"])
		out.add_child(row)
	return out

## İdeolojik yön: üç yönelimden baskın olanın rengi ve adı.
static func lean_chip(action: Dictionary) -> Control:
	var pole := CabinetActions.lean(action)
	return UiKit.chip(Ideology.title(pole), UiSkin.readable(Ideology.color(pole)), "tri")

static func cost_chip(action: Dictionary, affordable: bool = true) -> Control:
	return UiKit.chip(Economy.money_full(float(action["cost"])), UiTheme.TEXT if affordable else UiTheme.BAD, "coin")

static func time_chip(rounds: int) -> Control:
	var chip := UiKit.chip(L.t("%d tur") % rounds, UiTheme.TEXT_MUTED, "clock")
	_tip(chip, L.t("Seçime kadar her tur işler"))
	return chip

## Üstünde durunca ne olduğunu söyler (tıklamayı engellemez).
static func _tip(control: Control, text: String) -> void:
	control.tooltip_text = text
	control.mouse_filter = Control.MOUSE_FILTER_PASS

## Bakanlık adı ("Bakanlığı" eki olmadan).
static func ministry_name(id: String) -> String:
	var short := {"ministry_interior": L.t("İçişleri"), "ministry_foreign": L.t("Dışişleri"), "ministry_finance": L.t("Maliye"),
		"ministry_justice": L.t("Adalet"), "ministry_education": L.t("Eğitim"), "ministry_health": L.t("Sağlık"),
		"ministry_defense": L.t("Savunma"), "ministry_agriculture": L.t("Tarım"), "ministry_labor": L.t("Çalışma")}
	return String(short.get(id, id))

static func ministry_icon(id: String) -> String:
	return {"ministry_interior": "shield", "ministry_foreign": "flag", "ministry_finance": "bank", "ministry_justice": "parl",
		"ministry_education": "cap", "ministry_health": "aid", "ministry_defense": "target", "ministry_agriculture": "org",
		"ministry_labor": "tool"}.get(id, "gov")
