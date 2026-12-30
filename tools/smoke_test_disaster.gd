extends SceneTree
## AFET testleri (yerel mod, RPC yok): bölge büyüklükleri ve komşuluk; gereken
## yardım ve koalisyon payları; hazine / kasa sınırları; sürelerin bitişi;
## seçimde eksik yardımın bedeli; kriz ekranının akışı (herkes karar verince
## kapanır, süre dolar, botlar); dönem başına afet sınırı; kayıt; bot kararı.
##   godot --headless --path . --script res://tools/smoke_test_disaster.gd

var mm
var pm
var cm
var gm
var fails := 0
var D
var BB
var gmap

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

## 1 başbakan, 2 ortak, 3 muhalefet.
func new_game() -> void:
	mm.players = {}
	pm.parties = {}
	var cores := {1: ["isveren", "dindar"], 2: ["isci", "milliyetci"], 3: ["genc", "ilerici"]}
	for peer_id in cores.keys():
		mm.players[peer_id] = {"name": "Lider%d" % peer_id}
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
	cm.election_seats = cm.last_seats.duplicate()
	cm.last_election_round = 1  # afet ilk seçimden sonra çıkar (kampanya dönemi afetsiz)
	gm.government = {"pm": 1, "deputy_pm": 2}
	gm.main_gov_peer_id = 1
	gm._set_phase(gm.Phase.GOVERNING)
	cm.funds = {1: 200.0, 2: 200.0, 3: 200.0}
	cm.agenda = {}
	cm.crisis = {}

func give_turn(peer_id: int) -> void:
	cm.current_turn_index = cm.turn_order.find(peer_id)

func connected(region: Array) -> bool:
	var seen := {String(region[0]): true}
	var stack: Array = [String(region[0])]
	var nb: Dictionary = gmap.neighbors()
	while not stack.is_empty():
		var p := String(stack.pop_back())
		for n in nb.get(p, []):
			if region.has(String(n)) and not seen.has(String(n)):
				seen[String(n)] = true
				stack.append(String(n))
	return seen.size() == region.size()

func _initialize() -> void:
	load("res://scripts/bot_brain.gd").skill_variance = false
	await process_frame
	await process_frame
	D = load("res://scripts/disaster.gd")
	BB = load("res://scripts/bot_brain.gd")
	gmap = root.get_node("GameMap")
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	cm.fixed_map_seed = 1950
	mm.room_code = ""
	gm.result_hold_seconds = 0.0
	GameRules.configure(2.5, 12)

	print("=== 1) BÖLGELER ===")
	new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var ids: Array = gmap.province_ids()
	var sizes_ok := true
	var connected_ok := true
	for kind in D.KINDS:
		for i in 40:
			var region: Array = D.pick_region(kind, rng, ids)
			var lim: Array = D.SIZES[kind]
			if region.size() < int(lim[0]) or region.size() > int(lim[1]):
				# Komşusu az bir ilde bölge küçük kalabilir; en az 1 il şart.
				if region.is_empty() or region.size() > int(lim[1]):
					sizes_ok = false
			if not connected(region):
				connected_ok = false
	check("bölge büyüklükleri (sel/kayma/çığ 1, yangın 2-3, deprem 3-5)", sizes_ok)
	check("bölgeler komşu illerden oluşur", connected_ok)
	var quake_sizes := {}
	for i in 60:
		quake_sizes[D.pick_region("deprem", rng, ids).size()] = true
	check("deprem çoğunlukla birkaç il", quake_sizes.has(3) or quake_sizes.has(4) or quake_sizes.has(5), str(quake_sizes.keys()))

	_aid_tests()
	_deadline_tests()
	_scene_tests()
	_limit_tests()
	_bot_tests()
	print("")
	if fails == 0:
		print("AFET TESTLERİ: HEPSİ GEÇTİ")
	else:
		print("AFET TESTLERİ: %d HATA" % fails)
	quit(1 if fails > 0 else 0)

func total(peer_id: int) -> float:
	return cm.voter_total(peer_id)

## Payların toplamı gereken yardıma eşit olsun: {parti: pay}.
func dues(entry: Dictionary) -> Dictionary:
	var out := {}
	var shares: Dictionary = cm.disaster_shares(entry)
	for pid in shares.keys():
		out[pid] = float(shares[pid]["due"])
	return out

