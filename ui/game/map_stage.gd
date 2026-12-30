class_name MapStage
extends Control
## HARİTA SAHNESİ: ülke haritasını verilen alana sığdırır; katman çubuğu, renk
## anahtarı, üstüne gelinen ilin özeti ve bildirimler haritanın üstünde durur.

const MAP := preload("res://scenes/Map.tscn")
const MARGIN := 10.0
const FOCUS_ZOOM := 2.2
const FOCUS_MOVE := 0.3
const FOCUS_HOLD := 0.9
const NOTICE_SECONDS := 5.0
const NOTICE_LIMIT := 3

## Ekran seçimden sonra yeniden açılınca katman seçimi korunur.
static var saved_layer := "parti"
static var saved_seats := true

var ctx: GameContext
var map: Node2D
var _clip: Control
var _marks: MapMarks
var _seats: Node2D
var _fx: MapFx
var _layers: HBoxContainer
var _legend: HFlowContainer
var _hover: PanelContainer
var _hint: PanelContainer
var _notices: VBoxContainer
var _focus: Tween
var _fit := 1.0

func setup(context: GameContext) -> void:
	ctx = context

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_clip)
	map = MAP.instantiate()
	map.draw_sea = false
	_clip.add_child(map)
	_seats = map.get_node("SeatMarkers")
	_marks = MapMarks.new()
	map.add_child(_marks)
	map.add_child(InvestRequestMarkers.new())
	_fx = MapFx.new()
	map.add_child(_fx)
	map.province_clicked.connect(_on_province_clicked)
	map.province_hovered.connect(_on_hover)
	GameMap.map_changed.connect(func(): refresh.call_deferred())
	_build_overlay()
	resized.connect(_fit_map)
	ctx.selection_changed.connect(_refresh_marks)
	ctx.targeting_changed.connect(_refresh_marks)
	CardManager.event_logged.connect(_on_event)
	_fit_map()
	refresh()

func _build_overlay() -> void:
	_layers = UiKit.hbox(2)
	var bar := UiKit.panel(_overlay_style(), _layers)
	bar.mouse_filter = MOUSE_FILTER_STOP
	bar.position = Vector2(MARGIN, MARGIN)
	add_child(bar)
	_hint = UiKit.panel(_overlay_style())
	_hint.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_hint.grow_horizontal = GROW_DIRECTION_BOTH
	_hint.offset_top = MARGIN + 44
	_hint.mouse_filter = MOUSE_FILTER_STOP
	add_child(_hint)
	_hover = UiKit.panel(_overlay_style())
	_hover.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_hover.grow_horizontal = GROW_DIRECTION_BEGIN
	_hover.offset_right = -MARGIN
	_hover.offset_top = MARGIN
	_hover.hide()
	add_child(_hover)
	var bottom := UiKit.hbox(UiTheme.GAP_M)
	bottom.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = GROW_DIRECTION_BEGIN
	bottom.offset_left = MARGIN
	bottom.offset_right = -MARGIN
	bottom.offset_bottom = -MARGIN
	add_child(bottom)
	_legend = UiKit.flow(UiTheme.GAP_M)
	_legend.size_flags_horizontal = SIZE_EXPAND_FILL
	_legend.size_flags_vertical = SIZE_SHRINK_END
	_legend.size_flags_stretch_ratio = 0.8
	bottom.add_child(_legend)
	_notices = UiKit.vbox(4)
	_notices.size_flags_horizontal = SIZE_EXPAND_FILL
	_notices.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(_notices)

static func _overlay_style() -> StyleBoxFlat:
	var out := UiSkin.bordered(Color(UiTheme.PANEL, 0.94), UiTheme.LINE)
	out.set_content_margin_all(4)
	return out

# --- Yerleşim ----------------------------------------------------------------------

func _fit_map() -> void:
	if map == null or size.x < 40.0 or size.y < 40.0:
		return
	var native := GameMap.map_size()
	var room := size - Vector2(MARGIN, MARGIN) * 2.0
	_fit = minf(room.x / native.x, room.y / native.y)
	if _focus != null:
		_focus.kill()
	map.scale = Vector2(_fit, _fit)
	map.position = Vector2.ZERO
	_clip.size = native * _fit
	_clip.position = ((size - _clip.size) * 0.5).round()
	_seats.queue_redraw()

# --- Katman -------------------------------------------------------------------------

func set_layer(id: String) -> void:
	saved_layer = id
	refresh()

