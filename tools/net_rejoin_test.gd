extends SceneTree
## YENİDEN KATILMA GÜVENLİĞİ (gerçek ağ, ENet, localhost, üç süreç): kopan
## oyuncu kendi kimliğiyle yerine döner; kimliği odadaki diğer oyunculara
## yayınlanmaz ve yanlış kimlikle yer alınamaz. Üçünü aynı anda başlatın:
##   godot --headless --path . --script res://tools/net_rejoin_test.gd -- --role=host
##   ... -- --role=victim      ... -- --role=spy
## İsteğe bağlı: --port=27916

const CODE := "NETTS"
const SECRET := "gizli-kimlik-kurban"
const TIMEOUT_SEC := 40.0

var mm
var cm
var role := ""
var port := 27916
var _start := 0

func finish(ok: bool, text: String) -> void:
	print("  [%s]  %s: %s" % ["OK" if ok else "HATA", role, text])
	quit(0 if ok else 1)

func wait_until(cond: Callable, label: String) -> bool:
	while not cond.call():
		if Time.get_ticks_msec() - _start > TIMEOUT_SEC * 1000.0:
			finish(false, "zaman aşımı: " + label)
			return false
		await create_timer(0.05).timeout
	print("  [OK]  %s: %s" % [role, label])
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
	match role:
		"host": await run_host()
		"victim": await run_victim()
		"spy": await run_spy()
		_: finish(false, "--role=host|victim|spy gerekli")

func connect_as(uid: String) -> void:
	mm.player_uid = uid
	mm.local_player_name = role
	mm._pending_code = CODE
	mm.room_code = CODE  # gerçek istemci gibi: yoksa kendini yerel oyun sanar
	var peer := ENetMultiplayerPeer.new()
	peer.create_client("127.0.0.1", port)
	peer.get_peer(1).set_timeout(0, 30000, 40000)
	root.multiplayer.multiplayer_peer = peer

func id_of(player_name: String) -> int:
	for peer_id in mm.players:
		if String(mm.players[peer_id].get("name", "")) == player_name:
			return int(peer_id)
	return -1

func run_host() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, 4) != OK:
		finish(false, "sunucu açılamadı")
		return
	# Oyun ekranı yüklenirken istemci birkaç saniye yanıt vermez: ENet koparmasın.
	peer.peer_connected.connect(func(id): peer.get_peer(id).set_timeout(0, 30000, 40000))
	root.multiplayer.multiplayer_peer = peer
	mm.is_host = true
	mm.room_code = CODE
	mm.owner_id = 1
	mm.players = {1: {"name": "host"}}
	if not await wait_until(func(): return id_of("victim") != -1 and id_of("spy") != -1, "iki oyuncu katıldı"):
		return
	var pm = root.get_node("PartyManager")
	mm.stage = mm.Stage.PARTY_SETUP
	pm.parties = {}
	for peer_id in mm.players:
		pm.parties[peer_id] = {"name": "P%d" % pm.parties.size(), "icon_index": 0, "icon_color": Color.WHITE,
			"bg_color": Color.RED, "core": ["isci", "milliyetci"], "ready": true}
	mm.finish_party_setup()
	var old_id := id_of("victim")
	if not await wait_until(func(): return mm.is_away(old_id), "oyuncu düştü"):
		return
	if not await wait_until(func(): return id_of("victim") != -1 and id_of("victim") != old_id, "oyuncu geri döndü"):
		return
	var new_id := id_of("victim")
	var seated: bool = (not mm.is_away(new_id) and cm.turn_order.has(new_id) and not cm.turn_order.has(old_id) and mm.players.size() == 3)
	# Tam durum büyük: dönen oyuncu alıp çıkana kadar host açık kalır.
	if await wait_until(func(): return mm.is_away(new_id), "dönen oyuncu işini bitirdi"):
		finish(seated, "oyuncu kendi yerine oturdu")

func run_victim() -> void:
	await create_timer(1.0).timeout
	connect_as(SECRET)
	if not await wait_until(func(): return cm.turn_order.has(root.multiplayer.get_unique_id()), "oyun başladı"):
		return
	await create_timer(1.0).timeout
	# finish() çağrısı süreci kapatır; burada yalnız bağlantı koparılıp geri dönülür.
	root.multiplayer.multiplayer_peer.close()
	mm._reset_state()
	await create_timer(0.5).timeout
	# Yanlış kimlik: oda oyunda olduğu için reddedilmeli.
	var rejected := [false]
	# ENet, host bağlantıyı hemen kestiği için ret iletisini düşürebilir: o zaman
	# yalnız bağlantı kapanır (room_closed). İkisi de reddir.
	mm.join_failed.connect(func(_reason): rejected[0] = true)
	mm.room_closed.connect(func(_reason): rejected[0] = true)
	connect_as("yanlis-kimlik")
	if not await wait_until(func(): return rejected[0] and mm.stage != mm.Stage.IN_GAME, "yanlış kimlik reddedildi"):
		return
	await create_timer(0.5).timeout
	connect_as(SECRET)
	if not await wait_until(func(): return mm.stage == mm.Stage.IN_GAME, "doğru kimlikle oyuna döndü"):
		return
	if await wait_until(func(): return cm.turn_order.has(root.multiplayer.get_unique_id()), "tam durum geldi"):
		await create_timer(1.0).timeout
		finish(true, "bitti")

func run_spy() -> void:
	await create_timer(1.0).timeout
	var leaked := [false]
	var saw_away := [false]
	mm.player_list_updated.connect(func():
		leaked[0] = leaked[0] or str(mm.players).contains(SECRET)
		saw_away[0] = saw_away[0] or (id_of("victim") != -1 and mm.is_away(id_of("victim"))))
	connect_as("casus-kimlik")
	if not await wait_until(func(): return saw_away[0], "oyuncunun düştüğü görüldü"):
		return
	finish(not leaked[0], "başkasının kimliği oyuncu listesinde yok")
