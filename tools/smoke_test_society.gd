extends SceneTree
## SEÇMEN SİSTEMİ (0.0.406): ideoloji üçgeni, tutarlılık, pasif ve aktif oy
## hareketi, katılım, memnuniyet, protesto, seçim hesabı ve kayıt.
##   godot --headless --path . --script res://tools/smoke_test_society.gd
var fails := 0
var mm
var pm
var cm
var gm
## Autoload'lara başvuran sınıflar açılıştan sonra yüklenir.
var model
var rules
const POST_PM := "pm"

func _initialize() -> void:
	call_deferred("run")

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  [%s]  %s%s" % ["OK" if ok else "HATA", label, ("  -> " + detail) if detail != "" else ""])

func near(a: float, b: float, tolerance: float = 0.001) -> bool:
	return absf(a - b) <= tolerance

## Bütün hücrelerde: bağlı seçmen + kararsız = nüfus, hiçbir sayı negatif değil.
func population_error() -> float:
	var worst := 0.0
	for pi in cm._province_ids.size():
		for gi in 8:
			var attached := 0.0
			for pid in cm.voter_base:
				for level in 3:
					var n: float = cm.voter_base[pid][cm._vb_i(pi, gi, level)]
					worst = maxf(worst, -n)
					attached += n
			worst = maxf(worst, attached - cm._vb_count(pi, gi))
			worst = maxf(worst, absf(attached + cm._vb_undecided(pi, gi) - cm._vb_count(pi, gi)))
	return worst

func bots_game(count: int, game_seed: int) -> void:
	cm.set_rng_seed(game_seed)
	seed(game_seed)
	mm.room_code = ""
	mm.players = {}
	pm.parties = {}
	mm.stage = mm.Stage.PARTY_SETUP
	for i in count:
		var id: int = mm.BOT_ID_BASE - i
		mm.players[id] = {"name": "Bot %d" % i, "bot": true}
		pm.add_bot_party(id)
	cm.init_game()

func run() -> void:
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	model = load("res://scripts/voter_model.gd")
	rules = load("res://scripts/move_rules.gd")
	gm.result_hold_seconds = 0.0
	cm.cabinet_meetings = false
	cm.legislature_meetings = false
	cm.disaster_scenes = false
	test_ideology()
	test_model()
	test_start()
	test_moves()
	test_turnout_and_votes()
	test_satisfaction()
	test_save()
	test_visibility()
	test_full_game()
	print("SONUC: %s (%d hata)" % ["GECTI" if fails == 0 else "HATA", fails])
	quit(1 if fails > 0 else 0)

func test_ideology() -> void:
	print("=== 1) İDEOLOJİ ÜÇGENİ ===")
	check("merkez: bağlılık 0, baskın yönelim yok", near(Ideology.commitment(Vector2.ZERO), 0.0) and Ideology.dominant(Vector2.ZERO) == "")
	for id in Ideology.IDS:
		check("köşe: tam bağlılık (%s)" % id, near(Ideology.commitment(Ideology.POLES[id]), 1.0) and Ideology.dominant(Ideology.POLES[id]) == id)
	var inside := true
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 500:
		var p := Ideology.clamp_point(Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)))
		var sum := 0.0
		for id in Ideology.IDS:
			sum += float(Ideology.leans(p)[id])
		inside = inside and Ideology.is_valid(p) and near(sum, Ideology.commitment(p), 0.002)
	check("her nokta üçgenin içinde, eğilimler bağlılığa eşit", inside)
	check("geçersiz konum merkeze düşer", Ideology.is_valid(Ideology.clamp_point(Vector2(NAN, INF))))
	var target: Vector2 = Ideology.POLES[Ideology.LIBERAL]
	var easy := Ideology.approach(Vector2.ZERO, target, 0.05, VoterBalance.VOTER_RESIST).length()
	var far := Ideology.at(Ideology.SOCIAL, 0.8)
	var hard := Ideology.approach(far, target, 0.05, VoterBalance.VOTER_RESIST).distance_to(far)
	check("merkezden uzak seçmen daha zor değişir", hard < easy * 0.5, "%.4f / %.4f" % [hard, easy])
	check("yaklaşma hedefi geçmez", Ideology.approach(target * 0.99, target, 5.0, 0.0).is_equal_approx(target))
	var out := Ideology.at(Ideology.SOCIAL, 0.8)
	var away = model.party_shift(out, Ideology.POLES[Ideology.SOCIAL], 0.05).distance_to(out)
	var back = model.party_shift(out, -Ideology.POLES[Ideology.SOCIAL], 0.05).distance_to(out)
	check("parti uçlaştıkça yavaşlar, merkeze dönebilir", away < back * 0.5 and near(back, 0.05))

