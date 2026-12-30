extends SceneTree
## KABİNE TOPLANTISI ekran görüntüleri (0.0.410): bakanlık seçimi, başbakanın
## kararı, sonuç, icraat sayfası; muhalefetin bekleme ekranı; başkanlıkta
## hükümet paneli.
##   PREVIEW_SIZE=1280x720 godot --path . --script res://tools/cabinet_preview.gd
## CABINET_VIEW=head (varsayılan) / member / opposition / president.

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])
	print("screenshot: " + name)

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
	var view := OS.get_environment("CABINET_VIEW")
	if view == "":
		view = "head"
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Barış")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	await process_frame
	var me: int = 1
	var bots: Array = cm.turn_order.filter(func(x): return int(x) != me)
	var a := int(bots[0])
	var b := int(bots[1])
	var main := me
	var second := a
	var third := b
	if view == "member":
		main = a
		second = me
	elif view == "opposition":
		main = a
		second = b
		third = -1
	cm.last_seats = {}
	for pid in cm.turn_order:
		cm.last_seats[int(pid)] = 100
	cm.last_seats[main] = 200
	cm.last_seats[second] = 90
	var gov := {"pm": main, "ministry_interior": main, "ministry_foreign": second,
		"ministry_finance": main, "ministry_justice": second, "ministry_education": second, "ministry_health": main,
		"ministry_defense": second, "ministry_agriculture": main, "ministry_labor": main}
	gov[root.get_node("GovernmentPresets").deputy_key(second)] = second
	if third != -1:
		gov[root.get_node("GovernmentPresets").deputy_key(third)] = third
		gov["ministry_labor"] = third
	gm.government = gov
	gm.main_gov_peer_id = main
	if view == "president":
		cm.president = main
	gm._set_phase(gm.Phase.GOVERNING)
	cm.start_approval()
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 40:
		await process_frame
	if scene.get("news") != null:
		scene.news.fx.hide()
	if view == "president":
		scene.ctx.open(&"government")
		await create_timer(0.6).timeout
		_shot("gov_panel_president")
		quit(0)
		return
	cm.economy["treasury"] = 300.0
	for pid in [main, second, third]:
		if pid != -1 and pid != me:
			mm.players[pid]["bot"] = false
	cm._open_cabinet()
	await create_timer(0.8).timeout
	_shot("cabinet_draft_" + view)
	for i in cm.cabinet_desks().size():
		var desk: Dictionary = cm.cabinet_desk(i)
		if int(desk["party"]) != me or view != "head" or i > 0:
			cm._apply_action_choice(int(desk["party"]), i, cm.CHOICE_PASS if i == 3 else i % 3)
	await create_timer(0.4).timeout
	if view == "head":
		_shot("cabinet_picked_head")
		cm._apply_action_choice(me, 0, 1)
		await create_timer(0.4).timeout
	var judged := 0
	for i in cm.cabinet_desks().size():
		if cm.can_judge_action(main, i):
			cm._apply_action_judgement(main, i, judged % 2 == 0)
			judged += 1
			if judged == 2:
				await create_timer(0.4).timeout
				_shot("cabinet_decide_" + view)
	for i in cm.cabinet_desks().size():
		cm._apply_action_judgement(main, i, false)
	await create_timer(0.6).timeout
	_shot("cabinet_reveal_" + view)
	cm._close_cabinet()
	var old: Dictionary = cm.country.active_actions()[-1]
	old["status"] = "ended"
	for page in [&"actions", &"government", &"country"]:
		scene.ctx.open(page)
		await create_timer(0.6).timeout
		_shot("cabinet_page_" + String(page))
	print("=== CABINET PREVIEW: %s ===" % OS.get_user_data_dir())
	quit(0)