func refresh() -> void:
	var me := ctx.me()
	map.replace_province_colors(MapLayers.colors(saved_layer, me))
	_seats.visible = saved_seats
	_refresh_seats()
	_refresh_layer_bar()
	_refresh_legend(me)
	_refresh_marks()
	var disasters: Array = []
	for entry in CardManager.open_disasters():
		disasters.append({"kind": entry["kind"], "provinces": entry["provinces"], "live": int(entry["round"]) == CardManager.round_number})
	map.set_disasters(disasters)

func _refresh_layer_bar() -> void:
	UiKit.clear(_layers)
	for id in MapLayers.IDS:
		if id == "emek":
			_layers.add_child(UiKit.vrule())
		var button := UiKit.icon_button(MapLayers.INFO[id][0], MapLayers.title(id), set_layer.bind(id), 30)
		button.set_meta("layer", id)
		_mark_active(button, id == saved_layer)
		_layers.add_child(button)
	var active := UiKit.label(MapLayers.title(saved_layer), UiTheme.FS_SMALL, UiTheme.TEXT, true)
	active.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	active.custom_minimum_size.x = 72
	active.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layers.add_child(active)
	_layers.add_child(UiKit.vrule())
	var seats := UiKit.icon_button("dots", L.t("Vekiller"), func():
		saved_seats = not saved_seats
		refresh(), 30)
	seats.set_meta("layer", "vekil")
	_mark_active(seats, saved_seats)
	_layers.add_child(seats)

static func _mark_active(button: Button, on: bool) -> void:
	if on:
		var box := UiSkin.flat(UiTheme.ACCENT)
		for state in UiSkin.BUTTON_STATES:
			button.add_theme_stylebox_override(state, box)

func _refresh_legend(me: int) -> void:
	UiKit.clear(_legend)
	for entry in MapLayers.legend(saved_layer, me):
		var row := UiKit.hbox(5)
		var swatch := ColorRect.new()
		swatch.color = entry[1]
		swatch.custom_minimum_size = Vector2(10, 10)
		swatch.size_flags_vertical = SIZE_SHRINK_CENTER
		swatch.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(swatch)
		row.add_child(UiKit.muted(String(entry[0]), UiTheme.FS_TINY))
		_legend.add_child(row)

func _refresh_seats() -> void:
	var all := {}
	if CardManager.last_province_results.is_empty():
		var counts := GameMap.seat_counts()
		for id in counts:
			var dots: Array = []
			dots.resize(int(counts[id]))
			dots.fill(UiTheme.TEXT_MUTED)
			all[id] = dots
	else:
		for id in CardManager.last_province_results:
			var dots: Array = []
			var entry: Dictionary = CardManager.last_province_results[id]
			for pid in entry:
				for i in int(entry[pid]["seats"]):
					dots.append(UiKit.party_color(int(pid)))
			if not dots.is_empty():
				all[id] = dots
	if all != _shown_seats:
		_shown_seats = all
		_seats.set_all(all)

var _shown_seats := {}

func _refresh_marks() -> void:
	var targets := ctx.valid_provinces()
	_marks.set_marks(targets, ctx.province)
	UiKit.clear(_hint)
	_hint.visible = not ctx.targeting.is_empty()
	if not _hint.visible:
		return
	var row := UiKit.hbox()
	row.add_child(UiKit.icon("target", 16, UiTheme.ACCENT_TEXT))
	var text := UiKit.label(hint_text(targets), UiTheme.FS_BODY, UiTheme.TEXT, true)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)
	row.add_child(UiKit.icon_button("x", L.t("Vazgeç"), ctx.cancel_targeting, 26))
	_hint.add_child(row)

func hint_text(targets: Array) -> String:
	if targets.is_empty():
		return L.t("Uygun il yok")
	match ctx.targeting.get("move", &""):
		GameContext.MOVE_ORG:
			return L.t("Teşkilat kurulacak ili seç")
		GameContext.MOVE_MITING:
			return L.t("Miting yapılacak ili seç")
		GameContext.MOVE_INVEST:
			return L.t("Yatırım yapılacak ili seç")
	return L.t("%s: haritadan il seç") % CardPresets.card_title(ctx.target_card())

# --- Etkileşim -----------------------------------------------------------------------

func _on_province_clicked(id: String) -> void:
	pick_province(id)