func test_model() -> void:
	print("=== 2) FORMÜLLER ===")
	var here := Ideology.at(Ideology.LIBERAL, 0.4)
	var slow := []
	for i in 12:
		slow.append([i, 0.0, 0.01 * i, i + 1])
	check("kademeli kayma tutarlılığı düşürmez", near(model.consistency(slow, Vector2(0, 0.12), 13), 1.0))
	var jump := [[0, -0.3, -0.2, 9], [1, here.x, here.y, 10]]
	check("ani dönüş tutarlılığı düşürür", model.consistency(jump, here, 10) < 0.7, "%.2f" % model.consistency(jump, here, 10))
	check("dönüş eskiyince güven geri gelir", near(model.consistency([[0, -0.3, -0.2, 1], [1, here.x, here.y, 2], [2, here.x, here.y, 3]], here, 12), 1.0))
	check("nötr seçmen ideolojiye bakmaz", near(model.affinity(here, Vector2.ZERO), 0.5))
	var social := Ideology.at(Ideology.SOCIAL, 0.8)
	check("bağlı seçmende yakın parti öne geçer", model.affinity(social, social) > 0.7 and model.affinity(Ideology.at(Ideology.LIBERAL, 0.8), social) < 0.5)
	check("aktif hamle: yakın gruba daha çok, tutarsız partiye daha az", model.active_mult(0.9, 1.0) > model.active_mult(0.2, 1.0) and model.active_mult(0.5, 0.5) < 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var worst := 0.0
	var negative := false
	for i in 3000:
		var cells := {}
		var pull := {}
		var trust := {}
		var free := rng.randf_range(0, 400)
		var total := free
		for pid in rng.randi_range(1, 6):
			cells[pid] = [rng.randf_range(0, 300), rng.randf_range(0, 200), rng.randf_range(0, 100)]
			pull[pid] = rng.randf()
			trust[pid] = rng.randf_range(VoterBalance.CONSISTENCY_MIN, 1.0)
			for n in cells[pid]:
				total += n
		var after = model.passive_step(cells, free, pull, trust, rng.randf_range(0, 100))
		var sum := 0.0
		for pid in after:
			for n in after[pid]:
				sum += n
				negative = negative or n < -0.0001
		worst = maxf(worst, sum - total)
	check("pasif hareket: seçmen üretmez, negatif olmaz (3000 rastgele hücre)", worst < 0.01 and not negative, "fazla %.5f" % worst)
	var equal = model.passive_step({1: [50.0, 20.0, 5.0], 2: [50.0, 20.0, 5.0]}, 100.0, {1: 0.5, 2: 0.5}, {1: 1.0, 2: 1.0})
	check("eşit çekicilikte kimse kazanmaz", near(equal[1][0], 50.0) and near(equal[2][0], 50.0))
	var apart = model.passive_step({1: [50.0, 20.0, 5.0], 2: [50.0, 20.0, 5.0]}, 100.0, {1: 0.7, 2: 0.4}, {1: 1.0, 2: 1.0})
	var won: float = apart[1][0] + apart[1][1] + apart[1][2] - 75.0
	check("yakınlık düşük düzeyde pasif oy getirir", won > 0.0 and won < 5.0, "+%.2f" % won)
	check("uzun süreli yakın destek sadakati artırır", model.loyalty(apart[1]) > 0.0 and apart[1][1] + apart[1][2] > 25.0)

func test_start() -> void:
	print("=== 3) BAŞLANGIÇ ===")
	mm.start_offline("Ben")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true, Ideology.LIBERAL)
	cm.set_rng_seed(5)
	cm.log_to_console = false
	check("oyuncu seçtiği eğilimle başlar", Ideology.dominant(cm.ideology_of(mm.owner_id)) == Ideology.LIBERAL
		and near(Ideology.commitment(cm.ideology_of(mm.owner_id)), VoterBalance.PARTY_START, 0.01))
	check("her partinin eğilimi var", cm._vb_parties().all(func(p): return Ideology.dominant(cm.ideology_of(p)) != ""))
	check("bütün seçmen grupları nötr", Array(cm.society.voters).all(func(v): return v == 0.0))
	check("il × grup × 2 konum", cm.society.voters.size() == cm._province_ids.size() * 16)
	check("memnuniyet grup başına tek değer", cm.country.satisfaction.size() == 8)
	check("nüfus korunur", population_error() < 0.05, "%.4f" % population_error())
	check("geçersiz eğilim reddedilir", not pm.is_valid_leaning("anarsist"))

