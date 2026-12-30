extends CanvasLayer
## DURAKLATMA MENÜSÜ ve AYARLAR (kalıcı katman). ESC ya da sağ üstteki menü
## düğmesi önce duraklatma menüsünü açar; AYARLAR tam ekran ayarları gösterir.
## Çevrim dışı oyunda menü açıkken oyun durur.
const FPS_OPTIONS := [30, 48, 60, 120, 144, 165, 240, 0]
const CATEGORIES := [["game", "Oyun menüsü"], ["display", "Görüntü"], ["sound", "Ses"], ["play", "Oynanış"], ["language", "Dil"]]

@onready var panel: Control = %FullScreenPanel
@onready var open_settings_button: Button = %OpenSettingsButton
var _menu: Control
var _category := "game"
var _nav_buttons: Dictionary = {}
var _pages: Dictionary = {}
var _content_scroll: ScrollContainer
var _notice: Label
var _status: Label
var _leave_button: Button
var _seed_copy: Button
var _save_button: Button
var _leave_armed := false
var _display_buttons: Array[Button] = []
var _rows: Array[BoxContainer] = []
var _nav_panel: PanelContainer
var _content_margin: MarginContainer
var _pause: Control
var _pause_stack: Control
var _quit_button: Button
var _quit_armed := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_menu = panel
	_build_menu()
	panel.hide()
	_build_pause_menu()
	open_settings_button.pressed.connect(_on_menu_button_pressed)
	UiKit.set_icon(open_settings_button, "menu", 18)
	open_settings_button.tooltip_text = L.t("Menü")
	GameSettings.display_mode_changed.connect(func(_mode): _refresh_display_buttons())
	get_viewport().size_changed.connect(_adapt_layout)

func _label(text: String, font_size: int, color: Color = UiTheme.TEXT, bold: bool = false) -> Label:
	return UiKit.label(L.t(text), font_size, color, bold)

func _button(text: String, callback: Callable, kind: StringName = &"") -> Button:
	var button := UiKit.button(L.t(text), callback, kind)
	button.custom_minimum_size.x = 150
	return button

func _build_menu() -> void:
	_pages.clear()
	_nav_buttons.clear()
	_rows.clear()
	_display_buttons.clear()
	panel.add_child(UiKit.backdrop())
	var shell := UiKit.vbox(0)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shell)
	var heading := UiKit.hbox(UiTheme.GAP_M)
	heading.add_child(_label("AYARLAR", UiTheme.FS_TITLE, UiTheme.TEXT, true))
	heading.add_child(UiKit.spacer())
	_status = _label("", UiTheme.FS_SMALL, UiTheme.TEXT_MUTED)
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(_status)
	shell.add_child(UiKit.panel(UiSkin.band(SIDE_BOTTOM), UiKit.margin(heading, 24, 12)))
	var body := UiKit.hbox(0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(body)
	var nav := UiKit.vbox(4)
	_nav_panel = UiKit.panel(UiSkin.band(SIDE_RIGHT), UiKit.margin(nav, 12, 16))
	body.add_child(_nav_panel)
	var stack := UiKit.vbox(0)
	_content_margin = UiKit.margin(stack, 24, 18)
	_content_scroll = UiKit.scroll(_content_margin)
	body.add_child(_content_scroll)
	for entry in CATEGORIES:
		var key: String = entry[0]
		var button := _button(entry[1], func(): _select_category(key))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav.add_child(button)
		_nav_buttons[key] = button
		var page := UiKit.vbox(0)
		stack.add_child(page)
		_pages[key] = page
		page.add_child(UiKit.section(L.t(entry[1])))
		_build_category(key, page)
	_notice = UiKit.note("")
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var footer := UiKit.hbox(UiTheme.GAP_M)
	footer.add_child(_notice)
	footer.add_child(_button("OYUNA DÖN", close_menu, UiSkin.PRIMARY))
	shell.add_child(UiKit.panel(UiSkin.band(SIDE_TOP), UiKit.margin(footer, 24, 10)))
	_select_category(_category)
	_adapt_layout()

func _row(box: VBoxContainer, title: String, control: Control) -> void:
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.GAP_S)
	var name_label := UiKit.note(L.t(title), UiTheme.TEXT, UiTheme.FS_BODY)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	_rows.append(row)
	box.add_child(UiKit.margin(row, 0, 10))
	box.add_child(UiKit.rule())

