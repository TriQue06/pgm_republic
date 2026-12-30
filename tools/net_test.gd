extends SceneTree
## İki süreçli GERÇEK ağ testi (ENet, localhost). RPC imzalarını, büyük seçim
## paketini, heartbeat ile kendini onarmayı ve ayrılan oyuncunun temizlenmesini
## doğrular. Röle yerine ENet kullanır — oyun katmanı aynıdır. (ENet, röleden
## farklı olarak client'a RASTGELE peer id verir; test gerçek id'leri kullanır.)
##   godot --headless --script res://tools/net_test.gd -- --role=host
##   godot --headless --script res://tools/net_test.gd -- --role=client

const PORT := 27915
const CODE := "NETTS"
const TIMEOUT_SEC := 50.0

var mm
var pm
var cm
var gm
var gp
var role := ""
var _elapsed := 0.0

func log_line(text: String) -> void:
	print("[%s %.1fs] %s" % [role.to_upper(), _elapsed, text])

func fail(text: String) -> void:
	log_line("FAIL: " + text)
	quit(1)

func wait_until(cond: Callable, label: String) -> bool:
	while true:
		if root.multiplayer.multiplayer_peer == null or root.multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			fail("multiplayer peer kayboldu (bekleniyordu: %s)" % label)
			return false
		if cond.call():
			break
		await create_timer(0.05).timeout
		_elapsed += 0.05
		# Custom SceneTree scripts disable the normal manager clocks.
		if role == "host":
			cm.tick(0.05)
			gm.tick(0.05)
		if _elapsed > TIMEOUT_SEC:
			fail("zaman aşımı: " + label)
			return false
	log_line("ok: " + label)
	return true

func all_posts_to(peer_id: int) -> Dictionary:
	var a := {}
	for post in gp.POSTS:
		a[post["id"]] = peer_id
	return a

var _proposed := false

## Hangi fazda olursak olalım üzerimize düşeni yapar (görev bizdeyse teklif,
## oylama açıksa EVET). Sonuç kesinleşince hükümet diğer tarafın fazları
## görmesine fırsat kalmadan kurulabildiği için adım adım beklemek yarışlıydı.
## Hükümet kurulduysa true döner.
func _drive_government(me: int) -> bool:
	if gm.phase == gm.Phase.FORMING and gm.mandate_peer_id() == me and not _proposed:
		_proposed = true
		gm.submit_government_proposal(all_posts_to(me))
	elif gm.phase == gm.Phase.VOTING and gm.voter_ids().has(me) and not gm.has_voted(me):
		gm.cast_vote(true)
	return gm.phase == gm.Phase.GOVERNING

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.substr(7)
	await process_frame
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	gp = root.get_node("GovernmentPresets")
	if role == "host":
		await run_host()
	else:
		await run_client()