func test_moves() -> void:
	print("=== 4) HAMLELER ===")
	var me: int = mm.owner_id
	var pid: int = cm.party_of(me)
	var province := String(cm._province_ids[0])
	cm.organizations[province] = {pid: 2}
	var before: Vector2 = cm.ideology_of(pid)
	var cell: Vector2 = cm.voter_ideology("isci", province)
	var other: Vector2 = cm.voter_ideology("isci", String(cm._province_ids[1]))
	var held: float = cm.voter_total(pid, province)
	var preview: Dictionary = rules.preview(TurnPhases.MITING, me, {"province": province, "tier": 0, "focus": ["isci"]})["changes"]
	cm._apply_miting_positioning(me, province, ["isci"], cm.miting_tier_mult(0))
	check("işçi mitingi partiyi sosyal demokrat yöne kaydırır", Ideology.leans(cm.ideology_of(pid))[Ideology.SOCIAL] > Ideology.leans(before)[Ideology.SOCIAL]
		or Ideology.leans(cm.ideology_of(pid))[Ideology.LIBERAL] < Ideology.leans(before)[Ideology.LIBERAL])
	check("ön izleme gerçek kaymayla aynı", cm.ideology_of(pid).is_equal_approx(preview["to"]))
	check("ildeki grup partiye yaklaşır", cm.voter_ideology("isci", province).distance_to(cm.ideology_of(pid)) < cell.distance_to(cm.ideology_of(pid)))
	check("başka ilin seçmeni değişmez", cm.voter_ideology("isci", String(cm._province_ids[1])).is_equal_approx(other))
	check("miting oy kazandırır", cm.voter_total(pid, province) > held)
	check("mitingden sonra nüfus korunur", population_error() < 0.05, "%.4f" % population_error())
	var from: Vector2 = cm.ideology_of(pid)
	cm.society.shift_party(pid, Ideology.POLES[Ideology.SOCIAL] * 0.0225, 0.0225)
	check("yasa mitingden daha çok kaydırır", cm.ideology_of(pid).distance_to(from) > from.distance_to(before))
	var still: PackedFloat32Array = cm.society.voters.duplicate()
	cm._society_round()
	check("müdahale yoksa seçmenin konumu korunur", cm.society.voters == still)
	check("tur sonunda nüfus korunur", population_error() < 0.05, "%.4f" % population_error())

func test_turnout_and_votes() -> void:
	print("=== 5) KATILIM VE SEÇİM ===")
	var state: Dictionary = cm.vb_election_state()
	var ok := true
	var split := true
	for id in state:
		var p: Dictionary = state[id]
		var attached := 0.0
		for pid in p["attached"]:
			attached += float(p["attached"][pid])
		ok = ok and near(attached + float(p["undecided"]), float(cm.province_profile(id)["_electorate"]), 0.5)
		var votes := 0.0
		for pid in p["votes"]:
			votes += float(p["votes"][pid]) + float(p["undecided_votes"].get(pid, 0.0))
		split = split and near(votes, float(p["cast"]), 0.5) and float(p["cast"]) <= attached + float(p["undecided"])
	check("her ilde bağlı + kararsız = seçmen", ok)
	check("partilere giden oylar = sandığa giden seçmen", split)
	var low = model.attached_turnout(0, 0.0, 0.0)
	check("sadakat, kampanya ve memnuniyet katılımı artırır, afet azaltır", model.attached_turnout(2, 0.0, 0.0) > low
		and model.attached_turnout(0, model.campaign_turnout(4.0, 2), 0.0) > low
		and model.condition_turnout(90.0, false) > 0.0 and model.condition_turnout(50.0, true) < 0.0)
	check("katılım sınırlar içinde", model.attached_turnout(2, 5.0, 5.0) <= VoterBalance.TURNOUT_MAX and model.undecided_turnout(-5.0, 0.0) >= VoterBalance.TURNOUT_MIN)
	cm._hold_election(cm.round_number, false)
	var sum := 0.0
	for pid in cm.last_vote_shares:
		sum += float(cm.last_vote_shares[pid])
	var seats := 0
	for pid in cm.last_seats:
		seats += int(cm.last_seats[pid])
	var expected := 0
	for id in cm._province_ids:
		expected += cm.province_seat_count(id)
	expected += ElectionModel.NATIONAL_LIST_SEATS
	check("ulusal oyların toplamı %100", near(sum, 100.0, 0.05), "%.3f" % sum)
	check("bütün vekiller dağıtıldı", seats == expected, "%d / %d" % [seats, expected])
	check("katılım kaydedildi", cm.last_turnout > 30.0 and cm.last_turnout < 97.0, "%.1f" % cm.last_turnout)

