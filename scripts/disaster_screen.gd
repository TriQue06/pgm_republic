class_name DisasterScreen
extends Control
## AFET KRİZ EKRANI (0.0.405). Durum CardManager.disaster["scene"]'de; GameScreen
## her değişimde sync() çağırır. Sıradan bağımsızdır: oyun durur, herkes aynı
## anda yardımına karar verir.
##   decide : solda nerede ne olduğu (harita, resim, iller); sağda gereken
##            yardım, partilerin durumu ve kendi kararın.
##   reveal : kararlar bitti, sonuç kısa süre ekranda kalır.
##   ""     : ekran kapanır.

const MAP_SCENE := preload("res://scenes/Map.tscn")
const LEFT_WIDTH := 400.0

## Olay gazetesi oynarken ekran bekler (üst üste iki pencere açılmasın).
var hold: Callable = func() -> bool: return false
var _id := -1
var _stage := ""
var _closing := false
var _deadline_ms := 0
var _board: PanelContainer
var _sub: Label
var _timer_label: Label
var _timer_chip: Control
var _need_value: Label
var _need_bar: AidNeedBar
var _need_note: Label
var _government: VBoxContainer
var _opposition: VBoxContainer
var _form: AidForm
var _status: Label
var _map_clip: Control
var _map: Node2D

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.04, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	modulate.a = 0.0
	visible = not hold.call()
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	_build()
	sync()
	AudioManager.play("paper_slap")

func _process(_delta: float) -> void:
	if not _closing:
		visible = not hold.call()
	var left := maxi(0, int(ceil(float(_deadline_ms - Time.get_ticks_msec()) / 1000.0)))
	_timer_label.text = "%d:%02d" % [left / 60, left % 60]

func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)

# ==============================================================================
# KURULUM (bir kez; kaydırıcılar karar sürerken yeniden kurulmaz)
# ==============================================================================

func _build() -> void:
	var entry := CardManager.active_disaster()
	if entry.is_empty():
		return
	_id = int(entry["id"])
	var kind := String(entry["kind"])
	var provinces: Array = entry["provinces"]
	var view := get_viewport_rect().size
	_board = PanelContainer.new()
	var skin := UiSkin.board()
	skin.set_content_margin_all(UiTheme.PAD_L)
	UiSkin.apply_style(_board, "panel", skin)
	_board.size = Vector2(minf(1200.0, view.x - 40.0), minf(640.0, view.y - 124.0))
	_board.position = (view - _board.size) * 0.5
	add_child(_board)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	_board.add_child(box)

	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 12)
	box.add_child(title)
	var icon := VoterGroupIcon.make("", 36.0)
	icon.set_disaster(kind)
	title.add_child(icon)
	title.add_child(UiTheme.mono_label(L.t("AFET: %s") % Disaster.title(kind).to_upper(), 26, UiTheme.INK, true))
	_sub = UiTheme.mono_label("", 13, UiTheme.TEXT_MUTED, true)
	_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(_sub)
	_timer_chip = PanelContainer.new()
	UiSkin.apply_style(_timer_chip, "panel", UiSkin.flat(UiTheme.INK, 10))
	_timer_label = UiTheme.mono_label("0:00", 17, UiTheme.INK_TEXT, true)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.custom_minimum_size = Vector2(62, 0)
	_timer_chip.add_child(_timer_label)
	title.add_child(_timer_chip)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	body.add_child(_build_place(kind, provinces))
	body.add_child(_build_desk())
	_form.open(multiplayer.get_unique_id(), _id)