func pick_province(id: String) -> void:
	if not ctx.targeting.is_empty() and not ctx.valid_provinces().has(id):
		ctx.toast(L.t("%s bu işlem için uygun değil.") % ElectionNightSim.province_name(id))
		return
	if ctx.targeting.get("kind", "") == "card":
		ctx.select_province(id)
		return
	var page := {GameContext.MOVE_MITING: ProvinceView.MITING, GameContext.MOVE_INVEST: ProvinceView.INVEST}
	ctx.open(&"province", {"id": id, "page": page.get(ctx.targeting.get("move", &""), "")})

func _on_hover(id: String) -> void:
	_hover.visible = id != ""
	if id == "":
		return
	UiKit.clear(_hover)
	var row := UiKit.hbox()
	row.add_child(UiKit.label(ElectionNightSim.province_name(id), UiTheme.FS_BODY, UiTheme.TEXT, true))
	row.add_child(UiKit.muted(L.t("%d vekil") % CardManager.province_seat_count(id)))
	var winner := MapLayers.winner_of(id)
	if winner != -1:
		row.add_child(UiKit.badge(PartyManager.data_of(winner), 18))
		row.add_child(UiKit.label(L.pct(float(CardManager.last_province_results[id][winner]["percent"]), 0), UiTheme.FS_BODY, UiTheme.TEXT, true))
	_hover.add_child(UiKit.margin(row, 6, 2))

# --- Olaylar ---------------------------------------------------------------------------

func _on_event(entry: Dictionary) -> void:
	_play_fx(entry)
	var text := String(entry.get("text", ""))
	if text == "":
		return
	var hint := String(entry.get("kind", "")) == "hint"
	var row := UiKit.hbox()
	var party := PartyManager.data_of(int(entry.get("peer_id", -1)))
	if party.is_empty():
		row.add_child(UiKit.icon("info", 15, UiTheme.ACCENT_TEXT if hint else UiTheme.TEXT_MUTED))
	else:
		row.add_child(UiKit.badge(party, 18))
	row.add_child(UiKit.note(text, UiTheme.TEXT if hint else UiTheme.TEXT_MUTED))
	var notice := UiKit.panel(UiSkin.bordered(Color(UiTheme.PANEL, 0.94), UiTheme.ACCENT if hint else UiTheme.LINE, 1, 6), row)
	while _notices.get_child_count() >= NOTICE_LIMIT:
		var oldest := _notices.get_child(0)
		_notices.remove_child(oldest)
		oldest.queue_free()
	_notices.add_child(notice)
	var tween := notice.create_tween()
	tween.tween_interval(NOTICE_SECONDS)
	tween.tween_property(notice, "modulate:a", 0.0, 0.4)
	tween.tween_callback(notice.queue_free)

## Haritadaki kısa olay animasyonu.
func _play_fx(entry: Dictionary) -> void:
	var id := String(entry.get("province", ""))
	if id == "":
		return
	var kind := String(entry.get("kind", ""))
	var pid := int(entry.get("peer_id", -1))
	var color := UiKit.party_color(pid) if not PartyManager.data_of(pid).is_empty() else UiTheme.ACCENT_TEXT
	if not _fx.play(kind, id, color, entry.get("fx", {})):
		map.pulse_province(id, color, _icon_of(kind), FOCUS_HOLD)

static func _icon_of(kind: String) -> String:
	return {"miting": "mic", CardPresets.EPIC_ORGANIZATION: "flag", "karalama": "megaphone", "kaset": "tape",
		"invest": "factory", "organization": "flag"}.get(kind, "pin")

## Olay günlüğünden: ile yaklaş, olayı yeniden oynat, geri çekil.
func focus_event(entry: Dictionary) -> void:
	var id := String(entry.get("province", ""))
	if id == "":
		return
	if _focus != null:
		_focus.kill()
	var zoom := _fit * FOCUS_ZOOM
	var at := _clip.size * 0.5 - GameMap.center_of(id) * zoom
	at = at.clamp(_clip.size - GameMap.map_size() * zoom, Vector2.ZERO)
	_focus = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).set_parallel(true)
	_focus.tween_property(map, "scale", Vector2(zoom, zoom), FOCUS_MOVE)
	_focus.tween_property(map, "position", at, FOCUS_MOVE)
	_focus.chain().tween_callback(_play_fx.bind(entry))
	_focus.chain().tween_interval(2.4)
	_focus.chain().tween_property(map, "scale", Vector2(_fit, _fit), FOCUS_MOVE)
	_focus.tween_property(map, "position", Vector2.ZERO, FOCUS_MOVE)
