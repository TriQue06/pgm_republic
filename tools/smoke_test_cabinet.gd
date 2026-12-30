extends SceneTree
## KABİNE TOPLANTISI VE İCRAATLAR (0.0.410) + GÖREV ONAYI + GENSORU, yerel mod.
##   godot --headless --path . --script res://tools/smoke_test_cabinet.gd

var mm
var pm
var cm
var gm
var fails := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

## Partinin gruptaki bağlı seçmeni.
func voters_of(pid: int, group: String) -> float:
	cm._vb_ensure()
	var gi: int = VoterGroups.GROUP_IDS.find(group)
	var total := 0.0
	for pi in cm._province_ids.size():
		for level in 3:
			total += cm.voter_base[pid][cm._vb_i(pi, gi, level)]
	return total

func near(a: float, b: float, tolerance := 0.001) -> bool:
	return absf(a - b) <= tolerance

## Toplantıyı açar; bakanlık botları elle karar versin diye herkes insan sayılır.
func meet(treasury := 1000.0) -> void:
	for pid in mm.players:
		mm.players[pid]["bot"] = false
	cm.economy["treasury"] = treasury
	cm.cabinet = {}
	cm._open_cabinet()

func desk_of(ministry: String) -> int:
	for i in cm.cabinet_desks().size():
		if cm.cabinet_desk(i)["ministry"] == ministry:
			return i
	return -1

## Verilen bakanlıklar ilk seçeneği önerir, gerisi pas geçer.
func propose(ministries: Array) -> void:
	for i in cm.cabinet_desks().size():
		var desk: Dictionary = cm.cabinet_desk(i)
		if desk.is_empty():
			return  # son pas toplantıyı kapattı
		cm._apply_action_choice(int(desk["party"]), i, 0 if ministries.has(desk["ministry"]) else cm.CHOICE_PASS)

## 1 başbakan (insan), 2 ortak (bot), 3 muhalefet (bot).
## Bütün gruplar aynı memnuniyette: görev onayı da bu değerdir.
func mood(value: float) -> void:
	for group in VoterGroups.GROUP_IDS:
		cm.country.satisfaction[group] = value

func new_game() -> void:
	mm.players = {}
	pm.parties = {}
	var cores := {1: ["isveren", "dindar"], 2: ["isci", "milliyetci"], 3: ["genc", "ilerici"]}
	for peer_id in cores.keys():
		mm.players[peer_id] = {"name": "Lider%d" % peer_id, "bot": peer_id != 1}
		pm.parties[peer_id] = {
			"name": "Parti%d" % peer_id, "icon_index": 0, "icon_color": Color.WHITE,
			"bg_color": Color(0.3, 0.5, 0.7), "groups": VoterGroups.start_affinities(cores[peer_id]), "ready": true,
		}
	cm.init_game()
	# Testteki turlar seçimsiz geçsin: takvim çok ileriye alınır.
	cm.election_anchor = 1000
	GameRules.set_election_anchor(1000)
	cm.turn_order = [1, 2, 3]
	cm.current_turn_index = 0
	cm.last_seats = {1: 250, 2: 100, 3: 150}
	cm.last_vote_shares = {1: 40.0, 2: 20.0, 3: 40.0}
	cm.election_seats = cm.last_seats.duplicate()
	cm.last_election_round = 1
	gm.government = {"pm": 1, "deputy_pm": 2, "ministry_interior": 1, "ministry_finance": 1, "ministry_education": 2, "ministry_health": 2}
	gm.main_gov_peer_id = 1
	gm._set_phase(gm.Phase.GOVERNING)
	cm.funds = {1: 500.0, 2: 500.0, 3: 500.0}
	cm.agenda = {}
	cm.crisis = {}
	mood(50.0)
	cm.start_approval()
	cm.invest_requests = {}

