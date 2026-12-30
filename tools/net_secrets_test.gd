extends SceneTree
## GİZLİ BİLGİ (gerçek ağ, ENet, localhost, üç süreç): bir oyuncunun eli, anketi,
## paketinden çıkanlar ve anonim kartın yapanı diğer istemcilere GÖNDERİLMEZ;
## sahibi kendi bilgisini eksiksiz alır. Üçünü aynı anda başlatın:
##   godot --headless --path . --script res://tools/net_secrets_test.gd -- --role=host
##   ... -- --role=owner      ... -- --role=spy
## İsteğe bağlı: --port=27917

const CODE := "NETTS"
const POLL_MARK := 7341
const TIMEOUT_SEC := 45.0

var mm
var cm
var role := ""
var port := 27917
var _start := 0
var _failed := 0
var _events: Array = []

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failed += 1
	print("  [%s]  %s: %s%s" % ["OK" if ok else "HATA", role, label, ("  -> " + detail) if detail != "" else ""])

func wait_until(cond: Callable, label: String) -> bool:
	while not cond.call():
		if Time.get_ticks_msec() - _start > TIMEOUT_SEC * 1000.0:
			check("zaman aşımı: " + label, false)
			quit(1)
			return false
		await create_timer(0.05).timeout
	return true

func _initialize() -> void:
	_start = Time.get_ticks_msec()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.substr(7)
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
	await process_frame
	mm = root.get_node("MultiplayerManager")
	cm = root.get_node("CardManager")
	if role == "host":
		await run_host()
	else:
		await run_client()

func id_of(player_name: String) -> int:
	for peer_id in mm.players:
		if String(mm.players[peer_id].get("name", "")) == player_name:
			return int(peer_id)
	return -1

func run_host() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, 4) != OK:
		check("sunucu açıldı", false)
		quit(1)
		return
	# Oyun ekranı yüklenirken istemci birkaç saniye yanıt vermez: ENet koparmasın.
	peer.peer_connected.connect(func(id): peer.get_peer(id).set_timeout(0, 30000, 40000))
	root.multiplayer.multiplayer_peer = peer
	mm.is_host = true
	mm.room_code = CODE
	mm.owner_id = 1
	mm.players = {1: {"name": "host"}}
	if not await wait_until(func(): return id_of("owner") != -1 and id_of("spy") != -1, "iki oyuncu katıldı"):
		return
	var pm = root.get_node("PartyManager")
	mm.stage = mm.Stage.PARTY_SETUP
	pm.parties = {}
	for peer_id in mm.players:
		pm.parties[peer_id] = {"name": "P%d" % pm.parties.size(), "icon_index": 0, "icon_color": Color.WHITE,
			"bg_color": Color.RED, "core": ["isci", "milliyetci"], "ready": true}
	pm._broadcast_parties()
	mm.finish_party_setup()
	var owner := id_of("owner")
	var spy := id_of("spy")
	cm.turn_order = [owner, spy, 1]
	cm.current_turn_index = 0
	cm._start_turn_flow(owner)
	cm.funds[owner] = 1000.0
	cm.inventories = {owner: [CardPresets.REPUTATION_CARD_TYPE, CardPresets.PACK_BASIC],
		spy: [CardPresets.POLL_CARD_TYPE], 1: [CardPresets.REBELLION_CARD_TYPE]}
	cm.polls = {owner: {"round": POLL_MARK, "parties": {}}}
	cm._stat_deed("kaset", owner, spy)
	cm._pending_dealt = {"peer_id": owner, "card": CardPresets.PACK_BASIC}
	cm._push_state({"type": "sync"})
	cm._apply_open_pack(owner, 1)
	check("paket açıldı", not (cm.inventories[owner] as Array).has(CardPresets.PACK_BASIC))
	cm._apply_buy(owner, CardPresets.PACK_BASIC)
	check("paket satın alındı", (cm.inventories[owner] as Array).has(CardPresets.PACK_BASIC))
	cm._push_state({"type": "full"}, true)
	# YASAMA: bir yasa sonuçlanır; sonuçta seçmen değişimi yayınlanmaz.
	cm.last_seats = {owner: 300, spy: 100, 1: 100}
	cm._legislature_due_round = cm.round_number
	cm._cabinet_due_round = -1
	cm._open_meetings()
	cm._apply_bill_choice(owner, 0)
	var gm = root.get_node("GovernmentManager")
	gm._apply_vote(spy, -1)
	gm._apply_vote(1, 0)
	check("yasa sonuçlandı", cm.legislature_stage() == "result")
	cm._push_state({"type": "full"}, true)
	# Oyun sonu: perde arkası (deeds) artık herkese açık.
	cm.game_finished = true
	cm._push_state({"type": "game_over"})
	if await wait_until(func(): return mm.is_away(owner) and mm.is_away(spy), "istemciler bitirdi"):
		quit(1 if _failed > 0 else 0)

