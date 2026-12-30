extends SceneTree
## BAŞTAN SONA ARAYÜZ OYUNU (0.0.407): ana menüden oyun sonu ekranına kadar
## oyuncu yalnız düğmelere ve haritaya tıklar. Oyun kodu doğrudan çağrılmaz
## (oyun uzunluğu dışında); botlar hızlandırılmış saatle oynar.
##   godot --headless --path . --script res://tools/smoke_test_ui_game.gd

const SPEED := 20.0
## Bu kadar oyun saniyesi hiçbir şey değişmezse ekran takılmıştır.
const STALL := 260.0

var fails := 0
var ui
var mm
var cm
var gm
var bm
var now := 0.0
var seen := {}
var did := {}
var missed := {}
var turn_key := ""
var tried := {}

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
	bm = root.get_node("BotManager")
	bm.set_process(false)
	await _menus()
	if fails == 0:
		await _play()
	print("ekranlar: ", seen)
	print("tıklanan hamleler: ", did)
	print("sonuç vermeyen tıklamalar: ", missed)
	print("=== UI OYUNU: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit(0 if fails == 0 else 1)

func _scene() -> String:
	return current_scene.scene_file_path.get_file().get_basename() if current_scene != null else ""

func _wait_scene(id: String) -> bool:
	for i in 400:
		if _scene() == id and not root.get_node("SceneTransition").fade_rect.color.a > 0.05:
			await ui.frames(4)
			return true
		await process_frame
	return false

func _menus() -> void:
	print("--- Menüler ---")
	Engine.time_scale = 4.0
	change_scene_to_file("res://scenes/Lobby.tscn")
	check("ana menü", await _wait_scene("Lobby"))
	var offline: BaseButton = current_scene._offline_button
	if not offline.is_visible_in_tree():
		await ui.click(ui.by_text("Çevrim Dışı"))
	check("botlarla oyna", await ui.click(offline))
	check("oda", await _wait_scene("RoomLobby"))
	mm.set_game_length(0.0, 2)
	for i in 5:
		var add: Array = ui.buttons().filter(func(b): return b.has_meta("add_bot") and not b.disabled)
		if not add.is_empty():
			await ui.click(add[0])
	check("botlar eklendi", mm.players.size() >= 5, str(mm.players.size()))
	check("oyunu başlat", await ui.click(current_scene.start_button))
	check("parti kurulumu", await _wait_scene("PartySetup"))
	for i in 6:
		if _scene() != "PartySetup" or not is_instance_valid(current_scene._next_button) or current_scene._is_locked:
			break
		await ui.click(current_scene._next_button)
	check("oyun ekranı", await _wait_scene("GameScreen"))

func _signature() -> String:
	return "%s|%d|%d|%d|%d|%d" % [_scene(), cm.round_number, cm.current_turn_index, cm.state_version, gm.state_version, gm.phase]

func _find(type: String) -> Node:
	for child in current_scene.get_children():
		var script: Script = child.get_script()
		if script != null and script.get_global_name() == type and child.visible and not child.is_queued_for_deletion():
			return child
	return null

func _count(key: String, ok: bool) -> void:
	var into: Dictionary = did if ok else missed
	into[key] = int(into.get(key, 0)) + 1

func _play() -> void:
	print("--- Oyun ---")
	Engine.time_scale = SPEED
	gm.result_hold_seconds = 0.5
	var last := ""
	var last_change := 0.0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 150000:
		await process_frame
		var delta: float = minf(root.get_process_delta_time(), 0.5)
		now += delta
		bm.step(now)
		var signature := _signature()
		if signature != last:
			last = signature
			last_change = now
		elif now - last_change > STALL:
			check("oyun akıyor", false, "%s takıldı" % signature)
			return
		if current_scene == null or root.get_node("SceneTransition").fade_rect.color.a > 0.3:
			continue
		seen[_scene()] = int(seen.get(_scene(), 0)) + 1
		match _scene():
			"GovernmentFormation":
				await _form()
			"ElectionResults":
				pass  # yayın kendi süresinde biter
			"GameScreen":
				if _find("EndgameSequence") != null:
					break
				await _step()
	check("oyun sonu ekranı", cm.game_finished and _find("EndgameSequence") != null, _signature())
	for id in ["ElectionResults", "GameScreen"]:
		check("görüldü: " + id, seen.has(id))
	for id in ["pass", "vote", "yasa teklifi", "buy", "card", "organization", "miting"]:
		check("arayüzden yapıldı: " + id, did.has(id))
	if cm.game_finished:
		await _finish()

func _finish() -> void:
	for i in 6000:
		var back: BaseButton = ui.by_text("Ana Menüye Dön")
		if back != null and back.get_parent().modulate.a > 0.9:
			check("ana menüye dön", await ui.click(back))
			check("menüye dönüldü", await _wait_scene("Lobby"))
			return
		if i % 5 == 0:
			ui.click_at(root.get_visible_rect().size * 0.5)
		await process_frame
	check("oyun sonu akışı biter", false)

func _form() -> void:
	var scene := current_scene
	if scene._propose_button.disabled:
		return
	for peer in scene._list_order():
		if scene._coalition_seats() * 2 > gm.total_seats():
			break
		if not scene._partners.has(peer):
			var rows: Array = scene.find_children("*", "Button", true, false).filter(func(b):
				return b.pressed.get_connections().any(func(c): return c["callable"].get_method() == "_on_partner_toggled" and c["callable"].get_bound_arguments() == [peer]))
			_count("ortak", not rows.is_empty() and await ui.click(rows[0]))
	_count("teklif", await ui.click(scene._propose_button))

func _press(key: String, value: Variant = null) -> bool:
	return await ui.click(ui.by_meta(key, value))

func _step() -> void:
	var screen := current_scene
	for type in ["PackOpener", "ElectionBriefing", "DisasterScreen", "CabinetMeeting", "LegislatureMeeting"]:
		var node := _find(type)
		if node != null:
			seen[type] = int(seen.get(type, 0)) + 1
			await _overlay(type, node)
			return
	if screen.news.is_playing():
		ui.click_at(root.get_visible_rect().size * 0.5)
		return
	if gm.is_voting():
		var me: int = mm.owner_id
		if gm.eligible_voter_ids().has(me) and not gm.has_voted(me):
			_count("vote", await _press("vote", gm.VOTE_YES))
		return
	if cm.can_act():
		await ui.frames(4)  # düğmeler yeni sıraya göre yenilensin
		if current_scene == screen and cm.can_act():
			await _my_move(screen)

func _overlay(type: String, node: Node) -> void:
	match type:
		"DisasterScreen":
			var forms: Array = node.find_children("*", "VBoxContainer", true, false).filter(func(n):
				return n.get_script() != null and n.get_script().get_global_name() == "AidForm" and n.is_visible_in_tree())
			if not forms.is_empty() and not forms[0]._confirm.disabled and not tried.has("aid%d" % cm.round_number):
				tried["aid%d" % cm.round_number] = true
				_count("afet yardımı", await ui.click(forms[0]._confirm))
			else:
				ui.click_at(root.get_visible_rect().size * 0.5)
		"CabinetMeeting":
			for id in ["cabinet_pick", "cabinet_accept", "cabinet_reject", "cabinet_pass"]:
				var button: BaseButton = ui.by_meta("action_id", id)
				if button != null and not button.disabled and node.is_ancestor_of(button):
					_count("kabine", await ui.click(button))
					return
		"LegislatureMeeting":
			var pick: BaseButton = ui.by_meta("action_id", "bill_pick")
			var vote: BaseButton = ui.by_meta("vote", [1, 0, -1][cm.round_number % 3])
			if pick != null and not pick.disabled and node.is_ancestor_of(pick):
				_count("yasa teklifi", await ui.click(pick))
			elif vote != null and not vote.disabled and node.is_ancestor_of(vote):
				_count("vote", await ui.click(vote))
			elif cm.legislature_stage() == "result":
				ui.click_at(root.get_visible_rect().size * 0.5)
		_:
			ui.click_at(root.get_visible_rect().size * 0.5)

## Her sıra: bir kez her hamleyi dene, sonra turu bitir.
func _my_move(screen: Node) -> void:
	var key := "%d" % cm.round_number
	if key != turn_key:
		turn_key = key
		tried = {}
	for move in ["buy", "card", "organization", "miting", "invest", "parliament"]:
		if tried.has(move):
			continue
		tried[move] = true
		var before: int = cm.state_version
		if move == "buy":
			await _press("move", "market")
			if not await _press("buy"):
				return
		elif move == "card":
			if not await _press("hand"):
				return
			var places: Array = screen.ctx.valid_provinces()
			if not places.is_empty():
				await _click_province(String(places[0]))
			if ui.by_meta("target") != null:
				await _press("target")
		elif move == "parliament":
			await _press("move", move)
			var entries: Array = ui.all_meta("action_id").filter(func(b): return String(b.get_meta("action_id")).begins_with("law_"))
			if entries.is_empty() or not await _press("action_id", "law_constitution") or not await _press("step", "threshold+"):
				return
			if not await _press("action_id", "law_submit"):
				return
		else:
			var able: Callable = {"organization": func(id): return cm.can_build_organization(cm.current_turn_peer_id(), id),
				"miting": func(id): return cm.can_miting(cm.current_turn_peer_id(), id, 0.0, 0),
				"invest": func(id): return cm.can_invest(cm.current_turn_peer_id(), id)}[move]
			var open: Array = cm._province_ids.filter(func(id): return able.call(String(id)))
			if open.is_empty():
				return
			await _click_province(String(open[0]))
			if move != "organization" and not await _press("action_id", "open_" + move):
				return
			await _press("action_id", {"organization": "build_org", "miting": "do_miting", "invest": "do_invest"}[move])
		_count(move, cm.state_version > before)
		return
	_count("pass", await _press("action_id", "pass"))

func _click_province(id: String) -> void:
	var map: CanvasItem = current_scene.stage.map
	ui.click_at(map.get_global_transform() * root.get_node("GameMap").center_of(id))
	await ui.frames(4)
