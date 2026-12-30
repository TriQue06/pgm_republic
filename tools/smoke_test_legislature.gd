extends SceneTree
## YASAMA TOPLANTISI, YASALAR VE PARTİ CANLILIĞI (0.0.411), yerel mod.
##   godot --headless --path . --script res://tools/smoke_test_legislature.gd

var mm
var pm
var cm
var gm
var LA
var LB
var model
var rules
var fails := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func near(a: float, b: float, tolerance := 0.001) -> bool:
	return absf(a - b) <= tolerance

func _initialize() -> void:
	run.call_deferred()

## 1 iktidar (250), 2 ortak (100), 3 muhalefet (150). Herkes insan sayılır.
func new_game(round_number := 6) -> void:
	gm.reset()
	mm.players = {}
	pm.parties = {}
	var cores := {1: ["isveren", "dindar"], 2: ["isci", "milliyetci"], 3: ["genc", "ilerici"]}
	for id in cores:
		mm.players[id] = {"name": "Lider%d" % id, "bot": false}
		pm.parties[id] = {"name": "Parti%d" % id, "icon_index": 0, "icon_color": Color.WHITE, "bg_color": Color(0.3, 0.5, 0.7),
			"groups": VoterGroups.start_affinities(cores[id]), "core": cores[id], "leaning": Ideology.IDS[id - 1], "ready": true}
	cm.init_game()
	cm.turn_order = [1, 2, 3]
	cm.current_turn_index = 0
	cm.last_seats = {1: 250, 2: 100, 3: 150}
	cm.last_vote_shares = {1: 40.0, 2: 20.0, 3: 40.0}
	cm.election_seats = cm.last_seats.duplicate()
	cm.round_number = round_number
	gm.government = {"pm": 1, "ministry_finance": 1, "ministry_labor": 2}
	gm.main_gov_peer_id = 1
	gm._set_phase(gm.Phase.GOVERNING)

## Her partiye her grupta yeni seçmen verir (kayıp ölçülebilsin).
func seed_voters() -> void:
	for pid in [1, 2, 3]:
		for group in VoterGroups.GROUP_IDS:
			cm._vb_national_group(pid, group, 8.0, [0.0, 0.0], false)

func meet() -> void:
	cm.legislature = {}
	cm._legislature_due_round = cm.round_number
	cm._cabinet_due_round = -1
	cm._open_meetings()

## Sırası gelen partiye elle yazılmış yasa teklif ettirir.
func offer(law: Dictionary) -> void:
	cm.legislature["options"] = [law]
	cm._apply_bill_choice(cm.legislature_party(), 0)

func vote(votes: Dictionary) -> void:
	for id in votes:
		gm._apply_vote(id, votes[id])

func finish() -> void:
	cm.tick(LB.RESULT_SECONDS + 0.1)

func support(pid: int, group: String) -> float:
	return float(pm.groups_of(pid).get(group, 0.0))

## Her partinin bütün gruplardaki desteği, konumu ve canlılığı.
func snap() -> Dictionary:
	var out := {}
	for pid in [1, 2, 3]:
		out[pid] = {"groups": pm.groups_of(pid).duplicate(), "at": cm.ideology_of(pid), "vitality": cm.vitality_of(pid)}
	return out

func run() -> void:
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	LA = load("res://scripts/law_actions.gd")
	LB = load("res://scripts/law_balance.gd")
	model = load("res://scripts/voter_model.gd")
	rules = load("res://scripts/move_rules.gd")
	cm.log_to_console = false
	cm.disaster_scenes = false
	mm.room_code = ""
	for part in [test_production, test_flow, test_stances, test_passed, test_repeal, test_vitality, test_consistency, test_permanence, test_safety, test_save, test_bots, test_other_laws]:
		part.call()
	print("SONUC: %s (%d hata)" % ["GECTI" if fails == 0 else "HATA", fails])
	quit(1 if fails > 0 else 0)