## SOL: nerede, ne oldu.
func _build_place(kind: String, provinces: Array) -> Control:
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT_WIDTH
	left.add_theme_constant_override("separation", 12)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	UiSkin.apply_style(frame, "panel", UiSkin.flat(UiTheme.SEA, 16))
	left.add_child(frame)
	_map_clip = Control.new()
	_map_clip.clip_contents = true
	_map_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_clip.resized.connect(_fit_map)
	frame.add_child(_map_clip)
	_map = MAP_SCENE.instantiate()
	_map.draw_sea = false
	_map_clip.add_child(_map)
	_map.set_process_unhandled_input(false)
	var markers := _map.get_node_or_null("SeatMarkers")
	if markers != null:
		markers.visible = false
	_map.set_disasters([{"kind": kind, "provinces": provinces, "live": true}])

	var story := PanelContainer.new()
	UiSkin.apply_style(story, "panel", UiSkin.card())
	left.add_child(story)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	story.add_child(row)
	var art_frame := PanelContainer.new()
	art_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	UiSkin.apply_style(art_frame, "panel", UiSkin.flat(Disaster.color(kind), 12))
	row.add_child(art_frame)
	var art := TextureRect.new()
	art.texture = Disaster.art(kind)
	art.custom_minimum_size = Vector2(128, 132)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_frame.add_child(art)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 4)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var headline := UiTheme.mono_label(Disaster.headline(kind, provinces.size()), 19, UiTheme.INK, true)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(headline)
	texts.add_child(UiTheme.mono_label(L.t("AFET BÖLGESİ"), 11, UiTheme.CRISIS, true))
	var names: Array = []
	for province_id in provinces:
		names.append(ElectionNightSim.province_name(String(province_id)))
	var where := UiTheme.body_label(", ".join(PackedStringArray(names)), 14, UiTheme.TEXT)
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(where)
	return left

## SAĞ: gereken yardım, partiler, kendi kararın.
func _build_desk() -> Control:
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var need := PanelContainer.new()
	UiSkin.apply_style(need, "panel", _padded_card())
	right.add_child(need)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	need.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var caption := UiTheme.mono_label(L.t("GEREKEN HAZİNE YARDIMI"), 13, UiTheme.TEXT_MUTED, true)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(caption)
	_need_value = UiTheme.mono_label("", 24, UiTheme.INK, true)
	top.add_child(_need_value)
	_need_bar = AidNeedBar.new()
	col.add_child(_need_bar)
	_need_note = UiTheme.body_label("", 13, UiTheme.TEXT_MUTED)
	_need_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_need_note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 14)
	sides.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(sides)
	_government = _side(sides, L.t("HÜKÜMET"), L.t("ödediği / payı"))
	_opposition = _side(sides, L.t("MUHALEFET"), L.t("gönüllü yardım"))

	var desk := PanelContainer.new()
	UiSkin.apply_style(desk, "panel", _padded_card())
	right.add_child(desk)
	var mine := VBoxContainer.new()
	desk.add_child(mine)
	_form = AidForm.new()
	_form.set_cancel_text(L.t("YARDIM YAPMA"))
	_form.confirmed.connect(func(party_m: float, state_m: float): CardManager.aid(party_m, state_m, _id))
	_form.cancelled.connect(func(): CardManager.pass_disaster())
	mine.add_child(_form)
	_status = UiTheme.mono_label("", 16, UiTheme.INK, true)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 72
	mine.add_child(_status)
	return right

static func _padded_card() -> BoardBox:
	var card := UiSkin.card()
	card.set_content_margin_all(12)
	return card

