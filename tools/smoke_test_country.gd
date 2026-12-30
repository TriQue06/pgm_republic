extends SceneTree
## ÜLKE DURUMU (0.0.409): başlangıç, dört vergi kademesi, türetilen onay,
## etkiler, sicil, kayıt ve eski kayıtların taşınması.
##   godot --headless --path . --script res://tools/smoke_test_country.gd
var fails := 0
var mm
var pm
var cm
var gm
var moves

func _initialize() -> void:
	call_deferred("run")

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  [%s]  %s%s" % ["OK" if ok else "HATA", label, ("  -> " + detail) if detail != "" else ""])

func near(a: float, b: float, tolerance: float = 0.001) -> bool:
	return absf(a - b) <= tolerance

func run() -> void:
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	moves = load("res://scripts/political_moves.gd")
	root.get_node("BotManager").set_process(false)
	mm.players = {1: {"name": "A"}, 2: {"name": "B"}, 3: {"name": "C"}}
	for id in [1, 2, 3]:
		pm.parties[id] = {"name": "P%d" % id, "icon_index": 0, "icon_color": Color.WHITE, "bg_color": Color.RED,
			"groups": VoterGroups.start_affinities(["isci", "genc"]), "ready": true}
	cm.country.indicators["inflation"] = 42.0
	cm.init_game()
	test_start()
	test_tax()
	test_approval()
	test_effects()
	test_records()
	test_state()
	print("SONUC: %s (%d hata)" % ["GECTI" if fails == 0 else "HATA", fails])
	quit(1 if fails > 0 else 0)

func test_start() -> void:
	print("=== 1) BAŞLANGIÇ ===")
	var c = cm.country
	check("enflasyon ve işsizlik %5 (yeni oyun sıfırlar)", near(c.indicator("inflation"), 5.0) and near(c.indicator("unemployment"), 5.0))
	check("hazine 200 M, vergi Normal", near(cm.state_treasury(), 200.0) and cm.tax_level() == Economy.TAX_NORMAL)
	check("sekiz grup ayrı ayrı 50", c.satisfaction.size() == 8 and c.satisfaction.values().all(func(v): return near(v, 50.0)))
	check("yasa, vaat ve icraat listeleri boş", [c.LAWS, c.PROMISES, c.ACTIONS].all(func(l): return c.record_list(l).is_empty()))
	check("ilk hükümete kadar onay yok", not cm.has_approval())
	check("bütçe tek yerde", is_same(cm.economy, c.economy))

func test_tax() -> void:
	print("=== 2) VERGİ ===")
	check("dört kademe", Economy.TAX_LEVELS.size() == 4 and Economy.TAX_TITLES.size() == 4 and Economy.TAX_IDS.size() == 4 and Economy.TAX_TURN_NATIONAL.size() == 4)
	check("gelirler 30 / 90 / 150 / 210", Economy.TAX_REVENUE == [30.0, 90.0, 150.0, 210.0])
	var cards = root.get_node("CardPresets")
	for level in Economy.TAX_LEVELS:
		check("yasa kimliği kademeyi verir: " + Economy.TAX_TITLES[level], cards.tax_law_level(cards.tax_law_type(level)) == level)
	cm._apply_tax_result(1, Economy.TAX_VERY_LOW, true)
	check("çok düşük vergi yasası uygulanır, gelir 30 M", cm.tax_level() == Economy.TAX_VERY_LOW and near(cm.expected_revenue(), 30.0))
	var before: float = cm.state_treasury()
	cm._advance_economy()
	check("hazineye 30 M girer", near(cm.state_treasury(), before + 30.0))
	check("HAYIR karşılığı geçerli kademedir", Economy.TAX_LEVELS.map(func(l): return Economy.opposite_tax(l)) == [Economy.TAX_HIGH, Economy.TAX_HIGH, Economy.TAX_NORMAL, Economy.TAX_LOW])
	check("çok düşük vergi seçmene düşük vergi gibi etkir", moves.tax_direction(Economy.TAX_VERY_LOW) == moves.tax_direction(Economy.TAX_LOW)
		and Economy.TAX_TURN_NATIONAL[Economy.TAX_VERY_LOW] == Economy.TAX_TURN_NATIONAL[Economy.TAX_LOW])

func test_approval() -> void:
	print("=== 3) ONAY ===")
	gm.government = {"pm": 1}
	gm.main_gov_peer_id = 1
	gm.phase = gm.Phase.GOVERNING
	cm.start_approval()
	check("hükümet kurulunca %50", cm.has_approval() and near(cm.approval_value(), 50.0))
	var counts: Dictionary = cm.national_group_counts()
	var sum := 0.0
	var total := 0.0
	for i in VoterGroups.GROUP_IDS.size():
		var group: String = VoterGroups.GROUP_IDS[i]
		cm.country.satisfaction[group] = 10.0 * i
		sum += 10.0 * i * float(counts[group])
		total += float(counts[group])
	check("nüfus ağırlıklı ortalama", near(cm.approval_value(), sum / total), "%.3f" % cm.approval_value())
	check("kalabalık grup daha çok etkiler", near(cm.country.approval({"isci": 3.0, "isveren": 1.0}),
		(cm.satisfaction_of("isci") * 3.0 + cm.satisfaction_of("isveren")) / 4.0))
	check("onay durumda saklanmaz", not cm._pack_state(true)["approval"].has("value"))