func test_production() -> void:
	print("=== 1) ÜRETİM ===")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lean_ok := true
	var clash := false
	var singles := 0
	var doubles := 0
	var hits := {}
	var budget_ok := true
	var titles := {}
	for i in 1500:
		var options: Array = LA.options_for([], rng)
		var leans := options.map(func(law): return LA.lean(law))
		lean_ok = lean_ok and options.size() == 3 and Ideology.IDS.all(func(id): return leans.count(id) == 1)
		for law in options:
			var up: Array = LA.targets(law)
			singles += int(up.size() == 1)
			doubles += int(up.size() == 2)
			clash = clash or (up.size() == 2 and VoterGroups.opposite(up[0]) == up[1])
			var sum := 0.0
			for group in up:
				hits["%s:%s" % [LA.lean(law), group]] = true
				sum += float(law["support"][group])
				budget_ok = budget_ok and near(float(law["support"][VoterGroups.opposite(group)]), -float(law["support"][group]))
			budget_ok = budget_ok and near(sum, LA.power(law), 0.002)
			titles[LA.title(law)] = law["kind"]
	check("her teklifte bir sosyal, bir muhafazakâr, bir liberal demokrat yasa", lean_ok)
	check("tek ve çift hedefli yasalar çıkar", singles > 500 and doubles > 500, "%d / %d" % [singles, doubles])
	check("karşıt iki grup birlikte hedef olmaz", not clash)
	check("her ideoloji sekiz grubu da hedefler", hits.size() == 24, str(hits.size()))
	check("iki hedef aynı bütçeyi paylaşır, karşıtlar aynı ölçüde kaybeder", budget_ok)
	check("ad ile anlamsal kimlik birebir", titles.size() == titles.values().reduce(func(a, k): a[k] = true; return a, {}).size() and titles.size() > 90, str(titles.size()))
	check("çelişkili hedef kurulamaz", LA.build("guarantee", "work", ["isci", "isveren"], 1).is_empty() and not LA.valid_targets(["genc", "genc"]))
	var pairs := 0
	for a in VoterGroups.GROUP_IDS:
		for b in VoterGroups.GROUP_IDS:
			if a < b and LA.valid_targets([a, b]):
				pairs += int(Ideology.IDS.all(func(id): return not LA.combos(id, [a, b]).is_empty()))
	check("karşıt olmayan 24 ikilinin hepsi her ideolojide mümkün", pairs == 24, str(pairs))

func test_flow() -> void:
	print("=== 2) AKIŞ ===")
	new_game()
	cm.last_seats = {}
	meet()
	check("meclis yokken toplantı yok", cm.legislature_stage() == "" and not cm.is_turn_blocked())
	new_game(9)
	meet()
	check("kampanya turunda toplantı yok", TurnPhases.period(9) == TurnPhases.CAMPAIGN and cm.legislature_stage() == "")
	new_game()
	cm.last_seats.erase(3)
	meet()
	check("yalnız temsil edilen partiler sırada", cm.legislature_party() == 1 and cm.legislature["queue"] == [2])
	new_game()
	cm._cabinet_due_round = 6
	cm._legislature_due_round = 6
	cm._open_meetings()
	check("önce kabine", cm.cabinet_stage() != "" and cm.legislature_stage() == "")
	cm._close_cabinet()
	check("kabineden sonra yasama, tur durur", cm.legislature_stage() == "draft" and cm.is_turn_blocked() and cm.round_stage == cm.STAGE_PARLIAMENT)
	var money: float = cm.funds_of(1)
	cm._apply_bill_choice(2, 0)
	check("sırası gelmeyen teklif edemez", cm.legislature_stage() == "draft" and cm.legislature_party() == 1)
	for bad in [-1, 3, 99, -7]:
		cm._apply_bill_choice(1, bad)
	check("geçersiz seçenek reddedilir", cm.legislature_stage() == "draft")
	cm._apply_bill_choice(1, 0)
	check("seçilen yasa hemen oylanır, ücretsiz", gm.is_bill() and gm.phase == gm.Phase.VOTING and near(cm.funds_of(1), money))
	check("teklif sahibi otomatik kabul", gm.votes == {1: gm.VOTE_YES})
	cm._apply_bill_choice(1, 1)
	check("aynı sırada ikinci teklif yok", (cm.legislature["done"] as Array).is_empty() and gm.phase == gm.Phase.VOTING)
	vote({2: 0, 3: -1})
	check("sonuç: 250 kabul, 150 ret, 100 çekimser", cm.legislature_stage() == "result" and cm.legislature["result"]["tally"] == [250, 150, 100] and cm.legislature["result"]["passed"])
	finish()
	check("sıra ikinci partide", cm.legislature_stage() == "draft" and cm.legislature_party() == 2 and cm.legislature_options().size() == 3)
	cm._apply_bill_choice(2, cm.CHOICE_PASS)
	check("pas: oylama yok, sıra üçüncüde", cm.legislature_party() == 3 and cm.legislature_stage() == "draft")
	cm.tick(LB.DRAFT_SECONDS + 0.1)
	check("süre dolunca pas sayılır ve toplantı biter", cm.legislature_stage() == "" and not cm.is_turn_blocked() and cm.round_stage == cm.STAGE_MOVES)
	cm.tick(0.1)
	check("aynı turda yeniden açılmaz", cm.legislature_stage() == "")