func _segments(options: Array, selected: int, callback: Callable, display: bool = false) -> HBoxContainer:
	var control := UiKit.hbox(2)
	control.custom_minimum_size.x = 280
	var buttons: Array[Button] = []
	for i in options.size():
		var button := _button(options[i], func():
			callback.call(i)
			_mark(buttons, i))
		button.custom_minimum_size.x = 1
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		control.add_child(button)
		buttons.append(button)
	_mark(buttons, selected)
	if display:
		_display_buttons = buttons
	return control

static func _mark(buttons: Array[Button], selected: int) -> void:
	for i in buttons.size():
		buttons[i].theme_type_variation = UiSkin.PRIMARY if i == selected else &""

func _toggle(value: bool, callback: Callable) -> CheckButton:
	var out := VectorSwitch.new()
	out.button_pressed = value
	out.toggled.connect(callback)
	return out

func _range(value: float, minimum: float, maximum: float, step: float, formatter: Callable, callback: Callable) -> HBoxContainer:
	var control := UiKit.hbox(UiTheme.GAP_M)
	control.custom_minimum_size.x = 280
	var slider := VectorSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.add_child(slider)
	var current := _label(formatter.call(value), UiTheme.FS_BODY, UiTheme.TEXT, true)
	current.custom_minimum_size.x = 72
	current.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	control.add_child(current)
	slider.value_changed.connect(func(v):
		current.text = formatter.call(v)
		callback.call(v))
	return control

func _build_category(key: String, box: VBoxContainer) -> void:
	match key:
		"game":
			_save_button = _button("OYUNU KAYDET", _save_game)
			_row(box, "Oyun kaydı", _save_button)
			_seed_copy = _button("— · KOPYALA", func():
				DisplayServer.clipboard_set(str(GameMap.seed_value()))
				_notice.text = L.t("Kopyalandı!"))
			_row(box, "Harita tohumu", _seed_copy)
			_row(box, "Oyun günlüğü", _button("LOG İNDİR", func():
				var path: String = GameLog.export_file()
				_notice.text = (L.t("Günlük kaydedildi: %s") % path) if path != "" else L.t("Günlük yazılamadı.")))
			_leave_button = _button("OYUNDAN AYRIL", _on_leave_pressed, UiSkin.DANGER)
			_row(box, "Oyundan ayrıl", _leave_button)
		"display":
			_row(box, "Ekran modu", _segments(["Pencereli", "Tam ekran"], GameSettings.display_mode, GameSettings.set_display_mode, true))
			var index := FPS_OPTIONS.find(GameSettings.fps_limit)
			_row(box, "FPS sınırı", _range(maxi(index, 0), 0, 7, 1, func(v): return L.t("Sınırsız") if FPS_OPTIONS[int(v)] == 0 else str(FPS_OPTIONS[int(v)]) + " FPS", func(v): GameSettings.set_fps_limit(FPS_OPTIONS[int(v)])))
			_row(box, "Dikey eşitleme", _toggle(GameSettings.vsync_enabled, GameSettings.set_vsync_enabled))
		"sound":
			for entry in [["master", "Ana ses"], ["music", "Müzik"], ["sfx", "Efektler"]]:
				var kind: String = entry[0]
				var value: float = GameSettings.get(kind + "_volume")
				_row(box, entry[1], _range(value * 100, 0, 100, 5, func(v): return str(int(v)) + "%", func(v):
					GameSettings.set_volume(kind, v / 100.0)
					if kind != "music": AudioManager.play("ui_click")))
		"play":
			_row(box, "Olay animasyonları", _toggle(GameSettings.event_fx, GameSettings.set_event_fx))
			_row(box, "Yayıncı modu", _toggle(GameSettings.streamer_mode, GameSettings.set_streamer_mode))
		"language":
			_row(box, "Oyun dili", _segments([L.t("Türkçe"), L.t("İngilizce")], L.LOCALES.find(GameSettings.language), func(i):
				if GameSettings.language != L.LOCALES[i]:
					GameSettings.set_language(L.LOCALES[i])
					get_tree().reload_current_scene()
					_rebuild.call_deferred("language")))