func test_satisfaction() -> void:
	print("=== 6) MEMNUNİYET VE PROTESTO ===")
	var s = cm.society
	var c = cm.country
	c.effects = []
	var start: float = c.satisfaction_of("isci")
	c.advance("")
	check("karşılanmayan talep memnuniyeti azaltır", c.satisfaction_of("isci") < start)
	var value: float = c.satisfaction_of("isci")
	var opposite: float = c.satisfaction_of("isveren")
	var trend: float = c.satisfaction_trend("isci", "")
	cm.add_social_effect("isci", 12.0, 3)
	cm.add_social_effect("isveren", -12.0, 3)
	c.advance("")
	var first: float = c.satisfaction_of("isci")
	c.advance("")
	check("süren etki kademeli memnun eder", first > value and c.satisfaction_of("isci") > first and trend < 0.0)
	check("olumsuz etki düşürür", c.satisfaction_of("isveren") < opposite)
	for i in 200:
		cm.add_social_effect("genc", 50.0, 2)
		cm.add_social_effect("emekli", -50.0, 2)
		c.advance("")
	check("değer 0..100 arasında kalır", c.satisfaction_of("genc") <= 100.0 and c.satisfaction_of("emekli") >= 0.0)
	cm.add_social_effect("isci", NAN, 2)
	check("geçersiz etki reddedilir", c.effects.all(func(e): return is_finite(float(e["amount"]))))
	c.effects = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for group in VoterGroups.GROUP_IDS:
		c.satisfaction[group] = 60.0
	var quiet := true
	for i in 100:
		quiet = quiet and s.roll_protests(c, rng, {}, 1).is_empty()
	check("memnun ülkede protesto yok", quiet)
	c.satisfaction["emekli"] = 0.0
	gm.government = {POST_PM: cm.party_ids()[0]}
	gm.main_gov_peer_id = cm.party_ids()[0]
	gm.phase = gm.Phase.GOVERNING
	cm.start_approval()
	var seen := 0
	var dense := true
	var shares := {}
	for id in cm._province_ids:
		shares[id] = VoterGroups.share(cm.province_profile(id), "emekli")
	var ranked: Array = shares.values()
	ranked.sort()
	ranked.reverse()
	for i in 40:
		cm.approval["pending"] = []
		cm._roll_protests()
		for protest in s.protests:
			seen += 1
			dense = dense and protest["group"] == "emekli" and float(shares[protest["province"]]) >= float(ranked[VoterBalance.PROTEST_PROVINCES - 1]) - 0.0001
			dense = dense and (cm.approval["pending"] as Array).any(func(item): return float(item["amount"]) < 0.0)
	check("düşük memnuniyet protesto çıkarır", seen > 20, "%d / 40" % seen)
	check("protesto grubun yoğun olduğu ilde, görev onayını düşürür", dense)
	s.protests = []