func _aid_tests() -> void:
	print("=== 2) GEREKEN YARDIM VE ÖDEME ===")
	new_game()
	give_turn(3)
	check("afet yokken yardım yapılamaz", not cm.can_aid(3))
	var region: Array = cm.start_disaster("deprem")
	var entry: Dictionary = cm.active_disaster()
	check("gereken yardım il sayısına göre", is_equal_approx(float(entry["need"]), 50.0 * region.size()), str(entry["need"]))
	var due: Dictionary = dues(entry)
	check("payı yalnız hükümet ortakları üstlenir, toplam gerekene eşit",
		due.size() == 2 and due.has(1) and due.has(2) and is_equal_approx(due[1] + due[2], float(entry["need"])) and due[1] > due[2] and due[2] > 0.0, str(due))
	check("muhalefet devlet hazinesini kullanamaz", not cm.can_aid(3, 0.0, 20.0)
		and cm.aid_block_reason(3, 0.0, 20.0).contains("hazine"))
	check("en az 5 milyon", not cm.can_aid(3, 0.0, 0.0) and not cm.can_aid(3, 3.0, 0.0))
	check("5 milyon adımı", not cm.can_aid(3, 12.0, 0.0))
	var purse: float = cm.funds_of(3)
	var state_purse: float = cm.state_treasury()
	for bad in [[-1000.0, 0.0], [0.0, -1000.0], [-1000.0, 1100.0], [NAN, 0.0], [-INF, 0.0], [INF, 0.0], [0.0, NAN], [0.0, INF]]:
		for who in [3, 1]:
			give_turn(who)
			cm._apply_aid_move(who, bad[0], bad[1])
	cm._apply_aid_move(3, 10.0, 0.0, 999)
	check("negatif, geçersiz tutar ve olmayan afet kasaya ve hazineye dokunmaz",
		is_equal_approx(cm.funds_of(3), purse) and is_equal_approx(cm.funds_of(1), 200.0) and is_equal_approx(cm.state_treasury(), state_purse), str(cm.funds_of(3)))
	give_turn(3)
	var outside := ""
	for province_id in cm._province_ids:
		if not region.has(province_id):
			outside = String(province_id)
			break
	var before := {}
	for province_id in region + [outside]:
		before[province_id] = cm.voter_total(3, String(province_id))
	cm._apply_aid_move(3, 40.0, 0.0)
	check("gönüllü yardım kasadan düşer", is_equal_approx(cm.funds_of(3), 160.0), str(cm.funds_of(3)))
	check("bütün afet illerinde ve ülkede oy getirir", (region + [outside]).all(func(p): return cm.voter_total(3, String(p)) > float(before[p])))
	check("muhalefetin yardımı hükümetin borcunu azaltmaz", is_equal_approx(cm.disaster_need_left(entry), float(entry["need"])))
	check("aynı afete ikinci yardım daha az getirir", D.local_gain(40.0, 80.0, region.size()) < D.local_gain(0.0, 40.0, region.size()))
	give_turn(1)
	var treasury: float = cm.state_treasury()
	var quota: float = cm.state_quota(1)
	var voters := total(1)
	cm._apply_aid_move(1, 0.0, 30.0)
	check("hükümet devlet hazinesinden öder; hazine ve kota düşer", is_equal_approx(cm.state_treasury(), treasury - 30.0)
		and is_equal_approx(cm.state_quota(1), quota - 30.0) and is_equal_approx(cm.funds_of(1), 200.0))
	check("hazineden yardım oy getirmez, borcu kapatır", is_equal_approx(total(1), voters) and is_equal_approx(cm.disaster_need_left(entry), float(entry["need"]) - 30.0))
	cm._apply_aid_move(1, 20.0, 0.0)
	check("hükümetin kasadan yardımı da borçtan düşer ve oy getirir", is_equal_approx(cm.funds_of(1), 180.0)
		and is_equal_approx(cm.disaster_need_left(entry), float(entry["need"]) - 50.0) and total(1) > voters)
	check("kotadan fazlası ödenemez", not cm.can_aid(1, 0.0, D.snap_amount(cm.state_quota(1)) + 5.0))
	cm.economy["treasury"] = 5000.0
	cm.economy["quota_round"] = -1
	check("gerekenden fazlası hazineden ödenemez", not cm.can_aid(1, 0.0, cm.disaster_need_left(entry) + 5.0) and cm.can_aid(1, 0.0, cm.disaster_need_left(entry)))
	give_turn(2)
	check("kriz ekranı kapalıyken sıra başkasındaysa yardım yok", not cm.can_aid(3, 10.0, 0.0))
	print("=== 3) KAYIT ===")
	var packed: Dictionary = bytes_to_var(var_to_bytes(cm._pack_state(false)))
	var saved: Dictionary = entry.duplicate(true)
	cm.disaster = {}
	cm._apply_state(packed)
	check("afet, ödemeler ve borç durumla taşınır", cm.active_disaster() == saved)
	packed["disaster"] = {"next_id": 4, "active": {"id": 3, "kind": "sel", "provinces": [outside], "round": cm.round_number, "aid": {3: 10.0}}}
	cm._apply_state(packed)
	check("eski kayıttaki afet açılır (borçsuz)", cm.has_disaster() and is_equal_approx(cm.disaster_aid_of(3), 10.0) and cm.disaster_need_left(cm.active_disaster()) == 0.0)
	packed["disaster"] = {"active": {}}
	cm._apply_state(packed)
	check("eski kayıtta afet yoksa boş", not cm.has_disaster())