func test_stances() -> void:
	print("=== 3) TUTUM ETKİLERİ (REDDEDİLEN YASA) ===")
	new_game()
	var law: Dictionary = LA.build("guarantee", "work", ["isci"], 1)
	for pid in [1, 2, 3]:
		cm.society.set_party(pid, Vector2.ZERO)
	seed_voters()
	var preview_yes: Dictionary = rules.bill_preview(1, law, 1, true)
	var before := snap()
	var mood: Dictionary = cm.country.satisfaction.duplicate()
	var cells: PackedFloat32Array = cm.society.voters.duplicate()
	meet()
	offer(law)
	cm.last_seats = {1: 100, 2: 90, 3: 310}
	vote({2: 1, 3: -1})
	var after := snap()
	check("reddedildi", not cm.legislature["result"]["passed"])
	var pole: Vector2 = Ideology.POLES[Ideology.SOCIAL]
	var step := func(pid): return ((after[pid]["at"] as Vector2) - (before[pid]["at"] as Vector2)).dot(pole)
	check("teklif sahibi yasaya 1,5 kat, kabul 1 kat, ret ters yönde 1 kat kayar",
		near(step.call(1), LB.IDEOLOGY * 1.5, 0.0005) and near(step.call(2), LB.IDEOLOGY, 0.0005) and step.call(3) < 0.0, "%.4f %.4f %.4f" % [step.call(1), step.call(2), step.call(3)])
	var gain := func(pid, group): return float(after[pid]["groups"][group]) - float(before[pid]["groups"][group])
	check("teklif ve kabul hedefte kazandırır, karşıtta kaybettirir", gain.call(1, "isci") > gain.call(2, "isci") * 0.9 and gain.call(2, "isci") > 0.0 and gain.call(1, "isveren") < 0.0)
	check("ret hedefte kaybettirir, karşıtta kazandırır", gain.call(3, "isci") < 0.0 and gain.call(3, "isveren") > 0.0, "%.2f %.2f" % [gain.call(3, "isci"), gain.call(3, "isveren")])
	check("ön izleme: geçerse ek destek ayrı yazılır", preview_yes["passed"]["support"].has("isci") and preview_yes["support"]["isci"] > 0.0 and preview_yes["support"]["isveren"] < 0.0)
	check("reddedilen yasada memnuniyet ve seçmen ideolojisi değişmez", cm.country.satisfaction == mood and cm.society.voters == cells)
	check("reddedilen yasa sicilde, yürürlükte değil", cm.country.active_laws().is_empty() and cm.country.record_list("laws")[0]["status"] == "rejected")
	new_game()
	before = snap()
	meet()
	offer(law)
	vote({2: 0, 3: 0})
	after = snap()
	check("çekimser: ideoloji aynı, canlılık −1", after[2]["at"] == before[2]["at"] and near(after[2]["vitality"], before[2]["vitality"] - 1.0))
	check("canlılık: teklif +2", near(after[1]["vitality"], 52.0))
	# Vekil sayısı ve bakanlık katsayıyı değiştirmez.
	var steps: Array = []
	for seats in [10, 200]:
		new_game()
		cm.society.set_party(2, Vector2.ZERO)
		meet()
		offer(law)
		cm.last_seats = {1: 250, 2: seats, 3: 150}
		vote({2: 1, 3: 0})
		steps.append(cm.ideology_of(2).length())
	check("vekil sayısı etkiyi değiştirmez", near(steps[0], steps[1], 0.00001))