func test_save() -> void:
	print("=== 7) KAYIT ===")
	var packed: Dictionary = cm._pack_state(true)
	var parties: Dictionary = cm.society.parties.duplicate()
	var voters: PackedFloat32Array = cm.society.voters.duplicate()
	var satisfaction: Dictionary = cm.country.satisfaction.duplicate()
	var copy: Dictionary = bytes_to_var(var_to_bytes(packed))
	cm.society.reset(cm._province_ids.size())
	cm.country.reset()
	cm._apply_state(copy)
	check("ideoloji ve memnuniyet kayıttan aynen döner", cm.society.parties == parties and cm.society.voters == voters and cm.country.satisfaction == satisfaction)
	copy.erase("society")
	copy.erase("country")
	cm._apply_state(copy)
	cm._vb_ensure()
	check("eski kayıt: seçmen nötr, partiler eğiliminde", Array(cm.society.voters).all(func(v): return v == 0.0)
		and cm._vb_parties().all(func(p): return cm.society.parties.has(p)) and cm.country.satisfaction.size() == 8)

func test_visibility() -> void:
	print("=== 8) GÖRÜNÜRLÜK ===")
	var me: int = mm.owner_id
	var rival := -1
	for pid in cm.party_ids():
		if int(pid) != cm.party_of(me):
			rival = int(pid)
	cm.polls = {}
	check("kendi desteği ve sadakati görünür", cm.visible_group_votes(me, cm.party_of(me)).size() == 8 and cm.visible_loyalty(me, cm.party_of(me)) >= 0.0)
	check("anket yokken rakip bilinmez", cm.visible_group_votes(me, rival).is_empty() and cm.visible_loyalty(me, rival) < 0.0)
	cm.polls[me] = {"round": cm.round_number, "parties": cm.national_poll_snapshot(me)}
	check("anketten sonra görünür", cm.visible_group_votes(me, rival).size() == 8 and cm.visible_loyalty(me, rival) >= 0.0)
	var public: Dictionary = cm._public_state(cm._pack_state(true))
	check("yayında taban yok, ideoloji var", not public.has("voter_base") and not public.has("election_groups") and public.has("society"))
	cm.polls = {}

func test_full_game() -> void:
	print("=== 9) BOTLARLA TAM OYUN ===")
	var brain = load("res://scripts/bot_brain.gd")
	var bm = root.get_node("BotManager")
	bots_game(5, 21)
	cm.log_to_console = false
	var worst := 0.0
	var bad_share := 0.0
	var moved := 0.0
	var start: Dictionary = cm.society.parties.duplicate()
	var last := -1
	var acts := 0
	var seen := -1
	var t0 := Time.get_ticks_msec()
	while not cm.game_finished and Time.get_ticks_msec() - t0 < 70000:
		if cm.round_number != seen:
			seen = cm.round_number
			worst = maxf(worst, population_error())
			if not cm.last_vote_shares.is_empty():
				var sum := 0.0
				for v in cm.last_vote_shares.values():
					sum += float(v)
				bad_share = maxf(bad_share, absf(sum - 100.0))
			for pid in cm.society.parties:
				moved = maxf(moved, (cm.society.party(pid) as Vector2).distance_to(start.get(pid, Vector2.ZERO)))
		if gm.phase == gm.Phase.VOTING:
			for b in gm.eligible_voter_ids():
				if not gm.has_voted(b):
					gm._apply_vote(b, brain.choose_vote(b))
					break
			continue
		if gm.phase == gm.Phase.FORMING:
			gm._apply_government_proposal(gm.mandate_peer_id(), brain.build_government(gm.mandate_peer_id()))
			if gm.phase == gm.Phase.FORMING:
				gm.tick(9999.0)
			continue
		if cm.is_turn_blocked():
			cm.tick(5.0)
			gm.tick(5.0)
			continue
		var bot: int = cm.current_turn_peer_id()
		if bot != last:
			last = bot
			acts = 0
		var done: Dictionary = bm.do_action(bot) if acts < 12 else {}
		acts += 1
		if done.is_empty():
			cm._apply_pass(bot, true)
	check("oyun sona erdi", cm.game_finished, "tur %d" % cm.round_number)
	check("her turda nüfus korundu", worst < 0.1, "%.4f" % worst)
	check("her seçimde oylar %100", bad_share < 0.05, "%.4f" % bad_share)
	check("partiler ideolojik olarak hareket etti", moved > 0.1, "%.2f" % moved)
	check("bütün konumlar geçerli", cm.society.parties.values().all(func(p): return Ideology.is_valid(p)))