func _adapt_layout() -> void:
	var width := get_viewport().get_visible_rect().size.x
	_nav_panel.custom_minimum_size.x = 200 if width > 850 else 150
	_status.visible = width > 850
	for side in ["left", "right", "top", "bottom"]:
		_content_margin.add_theme_constant_override("margin_" + side, 24 if width > 850 else 16)
	for row in _rows:
		row.vertical = width <= 850
		var control := row.get_child(1) as Control
		control.size_flags_horizontal = Control.SIZE_FILL if width > 850 else Control.SIZE_EXPAND_FILL

func _select_category(key: String) -> void:
	_category = key
	for category in _pages:
		_pages[category].visible = category == key
		(_nav_buttons[category] as Button).theme_type_variation = UiSkin.PRIMARY if category == key else UiSkin.GHOST
	_content_scroll.scroll_vertical = 0

func _refresh_display_buttons() -> void:
	_mark(_display_buttons, GameSettings.display_mode)

func _scene_path() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path if scene != null else ""

func open_menu() -> void:
	_leave_armed = false
	_leave_button.text = L.t("OYUNDAN AYRIL")
	_notice.text = ""
	var path := _scene_path()
	var in_game := path in ["res://scenes/GameScreen.tscn", "res://scenes/GovernmentFormation.tscn", "res://scenes/ElectionResults.tscn"]
	_leave_button.disabled = MultiplayerManager.room_code == "" and not in_game and path != "res://scenes/PartySetup.tscn"
	_seed_copy.disabled = not in_game
	_seed_copy.text = (str(GameMap.seed_value()) if in_game else "—") + " · " + L.t("KOPYALA")
	_save_button.disabled = path != "res://scenes/GameScreen.tscn" or not MultiplayerManager.offline_mode or SaveGame.block_reason() != ""
	_status.text = L.t("Çevrim dışı · Oyun duraklatıldı") if MultiplayerManager.offline_mode and in_game else L.t("Çevrim içi · Oyun devam ediyor") if in_game else L.t("PGM: REPUBLIC")
	_select_category("game")
	_pause.hide()
	var was_open := panel.visible
	panel.show()
	if not was_open:
		UiMotion.pop_in(panel, 0.95, 0.24)
	# Ayarlar ekranında sağ üstte hiçbir düğme olmaz (0.0.321).
	open_settings_button.hide()
	_sync_pause()

## Her şeyi kapatıp oyuna döner.
func close_menu() -> void:
	panel.hide()
	_pause.hide()
	open_settings_button.show()
	_sync_pause()

## 0.0.402: seçim gecesi gibi kaçırılmaması gereken bir an başlarken ayarlar ya
## da duraklatma menüsü açıksa kapanır. Çevrim içi oyunda menü oyunu durdurmaz:
## seçim gecesi menünün arkasında oynayıp bitiyor, oyuncu ESC'ye bastığında
## oyuna dönüyor ve seçim gecesini hiç görmüyordu.
func close_for_event() -> void:
	if panel.visible or _pause.visible:
		close_menu()

func open() -> void:
	open_menu()
	_select_category("display")

func close() -> void:
	close_menu()

# --- DURAKLATMA MENÜSÜ (0.0.320) ----------------------------------------------------