func _initialize() -> void:
	load("res://scripts/bot_brain.gd").skill_variance = false
	await process_frame
	await process_frame
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	cm.disaster_scenes = false  # turlar elle döner, kriz ekranı beklemesin (bkz. smoke_test_disaster)
	cm.enforce_turn_flow = false
	gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	cm.fixed_map_seed = 1950
	mm.room_code = ""
	gm.result_hold_seconds = 0.0
	GameRules.configure(2.5, 12)

	var CA = load("res://scripts/cabinet_actions.gd")
	var CB = CabinetBalance
	var actions_key: String = "actions"

	print("=== 1) İCRAAT ÜRETİMİ ===")
	var posts: Array = root.get_node("GovernmentPresets").post_ids()
	check("dokuz bakanlığın da konusu var", CA.ministries().size() == 9 and CA.ministries().all(func(m): return posts.has(m)))
	var broken := []
	var smallest := 999
	var titles := {}
	for ministry in CA.ministries():
		var combos: Array = CA.combos(ministry)
		smallest = mini(smallest, combos.size())
		for lean in Ideology.IDS:
			if combos.filter(func(x): return CB.KINDS[x["kind"]]["lean"] == lean).size() < 5:
				broken.append("%s: %s az" % [ministry, lean])
		for area in CA.AREAS[ministry]:
			for kind in CA.AREAS[ministry][area]["kinds"]:
				if not combos.any(func(x): return x["area"] == area and x["kind"] == kind):
					broken.append("ölü tür %s:%s:%s" % [ministry, area, kind])
		for combo in combos:
			for main in combo["mains"]:
				for second in [""] + CA.targets(ministry, combo["area"], combo["kind"]):
					for size in 3:
						var a: Dictionary = CA.build(ministry, combo["area"], combo["kind"], main, second, size)
						var mood_of: Dictionary = CA.satisfaction(a)
						var ups: Array = mood_of.keys().filter(func(g): return mood_of[g] > 0.0)
						if a.is_empty() or ups.is_empty() or ups.size() == mood_of.size() \
								or ups.any(func(g): return ups.has(VoterGroups.opposite(g))) \
								or float(a["cost"]) < 5.0 or float(a["cost"]) > 120.0 or CA.lean(a) != CB.KINDS[combo["kind"]]["lean"]:
							broken.append("%s %s/%s/%d %s" % [a.get("kind", "?"), main, second, size, CA.lean(a) if not a.is_empty() else ""])
						titles[CA.title(a)] = a["kind"]
	check("bütün birleşimler tutarlı: kazanan ve kaybeden var, yön türle aynı", broken.is_empty(), "%d sorun %s" % [broken.size(), str(broken.slice(0, 6))])
	check("bakanlık başına en az 20 farklı icraat", smallest >= 20, str(smallest))
	check("ad ile anlamsal kimlik bire bir", titles.size() == titles.values().reduce(func(acc, k): acc[k] = true; return acc, {}).size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := 0
	for n in 1800:
		var ministry: String = CA.ministries()[n % 9]
		var trio: Array = CA.options_for(ministry, [], 60.0, rng)
		var kinds := {}
		var leans := {}
		var areas := {}
		for a in trio:
			kinds[a["kind"]] = true
			leans[CA.lean(a)] = true
			areas[CA.parts(a["kind"])["area"]] = true
		if trio.size() != 3 or kinds.size() != 3 or leans.size() != 3 or areas.size() != 3 \
				or not trio.any(func(a): return float(a["cost"]) <= 60.0) or trio.any(func(a): return CA.ministry_of(a) != ministry):
			bad += 1
	check("1800 üçlü: farklı konu ve yönelim, kendi alanında, biri karşılanabilir", bad == 0, "%d kötü" % bad)
	# Havuz tükenene kadar: kabul edilen bir daha çıkmaz.
	var used := []
	var repeated := false
	while true:
		var trio: Array = CA.options_for("ministry_labor", used, 500.0, rng)
		if trio.is_empty():
			break
		repeated = repeated or trio.any(func(a): return used.has(a["kind"]))
		used.append(trio[0]["kind"])
	check("kabul edilen icraat hiçbir büyüklükle yeniden üretilmez", not repeated and used.size() == CA.combos("ministry_labor").size(), str(used.size()))

	print("=== 2) SİYASİ PAY ===")
	var share: Dictionary = CA.shares({1: 5, 2: 3, 3: 2}, 2)
	check("örnek: %43,48 / %39,13 / %17,39", near(share[1], 0.4348) and near(share[2], 0.3913) and near(share[3], 0.1739), str(share))
	check("pay toplamı 1", near(share[1] + share[2] + share[3], 1.0))
	check("tek parti bütün payı alır", near(CA.shares({4: 10}, 4)[4], 1.0))

	print("=== 3) TOPLANTI AKIŞI ===")
	new_game()
	meet()
	check("her bakanlığa bir masa, üçer seçenek", cm.cabinet_stage() == "draft" and cm.cabinet_desks().size() == 4
		and cm.cabinet_desks().all(func(d): return d["options"].size() == 3))
	check("çok bakanlıklı parti her bakanlığı için ayrı seçer", cm.cabinet_desks().filter(func(d): return d["party"] == 2).size() == 2)
	check("muhalefetin masası yok, tur durur", not cm.cabinet_parties().has(3) and cm.is_turn_blocked())
	var edu := desk_of("ministry_education")
	var health := desk_of("ministry_health")
	var fin := desk_of("ministry_finance")
	for wrong in [[1, edu, 0], [3, edu, 0], [2, edu, 3], [2, edu, -1], [2, edu, -7], [2, -1, 0], [2, 99, 0]]:
		cm._apply_action_choice(wrong[0], wrong[1], wrong[2])
	check("başkasının bakanlığı ve sınır dışı seçim reddedilir", cm.cabinet_desks().all(func(d): return d["choice"] == cm.CHOICE_NONE))
	cm._apply_action_choice(2, edu, 0)
	cm._apply_action_choice(2, edu, 2)
	check("aşama bitene kadar seçim değişebilir, tek icraat kalır", cm.cabinet_desk(edu)["choice"] == 2)
	check("bakanlar seçerken karar verilemez", not cm.can_judge_action(1, edu))
	propose(["ministry_education", "ministry_health", "ministry_finance"])
	check("herkes seçti: başbakan aşaması", cm.cabinet_stage() == "decide")
	check("pas geçilen bakanlık karara gelmez", not cm.can_judge_action(1, desk_of("ministry_interior")))
	cm._apply_action_judgement(2, edu, true)
	cm._apply_action_judgement(3, edu, true)
	check("yalnız başbakan karar verir", cm.cabinet_desk(edu)["decision"] == "")
	var t0: float = cm.state_treasury()
	var funds_before: Dictionary = cm.funds.duplicate()
	var approval_before: float = cm.approval_value()
	var gov_before: Vector2 = cm.society.government
	var edu_action: Dictionary = cm.desk_action(cm.cabinet_desk(edu))
	cm._apply_action_judgement(1, edu, true)
	check("kabul: bedel hazineden düşer, parti bütçesi değişmez", near(cm.state_treasury(), t0 - edu_action["cost"]) and cm.funds == funds_before)
	cm._apply_action_judgement(1, edu, true)
	cm._apply_action_judgement(1, edu, false)
	check("aynı icraat iki kez kabul edilemez, bedel bir kez", near(cm.state_treasury(), t0 - edu_action["cost"]) and cm.country.active_actions().size() == 1)
	check("hükümet icraatın yönüne kayar", (cm.society.government - gov_before).dot(edu_action["ideology"]) > 0.0)
	check("kabul anında onay değişmez", near(cm.approval_value(), approval_before))
	var t1: float = cm.state_treasury()
	var gov1: Vector2 = cm.society.government
	cm._apply_action_judgement(1, health, false)
	check("ret: bedel, kayıt ve ideoloji etkisi yok", near(cm.state_treasury(), t1) and cm.country.active_actions().size() == 1 and cm.society.government == gov1)
	check("kararsız öneri varken toplantı sürer", cm.cabinet_stage() == "decide")
	cm._apply_action_judgement(1, fin, true)
	check("başbakan kendi partisinin önerisini de onaylar", cm.country.active_actions().size() == 2)
	check("hepsi sonuçlandı: sonuç ekranı", cm.cabinet_stage() == "reveal")
	cm.tick(CB.REVEAL_SECONDS + 0.1)
	check("toplantı kendiliğinden bitti, tur akıyor", cm.cabinet_stage() == "" and not cm.is_turn_blocked())
	var rec: Dictionary = cm.country.active_actions()[0]
	check("kayıt: kimlik, parti, tur, dönem, bedel, pay", rec["id"] > 0 and rec["party"] == 2 and rec["round"] == cm.round_number
		and rec["term"] == cm.elections_held and near(rec["cost"], edu_action["cost"]) and near(rec["shares"][1] + rec["shares"][2], 1.0) and not rec["shares"].has(3))
	var again := false
	for i in 60:
		cm._open_cabinet()
		again = again or cm.cabinet_desk(edu)["options"].any(func(a): return a["kind"] == edu_action["kind"])
	check("kabul edilen dönem içinde yeniden sunulmaz", not again)
	cm.cabinet = {}

	print("=== 4) PAS, RET, HAZİNE, SÜRE ===")
	new_game()
	meet()
	var before: Dictionary = cm.country.pack().duplicate(true)
	propose([])
	check("bütün bakanlıklar pas: toplantı hemen biter, etki yok", cm.cabinet_stage() == "" and str(before) == str(cm.country.pack()))
	meet()
	propose(["ministry_education", "ministry_health"])
	before = cm.country.pack().duplicate(true)
	for i in 4:
		cm._apply_action_judgement(1, i, false)
	check("bütün öneriler ret: bedelsiz ve etkisiz", cm.cabinet_stage() == "reveal" and str(before) == str(cm.country.pack()))
	meet(0.0)
	propose(["ministry_education"])
	edu = desk_of("ministry_education")
	cm._apply_action_judgement(1, edu, true)
	check("hazine yetmezse kabul edilemez", not cm.can_accept_action(1, edu) and cm.cabinet_desk(edu)["decision"] == "" and cm.country.active_actions().is_empty())
	cm.tick(CB.DECIDE_SECONDS + 0.1)
	check("karar süresi doldu: ret sayılır", cm.cabinet_desk(edu)["decision"] == "timeout" and cm.cabinet_stage() == "reveal" and cm.country.active_actions().is_empty())
	meet()
	cm._apply_action_choice(2, edu, 1)
	cm.tick(CB.DRAFT_SECONDS + 0.1)
	check("seçim süresi doldu: seçmeyen pas geçer, seçilen karara gider", cm.cabinet_stage() == "decide"
		and cm.cabinet_desks().filter(func(d): return d["choice"] == cm.CHOICE_PASS).size() == 3)
	cm.cabinet = {}
	# Kalan bakiye her kabulden sonra denetlenir.
	meet()
	propose(["ministry_education", "ministry_health"])
	health = desk_of("ministry_health")
	cm.economy["treasury"] = float(cm.desk_action(cm.cabinet_desk(edu))["cost"])
	check("ilk öneri karşılanır", cm.can_accept_action(1, edu))
	cm._apply_action_judgement(1, edu, true)
	check("kabulden sonra bakiye sıfır, ikinci kabul edilemez", near(cm.state_treasury(), 0.0) and not cm.can_accept_action(1, health) and cm.can_judge_action(1, health))
	cm.cabinet = {}

	print("=== 5) TUR ETKİLERİ ===")
	new_game()
	meet()
	propose(["ministry_education"])
	# Etkisi bilinen icraat: işçiye destek, işveren zararda.
	edu = desk_of("ministry_education")
	cm.cabinet_desk(edu)["options"][0] = CA.build("ministry_education", "meals", "public", "isci", "", 1)
	cm._apply_action_judgement(1, edu, true)
	cm.cabinet = {}
	cm.society_rounds = true
	var isci: float = cm.satisfaction_of("isci")
	var trend: float = cm.satisfaction_trend("isci")
	var inflation: float = cm.country.indicator("inflation")
	var jobless: float = cm.country.indicator("unemployment")
	var plain: float = cm.satisfaction_trend("ilerici")
	check("etki doğal eğilime eklenir", near(trend - plain, 2.0 * CB.SATISFACTION_STEP), "%.2f / %.2f" % [trend, plain])
	t0 = cm.state_treasury()
	cm.country.advance("")
	check("ulusal etkiler bir kez ve tam işler", near(cm.satisfaction_of("isci"), isci + trend) and near(cm.country.indicator("inflation"), inflation + CB.INFLATION_STEP)
		and near(cm.country.indicator("unemployment"), jobless - 2.0 * CB.UNEMPLOYMENT_STEP))
	cm.country.advance("")
	check("her tur yeniden işler, bedel bir daha alınmaz", near(cm.country.indicator("inflation"), inflation + 2.0 * CB.INFLATION_STEP) and near(cm.state_treasury(), t0))
	# Siyasi etki: kazanç ve kayıp ortaklara aynı payla yazılır.
	var up := {1: voters_of(1, "isci"), 2: voters_of(2, "isci"), 3: voters_of(3, "isci")}
	cm.voter_base[2] = cm.voter_base[1].duplicate()
	var down := {1: voters_of(1, "isveren"), 2: voters_of(2, "isveren"), 3: voters_of(3, "isveren")}
	up[2] = voters_of(2, "isci")
	cm._action_round()
	check("olumlu grup: iki ortak da kazanır", voters_of(1, "isci") > up[1] and voters_of(2, "isci") > up[2])
	check("olumsuz grup: iki ortak da kaybeder", voters_of(1, "isveren") < down[1] and voters_of(2, "isveren") < down[2])
	check("muhalefet olumsuz etkiden kaybetmez", voters_of(3, "isveren") >= down[3] - 0.5)
	var shares_now: Dictionary = cm.country.active_actions()[0]["shares"]
	check("öneren 2 bakanlıkla 3/6, başbakan 3 görevle 3/6", near(shares_now[1], 0.5) and near(shares_now[2], 0.5), str(shares_now))
	# Gerçek tur sonu: etki bir turda bir kez.
	inflation = cm.country.indicator("inflation")
	cm._finish_round()
	check("kabul edildiği turun sonunda işler (tur sonu yolu)", near(cm.country.indicator("inflation"), inflation + CB.INFLATION_STEP), "%.3f" % (cm.country.indicator("inflation") - inflation))

	print("=== 6) HÜKÜMET İDEOLOJİSİ ===")
	new_game()
	cm.society.set_party(1, Ideology.POLES[Ideology.LIBERAL] * 0.6)
	cm.society.set_party(2, Ideology.POLES[Ideology.SOCIAL] * 0.6)
	cm.society.set_party(3, Ideology.POLES[Ideology.CONSERVATIVE] * 0.6)
	cm.start_approval()
	var expected: Vector2 = (cm.ideology_of(1) * 3.0 + cm.ideology_of(2) * 2.0) / 5.0
	check("kuruluş: ortakların görev ağırlıklı ortası", cm.society.government.distance_to(expected) < 0.01, str(cm.society.government))
	var gov: Vector2 = cm.society.government
	var pos := {1: cm.ideology_of(1), 2: cm.ideology_of(2), 3: cm.ideology_of(3)}
	cm._action_round()
	check("ortaklar hükümete kademeli yaklaşır", cm.ideology_of(1).distance_to(gov) < pos[1].distance_to(gov) and cm.ideology_of(2).distance_to(gov) < pos[2].distance_to(gov)
		and cm.ideology_of(1).distance_to(pos[1]) < 0.05 and cm.ideology_of(1).distance_to(gov) > 0.1)
	check("muhalefet ve hükümet yerinde kalır", cm.ideology_of(3) == pos[3] and cm.society.government == gov)
	for i in 400:
		cm.society.shift_government(Ideology.POLES[Ideology.SOCIAL] * 1.4)
		cm.society.pull_partners([1, 2])
	check("konumlar üçgenin içinde kalır", cm.society.government.distance_to(Ideology.clamp_point(cm.society.government)) < 0.001
		and cm.ideology_of(1).distance_to(Ideology.clamp_point(cm.ideology_of(1))) < 0.001 and cm.society.government.is_finite())

	print("=== 7) DÖNEM SONU VE HÜKÜMET DEĞİŞİKLİĞİ ===")
	new_game()
	meet()
	propose(["ministry_education"])
	cm._apply_action_judgement(1, desk_of("ministry_education"), true)
	cm.cabinet = {}
	for pid in mm.players:
		mm.players[pid]["bot"] = pid != 1
	var kept: Dictionary = cm.country.active_actions()[0].duplicate(true)
	# Hükümet düşer: icraat dönem sonuna kadar sürer, sorumluluk eski ortaklarda.
	gm.government = {"pm": 3, "ministry_interior": 3}
	gm.main_gov_peer_id = 3
	check("hükümet değişse de icraat sürer, paylar aynı", cm.country.active_actions().size() == 1 and cm.country.active_actions()[0]["shares"] == kept["shares"])
	cm.early_election_pending = true
	check("erken seçim kararı: son tur", cm.action_rounds_left() == 1)
	var value: float = cm.country.indicator("inflation")
	cm._finish_round()
	check("erken seçim dönemi bitirir", cm.country.active_actions().is_empty() and cm.country.used_actions().is_empty())
	var past: Array = cm.country.record_list(actions_key)
	check("geçmiş saklanır, değişim geri alınmaz", past.size() == 1 and past[0]["status"] == "ended" and past[0]["kind"] == kept["kind"]
		and near(cm.country.indicator("inflation"), value + CA.param_amount(kept, "inflation")))
	check("biten icraatın tur etkisi yok", near(cm.country.action_rate("inflation"), 0.0) and near(cm.country.action_rate("satisfaction", "isci"), 0.0))
	check("seçimden sonra toplantı hükümeti bekler", cm.cabinet_stage() == "")
	# Toplantı sürerken hükümet düşerse dağılır.
	new_game()
	meet()
	gm.government = {}
	gm.main_gov_peer_id = -1
	cm.tick(0.1)
	check("hükümet düşünce toplantı dağılır", cm.cabinet_stage() == "")
	new_game()
	meet()
	cm.remove_player(2)
	gm.remove_player(2)
	mm.players.erase(2)
	pm.parties.erase(2)
	cm.tick(0.1)
	check("ortak ayrılınca bakanlıkları pas sayılır, toplantı sürer", cm.cabinet_stage() == "" or cm.cabinet_desks().filter(func(d): return d["party"] == 2).all(func(d): return d["choice"] == cm.CHOICE_PASS))
	propose([])
	check("kalan parti toplantıyı bitirebilir", cm.cabinet_stage() == "")
	new_game()
	meet()
	mm.players[2]["away"] = true
	mm.away_mode = mm.AWAY_PASSIVE
	if mm.is_passive_away(2):
		cm.tick(0.1)
		check("bağlantısı kopan (pasif) oyuncunun bakanlıkları pas geçer", cm.cabinet_desks().filter(func(d): return d["party"] == 2).all(func(d): return d["choice"] == cm.CHOICE_PASS))
	else:
		check("pasif oyuncu kurulabildi", false)
	mm.away_mode = mm.AWAY_BOT
	cm.cabinet = {}

	print("=== 8) TUR BAŞI ===")
	new_game()
	gm.government = {}
	gm.main_gov_peer_id = -1
	cm._open_cabinet()
	check("hükümet yoksa toplantı yok", cm.cabinet_stage() == "")
	new_game()
	cm.turn_order = [3, 1, 2]
	cm.round_number = 2
	cm._finish_round()
	check("toplantı ilk oyuncudan önce açılır (başbakan ikinci sırada)", cm.cabinet_stage() == "draft" and cm.current_turn_peer_id() == 3 and cm.is_turn_blocked())
	cm.cabinet = {}
	cm.on_block_state_changed(false)
	cm._advance_turn()
	cm.tick(0.1)
	check("aynı turda ikinci toplantı yok", cm.cabinet_stage() == "")
	new_game()
	gm.government = {"pm": 1}
	cm._open_cabinet()
	check("yalnız başbakanlık varsa öneri yok, oyun durmaz", cm.cabinet_stage() == "")
	new_game()
	gm.government = {}
	for post in posts:
		gm.government[post] = 1
	cm.start_approval()
	meet()
	check("tek parti hükümeti: dokuz bakanlık bir partide", cm.cabinet_desks().size() == 9 and cm.cabinet_parties() == [1])
	propose(["ministry_labor"])
	cm._apply_action_judgement(1, desk_of("ministry_labor"), true)
	check("tek parti bütün payı taşır", cm.country.active_actions()[0]["shares"] == {1: 1.0})
	cm.cabinet = {}

	print("=== 9) BOT ===")
	new_game()
	cm.economy["treasury"] = 400.0
	cm._open_cabinet()
	check("bot ortak hemen seçer, insan beklenir", cm.cabinet_stage() == "draft"
		and cm.cabinet_desks().all(func(d): return (d["choice"] == cm.CHOICE_NONE) == (d["party"] == 1)))
	cm.cabinet = {}
	mm.players[1]["bot"] = true
	var picked := 0
	var taken := 0
	var total := 0
	var overdrawn := false
	new_game()
	mm.players[1]["bot"] = true
	mm.players[3]["bot"] = false  # sonuç ekranı kapanmasın
	for i in 60:
		cm.country.records["actions"].clear()
		cm.economy["treasury"] = [30.0, 150.0, 600.0][i % 3]
		cm._open_cabinet()
		for desk in cm.cabinet_desks():
			total += 1
			picked += 1 if desk["choice"] >= 0 else 0
			taken += 1 if desk["decision"] == "approve" else 0
		overdrawn = overdrawn or cm.state_treasury() < 0.0 or (i % 3 == 0 and not cm.country.active_actions().is_empty())
		cm.cabinet = {}
	check("bot hazineyi boşaltmaz, yedek bırakır", not overdrawn)
	check("botlar önerir, bazen pas geçer; başbakan bot bazen reddeder", picked > 0 and picked < total and taken > 0 and taken < picked, "%d masa, %d öneri, %d kabul" % [total, picked, taken])
	new_game()
	for pid in mm.players:
		mm.players[pid]["bot"] = true
	cm._open_cabinet()
	check("izleyen insan yoksa toplantı beklemeden biter", cm.cabinet_stage() == "")

	print("=== 10) KAYIT VE AĞ PAKETİ ===")
	new_game()
	meet()
	propose(["ministry_education", "ministry_health"])
	cm._apply_action_judgement(1, desk_of("ministry_education"), true)
	var state: Dictionary = cm._pack_state(true).duplicate(true)
	check("sicil ayrı üst anahtarda", state.has("country_records") and not state["country"].has("records"))
	var wire: Dictionary = bytes_to_var(var_to_bytes(state))
	var snapshot := str([cm.cabinet["desks"], cm.country.pack(), cm.society.government])
	new_game()
	cm._apply_state(wire)
	check("toplantı, icraatlar ve hükümet konumu geri yüklenir", str([cm.cabinet["desks"], cm.country.pack(), cm.society.government]) == snapshot)
	check("yüklemeden sonra karar verilebilir", cm.can_judge_action(1, desk_of("ministry_health")) and not cm.can_judge_action(1, desk_of("ministry_education")))
	cm._rekey_party(2, 77, 1)
	check("dönen oyuncu: masa, kayıt ve pay yeni kimlikte", cm.cabinet_desks().any(func(d): return d["party"] == 77) and not cm.cabinet_desks().any(func(d): return d["party"] == 2)
		and cm.country.active_actions()[0]["party"] == 77 and cm.country.active_actions()[0]["shares"].has(77))
	state["cabinet"] = {"round": 3, "stage": "draft", "files": []}
	cm._apply_state(state)
	check("eski kayıttaki dosya toplantısı temizlenir", cm.cabinet_stage() == "")
	cm.cabinet = {}

	print("=== 3) GÖREV ONAYI ===")
	cm.society_rounds = false  # pasif oy hareketi ayrı testte (smoke_test_society)
	new_game()
	check("onay %50'den başlar", is_equal_approx(cm.approval_value(), 50.0))
	# Oy değişimi onayı oynatmaz; memnuniyet oynatır.
	cm._add_national(1, -2.0)
	cm._finish_round()
	check("oy kaybı onayı değiştirmez", is_equal_approx(cm.approval_value(), 50.0), "%.1f" % cm.approval_value())
	mood(70.0)
	check("%50 üstü artı yazmaz", is_equal_approx(cm.approval_national(1), 0.0))
	mood(20.0)
	check("%50 altı kayıp yazar", cm.approval_national(1) < 0.0 and cm.approval_national(3) == 0.0)

	print("=== 4) GENSORU ===")
	new_game()
	cm.current_turn_index = 2
	check("çoğunluklu hükümete de gensoru verilebilir", gm.has_majority() and cm.can_censure(3))
	var BB = load("res://scripts/bot_brain.gd")
	gm.formed_round = -5
	mood(40.0)
	check("bot çoğunluklu ve onayı %25 üstü hükümete gensoru vermez", not BB._censure_worth_it(3))
	cm.last_seats = {1: 100, 2: 50, 3: 350}
	check("bot azınlık hükümetine gensoru verir (geçecekse)", BB._censure_worth_it(3))
	cm.last_seats = {1: 250, 2: 100, 3: 150}
	mood(20.0)
	print("    onay %%20, çoğunluk var: bot kararı = %s" % str(BB._censure_worth_it(3)))

	print("=== KABİNE: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit(1 if fails else 0)
