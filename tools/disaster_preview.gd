extends SceneTree
## AFET ÖNİZLEMESİ: kriz ekranı (karar, bekleme, sonuç), haritadaki afet bölgesi
## ve tur içindeki YARDIM paneli (iki afetle).
##   PREVIEW_SIZE=1920x1080 godot --path . --script res://tools/disaster_preview.gd
## DISASTER_VIEW=government (varsayılan) / opposition; PREVIEW_LANG=en; PREVIEW_DARK=1.

var fails := 0

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func _inside(control: Control) -> bool:
	return Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(control.get_global_rect())

func _initialize() -> void:
	await process_frame
	if OS.get_environment("PREVIEW_LANG") != "":
		root.get_node("GameSettings").language = OS.get_environment("PREVIEW_LANG")
		TranslationServer.set_locale(OS.get_environment("PREVIEW_LANG"))
	if OS.get_environment("PREVIEW_DARK") != "":
		load("res://scripts/ui_theme.gd").set_dark(true)
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	var view := OS.get_environment("DISASTER_VIEW")
	if view == "":
		view = "government"
	var tag := "disaster_%s%s%s" % [view, "_en" if OS.get_environment("PREVIEW_LANG") == "en" else "", "_dark" if OS.get_environment("PREVIEW_DARK") != "" else ""]
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Barış")
	for i in 5:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "dindar"], true)
	cm.set_rng_seed(4242)
	gm.result_hold_seconds = 0.0
	cm._hold_election(cm.round_number, false)
	cm.election_hold_left = 0.0
	var me: int = mm.owner_id
	var bots: Array = mm.bot_ids()
	var head: int = me if view == "government" else int(bots[0])
	var partner := int(bots[1])
	gm.government = {"pm": head, "ministry_finance": head, "ministry_interior": head, "ministry_health": partner, "ministry_education": partner}
	gm.main_gov_peer_id = head
	gm._set_phase(gm.Phase.GOVERNING)
	cm.current_turn_index = cm.turn_order.find(me)
	cm.funds[me] = 120.0
	cm.economy["treasury"] = 260.0
	cm.agenda = {}
	cm.crisis = {}
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	Input.warp_mouse(Vector2(2, 2))
	await create_timer(0.8).timeout
	scene._event_fx.skip_all()
	var region: Array = cm.start_disaster("deprem")
	cm._open_disaster_scene(cm._disaster_due)
	cm._push_state({"type": "round"})
	await create_timer(0.8).timeout
	scene._event_fx.skip_all()
	await create_timer(0.4).timeout
	var crisis = scene._disaster_view
	check("kriz ekranı açıldı", crisis != null and crisis.visible)
	check("ekrana sığıyor", _inside(crisis._board) and _inside(crisis._form._confirm), str(crisis._board.get_global_rect()))
	check("içerik panodan taşmıyor", crisis._board.get_global_rect().encloses(crisis._form._confirm.get_global_rect()))
	check("hazine kaydırıcısı yalnız hükümette", crisis._form._state_row.visible == (view == "government"))
	_shot(tag + "_1_decide")
	crisis._form._party_slider.value = 20.0
	crisis._form._confirm.pressed.emit()
	await create_timer(0.3).timeout
	check("karar gönderildi", cm.disaster_decided(me) and cm.disaster_aid_of(me) == 20.0)
	_shot(tag + "_2_wait")
	for i in 40:
		if cm.disaster_stage() == "reveal":
			break
		await create_timer(0.25).timeout
	await create_timer(0.3).timeout
	check("botlar karar verince sonuç kendiliğinden geldi", cm.disaster_stage() == "reveal")
	_shot(tag + "_3_result")
	cm.skip_disaster_reveal()
	await create_timer(0.6).timeout
	check("ekran kapandı", not is_instance_valid(crisis) and not cm.is_turn_blocked())
	cm.cabinet = {}
	check("harita afet bölgesini işaretliyor", scene.map_holder._disaster_ids == region, str(region))
	# İkinci afet: YARDIM panelinde sekmeler.
	cm.disaster_scenes = false
	cm.start_disaster("yangin")
	cm.current_turn_index = cm.turn_order.find(me)
	cm._push_state({"type": "timer"})
	await create_timer(0.3).timeout
	_shot(tag + "_4_map")
	scene._on_aid_button_pressed()
	await create_timer(0.3).timeout
	check("yardım paneli açıldı ve sığıyor", scene._aid_panel.visible and _inside(scene._aid_panel), str(scene._aid_panel.get_global_rect()))
	check("iki afet iki sekme", scene._aid_panel._tabs.get_child_count() == 2)
	_shot(tag + "_5_panel")
	var before: float = cm.funds_of(me)
	scene._aid_panel.form._state_slider.value = 0.0
	scene._aid_panel.form._party_slider.value = 10.0
	scene._aid_panel.form._confirm.pressed.emit()
	await create_timer(0.3).timeout
	check("tur içinde yardım uygulandı", is_equal_approx(cm.funds_of(me), before - 10.0))
	print("=== AFET ÖNİZLEMESİ: %s ===" % ("HEPSİ GEÇTİ" if fails == 0 else "%d HATA" % fails))
	quit(1 if fails > 0 else 0)
