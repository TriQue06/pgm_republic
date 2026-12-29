extends SceneTree
## SEÇİM DÖNGÜSÜ, DÖNEM KİLİTLERİ, TUR AŞAMALARI, GEÇMİŞ ve ESKİ KAYIT testi.
## Sonunda botlar hiçbir kurala elle dokunulmadan oyunu baştan sona oynar.
##   godot --headless --path . -s res://tools/smoke_test_turn_phases.gd

var mm
var pm
var cm
var gm
var bm
var brain
var move_rules  # otomatik yüklemelere bağlı: çalışırken yüklenir
var cp
var fails := 0
var stages: Array = []
var periods: Array = []

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func _new_game(count: int) -> void:
	mm.start_offline("Deneme")
	mm.players = {}
	pm.parties = {}
	pm.politicians = {}
	for i in 4:
		mm.players[i + 1] = {"name": "Bot %d" % i, "bot": i != 0}
		pm.parties[i + 1] = {"name": "Parti %d" % i, "icon_index": i, "icon_color": Color.WHITE,
			"bg_color": Color.RED, "groups": VoterGroups.neutral_affinities(), "ready": true}
	mm.set_game_length(2.5, count)
	cm.init_game()
	gm.result_hold_seconds = 0.0
	mm.stage = mm.Stage.IN_GAME

## Bir oyuncunun adımı: oylama, hükümet kurma ya da sıra.
func _step(state: Dictionary) -> void:
	if gm.phase == gm.Phase.VOTING:
		for bot in gm.eligible_voter_ids():
			if not gm.has_voted(bot):
				gm._apply_vote(bot, brain.choose_vote(bot))
				return
		return
	if gm.phase == gm.Phase.FORMING:
		var holder: int = gm.mandate_peer_id()
		gm._apply_government_proposal(holder, brain.build_government(holder))
		if gm.phase == gm.Phase.FORMING:
			gm.tick(GameRules.FORMATION_TIMEOUT + 100.0)
		return
	if cm.cabinet_stage() != "":
		cm.tick(100.0)
		return
	var bot: int = cm.current_turn_peer_id()
	if bot != state.get("last", -1):
		state["last"] = bot
		state["n"] = 0
	var done: Dictionary = bm.do_action(bot) if int(state["n"]) < 12 else {}
	state["n"] = int(state["n"]) + 1
	if done.is_empty():
		cm._apply_pass(bot, true)
		state["n"] = 0