func _side(parent: Control, title: String, note: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size.x = 1
	parent.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	head.add_child(UiTheme.mono_label(title, 13, UiTheme.TEXT, true))
	var hint := UiTheme.body_label(note, 12, UiTheme.TEXT_MUTED)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	col.add_child(rows)
	return rows

func _fit_map() -> void:
	var native := GameMap.map_size()
	var space := _map_clip.size - Vector2(24, 24)
	if native.x <= 0.0 or native.y <= 0.0 or space.x <= 0.0 or space.y <= 0.0:
		return
	var s := minf(space.x / native.x, space.y / native.y)
	_map.scale = Vector2(s, s)
	_map.position = (_map_clip.size - native * s) * 0.5

# ==============================================================================
# DURUM
# ==============================================================================

func sync() -> void:
	if _closing:
		return
	var entry := CardManager.active_disaster()
	if CardManager.disaster_stage() == "" or entry.is_empty() or int(entry["id"]) != _id:
		close()
		return
	_stage = CardManager.disaster_stage()
	_deadline_ms = Time.get_ticks_msec() + int(CardManager.disaster_seconds_left() * 1000.0)
	_timer_chip.visible = _stage == "decide"
	_sub.text = (L.t("%d. TUR · HERKES KARAR VERİYOR") if _stage == "decide" else L.t("%d. TUR · SONUÇ")) % CardManager.round_number
	var need := float(entry["need"])
	var left := CardManager.disaster_need_left(entry)
	_need_value.text = "%s / %s" % [Economy.money_full(need - left), Economy.money_full(need)]
	_need_bar.set_entry(entry)
	_need_note.text = L.t("Hükümet gereken yardımın tamamını sağladı.") if left <= 0.0 \
		else L.t("%s eksik. Koalisyon ortakları payını seçime kadar tamamlamazsa ciddi oy kaybeder.") % Economy.money_full(left)
	_fill_parties(entry)
	var me := multiplayer.get_unique_id()
	var deciding := _stage == "decide" and CardManager.turn_order.has(me) and not CardManager.disaster_decided(me)
	_form.visible = deciding
	_status.visible = not deciding
	if deciding:
		_form.refresh()
	else:
		_status.text = _status_text(me, left)

func _status_text(me: int, left: float) -> String:
	if _stage == "reveal":
		var verdict := L.t("Hükümet bölgeye gereken yardımı ulaştırdı.") if left <= 0.0 \
			else L.t("Hükümetin yardımı %s eksik kaldı; seçime kadar tamamlayabilir.") % Economy.money_full(left)
		return verdict + "\n" + L.t("Tur bitene kadar kendi sıranda yine yardım yapabilirsin.")
	var given := float((CardManager.disaster_scene().get("decided", {}) as Dictionary).get(me, 0.0))
	var mine := L.t("%s yardım gönderdin.") % Economy.money_full(given) if given > 0.0 else L.t("Yardım yapmadın.")
	return mine + "\n" + L.t("Diğer partilerin kararı bekleniyor.")

func _fill_parties(entry: Dictionary) -> void:
	for rows in [_government, _opposition]:
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
	var shares := CardManager.disaster_shares(entry)
	for pid in CardManager.party_ids():
		var share: Dictionary = shares.get(int(pid), {})
		var paid := float(share.get("paid", 0.0)) if not share.is_empty() else float(entry["aid"].get(pid, 0.0))
		var row := _party_row(int(pid), paid, float(share.get("due", -1.0)))
		(_opposition if share.is_empty() else _government).add_child(row)
	if _opposition.get_child_count() == 0:
		_opposition.add_child(UiTheme.body_label(L.t("Muhalefet partisi yok."), 13, UiTheme.TEXT_MUTED))

## Parti satırı: pul, ad, tutar (hükümette ödenen / pay), karar durumu.
func _party_row(pid: int, paid: float, due: float) -> PanelContainer:
	var panel := PanelContainer.new()
	var skin := UiSkin.flat(UiTheme.SOFT_GOLD if pid == CardManager.party_of(multiplayer.get_unique_id()) else UiTheme.ROW, 12)
	skin.content_margin_left = 9
	skin.content_margin_right = 9
	skin.content_margin_top = 2
	skin.content_margin_bottom = 2
	UiSkin.apply_style(panel, "panel", skin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)
	var data := PartyManager.data_of(pid)
	var badge := PartyBadge.build(data, Vector2(22, 22), 22)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var name_label := UiTheme.mono_label(String(data.get("name", "?")), 14, UiTheme.TEXT, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	var ready := true
	for peer_id in CardManager.turn_order:
		if CardManager.party_of(int(peer_id)) == pid and not CardManager.disaster_decided(int(peer_id)):
			ready = false
	var short := due > 0.0 and paid < due
	var money := Economy.money_full(paid) if due < 0.0 else "%s / %s" % [GameRules.amount(paid), GameRules.amount(due)]
	var color: Color = UiTheme.TEXT
	if _stage == "reveal" and due >= 0.0:
		color = UiTheme.RED_DARK if short and CardManager.disaster_need_left(CardManager.active_disaster()) > 0.0 else UiTheme.GREEN_DARK
	row.add_child(UiTheme.mono_label(money, 14, color, true))
	var mark := UiIcons.rect("check" if ready else "clock", 16.0, UiTheme.GREEN_DARK if ready else UiTheme.TEXT_MUTED)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	return panel

# ==============================================================================
# GİRDİ
# ==============================================================================

func _gui_input(event: InputEvent) -> void:
	if _stage == "reveal" and event is InputEventMouseButton and event.pressed:
		CardManager.skip_disaster_reveal()

func _unhandled_input(event: InputEvent) -> void:
	if _stage == "reveal" and event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		CardManager.skip_disaster_reveal()
