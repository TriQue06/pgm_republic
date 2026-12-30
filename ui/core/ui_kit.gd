class_name UiKit
extends RefCounted
## YENİDEN KULLANILABİLİR BİLEŞENLER. Ekranlar etiket, düğme, satır, ölçer ve
## bölüm başlığını buradan alır; görünüm UiSkin / UiTheme'dedir. Durum tutmaz.

const MUTE := Control.MOUSE_FILTER_IGNORE

# --- Yazı ------------------------------------------------------------------------

static func label(text: String, size: int = UiTheme.FS_BODY, color: Color = UiTheme.TEXT, bold: bool = false) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	if bold:
		out.add_theme_font_override("font", UiTheme.font(true))
	out.mouse_filter = MUTE
	return out

static func muted(text: String, size: int = UiTheme.FS_SMALL) -> Label:
	return label(text, size, UiTheme.TEXT_MUTED)

## Satır kaydıran metin.
static func note(text: String, color: Color = UiTheme.TEXT_MUTED, size: int = UiTheme.FS_SMALL) -> Label:
	var out := label(text, size, color)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.custom_minimum_size.x = 1.0
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return out

## Kalan yeri dolduran, sığmazsa üç noktayla kısalan etiket.
static func fill_label(text: String, size: int = UiTheme.FS_BODY, color: Color = UiTheme.TEXT, bold: bool = false) -> Label:
	var out := label(text, size, color, bold)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.clip_text = true
	out.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return out

# --- Kutular ----------------------------------------------------------------------

static func hbox(gap: int = UiTheme.GAP_S) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", gap)
	out.mouse_filter = MUTE
	return out

static func vbox(gap: int = UiTheme.GAP_S) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", gap)
	out.mouse_filter = MUTE
	return out

static func grid(columns: int, gap: int = UiTheme.GAP_XS) -> GridContainer:
	var out := GridContainer.new()
	out.columns = columns
	out.add_theme_constant_override("h_separation", gap)
	out.add_theme_constant_override("v_separation", gap)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.mouse_filter = MUTE
	return out

static func flow(gap: int = UiTheme.GAP_XS) -> HFlowContainer:
	var out := HFlowContainer.new()
	out.add_theme_constant_override("h_separation", gap)
	out.add_theme_constant_override("v_separation", gap)
	out.mouse_filter = MUTE
	return out

static func margin(child: Control, x: int, y: int = -1) -> MarginContainer:
	var out := MarginContainer.new()
	for side in ["left", "right"]:
		out.add_theme_constant_override("margin_" + side, x)
	for side in ["top", "bottom"]:
		out.add_theme_constant_override("margin_" + side, x if y < 0 else y)
	out.mouse_filter = MUTE
	out.add_child(child)
	return out

static func spacer() -> Control:
	var out := Control.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	out.mouse_filter = MUTE
	return out

static func panel(style: StyleBox, child: Control = null) -> PanelContainer:
	var out := PanelContainer.new()
	out.add_theme_stylebox_override("panel", style)
	out.mouse_filter = MUTE
	if child != null:
		out.add_child(child)
	return out

static func card(child: Control = null, bg: Color = UiTheme.ROW) -> PanelContainer:
	return panel(UiSkin.card(bg), child)

static func rule() -> ColorRect:
	var out := ColorRect.new()
	out.color = UiTheme.LINE
	out.custom_minimum_size = Vector2(0, 1)
	out.mouse_filter = MUTE
	return out

static func vrule(height: float = 22.0) -> ColorRect:
	var out := ColorRect.new()
	out.color = UiTheme.LINE
	out.custom_minimum_size = Vector2(1, height)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = MUTE
	return out

static func scroll(child: Control) -> SmoothScrollContainer:
	var out := SmoothScrollContainer.new()
	out.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_child(child)
	return out

static func clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

# --- Satırlar -----------------------------------------------------------------------

## Bölüm başlığı: küçük yazı, sağa uzanan çizgi, isteğe bağlı sağ not.
static func section(title: String, extra: String = "") -> Control:
	var row := hbox()
	row.add_child(label(title.to_upper(), UiTheme.FS_TINY, UiTheme.TEXT_MUTED, true))
	var line := rule()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)
	if extra != "":
		row.add_child(label(extra, UiTheme.FS_TINY, UiTheme.TEXT_DIM))
	var out := MarginContainer.new()
	out.add_theme_constant_override("margin_top", 6)
	out.mouse_filter = MUTE
	out.add_child(row)
	return out

## Simge + ad ....... değer.
static func kv(key: String, value: String, color: Color = UiTheme.TEXT, icon_name: String = "") -> HBoxContainer:
	var row := hbox()
	if icon_name != "":
		row.add_child(icon(icon_name, 15, UiTheme.TEXT_MUTED))
	row.add_child(fill_label(key, UiTheme.FS_BODY, UiTheme.TEXT_MUTED))
	row.add_child(label(value, UiTheme.FS_BODY, color, true))
	return row

## Küçük etiket: ince çerçeve, renkli yazı.
static func chip(text: String, color: Color = UiTheme.TEXT_MUTED, icon_name: String = "") -> PanelContainer:
	var style := UiSkin.bordered(Color(color, 0.12), Color(color, 0.45), 1)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	var row := hbox(4)
	if icon_name != "":
		row.add_child(icon(icon_name, 12, color))
	if text != "":
		row.add_child(label(text, UiTheme.FS_TINY, color, true))
	var out := panel(style, row)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out

static func empty(text: String) -> Control:
	var text_label := note(text, UiTheme.TEXT_DIM)
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return margin(text_label, 0, 10)