func _start_quake() -> Dictionary:
	new_game()
	cm.disaster_scenes = false
	cm.cabinet_meetings = false
	cm.legislature_meetings = false
	cm.start_disaster("deprem", cm._province_ids.slice(0, 4))
	return cm.active_disaster()

func _deadline_tests() -> void:
	print("=== 4) SÜRELER VE SEÇİM ===")
	var entry := _start_quake()
	cm._settle_disasters(cm.round_number, false)
	cm.round_number += 1
	check("eksik yardımlı afet sonraki turda sürer", cm.has_disaster())
	give_turn(3)
	check("muhalefetin gönüllü süresi tur sonunda biter", not cm.can_aid(3) and cm.aid_targets(3).is_empty())
	give_turn(1)
	check("hükümet sonraki turda da öder", cm.can_aid(1, 0.0, 20.0))
	cm.funds[1] = 1000.0
	check("sonraki turda borçtan fazlası ödenemez", not cm.can_aid(1, float(entry["need"]) + 5.0, 0.0) and cm.can_aid(1, float(entry["need"]), 0.0))
	cm._apply_aid_move(1, float(entry["need"]), 0.0)
	check("borç kapanınca yardım biter", cm.disaster_need_left(entry) == 0.0 and not cm.can_aid(1))
	cm._settle_disasters(cm.round_number, false)
	check("yardımı tamamlanan afet tur sonunda kapanır", not cm.has_disaster())

	entry = _start_quake()
	var full := [total(1), total(2), total(3)]
	var share: float = cm.expected_national_percent(1)
	cm._settle_disasters(cm.round_number, true)
	var lost := [1.0 - total(1) / full[0], 1.0 - total(2) / full[1], 1.0 - total(3) / full[2]]
	print("  hiç ödenmedi: seçmen kaybı ", lost, " oy oranı %.1f -> %.1f" % [share, cm.expected_national_percent(1)])
	check("seçimde hiç ödenmeyen yardım bütün ortaklara ciddi kaybettirir", lost[0] > 0.05 and lost[1] > 0.05 and is_zero_approx(lost[2]), str(lost))
	check("seçimle bütün afetler kapanır", not cm.has_disaster())

	entry = _start_quake()
	var due := dues(entry)
	cm.funds[1] = 1000.0
	give_turn(1)
	cm._apply_aid_move(1, due[1], 0.0)
	var ratios: Dictionary = cm.disaster_miss_ratios(entry)
	check("payını ödeyen ortak kaybetmez, ödemeyen kaybeder", not ratios.has(1) and is_equal_approx(float(ratios[2]), 1.0), str(ratios))
	cm._apply_aid_move(1, D.snap_amount(due[2] * 0.5), 0.0)
	ratios = cm.disaster_miss_ratios(entry)
	check("ortağın fazlası eksiği olanın kaybını azaltır", float(ratios[2]) < 0.75 and float(ratios[2]) > 0.25, str(ratios))
	# Hükümet değişir: eskinin ödediği düşülür, kalan yeni hükümetin.
	gm.government = {"pm": 3}
	gm.main_gov_peer_id = 3
	var next := dues(entry)
	check("yeni hükümet kalan borcu üstlenir", next.keys() == [3] and is_equal_approx(next[3], cm.disaster_need_left(entry)), str(next))
	cm._note_disaster_government()
	gm.government = {}
	gm.main_gov_peer_id = -1
	check("hükümet düşünce sorumluluk son hükümette kalır", dues(entry).keys() == [3])
	entry = _start_quake()
	cm._rekey_party(2, 22, -1)
	check("parti anahtarı değişince ödemeler taşınır", entry["resp"].has(22) and not entry["resp"].has(2))
	pm.parties.erase(22)