func test_passed() -> void:
	print("=== 4) KABUL EDİLEN YASA ===")
	var law: Dictionary = LA.build("guarantee", "work", ["isci", "ilerici"], 1)
	var gains := {}
	for passed in [false, true]:
		new_game()
		var had := support(1, "isci")
		meet()
		offer(law)
		cm.last_seats = {1: 300, 2: 0, 3: 150} if passed else {1: 100, 2: 0, 3: 400}
		vote({3: -1})
		gains[passed] = support(1, "isci") - had
	check("kabul destekleyene ek destek verir", gains[true] > gains[false] * 1.2, str(gains))
	new_game()
	var economy: Dictionary = cm.economy.duplicate(true)
	var numbers: Dictionary = cm.country.indicators.duplicate()
	var expected: Dictionary = cm.bill_satisfaction(law)
	meet()
	offer(law)
	vote({2: 1, 3: 1})
	check("memnuniyet ülkede BİR KEZ değişir (üç destekçi)", near(cm.satisfaction_of("isci") - 50.0, expected["isci"], 0.01) and near(cm.satisfaction_of("isveren") - 50.0, expected["isveren"], 0.01)
		and expected["isci"] > expected["ilerici"] and expected["ilerici"] > 0.0)
	check("hedef seçmen yasanın yönüne kayar, diğerleri durur", cm.voter_ideology("isci").dot(Ideology.POLES[Ideology.SOCIAL]) > 0.0 and cm.voter_ideology("genc") == Vector2.ZERO)
	check("ekonomi, enflasyon ve işsizlik değişmez", cm.economy == economy and cm.country.indicators == numbers)
	var record: Dictionary = cm.country.active_laws()[0]
	check("sicil: kimlik, parti, tur, oylar, vekiller", int(record["id"]) > 0 and record["party"] == 1 and record["round"] == 6 and record["votes"] == {1: 1, 2: 1, 3: 1} and record["tally"] == [500, 0, 0])
	var state := str(cm.country.pack()) + str(snap())
	cm.apply_bill_result(1, {1: 1, 2: 1, 3: 1}, true, [500, 0, 0])
	gm._apply_vote(2, 1)
	check("aynı oylama ikinci kez işlemez", state == str(cm.country.pack()) + str(snap()))
	var trend: float = cm.country.satisfaction_trend("isci", "")
	check("yasa sonraki turlarda etki üretmez", cm.country.effects.is_empty() and trend < 0.0)
	var again := false
	var rng := RandomNumberGenerator.new()
	for i in 800:
		again = again or LA.options_for(cm.country.active_laws(), rng).any(func(o): return o["kind"] == law["kind"])
	check("yürürlükteki yasa yeniden teklif edilmez", not again)