func _initialize() -> void:
	# Betik hatası testi asılı bırakmasın.
	create_timer(110.0).timeout.connect(func():
		print("[HATA] sure doldu")
		quit(1))
	await process_frame
	await process_frame
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	cm.disaster_scenes = false  # turlar elle döner, kriz ekranı beklemesin (bkz. smoke_test_disaster)
	gm = root.get_node("GovernmentManager")
	bm = root.get_node("BotManager")
	cp = root.get_node("CardPresets")
	brain = load("res://scripts/bot_brain.gd")
	move_rules = load("res://scripts/move_rules.gd")
	bm.set_process(false)
	cm.set_process(false)
	gm.set_process(false)
	cm.fixed_map_seed = 1950
	cm.round_stage_changed.connect(func(stage, r): stages.append([stage, r]))
	cm.period_changed.connect(func(p): periods.append([p, cm.round_number]))

	print("=== 1) TAKVIM ===")
	_new_game(6)
	var seen: Array = []
	for r in range(1, 11):
		seen.append("%d%s" % [TurnPhases.turn_in_term(r), "y" if TurnPhases.period(r) == TurnPhases.LEGISLATIVE else "k"])
	check("her donem 3 yasama + 2 kampanya", seen == ["1y", "2y", "3y", "4k", "5k", "1y", "2y", "3y", "4k", "5k"], str(seen))
	check("secim 5. ve 10. turun sonunda", GameRules.is_election_round(5) and GameRules.is_election_round(10)
		and not GameRules.is_election_round(4) and GameRules.next_election_round(6) == 10)
	check("varsayilan oyun 30 tur", GameRules.MAX_ROUNDS == 30, str(GameRules.MAX_ROUNDS))
	mm.set_game_length(4.0, 6)
	check("lobi araligi degistiremez", GameRules.ELECTION_INTERVAL == 5)
	check("oyun basinda asama: hamleler", cm.round_stage == cm.STAGE_MOVES and stages.slice(-2) == [["round_start", 1], ["moves", 1]], str(stages))
	GameRules.set_election_anchor(7)
	check("erken secimden sonra dongu bastan", TurnPhases.turn_in_term(8) == 1 and TurnPhases.turn_in_term(12) == 5 and GameRules.is_election_round(12))
	GameRules.set_election_anchor(0)

	print("=== 2) DONEM KILITLERI ===")
	cm.turn_order = [1, 2, 3, 4]
	cm.current_turn_index = 0
	var home := String(cm._province_ids[0])
	var other := String(cm._province_ids[1])
	cm.organizations = {home: {1: 1}}
	cm.funds[1] = 500.0
	for r in range(1, 6):
		cm.round_number = r
		var leg: bool = r <= 3
		check("%d. tur: teskilat %s, miting %s" % [r, "acik" if leg else "kilitli", "kilitli" if leg else "acik"],
			cm.can_build_organization(1, other) == leg and cm.can_miting(1, home) != leg)
	cm.round_number = 2
	var money: float = cm.funds[1]
	cm._apply_miting_move(1, home)
	check("kilitli miting host'ta reddedilir, para gitmez", is_equal_approx(cm.funds[1], money))
	var why: String = move_rules.block_reason(TurnPhases.MITING, 1, {"province": home})
	check("nedeni yazar", why == TurnPhases.lock_reason(TurnPhases.MITING, 2) and why != "", why)
	cm.organizations[home][1] = 2
	check("destansi teskilat karti yasamada acik", cm.can_play_card(1, cp.EPIC_ORGANIZATION, -1, home))
	cm.round_number = 4
	cm._apply_organization(1, other)
	check("kilitli teskilat host'ta reddedilir", cm.organization_level(other, 1) == 0 and is_equal_approx(cm.funds[1], money))
	check("destansi teskilat karti kampanyada kilitli", not cm.can_play_card(1, cp.EPIC_ORGANIZATION, -1, home))
	check("tabloda olmayan faaliyet serbest", TurnPhases.is_allowed("invest", 2) and TurnPhases.is_allowed("invest", 4))

	print("=== 3) ON IZLEME DURUMU DEGISTIRMEZ ===")
	cm.round_number = 1
	var before := var_to_bytes(cm._pack_state(true))
	var p: Dictionary = move_rules.preview(TurnPhases.ORGANIZATION, 1, {"province": other})
	cm.round_number = 4
	var q: Dictionary = move_rules.preview(TurnPhases.MITING, 1, {"province": home, "focus": ["isci"]})
	cm.round_number = 1
	check("durum ayni", var_to_bytes(cm._pack_state(true)) == before)
	check("miting on izlemesi grup kazanci verir", bool(q["ok"]) and not (q["changes"]["group_gains"] as Array).is_empty())
	cm._apply_organization(1, other)
	check("teskilat on izlemesi sonucla ayni", bool(p["ok"]) and is_equal_approx(cm.funds[1], float(p["funds_after"]))
		and cm.organization_level(other, 1) == int(p["changes"]["level_after"]))
	var last: Dictionary = cm.action_history[-1]
	check("hamle gecmise yazildi", last["kind"] == TurnPhases.ORGANIZATION and last["peer"] == 1 and last["province"] == other and last["round"] == 1, str(last))
	check("gecmis aga gitmez", not cm._pack_state(true).has("action_history"))

	print("=== 4) MECLIS ASAMASI ===")
	var law := String(cp.law_type("isci"))
	check("meclis yokken yasa siraya alinmaz", not cm.queue_parliament_vote(1, law))
	cm.last_seats = {1: 150, 2: 200, 3: 100, 4: 50}
	cm.election_seats = cm.last_seats.duplicate()
	cm.last_election_round = 5
	cm.round_number = 9
	check("kampanyada meclis asamasi yok", not cm.queue_parliament_vote(1, law))
	cm.round_number = 7
	gm._set_phase(gm.Phase.GOVERNING)
	gm.government = {"pm": 2}
	check("iki yasa siraya alinir", cm.queue_parliament_vote(1, law) and cm.queue_parliament_vote(2, law))
	stages.clear()
	for peer in [1, 2, 3, 4]:
		cm._apply_pass(peer)
	check("herkes oynayinca oylama acilir, tur bekler", gm.is_voting() and cm.round_number == 7 and cm.round_stage == cm.STAGE_PARLIAMENT)
	check("oylama surerken kimse hamle yapamaz", not cm.can_choose_main_action(cm.current_turn_peer_id()))
	var votes := 0
	while gm.is_voting() and votes < 20:
		for voter in gm.eligible_voter_ids():
			if not gm.has_voted(voter):
				gm._apply_vote(voter, gm.VOTE_YES)
				votes += 1
				break
	check("iki oylama bitince yeni tur", cm.round_number == 8 and cm.parliament_queue.is_empty() and votes == 6, "tur %d, oy %d" % [cm.round_number, votes])
	check("asama sirasi", stages == [["parliament", 7], ["round_end", 7], ["round_start", 8], ["moves", 8]], str(stages))
	check("iki karar gecmiste", cm.action_history.filter(func(e): return e["kind"] == "decision" and e["round"] == 7).size() == 2)

	print("=== 5) ESKI KAYIT (2 yilda bir, 6 secim) ===")
	_new_game(6)
	var save_game = load("res://scripts/save_game.gd")
	cm.round_number = 10
	cm.last_election_round = 8
	var old: Dictionary = bytes_to_var(var_to_bytes(save_game._collect()))
	old["mm"]["election_interval"] = 2.0
	old["rules"]["election_anchor"] = 4
	for key in ["income_deferred", "round_stage", "parliament_queue", "action_history"]:
		old["cm_host"].erase(key)
	save_game.apply(bytes_to_var(var_to_bytes(old)))
	# Eski takvim: 12, 16, 20, 24 = 4 secim kaldi.
	check("kalan 4 secim korunur, 5'er tur", cm.remaining_elections() == 4 and cm.next_election_round() == 13 and GameRules.MAX_ROUNDS == 28,
		"kalan %d sonraki %d son %d" % [cm.remaining_elections(), cm.next_election_round(), GameRules.MAX_ROUNDS])
	check("donem sirasi: son secimden sonraki 2. tur", TurnPhases.turn_in_term(cm.round_number) == 2)
	old["cm"]["round"] = 25
	old["cm_host"]["final_election_pending"] = true
	save_game.apply(bytes_to_var(var_to_bytes(old)))
	check("son secimi yapilmis kayit uzamaz", cm.remaining_elections() == 0 and GameRules.MAX_ROUNDS == 24 and cm.final_election_pending)

	print("=== 6) BOTLAR OYUNU BASTAN SONA OYNAR (4 secim, 20 tur) ===")
	_new_game(4)
	stages.clear()
	periods.clear()
	var state := {}
	var steps := 0
	var started := Time.get_ticks_msec()
	while not cm.game_finished and steps < 20000 and Time.get_ticks_msec() - started < 80000:
		steps += 1
		_step(state)
	check("oyun bitti", cm.game_finished, "tur %d, %d adim, %d sn" % [cm.round_number, steps, (Time.get_ticks_msec() - started) / 1000])
	check("en az 4 secim yapildi", cm.elections_held >= 4, str(cm.elections_held))
	var elections: Array = cm.action_history.filter(func(e): return e["kind"] == "election")
	var normal: Array = elections.filter(func(e): return not e["early"]).map(func(e): return e["round"])
	print("  secim turlari: ", elections.map(func(e): return "%d%s" % [e["round"], "e" if e["early"] else ""]))
	check("gecmisteki secimler sayacla ayni", elections.size() == cm.elections_held)
	# Her hamlenin donemi, o turdaki takvime gore (secimler gecmisten okunur).
	var ends: Array = elections.map(func(e): return int(e["round"]))
	var wrong: Array = []
	var orgs := 0
	var rallies := 0
	for e in cm.action_history:
		if not e["kind"] in [TurnPhases.ORGANIZATION, TurnPhases.MITING]:
			continue
		var start := 0
		for end in ends:
			if end < int(e["round"]):
				start = end
		var in_term := int(e["round"]) - start
		if e["kind"] == TurnPhases.ORGANIZATION:
			orgs += 1
		else:
			rallies += 1
		if (e["kind"] == TurnPhases.ORGANIZATION) != (in_term <= 3):
			wrong.append([e["round"], e["kind"]])
	check("botlar kilitlere uydu", wrong.is_empty() and orgs > 0 and rallies > 0, "%d teskilat, %d miting, hatali %s" % [orgs, rallies, str(wrong)])
	check("olagan secim hep 5. turda", normal.all(func(r):
		var i := ends.find(r)
		return int(r) - (int(ends[i - 1]) if i > 0 else 0) == 5))
	check("kampanya ilk kez 4. turda basladi", periods.size() > 0 and periods[0] == [TurnPhases.CAMPAIGN, 4], str(periods.slice(0, 3)))
	var starts: Array = stages.filter(func(s): return s[0] == "round_start").map(func(s): return s[1])
	check("her tur bir kez basladi", starts == range(2, starts.size() + 2) , str(starts))
	print("SONUC: %s" % ("TEMIZ" if fails == 0 else "%d HATA" % fails))
	quit(1 if fails > 0 else 0)