func _open_scene(kind: String = "sel") -> void:
	cm.disaster_scenes = true
	cm.start_disaster(kind)
	cm._open_disaster_scene(cm._disaster_due)

func _scene_tests() -> void:
	print("=== 5) KRİZ EKRANI ===")
	new_game()
	cm.cabinet_meetings = false
	cm.legislature_meetings = false
	give_turn(2)
	_open_scene()
	var entry: Dictionary = cm.active_disaster()
	check("kriz ekranı oyunu durdurur", cm.disaster_stage() == "decide" and cm.is_turn_blocked() and not cm.can_choose_main_action(2))
	check("sıradan bağımsız: herkes yardım edebilir", cm.can_aid(1, 0.0, 10.0) and cm.can_aid(2, 10.0, 0.0) and cm.can_aid(3, 10.0, 0.0))
	var left: float = cm._turn_time_left
	cm.tick(1.0)
	check("sıra süresi yanmaz", is_equal_approx(cm._turn_time_left, left))
	cm._apply_aid_move(3, 10.0, 0.0)
	check("karar bir kez verilir", cm.disaster_decided(3) and not cm.can_aid(3, 10.0, 0.0) and is_equal_approx(cm.funds_of(3), 190.0))
	cm._apply_disaster_pass(1)
	cm._apply_disaster_pass(77)
	check("masada olmayan karar veremez", not cm.disaster_scene()["decided"].has(77))
	check("bir karar beklenirken ekran açık", cm.disaster_stage() == "decide" and cm.disaster_waiting() == [2])
	cm._apply_aid_move(2, 0.0, 10.0)
	check("herkes karar verince kendiliğinden sonuç", cm.disaster_stage() == "reveal")
	cm.tick(cm.DISASTER_REVEAL_SECONDS + 0.1)
	check("sonuçtan sonra ekran kapanır, sıra kaldığı oyuncuda", cm.disaster_stage() == "" and not cm.is_turn_blocked() and cm.current_turn_peer_id() == 2)
	check("tur içinde kendi sırasında yine yardım edilir", cm.can_aid(2, 10.0, 0.0) and not cm.can_aid(3, 10.0, 0.0))
	check("ödenen kısım borçtan düştü", is_equal_approx(cm.disaster_need_left(entry), float(entry["need"]) - 10.0))
	new_game()
	_open_scene()
	cm._apply_disaster_pass(1)
	cm.tick(cm.DISASTER_DECIDE_TIMEOUT + 1.0)
	check("süre dolunca karar vermeyenler yardım etmemiş sayılır", cm.disaster_stage() == "reveal" and cm.disaster_scene()["decided"] == {1: 0.0, 2: 0.0, 3: 0.0})
	cm._close_disaster_scene()
	new_game()
	_open_scene()
	cm._apply_disaster_pass(1)
	cm._apply_disaster_pass(2)
	cm.turn_order.erase(3)
	cm.tick(0.1)
	check("oyundan ayrılan beklenmez", cm.disaster_stage() == "reveal")
	cm._close_disaster_scene()
	new_game()
	mm.players[2]["bot"] = true
	mm.players[3]["bot"] = true
	_open_scene()
	cm._apply_disaster_pass(1)
	check("botlar hemen değil, biraz düşünüp karar verir", cm.disaster_stage() == "decide")
	for i in 8:
		cm.tick(1.0)
	check("botlar kendi kararını verir", cm.disaster_stage() == "reveal")
	cm._close_disaster_scene()
	new_game()
	for p in [1, 2, 3]:
		mm.players[p]["bot"] = true
	_open_scene()
	cm._disaster_advance()
	check("izleyen insan yoksa ekran beklemeden kapanır", cm.disaster_stage() == "" and cm.disaster_need_left(cm.active_disaster()) < float(cm.active_disaster()["need"]))
	# Gerçek tur sonu: afet zarı gelince ekran yeni turun başında açılır.
	new_game()
	cm.cabinet_meetings = true
	gm.government["ministry_finance"] = 1
	cm.approval = {}
	var opened := false
	for i in 60:
		cm.disaster = {}
		cm.cabinet = {}
		cm.current_turn_index = 0
		cm._finish_round()
		if cm.disaster_stage() == "decide":
			opened = true
			break
	check("tur sonunda çıkan afet kriz ekranını açar", opened and int(cm.active_disaster()["round"]) == cm.round_number)
	check("kabine toplantısı kriz ekranını bekler", cm.cabinet_stage() == "")
	for p in [1, 2, 3]:
		cm._apply_disaster_pass(p)
	cm._close_disaster_scene()
	check("kriz ekranı kapanınca kabine toplanır", cm.cabinet_stage() == "draft")
	cm.cabinet = {}
	cm.cabinet_meetings = false
	cm.legislature_meetings = false