func _build_pause_menu() -> void:
	_pause = Control.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause.theme = panel.theme
	_pause.hide()
	add_child(_pause)
	var dim := UiKit.dim(0.7)
	dim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close_menu())
	_pause.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause.add_child(center)
	var stack := UiKit.vbox(UiTheme.GAP_S)
	stack.custom_minimum_size.x = 260
	center.add_child(UiKit.panel(UiSkin.board(), UiKit.margin(stack, 8, 8)))
	stack.add_child(_label("PGM: REPUBLIC", UiTheme.FS_HEAD, UiTheme.TEXT, true))
	stack.add_child(UiKit.rule())
	_pause_stack = stack
	stack.add_child(_pause_button("GERİ DÖN", UiSkin.PRIMARY, close_menu))
	stack.add_child(_pause_button("AYARLAR", &"", open_menu))
	_quit_button = _pause_button("OYUNDAN ÇIK", UiSkin.DANGER, _on_quit_pressed)
	stack.add_child(_quit_button)
	# Menü düğmesi kararan zeminin üstünde kalsın (tekrar basınca kapanır).
	move_child(open_settings_button, get_child_count() - 1)

func _pause_button(text: String, kind: StringName, callback: Callable) -> Button:
	var button := _button(text, callback, kind)
	button.custom_minimum_size.y = 42
	return button

func open_pause() -> void:
	_quit_armed = false
	_quit_button.text = L.t("OYUNDAN ÇIK")
	panel.hide()
	var was_paused := _pause.visible
	_pause.show()
	if not was_paused:
		UiMotion.fade_in(_pause, 0.14)
	open_settings_button.show()
	_sync_pause()

## Ana menüde oyun kapanır; başka her yerde oyundan (odadan) ayrılınır.
## İki aşamalı: ilk basış onay ister.
func _on_quit_pressed() -> void:
	if not _quit_armed:
		_quit_armed = true
		_quit_button.text = L.t("TEKRAR BAS · ÇIK")
		return
	var at_main_menu := _scene_path() == "res://scenes/Lobby.tscn" and MultiplayerManager.room_code == ""
	close_menu()
	if at_main_menu:
		get_tree().quit()
	else:
		MultiplayerManager.leave_game()

func _on_menu_button_pressed() -> void:
	if panel.visible or _pause.visible: close_menu()
	else: open_pause()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# Ayarlarda ya da duraklatma menüsünde ESC oyuna döner (OYUNA DÖN ile aynı).
		if panel.visible or _pause.visible: close_menu()
		else: open_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		GameSettings.toggle_display_mode()
		get_viewport().set_input_as_handled()

func _sync_pause() -> void:
	get_tree().paused = MultiplayerManager.offline_mode and _scene_path() in ["res://scenes/GameScreen.tscn", "res://scenes/GovernmentFormation.tscn", "res://scenes/ElectionResults.tscn"] and (panel.visible or _pause.visible)

func _save_game() -> void:
	var err := SaveGame.save(SaveGame.MANUAL_SLOT)
	_notice.text = L.t("Oyun kaydedildi. Ana menüden \"Kayıtlı Oyuna Devam Et\" ile dönebilirsin.") if err == "" else err

func _on_leave_pressed() -> void:
	if not _leave_armed:
		_leave_armed = true
		_leave_button.text = L.t("TEKRAR BAS · AYRIL")
		_notice.text = L.t("Oyun kapanır, ana menüye dönersin.") if MultiplayerManager.room_code == "" else L.t("Oda sahibisin: ayrılırsan oda herkes için kapanır.") if MultiplayerManager.is_host else L.t("Oyun sensiz devam eder; kartların ve vekillerin oyundan çıkarılır.")
		return
	close_menu()
	MultiplayerManager.leave_game()

func _rebuild(category: String) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	_category = category
	_build_menu()
	open_menu()
	_select_category(category)