func run_host() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 4) != OK:
		fail("sunucu açılamadı")
		return
	root.multiplayer.multiplayer_peer = peer
	mm.is_host = true
	mm.room_code = CODE
	mm.owner_id = 1
	mm.players = {1: {"name": "Host"}}
	mm.stage = mm.Stage.LOBBY
	if not await wait_until(func(): return mm.players.size() == 2, "client odaya katıldı (_request_join)"):
		return
	var client_id := 0
	for peer_id in mm.players.keys():
		if peer_id != 1:
			client_id = peer_id
	mm.stage = mm.Stage.PARTY_SETUP
	pm.parties = {
		1: {"name": "HostP", "icon_index": 0, "icon_color": Color.WHITE, "bg_color": Color.RED,
			"core": ["isveren", "milliyetci"], "ready": true},
		client_id: {"name": "ClientP", "icon_index": 1, "icon_color": Color.WHITE, "bg_color": Color.BLUE,
			"core": ["isci", "milliyetci"], "ready": true},
	}
	pm._broadcast_parties()
	mm.finish_party_setup()
	cm.turn_order = [client_id, 1]
	cm.current_turn_index = 0
	cm._start_turn_flow(client_id)
	cm.funds[client_id] = 10  # teşkilat (2) + her kart (en çok 3)
	cm.inventories[client_id] = []
	cm.inventories[1] = []
	cm._push_state({"type": "full"}, true)
	log_line("oyun başladı, sıra client'ta (id %d)" % client_id)

	if not await wait_until(func(): return cm.current_turn_peer_id() == 1, "client hamle yapıp turu bitirdi, sıra host'ta"):
		return
	cm.pass_turn()
	# İlk seçim normalde 3. tur sonunda: test hızlı olsun diye host doğrudan yaptırır.
	cm._hold_election(1, false)
	if not await wait_until(func(): return cm.last_election_round == 1, "seçim yapıldı"):
		return
	if not await wait_until(func(): return _drive_government(1), "hükümet kuruldu"):
		return

	# KABİNE: client bakan, host başbakan. Client'ın seçimi RPC ile gelir, geçersizi elenir.
	gm.government = {"pm": 1, "ministry_health": 1, "ministry_labor": client_id}
	gm.main_gov_peer_id = 1
	gm._push_state()
	cm.start_approval()
	cm.economy["treasury"] = 500.0
	cm.cabinet = {}
	cm._open_cabinet()
	if cm.cabinet_desks().size() != 2 or cm.cabinet_stage() != "draft":
		fail("kabine açılmadı")
		return
	cm.choose_action(0, cm.CHOICE_PASS)
	if not await wait_until(func(): return cm.cabinet_stage() == "decide", "client bakanlığının icraatını seçti"):
		return
	if cm.cabinet_desk(0)["choice"] != cm.CHOICE_PASS or cm.cabinet_desk(1)["choice"] != 2:
		fail("client başkasının bakanlığını ya da sınır dışı seçeneği değiştirdi: " + str(cm.cabinet_desks().map(func(d): return d["choice"])))
		return
	await create_timer(0.5).timeout  # client'ın yetkisiz kabul denemesi bu arada gelir
	if cm.cabinet_desk(1)["decision"] != "" or cm.state_treasury() != 500.0:
		fail("başbakan olmayan client icraat kabul etti")
		return
	cm.judge_action(1, true)
	if cm.country.active_actions().size() != 1 or cm.state_treasury() >= 500.0:
		fail("icraat kabul edilmedi")
		return
	var deed: Dictionary = cm.country.active_actions()[0]
	log_line("icraat %s bedel %.0f hazine %.0f" % [deed["kind"], deed["cost"], cm.state_treasury()])
	if not await wait_until(func(): return cm.cabinet_stage() == "", "toplantı kendiliğinden bitti"):
		return

	# YASAMA: client teklif eder, host ret verir; sonra host teklif eder, client oylar.
	gm.result_hold_seconds = 0.5
	cm.last_seats = {client_id: 300, 1: 200}
	cm.legislature = {}
	cm._legislature_due_round = cm.round_number
	cm._cabinet_due_round = -1
	cm._open_meetings()
	if cm.legislature_party() != client_id or cm.legislature_options().size() != 3:
		fail("yasama açılmadı")
		return
	if not await wait_until(func(): return gm.is_bill() and gm.phase == gm.Phase.VOTING, "client yasa teklif etti"):
		return
	if gm.votes != {client_id: 1} or cm.legislature_law()["kind"] == "":
		fail("teklif sahibinin oyu otomatik kabul değil: " + str(gm.votes))
		return
	gm.cast_vote(-1)
	if not await wait_until(func(): return cm.legislature_party() == 1 and cm.legislature_stage() == "draft", "sıra host'ta"):
		return
	if cm.country.active_laws().size() != 1 or cm.vitality_of(client_id) != 52.0:
		fail("yasa ya da canlılık yanlış")
		return
	cm.choose_bill(1)
	if not await wait_until(func(): return cm.legislature_stage() == "", "ikinci yasa da oylandı, toplantı bitti"):
		return
	if cm.country.record_list("laws").size() != 2 or cm.vitality_of(client_id) != 51.0:
		fail("çekimser oy yanlış işlendi: %s" % cm.vitality_of(client_id))
		return
	await create_timer(1.0).timeout  # client son durumu görsün

	# Kayıp mesaj simülasyonu: durumu değiştirip YAYINLAMADAN sürümü artır.
	cm.round_number = 99
	cm.state_version += 1
	log_line("kayıp mesaj simüle edildi (round=99, yayın yok)")

	if not await wait_until(func(): return mm.is_away(client_id), "client ayrıldı, bağlantı durumu güncellendi"):
		return
	if not await wait_until(func(): return cm.turn_order.has(client_id) and mm.is_ai_controlled(client_id), "ayrılan oyuncunun yerini bot devraldı"):
		return
	log_line("HOST PASS")
	quit(0)