func test_effects() -> void:
	print("=== 4) ETKİLER ===")
	var c = cm.country
	c.reset()
	cm.apply_country_effect({"param": "inflation", "amount": 2.0})
	check("anlık etki", near(c.indicator("inflation"), 7.0))
	cm.apply_country_effect({"param": "unemployment", "amount": -1.0, "rounds": 2})
	cm.apply_country_effect({"param": "treasury", "amount": -10.0, "rounds": 1})
	check("süreli etki hemen işlemez", near(c.indicator("unemployment"), 5.0) and near(c.treasury(), 200.0))
	for i in 3:
		c.advance("")
	check("süreli etki süresi kadar işler", near(c.indicator("unemployment"), 3.0) and near(c.treasury(), 190.0) and c.effects.is_empty())
	c.apply({"param": "inflation", "amount": 1000.0})
	c.apply({"param": "treasury", "amount": -1000.0})
	check("sınırlar korunur", near(c.indicator("inflation"), 100.0) and near(c.treasury(), 0.0))
	var before: String = str(c.pack())
	check("geçersiz etki reddedilir", not c.apply({"param": "inflation", "amount": NAN}) and not c.apply({"param": "yok", "amount": 1.0})
		and not c.apply({"param": "satisfaction", "group": "yok", "amount": 1.0}) and not c.apply({"param": "treasury", "amount": 1.0, "rounds": -1})
		and str(c.pack()) == before)
	c.reset()
	for i in 6:
		c.advance("")
	check("göstergeler kendiliğinden değişmez", near(c.indicator("inflation"), 5.0) and near(c.indicator("unemployment"), 5.0))

func test_records() -> void:
	print("=== 5) SİCİL ===")
	var c = cm.country
	var law: Dictionary = c.add_record(c.LAWS, {"kind": "law:isci", "party": 1, "round": 2, "yabanci": 1,
		"effects": [{"param": "inflation", "amount": 1.0, "rounds": 2}, {"param": "yok", "amount": 1.0}]})
	var promise: Dictionary = c.add_record(c.PROMISES, {"kind": "tax", "party": 2, "due": 5})
	check("kayıtlar ayrı kimlik alır", law["id"] != promise["id"] and promise["status"] == "open")
	check("yabancı alan ve geçersiz etki alınmaz", not law.has("yabanci") and law["effects"].size() == 1)
	check("bilinmeyen liste reddedilir", c.add_record("yok", {}).is_empty())
	c.rekey(1, 9)
	check("oyuncu kimliği değişince sicil izler", c.record_list(c.LAWS)[0]["party"] == 9)
	var action: Dictionary = c.add_record(c.ACTIONS, {"kind": "invest"})
	c.remove_record(c.ACTIONS, action["id"])
	check("kayıt silinir", c.record_list(c.ACTIONS).is_empty())

func test_state() -> void:
	print("=== 6) KAYIT VE AĞ DURUMU ===")
	var c = cm.country
	c.apply({"param": "inflation", "amount": 3.5})
	c.apply({"param": "satisfaction", "group": "genc", "amount": 12.0, "rounds": 2})
	c.satisfaction["emekli"] = 31.0
	var expected := str(c.pack())
	var packed: Dictionary = bytes_to_var(var_to_bytes(cm._pack_state(true)))
	check("ülke durumu istemciye gider", cm._public_state(packed).has("country") and not packed.has("economy") and not packed["society"].has("satisfaction"))
	c.reset()
	cm._apply_state(packed)
	check("durum aynen döner", str(cm.country.pack()) == expected)
	c.unpack({"indicators": {"inflation": NAN, "yok": 3.0}, "satisfaction": {"genc": 900.0}, "economy": {"tax": 99}})
	check("bozuk değerler düzeltilir", near(c.indicator("inflation"), 5.0) and not c.indicators.has("yok") and near(c.satisfaction_of("genc"), 100.0) and cm.tax_level() == Economy.TAX_HIGH)
	# 0.0.408: üç kademe (0 düşük, 1 normal, 2 yüksek), memnuniyet society içinde.
	for level in 3:
		var old: Dictionary = packed.duplicate(true)
		old.erase("country")
		old["economy"] = {"tax": level, "treasury": 640.0}
		old["society"]["satisfaction"] = {"isci": 71.0}
		old["society"]["effects"] = [{"group": "isci", "amount": 2.0, "rounds": 3}]
		old["approval"] = {"value": 80.0, "delta": 1.0, "base": {}, "history": [50.0], "pending": []}
		cm._apply_state(old)
		check("eski kayıt taşınır: " + Economy.tax_title(level + 1), cm.tax_level() == level + 1 and near(cm.state_treasury(), 640.0) and near(cm.satisfaction_of("isci"), 71.0)
			and cm.country.effects.size() == 1 and near(cm.country.indicator("inflation"), 5.0) and not cm.approval.has("value"))