func _limit_tests() -> void:
	print("=== 6) DÖNEM SINIRI ===")
	check("lobi ayarı 1 / 2 / 3, varsayılan 2", mm.WORLD_OPTIONS["disaster_limit"] == [1, 2, 3] and int(mm.WORLD_DEFAULTS["disaster_limit"]) == 2)
	cm.disaster_scenes = false
	for limit in [1, 2, 3]:
		new_game()
		mm.world_settings["disaster_limit"] = limit
		for i in 100:
			cm._roll_round_event(false)
		check("bir dönemde en fazla %d afet" % limit, cm.open_disasters().size() == limit, str(cm.open_disasters().size()))
		var used := {}
		var overlap := false
		for entry in cm.open_disasters():
			for province_id in entry["provinces"]:
				overlap = overlap or used.has(province_id)
				used[province_id] = true
		check("süren afetler aynı ili vurmaz", not overlap)
		cm.last_election_round += 5
		check("yeni dönemde sayaç sıfırlanır", cm.disasters_left() == limit)
	mm.world_settings["disaster_limit"] = 2
	var hits := 0
	for i in 600:
		cm.disaster = {}
		cm._roll_round_event(false)
		if cm.has_disaster():
			hits += 1
			if cm._crisis_due:
				hits = -9999
	check("sınıra kadar tur başına ~1/3 afet, aynı turda kriz yok", hits > 160 and hits < 240, str(hits))

func _bot_tests() -> void:
	print("=== 7) BOT ===")
	new_game()
	cm.start_disaster("sel")
	give_turn(3)
	var plan: Dictionary = BB.eval_aid(3)
	check("muhalefet botu kasasından gönüllü yardım planlar", not plan.is_empty() and float(plan["party"]) >= D.AID_MIN and float(plan["state"]) == 0.0, str(plan))
	give_turn(1)
	var entry: Dictionary = cm.active_disaster()
	plan = BB.eval_aid(1)
	check("hükümet botu payını hazineden kapatır", not plan.is_empty() and is_equal_approx(float(plan["state"]) + float(plan["party"]), cm.disaster_due_left(1, entry)) and float(plan["state"]) > 0.0, str(plan))
	cm._apply_aid_move(1, float(plan["party"]), float(plan["state"]), int(plan["id"]))
	check("payını ödeyen bot yeniden plan yapmaz", BB.eval_aid(1).is_empty())
	cm.round_number += 1
	give_turn(2)
	check("payı eksik bot sonraki turda da öder", not BB.eval_aid(2).is_empty())