func run_client() -> void:
	await create_timer(1.5).timeout
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client("127.0.0.1", PORT) != OK:
		fail("client oluşturulamadı")
		return
	mm.is_host = false
	mm._pending_code = CODE
	mm.room_code = CODE
	root.multiplayer.multiplayer_peer = peer
	mm.room_closed.connect(func(r): log_line("room_closed: " + r))
	mm.join_failed.connect(func(r): log_line("join_failed: " + r))
	if not await wait_until(func(): return mm._has_synced_once, "odaya katılım onaylandı"):
		return
	var me: int = root.multiplayer.get_unique_id()
	if not await wait_until(func(): return cm.turn_order.size() == 2 and pm.parties.has(me) and cm.is_my_turn(),
			"tam durum + parti verisi alındı, sıra bende"):
		return
	cm.build_organization(TestProvinces.id("izmir"))
	if not await wait_until(func(): return cm.organization_level(TestProvinces.id("izmir"), me) == 1 and not cm.province_poll(me, TestProvinces.id("izmir")).is_empty(), "teşkilat hamlesi RPC'si"):
		return
	cm.pass_turn()
	if not await wait_until(func(): return not cm.province_profiles.is_empty() and cm.province_profiles.size() == root.get_node("GameMap").province_ids().size(), "illerin seçmen profilleri senkronlandı"):
		return
	if not await wait_until(func(): return cm.last_election_round == 1 and not cm.last_province_results.is_empty() and cm.last_province_results.size() == root.get_node("GameMap").province_ids().size(),
			"seçim sonucu (bütün iller, büyük paket) alındı"):
		return
	if not await wait_until(func(): return _drive_government(me), "hükümet kuruldu (client)"):
		return
	if not await wait_until(func(): return cm.cabinet_stage() == "draft" and cm.cabinet_desks().size() == 2, "kabine toplantısı senkronlandı"):
		return
	cm.choose_action(0, 0)    # host'un bakanlığı: reddedilmeli
	cm.choose_action(1, 7)    # sınır dışı
	cm.choose_action(1, -9)
	cm.choose_action(1, 2)
	if not await wait_until(func(): return cm.cabinet_stage() == "decide", "başbakan aşaması"):
		return
	var offer: Dictionary = cm.desk_action(cm.cabinet_desk(1))
	cm.judge_action(1, true)  # başbakan değil: reddedilmeli
	if not await wait_until(func(): return cm.country.active_actions().size() == 1, "kabul edilen icraat senkronlandı"):
		return
	var deed: Dictionary = cm.country.active_actions()[0]
	if deed["kind"] != offer["kind"] or deed["party"] != me or absf(cm.state_treasury() - (500.0 - float(deed["cost"]))) > 0.01 or cm.society.government == Vector2.ZERO:
		fail("client'taki icraat, hazine ya da hükümet konumu host'la uyuşmuyor")
		return
	if not await wait_until(func(): return cm.cabinet_stage() == "", "toplantı client'ta da kapandı"):
		return
	if not await wait_until(func(): return cm.legislature_stage() == "draft" and cm.can_choose_bill(me), "yasama toplantısı senkronlandı"):
		return
	cm._request_bill_choice.rpc_id(1, 9)   # sınır dışı
	cm._request_bill_choice.rpc_id(1, -5)
	var wanted: String = cm.legislature_options()[2]["kind"]
	cm.choose_bill(2)
	if not await wait_until(func(): return cm.legislature_stage() == "vote" and gm.is_bill(), "teklif oylanıyor"):
		return
	if cm.legislature_law()["kind"] != wanted:
		fail("host başka yasa oyladı")
		return
	if not await wait_until(func(): return cm.legislature_stage() == "result" and cm.country.active_laws().size() == 1, "sonuç ve yasa sicili senkronlandı"):
		return
	cm._request_bill_choice.rpc_id(1, 0)   # sırası değil
	if not await wait_until(func(): return cm.legislature_party() == 1 and cm.legislature_stage() == "vote" and not gm.has_voted(me), "host'un yasası oylanıyor"):
		return
	gm.cast_vote(0)
	if not await wait_until(func(): return cm.country.record_list("laws").size() == 2 and cm.vitality_of(me) == 51.0, "çekimser oyun canlılık etkisi senkronlandı"):
		return
	if not await wait_until(func(): return cm.round_number == 99, "heartbeat sürüm farkını yakaladı -> tam senkron"):
		return
	log_line("CLIENT PASS")
	root.multiplayer.multiplayer_peer.close()
	await create_timer(0.5).timeout
	quit(0)