## Yatay ölçer: 0..1 arası parçalar yan yana. parts: [[pay, renk], ...]
static func meter(parts: Array, height: float = 6.0, mark: float = -1.0) -> Control:
	var out := Control.new()
	out.custom_minimum_size = Vector2(0, height)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = MUTE
	out.draw.connect(func():
		out.draw_rect(Rect2(Vector2.ZERO, out.size), UiTheme.SLOT)
		var x := 0.0
		for part in parts:
			var w := out.size.x * clampf(float(part[0]), 0.0, 1.0)
			out.draw_rect(Rect2(x, 0, minf(w, out.size.x - x), out.size.y), part[1])
			x += w
		if mark >= 0.0:
			out.draw_rect(Rect2(out.size.x * mark - 1.0, -2.0, 2.0, out.size.y + 4.0), UiTheme.TEXT))
	return out

static func icon(icon_name: String, size: float = 16.0, color: Color = UiTheme.TEXT) -> TextureRect:
	return UiIcons.rect(icon_name, size, color, 2.0)

## Parti logosu (fareye geçirgen).
static func badge(party: Dictionary, side: float = 22.0, own: bool = false) -> Control:
	var out := PartyBadge.build(party, Vector2(side, side), 128 if side > 60.0 else 64, own)
	out.mouse_filter = MUTE
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return out

# --- Düğmeler ------------------------------------------------------------------------

## kind: "" (nötr) ya da UiSkin.PRIMARY / POSITIVE / DANGER / GHOST / NAV.
static func button(text: String, action: Callable = Callable(), kind: StringName = &"", icon_name: String = "") -> Button:
	var out := Button.new()
	out.text = text
	out.theme_type_variation = kind
	out.focus_mode = Control.FOCUS_NONE
	out.custom_minimum_size.y = UiTheme.CONTROL_H
	if icon_name != "":
		set_icon(out, icon_name)
	if action.is_valid():
		out.pressed.connect(action)
	return out

static func set_icon(target: Button, icon_name: String, size: int = 16) -> void:
	target.icon = UiIcons.texture(icon_name, size * 2, 2.0)
	target.add_theme_constant_override("icon_max_width", size)
	target.add_theme_constant_override("h_separation", 6)

static func icon_button(icon_name: String, tip: String, action: Callable, side: float = 30.0) -> Button:
	var out := button("", action, UiSkin.GHOST, icon_name)
	out.custom_minimum_size = Vector2(side, side)
	out.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.tooltip_text = tip
	for state in UiSkin.BUTTON_STATES:
		var box := UiSkin.button_box(Color.TRANSPARENT, state)
		box.set_content_margin_all(2)
		out.add_theme_stylebox_override(state, box)
	return out

## İçeriği serbest, bütün yüzeyi tıklanan satır.
static func row_button(content: Control, action: Callable, height: float = 40.0, selected: bool = false) -> Button:
	var out := Button.new()
	out.focus_mode = Control.FOCUS_NONE
	out.custom_minimum_size.y = height
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in UiSkin.BUTTON_STATES:
		out.add_theme_stylebox_override(state, UiSkin.button_box(UiTheme.SLOT if selected else UiTheme.ROW, state,
			UiTheme.ACCENT_TEXT if selected else Color.TRANSPARENT))
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8
	content.offset_right = -8
	out.add_child(content)
	if action.is_valid():
		out.pressed.connect(action)
	return out

## Yan yana seçenekler. items: [[id, metin], ...]; seçilen dolu.
static func segmented(items: Array, selected: Variant, on_pick: Callable, height: float = 30.0) -> HBoxContainer:
	var row := hbox(2)
	for item in items:
		var id: Variant = item[0]
		var on: bool = id == selected
		var option := button(String(item[1]), on_pick.bind(id), UiSkin.PRIMARY if on else &"")
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size = Vector2(1, height)
		option.clip_text = true
		option.add_theme_font_size_override("font_size", UiTheme.FS_SMALL)
		row.add_child(option)
	return row

## İki basışta onaylanan (geri dönüşü olmayan) işlem.
static func confirm_button(text: String, action: Callable, kind: StringName = UiSkin.DANGER) -> Button:
	var out := button(text, Callable(), kind)
	out.pressed.connect(func():
		if out.has_meta("armed"):
			action.call()
			return
		out.set_meta("armed", true)
		out.text = L.t("Emin misin? Tekrar bas"))
	return out

## Ekranı karartan zemin (kendi başına açılan pencereler için).
static func dim(alpha: float = 0.6) -> ColorRect:
	var out := ColorRect.new()
	out.color = Color(UiTheme.BG, alpha)
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = Control.MOUSE_FILTER_STOP
	return out

## Renkli küçük etiket kutusu (yazıya yanlardan pay).
static func tag_box(color: Color) -> StyleBoxFlat:
	var out := UiSkin.flat(color)
	out.content_margin_left = 6
	out.content_margin_right = 6
	out.content_margin_top = 1
	out.content_margin_bottom = 1
	return out

## Ekranın düz zemini (en alta eklenir).
static func backdrop() -> ColorRect:
	var out := ColorRect.new()
	out.color = UiTheme.BG
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	out.mouse_filter = MUTE
	return out

static func fade_in(control: CanvasItem, time: float = 0.12) -> void:
	control.modulate.a = 0.0
	control.create_tween().tween_property(control, "modulate:a", 1.0, time)

static func party_name(peer_id: int) -> String:
	return String(PartyManager.data_of(peer_id).get("name", "?"))

static func party_color(peer_id: int) -> Color:
	return Color(PartyManager.data_of(peer_id).get("bg_color", UiTheme.NEUTRAL), 1.0)
