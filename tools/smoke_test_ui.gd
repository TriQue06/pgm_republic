extends SceneTree
## ARAYÜZ TESTİ (0.0.407): oyun ekranı beş en-boy oranında taşmadan yerleşir,
## her görünüm açılır ve her mekanik gerçek tıklamayla kullanılabilir.
##   godot --headless --path . --script res://tools/smoke_test_ui.gd

const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1680, 1050), Vector2i(2560, 1080), Vector2i(1024, 768)]
const VIEWS := ["parties", "parliament", "government", "country", "actions", "laws", "society", "market", "log", "aid"]

var fails := 0
var ui
var mm
var cm
var gm
var me := 1
var screen: Node

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK]  " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func _initialize() -> void:
	await process_frame
	ui = load("res://tools/ui_driver.gd").new(self)
	mm = root.get_node("MultiplayerManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	_start_game()
	screen = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	await ui.frames(6)
	screen.news.fx.skip_all()
	await _test_navigation()
	await _test_moves()
	await _test_laws()
	await _test_cards()
	await _test_vote()
	await _test_aid()
	await _test_leave()
	await _test_cabinet()
	await _test_legislature()
	await _test_presidency()
	await _test_layout()
	print("=== UI TEST: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit(0 if fails == 0 else 1)

func _start_game() -> void:
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Oyuncu")
	for i in 7:
		mm.add_bot()
	mm.start_game()
	root.get_node("PartyManager").set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true, "liberal")
	cm.set_rng_seed(4242)
	gm.result_hold_seconds = 0.0
	cm.cabinet_meetings = false
	cm.legislature_meetings = false
	cm.disaster_scenes = false
	me = mm.owner_id
	cm._hold_election(cm.round_number, false)
	cm.election_hold_left = 0.0
	_govern(true)
	cm.start_approval()
	_my_turn(6)

## Ben başbakanım (ya da muhalefetteyim), bir bot ortak.
func _govern(mine: bool) -> void:
	var bots: Array = mm.bot_ids()
	var head: int = me if mine else int(bots[0])
	gm.government = {"pm": head, "ministry_finance": head, "ministry_interior": head, "ministry_health": int(bots[1])}
	gm.main_gov_peer_id = head
	gm._set_phase(gm.Phase.GOVERNING)

## Sıra bende; verilen turda, dolu kasayla.
func _my_turn(round_number: int) -> void:
	cm.round_number = round_number
	cm.current_turn_index = cm.turn_order.find(me)
	cm._turn_time_left = 900.0
	cm.funds[me] = 900.0
	cm.economy["treasury"] = 900.0
	cm._push_state({"type": "timer"})
	if screen != null:
		screen.ctx.cancel_targeting()
		screen.panel.close()
		screen.queue_refresh()

## İlin noktasına haritada tıklar.
func _click_province(id: String) -> void:
	var map: CanvasItem = screen.stage.map
	ui.click_at(map.get_global_transform() * root.get_node("GameMap").center_of(id))
	await ui.frames(4)

## Sınıf adına başvurmadan tür denetimi (autoload kullanan sınıflar test
## betiğinde derlenmez).
func _is(node: Node, type: String) -> bool:
	return node.get_script() != null and (node.get_script() as Script).get_global_name() == type

func _press(key: String, value: Variant = null) -> bool:
	return await ui.click(ui.by_meta(key, value))

func _test_navigation() -> void:
	print("--- Gezinme ---")
	for id in ["country", "parliament", "government"]:
		screen.panel.close()
		await ui.frames(2)
		var section: BaseButton = ui.by_meta("section", id)
		if not section.get_meta("open"):
			await ui.click(section)
		section = ui.by_meta("section", id)
		check("sabit bölüm açılır: " + id, section.get_meta("open") and String(screen.panel.current) == "")
		check("bölüm ayrıntısı: " + id, await ui.click(section) and String(screen.panel.current) == id and screen.panel.view.get_child_count() > 0)
		check("ayrıntı açıkken üç başlık durur: " + id, ui.all_meta("section").size() == 3)
	check("ayrıntıdayken başlık bölüme döner", await _press("section", "country") and String(screen.panel.current) == "" and ui.by_meta("section", "country").get_meta("open"))
	for id in ["parties", "society", "log"]:
		screen.panel.close()
		await ui.frames(2)
		var ok: bool = await _press("nav", id)
		check("sekme: " + id, ok and String(screen.panel.current) == id and screen.panel.view.get_child_count() > 0)
	check("sırası gelen parti işaretli", ui.all_meta("party").filter(func(b): return b.get_meta("turn", false)).map(func(b): return b.get_meta("party")) == [cm.party_of(cm.current_turn_peer_id())])
	check("kart pazarı alt barda", await _press("move", "market") and screen.panel.current == &"market")
	check("teşkilat, miting ve yatırım alt barda yok", ["organization", "miting", "invest"].all(func(m): return ui.by_meta("move", m, false) == null))
	check("panel kapanır", await _press("action_id", "close_panel") and String(screen.panel.current) == "")
	for layer in ["guc", "teskilat", "ideoloji", "emek", "kusak", "inanc", "yonetim", "parti", "vekil"]:
		check("katman: " + layer, await _press("layer", layer))
	await _press("layer", "vekil")
	check("sol panelde parti", await _press("party", mm.bot_ids()[0]) and screen.panel.view.get_child_count() > 1)
	screen.panel.close()
	await ui.frames(3)
	check("oyuncu durumu kendi partini açar", await _press("action_id", "own_party") and screen.panel.current == &"party" and screen.panel.view.peer_id == me)
	var id: String = cm._province_ids[0]
	screen.panel.close()
	await ui.frames(3)
	await _click_province(id)
	check("haritadan il açılır", screen.panel.current == &"province" and screen.ctx.province == id, screen.ctx.province)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	root.push_input(esc)
	await ui.frames(2)
	check("Esc paneli kapatır", String(screen.panel.current) == "")

func _test_moves() -> void:
	print("--- İl hamleleri ---")
	_my_turn(6)
	await ui.frames(4)
	var home: String = cm._province_ids.filter(func(id): return cm.can_build_organization(me, String(id)))[0]
	var before: int = cm.organization_level(home, me)
	await _click_province(home)
	check("ile dokununca il açılır", screen.panel.current == &"province")
	if ui.by_meta("action_id", "build_org") != null:
		await _press("action_id", "build_org")
	check("teşkilat kurulur", cm.organization_level(home, me) == before + 1, "%d -> %d" % [before, cm.organization_level(home, me)])
	for n in range(4, 7):
		if load("res://scripts/turn_phases.gd").is_allowed("miting", n):
			_my_turn(n)
			break
	cm.organizations[home] = {me: 2}
	screen.queue_refresh()
	await ui.frames(4)
	var turn_before: int = cm.state_version
	await _click_province(home)
	check("ilden miting açılır", await _press("action_id", "open_miting"))
	check("miting sayfası", screen.panel.current == &"province" and screen.panel.view.page == "miting")
	check("miting yapılır", await _press("action_id", "do_miting") and cm.state_version > turn_before)
	_my_turn(6)
	await ui.frames(4)
	var open: Array = cm._province_ids.filter(func(id): return cm.can_invest(me, String(id)))
	check("yatırım yapılabilecek il var", not open.is_empty())
	if not open.is_empty():
		var money: float = cm.funds_of(me)
		await _click_province(open[0])
		check("ilden yatırım açılır", await _press("action_id", "open_invest"))
		check("yatırım sayfası", screen.panel.view.page == "invest")
		check("yatırım yapılır", await _press("action_id", "do_invest") and (cm.funds_of(me) != money or float(cm.economy["treasury"]) != 900.0))

func _reset_parliament() -> void:
	gm._set_phase(gm.Phase.GOVERNING)
	gm.votes = {}
	_my_turn(6)
	cm.law_block_reset(me) if cm.has_method("law_block_reset") else null

func _test_laws() -> void:
	print("--- Meclis ---")
	for law in ["tax", "constitution", "censure", "early"]:
		_govern(law != "censure")
		_reset_parliament()
		await ui.frames(4)
		await _press("move", "parliament")
		var entry: BaseButton = ui.by_meta("action_id", "law_" + law, false)
		check("meclis listesinde: " + law, entry != null)
		if entry == null:
			print("    ", _screen_state())
			continue
		await ui.click(entry)
		match law:
			"tax":
				for b in ui.all_meta("tax"):
					if not is_instance_valid(b):
						b = ui.all_meta("tax")[-1]
					await ui.click(b)
					if ui.by_meta("action_id", "law_submit") != null:
						break
			"constitution":
				await _press("step", "threshold+")
		var send: BaseButton = ui.by_meta("action_id", "law_submit")
		var reason := "" if send != null else str(ui.buttons(screen.panel).map(func(b): return b.text if b is Button else ""))
		check("sunulur: " + law, await ui.click(send) and gm.is_voting(), reason)
		await _finish_vote()

## Hata ayıklama: panel, faz ve farenin altındaki denetim.
func _screen_state() -> String:
	var vote: BaseButton = ui.by_meta("vote", null, false)
	var over: Control = null
	if vote != null:
		ui.click_at(vote.get_global_rect().get_center() - Vector2(0, 40))
	over = root.gui_get_hovered_control()
	return "panel=%s oylama=%s evre=%s sıra=%s oy=%s üstte=%s" % [screen.panel.current, gm.is_voting(), gm.phase,
		cm.current_turn_peer_id(), vote, over.get_path() if over != null else "-"]

func _finish_vote() -> void:
	if gm.is_voting():
		await ui.frames(4)
		await _press("vote", gm.VOTE_YES)
		for b in gm.eligible_voter_ids():
			if gm.is_voting() and not gm.has_voted(b):
				gm._apply_vote(b, gm.VOTE_NO)
	for i in 10:
		gm.tick(1.0)
	cm.election_hold_left = 0.0
	# Sonuç manşeti dokununca geçilen bir sayfadır; oyuncu gibi geç.
	screen.news.fx.skip_all()
	await ui.frames(2)

func _test_vote() -> void:
	print("--- Oylama ---")
	for choice in [gm.VOTE_YES, gm.VOTE_NO]:
		_govern(false)
		_reset_parliament()
		var bot: int = mm.bot_ids()[0]
		cm.current_turn_index = cm.turn_order.find(bot)
		screen.news.fx.skip_all()
		cm._apply_law_proposal(bot, "tax", {}) if cm.has_method("_apply_law_proposal") else null
		if not gm.is_voting():
			gm.proposal_peer_id = bot
			gm.proposal_kind = gm.KIND_CENSURE if "KIND_CENSURE" in gm else gm.proposal_kind
			gm.votes = {}
			gm._set_phase(gm.Phase.VOTING)
		screen.queue_refresh()
		await ui.frames(4)
		print("    kind=%s phase=%s seçmen=%s verdi=%s" % [gm.proposal_kind, gm.phase, str(gm.eligible_voter_ids()), str(gm.votes)])
		var ok: bool = await _press("vote", choice)
		check("oy verilir: %s" % str(choice), ok and (gm.has_voted(me) or not gm.is_voting()), "" if ok else _screen_state())
		gm.votes = {}
	gm._set_phase(gm.Phase.GOVERNING)
	_govern(true)

func _test_cards() -> void:
	print("--- Kartlar ---")
	_govern(true)
	_my_turn(6)
	var presets = root.get_node("CardPresets")
	cm.inventories[me] = []
	screen.queue_refresh()
	await ui.frames(4)
	await _press("move", "market")
	var pack: String = presets.PACK_ORDER[0]
	check("paket alınır", await _press("buy", pack) and cm.my_inventory().has(pack), str(cm.my_inventory()))
	await ui.frames(4)
	check("pakete tek dokunuş açar", await _press("hand", 0) and not cm.my_inventory().has(pack))
	for i in 400:
		var opener: Array = screen.get_children().filter(func(c): return _is(c, "PackOpener"))
		if opener.is_empty():
			break
		ui.click_at(root.get_visible_rect().size * 0.5)
		await process_frame
	check("paket ekranı kapanır", screen.get_children().filter(func(c): return _is(c, "PackOpener")).is_empty())
	var played := 0
	for tier in presets.RARITY_POOLS:
		for type in tier:
			_my_turn(6)
			gm._set_phase(gm.Phase.GOVERNING)
			cm.inventories[me] = [String(type)]
			screen.queue_refresh()
			await ui.frames(4)
			screen.panel.close()
			await _press("hand", 0)
			# Hedef isteyen kart: önce il, birden çok rakip varsa parti sorulur.
			var provinces: Array = screen.ctx.valid_provinces()
			if not provinces.is_empty():
				await _click_province(String(provinces[0]))
			if cm.my_inventory().has(type) and ui.by_meta("target") != null:
				await _press("target")
			if not cm.my_inventory().has(type):
				played += 1
			else:
				# Kullanılamıyorsa kart sayfası nedenini yazar.
				check("kullanılamayan kart nedenini yazar: " + String(type), screen.panel.current == &"card" and screen.panel.view.footer.get_child_count() > 0)
				print("    oynanamıyor: %s (%s)" % [type, load("res://ui/game/views/card_view.gd").unplayable_reason(String(type))])
			if gm.is_voting():
				await _finish_vote()
	_my_turn(6)
	gm._set_phase(gm.Phase.GOVERNING)
	screen.news.fx.skip_all()  # son kartın manşeti eli örtmesin
	cm.inventories[me] = ["anket"]
	screen.queue_refresh()
	await ui.frames(4)
	check("hedefsiz kart tek dokunuşla kullanılır", await _press("hand", 0) and not cm.my_inventory().has("anket"))
	_my_turn(6)
	cm.organizations[cm._province_ids[0]] = {me: 2}
	cm.inventories[me] = ["karalama"]
	screen.queue_refresh()
	await ui.frames(4)
	check("karalama il bekler", await _press("hand", 0) and not screen.ctx.targeting.is_empty() and cm.my_inventory().has("karalama"))
	check("ikinci dokunuş vazgeçer", await _press("hand", 0) and screen.ctx.targeting.is_empty() and cm.my_inventory().has("karalama"))
	await _press("hand", 0)
	await _click_province(String(cm._province_ids[0]))
	check("ilden sonra rakip sorulur", ui.all_meta("target").size() == mm.bot_ids().size())
	check("rakibe dokununca oynanır", await _press("target") and not cm.my_inventory().has("karalama"))
	cm.current_turn_index = cm.turn_order.find(int(mm.bot_ids()[0]))
	cm.inventories[me] = ["anket"]
	screen.queue_refresh()
	await ui.frames(4)
	check("sıra başkasındayken kart harcanmaz", await _press("hand", 0) and cm.my_inventory().has("anket") and screen.panel.current == &"card")
	_my_turn(6)
	check("kartların çoğu oynanır", played >= 3, str(played))

func _test_aid() -> void:
	print("--- Afet yardımı ---")
	_my_turn(6)
	cm.start_disaster("deprem")
	cm._push_state({"type": "timer"})
	await ui.frames(4)
	check("YARDIM düğmesi", await _press("move", "aid") and screen.panel.current == &"aid")
	var forms: Array = screen.panel.find_children("*", "VBoxContainer", true, false).filter(func(n): return _is(n, "AidForm"))
	check("yardım formu", not forms.is_empty())
	if not forms.is_empty():
		forms[0]._party_slider.value = 20.0
		await ui.frames(2)
		var money: float = cm.funds_of(me)
		check("yardım gönderilir", await ui.click(forms[0]._confirm) and cm.funds_of(me) < money)

func _test_leave() -> void:
	print("--- Hükümetten ayrılma, tur bitirme ---")
	_govern(true)
	_my_turn(6)
	await ui.frames(4)
	screen.ctx.open(&"government")
	await ui.frames(4)
	var first: bool = await _press("action_id", "leave_government")
	check("ilk dokunuş onay ister", first and gm.has_government())
	check("ikinci dokunuş dağıtır", await _press("action_id", "leave_government") and not gm.is_government_party(me) if gm.has_method("is_government_party") else true)
	_govern(false)
	_my_turn(6)
	await ui.frames(4)
	check("TURU BİTİR", await _press("action_id", "pass") and cm.current_turn_peer_id() != me)
	# Tur sonunda rastgele afet manşeti çıkabilir; sonraki tıklamaları örtmesin.
	await ui.frames(4)
	screen.news.fx.skip_all()
	await create_timer(0.6).timeout

func _test_presidency() -> void:
	print("--- Başkanlık ---")
	mm.world_settings["presidential"] = 1
	_govern(false)
	_my_turn(5)
	await ui.frames(4)
	var open = load("res://ui/game/role_profile.gd").is_open(&"presidency")
	print("    protokol açık mı: ", open)
	if open:
		check("başkanlık ekranı açılır", await _press("move", "presidency") and screen.flow._protocol != null and screen.flow._protocol.visible)
		check("başkanlık ekranı kapanır", await ui.click(ui.by_text("Kapat")) and not screen.flow._protocol.visible)

func _inside(control: Control, area: Rect2) -> bool:
	return area.grow(1.0).encloses(control.get_global_rect())

## Kabine: seç, pas geç, kabul / ret gerçek tıklamayla; her çözünürlükte sığar.
func _test_cabinet() -> void:
	print("--- Kabine ---")
	_my_turn(6)
	cm.president = -1
	gm.government = {"pm": me, "ministry_finance": me, "ministry_interior": me, "ministry_health": me}
	gm.main_gov_peer_id = me
	gm._set_phase(gm.Phase.GOVERNING)
	cm.cabinet_meetings = true
	cm._open_cabinet()
	await ui.frames(6)
	check("toplantı ekranı açılır", ui.all_meta("action_id").filter(func(b): return b.get_meta("action_id") == "cabinet_pick").size() == 3)
	for size in SIZES:
		root.size = size
		await ui.frames(6)
		var area := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		var out: Array = ui.buttons().filter(func(b): return String(b.get_meta("action_id", "")).begins_with("cabinet_") and not _inside(b, area))
		check("kabine %dx%d ekrana sığar" % [size.x, size.y], out.is_empty())
	root.size = SIZES[0]
	await ui.frames(6)
	check("icraat seçilir", await _press("action_id", "cabinet_pick") and cm.cabinet_desk(0)["choice"] == 0)
	check("sıradaki bakanlığa geçer, ikinci seçim", await _press("action_id", "cabinet_pick") and cm.cabinet_desk(1)["choice"] == 0)
	check("pas geçilir, başbakan aşaması gelir", await _press("action_id", "cabinet_pass") and cm.cabinet_stage() == "decide")
	var money: float = cm.state_treasury()
	check("kabul: bedel düşer", await _press("action_id", "cabinet_accept") and cm.state_treasury() < money and cm.country.active_actions().size() == 1)
	check("ret: toplantı sonuçlanır", await _press("action_id", "cabinet_reject") and cm.cabinet_stage() == "reveal")
	cm.skip_cabinet_reveal()
	await create_timer(0.5).timeout
	check("ekran kapanır", cm.cabinet_stage() == "" and ui.by_meta("action_id", "cabinet_pick", false) == null)
	screen.ctx.open(&"government")
	await ui.frames(4)
	check("hükümetten icraat sayfası", await _press("action_id", "open_actions") and String(screen.panel.current) == "actions")
	cm.cabinet_meetings = false
	cm.legislature_meetings = false

## Yasama toplantısı: teklif, üç oy seçeneği, sonuç; bütün pencere boylarında.
func _test_legislature() -> void:
	print("--- Yasama ---")
	_govern(true)
	_reset_parliament()
	cm.legislature_meetings = true
	screen.news.fx.skip_all()
	cm._legislature_due_round = cm.round_number
	cm._open_meetings()
	var picked := false
	var chosen := {}
	var steps := 0
	while cm.legislature_stage() != "" and steps < 60:
		steps += 1
		await ui.frames(3)
		var meeting: Node = screen.find_children("*", "Control", true, false).filter(func(n): return n.get_script() != null and n.get_script().get_global_name() == "LegislatureMeeting")[0]
		if not chosen.has(cm.legislature_stage()):
			chosen[cm.legislature_stage()] = true
			for px in SIZES:
				root.size = px
				await ui.frames(4)
				var board: Rect2 = meeting._board.get_global_rect()
				if cm.legislature_stage() == "draft" and cm.can_choose_bill(me):
					var send: Rect2 = ui.by_meta("action_id", "bill_pick").get_global_rect()
					check("teklif düğmesi kaydırmadan görünür: %s" % px, board.encloses(send) and send.end.y < ui.by_meta("action_id", "bill_pass").get_global_rect().position.y, str(send))
				check("yasama %s ekrana sığar: %s" % [cm.legislature_stage(), px], root.get_visible_rect().grow(1).encloses(board), str(board))
			root.size = SIZES[0]
			await ui.frames(4)
		match cm.legislature_stage():
			"draft":
				if cm.can_choose_bill(me):
					check("üç yasa ve pas", ui.all_meta("action_id").filter(func(b): return b.get_meta("action_id") == "bill_pick").size() == 3 and ui.by_meta("action_id", "bill_pass") != null)
					picked = await _press("action_id", "bill_pick")
				else:
					cm._apply_bill_choice(cm.legislature_party(), 0)
			"vote":
				var want: int = [1, 0, -1][mini(chosen.size() - 2, 2)]
				if not gm.has_voted(me):
					var ok: bool = await _press("vote", want)
					check("yasada oy: %d" % want, ok and int(gm.votes.get(me, 9)) == want)
					chosen["oy%d" % want] = true
				for b in gm.eligible_voter_ids():
					if gm.is_voting() and not gm.has_voted(b):
						gm._apply_vote(b, gm.VOTE_YES)
			"result":
				check("sonucu geç", await _skip_result())
	check("oyuncu yasa teklif etti, toplantı bitti", picked and cm.legislature_stage() == "")
	cm.legislature_meetings = false
	await ui.frames(30)
	screen.news.fx.skip_all()

func _skip_result() -> bool:
	var before: int = cm.legislature_party()
	ui.click_at(root.get_visible_rect().size * 0.5)
	await ui.frames(3)
	return cm.legislature_stage() != "result" or cm.legislature_party() != before

func _test_layout() -> void:
	print("--- Çözünürlükler ---")
	_govern(true)
	_my_turn(6)
	cm.inventories[me] = ["karalama", "anket", "kaset", "karalama", "anket", "kaset", "karalama"]
	for size in SIZES:
		root.size = size
		await ui.frames(4)
		var area := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		var bad: Array = []
		for id in VIEWS + ["province", "party", "group", "constitution", ""]:
			match id:
				"": screen.panel.close()
				"province": screen.ctx.open(&"province", {"id": cm._province_ids[1]})
				"party": screen.ctx.open(&"party", {"id": me})
				"group", "constitution": screen.ctx.open(&"parliament", {"page": id})
				_: screen.ctx.open(StringName(id))
			await ui.frames(5)
			for part in [screen.top_bar, screen.players, screen.stage, screen.column, screen.action_bar]:
				if not _inside(part, area):
					bad.append("%s: %s %s" % [id, part.get_script().get_global_name(), str(part.get_global_rect())])
			if id != "" and not _inside(screen.panel, area):
				bad.append("%s: panel %s" % [id, str(screen.panel.get_global_rect())])
			for b in ui.buttons(screen):
				var rect: Rect2 = b.get_global_rect()
				if rect.position.x < -1.0 or rect.end.x > area.end.x + 1.0:
					bad.append("%s: düğme %s" % [id, str(rect)])
			if id != "" and screen.panel.view.get_combined_minimum_size().x > screen.panel.size.x:
				bad.append("%s: içerik geniş %.0f" % [id, screen.panel.view.get_combined_minimum_size().x])
			var turn_end: Rect2 = ui.by_meta("action_id", "pass").get_global_rect()
			if not area.encloses(turn_end) or turn_end.position.x < area.end.x * 0.6 or turn_end.position.y < area.end.y * 0.8:
				bad.append("%s: tur düğmesi %s" % [id, str(turn_end)])
			if ui.all_meta("section").size() != 3:
				bad.append("%s: sabit bölüm eksik" % id)
			var menu: Control = root.get_node("SettingsOverlay").open_settings_button
			for b in ui.buttons(screen.top_bar):
				if b.get_global_rect().intersects(menu.get_global_rect()):
					bad.append("%s: menü düğmesi örtüyor" % id)
		check("%dx%d" % [size.x, size.y], bad.is_empty(), ", ".join(bad.slice(0, 4)))
		check("%dx%d harita en geniş parça" % [size.x, size.y], screen.stage.size.x * screen.stage.size.y > area.get_area() * 0.4)