func run_client() -> void:
	await create_timer(1.0).timeout
	mm.local_player_name = role
	mm._pending_code = CODE
	mm.room_code = CODE
	cm.event_presented.connect(func(event, _version): _events.append(event.duplicate(true)))
	var drawn: Array = []
	cm.card_drawn.connect(func(peer_id, _card): drawn.append(peer_id))
	var opened: Array = []
	cm.pack_opened.connect(func(event): opened.append(event.duplicate(true)))
	var early_deeds := [false]
	var foreign := [false]
	var foreign_base := [false]
	var pm = root.get_node("PartyManager")
	cm.inventories_updated.connect(func():
		var me_now: int = root.multiplayer.get_unique_id()
		foreign[0] = foreign[0] or cm.inventories.keys().any(func(k): return k != me_now) or cm.polls.keys().any(func(k): return k != me_now)
		foreign_base[0] = foreign_base[0] or cm.voter_base.keys().any(func(k): return k != cm.party_of(me_now))
		if not cm.game_finished and not (cm.game_stats.get("deeds", []) as Array).is_empty():
			early_deeds[0] = true)
	var peer := ENetMultiplayerPeer.new()
	peer.create_client("127.0.0.1", port)
	peer.get_peer(1).set_timeout(0, 30000, 40000)
	root.multiplayer.multiplayer_peer = peer
	if not await wait_until(func(): return cm.game_finished, "oyun sonu durumu geldi"):
		return
	var me: int = root.multiplayer.get_unique_id()
	check("ağdan gelen durumda el ve anket alanı yok", not cm._received_snapshot.has("inventories") and not cm._received_snapshot.has("polls"))
	check("başkasının eli ve anketi hiç görülmedi", not foreign[0])
	# SEÇMEN (0.0.406): ideoloji ve memnuniyet herkese açık, taban yalnız sahibinde.
	var pid: int = cm.party_of(me)
	check("ağdan gelen durumda seçmen tabanı yok", not cm._received_snapshot.has("voter_base") and not cm._received_snapshot.has("election_groups"))
	check("rakibin seçmen tabanı hiç görülmedi", not foreign_base[0])
	check("kendi tabanı geldi", cm.voter_base.has(pid) and cm.group_vote_estimates(pid).size() == 8)
	var hidden := true
	for p in cm.party_ids():
		if int(p) != pid:
			hidden = hidden and cm.visible_group_votes(me, int(p)).is_empty() and cm.visible_loyalty(me, int(p)) < 0.0 \
				and not pm.parties[int(p)].has("groups")
	check("rakibin grup desteği ve gücü bilinmez", hidden)
	check("ideoloji ve memnuniyet herkese açık", cm.society.parties.size() == 3 and cm.country.satisfaction.size() == 8)
	check("ülke durumu istemciye geldi", cm.country.pack()["indicators"].size() == 2 and cm._received_snapshot.has("country")
		and cm.state_treasury() > 0.0 and cm.country.economy.has("tax"))
	var sitting: Dictionary = cm._received_snapshot.get("legislature", {})
	check("yasama durumu geldi, yalnız herkese açık alanlar", not sitting.is_empty() and not (sitting["result"] as Dictionary).has("support")
		and (sitting["result"] as Dictionary).keys().all(func(k): return k in ["passed", "votes", "tally", "vitality", "satisfaction"]), str(sitting.keys()))
	check("canlılık herkese açık", cm.society.vitality.values().has(52.0) and cm.society.vitality.values().has(49.0), str(cm.society.vitality))
	check("tahmin yalnız teşkilatlı illerde", cm.projection_all(me).keys().all(func(id): return cm.sees_province_strength(me, id)))
	check("anonim kartın yapanı oyun bitmeden gelmedi", not early_deeds[0])
	check("oyun sonunda perde arkası geldi", (cm.game_stats.get("deeds", []) as Array).size() == 1)
	var by_type := {}
	for event in _events:
		by_type[event.get("type", "")] = event
	check("olaylar ulaştı", by_type.has("pack_open") and by_type.has("buy"), str(by_type.keys()))
	var pack: Dictionary = by_type.get("pack_open", {})
	var buy: Dictionary = by_type.get("buy", {})
	# İlk sıra rastgele: oyun başında kendisine de paket dağıtılmış olabilir.
	check("yalnız kendine dağıtılan kartı görür", drawn.all(func(p): return p == me)
		and _events.all(func(e): return not e.has("dealt") or int(e["dealt"]["peer_id"]) == me), str(drawn))
	if role == "owner":
		check("kendi eli eksiksiz", cm.my_inventory().has(CardPresets.REPUTATION_CARD_TYPE) and cm.my_inventory().has(CardPresets.PACK_BASIC), str(cm.my_inventory()))
		check("kendi anketi geldi", int(cm.my_poll(me).get("round", 0)) == POLL_MARK)
		check("kendi paketi bir kez açıldı, kartları geldi", opened.size() == 1 and not (opened[0].get("draws", []) as Array).is_empty())
		check("dağıtılan kart kendi ekranında", not drawn.is_empty(), str(drawn))
		check("kendi alımını görür", buy.get("card", "") == CardPresets.PACK_BASIC)
	else:
		check("kendi eli eksiksiz", cm.my_inventory() == [CardPresets.POLL_CARD_TYPE], str(cm.my_inventory()))
		check("başkasının anketi yok", cm.my_poll(id_of("owner")).is_empty())
		check("başkasının paketinden çıkanlar yok", not pack.has("draws") and not pack.has("card") and opened.is_empty())
		check("başkasının aldığı kartın türü yok", not buy.has("card"))
	quit(1 if _failed > 0 else 0)
