extends SceneTree
## OYUN EKRANI GÖRÜNTÜLERİ: botlarla sanal bir oyun oynar, istenen görünümleri
## açıp SHOT_DIR (yoksa kullanıcı verisi) içine kaydeder.
##   PREVIEW_SIZE=1280x720 VIEWS=none,province,parliament godot --path . --script res://tools/ui_shots.gd
## ROUND: kaçıncı turda durulsun (11); PREVIEW_LANG=en; CARDS=1: örnek el.
## VIEWS: ContextPanel görünümleri, "own", "rival", "miting", "invest",
## "group", "tax", "constitution", "censure", "card0".., "layer_<katman>".

func _wait(s: float) -> void:
	await create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := OS.get_environment("SHOT_DIR") if OS.get_environment("SHOT_DIR") != "" else OS.get_user_data_dir()
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [dir, OS.get_environment("PREVIEW_SIZE"), name])

func _initialize() -> void:
	await process_frame
	if OS.get_environment("PREVIEW_LANG") != "":
		root.get_node("GameSettings").language = OS.get_environment("PREVIEW_LANG")
		TranslationServer.set_locale(OS.get_environment("PREVIEW_LANG"))
	var parts := OS.get_environment("PREVIEW_SIZE").split("x")
	if parts.size() == 2:
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	var mm = root.get_node("MultiplayerManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var bm = root.get_node("BotManager")
	bm.set_process(false)
	mm.start_offline("Oyuncu")
	for i in 5:
		mm.add_bot()
	mm.start_game()
	root.get_node("PartyManager").set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true, "liberal")
	cm.set_rng_seed(4242)
	bm._rng.seed = 4242
	gm.result_hold_seconds = 0.0
	cm.cabinet_meetings = false
	cm.disaster_scenes = false
	var me: int = mm.owner_id
	var goal := int(OS.get_environment("ROUND")) if OS.get_environment("ROUND") != "" else 11
	_play_until(goal, me, mm, cm, gm, bm)
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _wait(0.6)
	scene.news.fx.skip_all()
	var province: String = String(cm._province_ids[3])
	cm.organizations[province] = {me: 2}
	if OS.get_environment("CARDS") != "":
		cm.inventories[me] = ["karalama", "anket", "kaset", String(root.get_node("CardPresets").PACK_ORDER[0])]
	scene.queue_refresh()
	await _wait(0.3)
	for v in OS.get_environment("VIEWS").split(",", false):
		match v:
			"none": scene.panel.close()
			"miting", "invest": scene.ctx.open(&"province", {"id": province, "page": v})
			"province": scene.ctx.open(&"province", {"id": province})
			"own": scene.ctx.open(&"party", {"id": me})
			"rival": scene.ctx.open(&"party", {"id": int(mm.bot_ids()[0])})
			"group", "tax", "constitution", "censure": scene.ctx.open(&"parliament", {"page": v, "group": "isci"})
			"presidency":
				mm.world_settings["presidential"] = 1
				cm.president = me
				scene.flow.toggle_protocol()
			"pack":
				cm.current_turn_index = cm.turn_order.find(me)
				cm.inventories[me] = [String(root.get_node("CardPresets").PACK_ORDER[0])]
				cm.open_pack(0)
				await _wait(1.6)
			_:
				if v.begins_with("card") and v.length() == 5:
					scene.ctx.open(&"card", {"index": int(v.right(1))})
				elif v.begins_with("layer_"):
					scene.stage.set_layer(v.trim_prefix("layer_"))
				else:
					scene.ctx.open(StringName(v))
		await _wait(0.35)
		await _shot(v)
	print("=== UI SHOTS: tur %d ===" % cm.round_number)
	quit()

func _play_until(goal: int, me: int, mm, cm, gm, bm) -> void:
	var brain = load("res://scripts/bot_brain.gd")
	var acts := 0
	var last := -1
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 25000:
		if (gm.has_government() or goal < 3) and cm.round_number >= goal and cm.current_turn_peer_id() == me and not cm.is_turn_blocked():
			return
		if gm.phase == gm.Phase.VOTING:
			for b in gm.eligible_voter_ids():
				if not gm.has_voted(b):
					gm._apply_vote(b, brain.choose_vote(b))
					break
		elif gm.phase == gm.Phase.FORMING:
			gm._apply_government_proposal(gm.mandate_peer_id(), brain.build_government(gm.mandate_peer_id()))
			if gm.phase == gm.Phase.FORMING:
				gm.tick(9999.0)
		elif cm.is_turn_blocked():
			cm.tick(5.0)
			gm.tick(5.0)
		else:
			var b: int = cm.current_turn_peer_id()
			if b != last:
				last = b
				acts = 0
			var done: Dictionary = bm.do_action(b) if acts < 12 else {}
			acts += 1
			if done.is_empty():
				cm._apply_pass(b, true)