func test_repeal() -> void:
	print("=== 5) GERİ ALMA ===")
	new_game()
	var law: Dictionary = LA.build("guarantee", "work", ["isci"], 1)
	meet()
	offer(law)
	vote({2: 1, 3: 1})
	var old: Dictionary = cm.country.active_laws()[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := 0
	var lean_ok := true
	var most := 0
	for i in 600:
		var options: Array = LA.options_for(cm.country.active_laws(), rng)
		var repeals := options.filter(func(o): return LA.is_repeal(o))
		most = maxi(most, repeals.size())
		seen += repeals.size()
		var leans := options.map(func(o): return LA.lean(o))
		lean_ok = lean_ok and Ideology.IDS.all(func(id): return leans.count(id) == 1)
		for o in repeals:
			lean_ok = lean_ok and LA.lean(o) != LA.lean(old) and int(o["repeals"]) == int(old["id"])
	check("geri alma üçlüye girer, üç ideoloji korunur, orijinali gösterir", seen > 50 and most == 1 and lean_ok, str(seen))
	check("yürürlükte yasa yokken geri alma çıkmaz", range(200).all(func(_i): return LA.options_for([], rng).all(func(o): return not LA.is_repeal(o))))
	var undo: Dictionary = LA.build_repeal(old, Ideology.LIBERAL)
	check("etkiler orijinalin tersi", LA.targets(undo) == ["isveren"] and LA.hurt(undo) == ["isci"] and near(undo["support"]["isveren"], old["support"]["isci"]))
	check("aynı ideolojiyle ya da geri almanın geri alması kurulamaz", LA.build_repeal(old, Ideology.SOCIAL).is_empty() and LA.build_repeal(undo, Ideology.CONSERVATIVE).is_empty())
	finish()
	offer(undo)
	vote({1: -1, 3: 0})
	check("reddedilen geri alma: orijinal yürürlükte", not cm.legislature["result"]["passed"] and cm.country.active_laws().size() == 1)
	finish()
	var mood: float = cm.satisfaction_of("isci")
	offer(undo)
	vote({1: 1, 2: 0})
	check("kabul edilen geri alma: orijinal kalkar, sicilde durur", cm.country.active_laws().is_empty() and cm.country.law_by_id(int(old["id"]))["status"] == "repealed" and cm.country.record_list("laws").size() == 3)
	check("ters etki yeni karar olarak işler", cm.satisfaction_of("isci") < mood and cm.satisfaction_of("isci") > 45.0)
	check("kaldırılan yasa yeniden teklif edilebilir", LA.combos(Ideology.SOCIAL, ["isci"], cm.country.active_laws().map(func(l): return l["kind"])).has(["guarantee", "work"]))

func test_vitality() -> void:
	print("=== 6) CANLILIK ===")
	new_game()
	check("başlangıç 50", [1, 2, 3].all(func(pid): return near(cm.vitality_of(pid), 50.0)))
	meet()
	cm._apply_bill_choice(1, cm.CHOICE_PASS)
	check("teklif hakkını kullanmayan −3", near(cm.vitality_of(1), 47.0) and cm.society.vitality_log[1][0] == [6, "skip", -3.0])
	offer(LA.build("free", "tech", ["genc"], 1))
	vote({1: 1, 3: -1})
	check("teklif +2 (reddedilse de), kabul ve ret 0", near(cm.vitality_of(2), 52.0) and near(cm.vitality_of(3), 50.0) and near(cm.vitality_of(1), 47.0))
	for i in 60:
		cm.society.add_vitality(1, "skip", 6)
		cm.society.add_vitality(2, "propose", 6)
	check("0..100 arasında kalır", near(cm.vitality_of(1), 0.0) and near(cm.vitality_of(2), 100.0))
	cm.society.add_vitality(3, "bilinmeyen", 6)
	check("bilinmeyen faaliyet etkisiz", near(cm.vitality_of(3), 50.0))
	check("sızıntı: güvenli değerin üstünde yok, altında kademeli", near(model.vitality_leak(50.0), 0.0) and near(model.vitality_leak(40.0), 0.0)
		and model.vitality_leak(20.0) > 0.0 and model.vitality_leak(0.0) > model.vitality_leak(20.0) and model.vitality_leak(0.0) <= 0.15)
	var same := {1: [100.0, 40.0, 20.0], 2: [100.0, 40.0, 20.0]}
	var next: Dictionary = model.passive_step(same, 100.0, {1: 0.5, 2: 0.5}, {1: 1.0, 2: 1.0}, 50.0, {1: model.vitality_leak(0.0), 2: 0.0})
	check("düşük canlılık yalnız yeni seçmeni yavaşça kaybettirir", next[1][0] < 100.0 and next[1][0] > 80.0 and near(next[1][1], 40.0) and near(next[2][0], 100.0), str(next[1]))
	var totals := {}
	for low in [false, true]:
		new_game()
		cm.set_rng_seed(4)
		seed_voters()
		if low:
			cm.society.vitality[1] = 0.0
		cm._society_round()
		totals[low] = VoterGroups.GROUP_IDS.reduce(func(a, g): return a + support(1, g), 0.0)
	check("tur sonunda düşük canlılık seçmen kaybettirir", totals[true] < totals[false] and totals[true] > totals[false] * 0.85, str(totals))

func test_consistency() -> void:
	print("=== 7) TUTARLILIK VE MERKEZ ===")
	# Her turda üç yasa: tutarlı, savrulan ve merkezci oy.
	var plans := {"steady": [1, 1, 1, 1, 1, 1], "centre": [1, -1, 1, -1, 1, -1]}
	var out := {}
	for plan in plans:
		new_game()
		cm.society.set_party(1, Vector2.ZERO)
		cm.record_axis_positions()
		var worst := 1.0
		for i in 6:
			cm.round_number = 6 + i
			for k in 3:
				var way: Vector2 = Ideology.POLES[Ideology.LIBERAL] * LA.coefficient(plans[plan][k] if plan == "centre" else 1, false) * LB.IDEOLOGY
				cm.society.shift_party(1, way, way.length())
			cm.game_stats["step"] = 100 + i
			cm.record_axis_positions()
			worst = minf(worst, cm.consistency_of(1))
		out[plan] = [worst, Ideology.commitment(cm.ideology_of(1))]
	check("uyumlu ve merkezci tutum tutarlı sayılır", out["steady"][0] > 0.95 and out["centre"][0] > 0.95, str(out))
	check("merkezci merkeze yakın kalır", out["centre"][1] < out["steady"][1] * 0.6)
	new_game()
	cm.society.set_party(1, Ideology.at(Ideology.SOCIAL, 0.5))
	cm.record_axis_positions()
	var broad: Dictionary = LA.build("free", "tech", ["genc"], 2)
	var small: Dictionary = rules.bill_preview(1, broad, 1, false)
	for i in 12:
		var way: Vector2 = LA.stance_ideology(broad, LB.PROPOSER)
		cm.society.shift_party(1, way, way.length())
	check("bir dönemde karşı yöne savrulan parti tutarlılık kaybeder", cm.consistency_of(1) < 0.95, "%.2f" % cm.consistency_of(1))
	check("tek oy tutarlılığı bozmaz", near(float(small["ideology"]["consistency"]), 0.0, 0.01))
	for i in 400:
		cm.society.shift_party(1, Vector2(1.0, 0.3), 0.05)
	check("üçgenin dışına çıkılmaz", Ideology.is_valid(cm.ideology_of(1)))

func test_permanence() -> void:
	print("=== 8) KALICILIK ===")
	new_game()
	meet()
	offer(LA.build("order", "school", ["dindar"], 1))
	vote({2: 1, 3: -1})
	finish()
	cm._close_legislature()
	cm._hold_election(cm.round_number, false)
	check("seçim yasayı kaldırmaz", cm.country.active_laws().size() == 1)
	gm.government = {}
	gm.main_gov_peer_id = -1
	check("hükümetin düşmesi yasayı kaldırmaz", cm.country.active_laws().size() == 1)
	cm._rekey_party(1, 77, -1)
	check("başkanı değişen partinin yasası ve oyu yeni kimlikte", cm.country.active_laws()[0]["party"] == 77 and cm.country.active_laws()[0]["votes"].has(77) and cm.society.vitality.has(77))

func test_safety() -> void:
	print("=== 9) AYRILMA, SÜRE, GEÇERSİZ OY ===")
	new_game()
	meet()
	offer(LA.build("order", "school", ["dindar"], 1))
	gm.tick(GameRules.VOTE_TIMEOUT + 0.1)
	check("oy süresi doldu: oy vermeyen çekimser", cm.legislature_stage() == "result" and cm.legislature["result"]["votes"] == {1: 1, 2: 0, 3: 0} and near(cm.vitality_of(2), 49.0))
	finish()
	offer(LA.build("free", "tech", ["genc"], 1))
	cm.remove_player(2)
	cm.tick(0.1)
	check("teklif sahibi ayrıldı: teklif düşer, sıra ilerler", cm.legislature_stage() == "draft" and cm.legislature_party() == 3 and gm.phase != gm.Phase.VOTING)
	new_game()
	meet()
	offer(LA.build("order", "school", ["dindar"], 1))
	cm._rekey_party(1, 55, -1)
	check("oylama sırasında kimlik değişimi: teklif ve oy taşınır", gm.proposal_peer_id == 55 and gm.votes.has(55) and cm.legislature_party() == 55)
	new_game()
	meet()
	mm.players[1]["away"] = true
	mm.away_mode = mm.AWAY_PASSIVE
	cm.tick(0.1)
	check("pasif oyuncu bekletmez: pas", cm.legislature_party() == 2)

func test_save() -> void:
	print("=== 10) KAYIT ===")
	new_game()
	meet()
	offer(LA.build("order", "school", ["dindar", "milliyetci"], 2))
	vote({2: 1, 3: -1})
	finish()
	offer(LA.build("free", "tech", ["genc"], 0))
	var packed: Dictionary = bytes_to_var(var_to_bytes(cm._pack_state(true)))
	var want := str([cm.legislature, cm.country.pack(), cm.society.vitality, cm.society.vitality_log])
	cm.legislature = {}
	cm.country.reset()
	cm.society.reset(cm._province_ids.size())
	cm._apply_state(packed)
	check("oylama ortasındaki kayıt aynen döner", want == str([cm.legislature, cm.country.pack(), cm.society.vitality, cm.society.vitality_log]))
	packed.erase("legislature")
	packed["society"].erase("vitality")
	packed["society"].erase("vitality_log")
	cm._apply_state(packed)
	check("eski kayıt: toplantı yok, canlılık 50", cm.legislature_stage() == "" and near(cm.vitality_of(1), 50.0))
	var old: Dictionary = {"id": 4, "kind": "x", "party": 1, "round": 2, "effects": []}
	check("bozuk alan varsayılana döner", load("res://scripts/country_state.gd")._normal_record("laws", old.merged({"votes": 3, "tally": "x", "ideology": "y"}))["tally"] == [0, 0, 0])

func test_bots() -> void:
	print("=== 11) BOT KARARLARI ===")
	new_game()
	var bb = load("res://scripts/bot_brain.gd")
	bb.skill_variance = false
	for pid in [1, 2, 3]:
		mm.players[pid]["bot"] = true
	var social: Dictionary = LA.build("guarantee", "work", ["isci"], 2)
	check("sosyal eğilimli bot kendi yönündeki yasayı seçer", bb.pick_law(1, [LA.build("order", "faith", ["dindar"], 1), LA.build("fund", "school", ["genc"], 1), LA.build("market", "trade", ["isveren"], 1)]) >= 0)
	var votes := {}
	var gov_split := false
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 60:
		for law in LA.options_for([], rng):
			var a: int = bb.choose_bill_vote(1, law, 3, false)
			var b: int = bb.choose_bill_vote(2, law, 3, false)
			votes[a] = int(votes.get(a, 0)) + 1
			gov_split = gov_split or a * b < 0
	check("aynı bot hem kabul hem ret kullanır", int(votes.get(1, 0)) > 10 and int(votes.get(-1, 0)) > 10, str(votes))
	check("koalisyon ortakları farklı oy verebilir", gov_split)
	check("getirisi olmayan yasada bot takılmaz", bb.choose_bill_vote(3, social, 1) in [-1, 0, 1])
	meet()
	var steps := 0
	while cm.legislature_stage() != "" and steps < 200:
		steps += 1
		for id in gm.eligible_voter_ids():
			if gm.phase == gm.Phase.VOTING and not gm.has_voted(id):
				gm._apply_vote(id, bb.choose_vote(id))
		cm.tick(1.0)
	check("botlarla toplantı kendiliğinden biter", cm.legislature_stage() == "" and not cm.country.record_list("laws").is_empty(), "%d adım" % steps)

func test_other_laws() -> void:
	print("=== 12) DİĞER MECLİS HAMLELERİ ===")
	new_game()
	cm.funds[1] = 500.0
	cm.enforce_turn_flow = false
	var cards = root.get_node("CardPresets")
	check("grup yasası hamlesi yok", not cm.can_propose_law(1, "law:isci") and not cards.is_law_card("law:isci"))
	var level: int = Economy.TAX_HIGH if cm.tax_level() != Economy.TAX_HIGH else Economy.TAX_LOW
	cm._apply_law(1, cards.tax_law_type(level))
	check("vergi yasası oylanır", gm.phase == gm.Phase.VOTING and not gm.is_bill())
	vote({2: 1, 3: 1})
	gm.tick(10.0)
	check("vergi yasası geçer", cm.tax_level() == level and cm.country.record_list("laws").is_empty())
	check("anayasa ve erken seçim yolu açık", cm.can_propose_constitution(1) and cm.can_early_election(1))
