extends SceneTree
## YASAMA TOPLANTISI ekran görüntüleri (0.0.411): yasa seçimi, oylama (oyuncu
## ve teklif sahibi), sonuç, yasalar sayfası, parti canlılığı, bekleme.
##   PREVIEW_SIZE=1280x720 godot --path . --script res://tools/legislature_preview.gd

func _shot(name: String) -> void:
	await create_timer(0.6).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])

func _initialize() -> void:
	await process_frame
	if OS.get_environment("PREVIEW_LANG") != "":
		root.get_node("GameSettings").language = OS.get_environment("PREVIEW_LANG")
		TranslationServer.set_locale(OS.get_environment("PREVIEW_LANG"))
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	var mm = root.get_node("MultiplayerManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var LA = load("res://scripts/law_actions.gd")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Oyuncu")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	root.get_node("PartyManager").set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_rng_seed(11)
	cm.disaster_scenes = false
	var me: int = mm.owner_id
	var bots: Array = mm.bot_ids()
	for id in bots:
		mm.players[id]["bot"] = false
	cm.turn_order = [me] + bots
	cm.last_seats = {me: 180, bots[0]: 160, bots[1]: 120, bots[2]: 40}
	gm.government = {"pm": me}
	gm.main_gov_peer_id = me
	gm._set_phase(gm.Phase.GOVERNING)
	var law: Dictionary = LA.build("free", "tech", ["genc", "isveren"], 2)
	cm.country.enact(law, bots[0], 1, {me: 1, bots[0]: 1}, [340, 160, 0], true)
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 40:
		await process_frame
	scene.news.fx.skip_all()
	cm._legislature_due_round = cm.round_number
	cm._cabinet_due_round = -1
	cm._open_meetings()
	cm.legislature["options"][1] = LA.build_repeal(cm.country.active_laws()[0], "sosyal")
	cm._push_state({"type": "legislature"})
	await _shot("leg_draft")
	cm._apply_bill_choice(me, 1)
	await _shot("leg_vote_owner")
	gm._apply_vote(bots[0], -1)
	gm._apply_vote(bots[1], 1)
	gm._apply_vote(bots[2], 0)
	await _shot("leg_result")
	cm._legislature_next()
	await _shot("leg_wait")
	cm.legislature["options"][0] = LA.build("guarantee", "work", ["isci", "ilerici"], 1)
	cm._apply_bill_choice(bots[0], 0)
	gm._apply_vote(bots[1], -1)
	await _shot("leg_vote")
	gm._apply_vote(me, 0)
	gm._apply_vote(bots[2], -1)
	await _shot("leg_rejected")
	cm._close_legislature()
	cm.society.vitality[me] = 28.0
	for page in [&"laws", &"parliament", &"parties"]:
		scene.ctx.open(page)
		if page == &"parties":
			scene.ctx.open(&"party", {"peer": me}) if scene.ctx.get_method_argument_count("open") > 1 else scene.ctx.open(&"party")
		await _shot("leg_page_" + String(page))
	print("=== LEGISLATURE PREVIEW: %s ===" % OS.get_user_data_dir())
	quit(0)
