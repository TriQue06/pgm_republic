class_name UiSkin
extends RefCounted
## Yüzey üretici (StyleBox) ve MERKEZİ TEMA. Bütün sahneler aynı tema kaynağını
## (assets/ui/main_theme.tres) kullanır; install_theme onu açılışta UiTheme
## değerleriyle doldurur, yani görünüm tek yerden değişir.

const THEME_PATH := "res://assets/ui/main_theme.tres"
## Button tema türleri (theme_type_variation): bkz. UiKit.button.
const PRIMARY := &"PrimaryButton"
const POSITIVE := &"PositiveButton"
const DANGER := &"DangerButton"
const GHOST := &"GhostButton"
const NAV := &"NavButton"

const BUTTON_STATES := ["normal", "hover", "pressed", "hover_pressed", "disabled"]
const FONT_KEYS := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]
const ICON_KEYS := ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]

# --- Yüzeyler ------------------------------------------------------------------

static func flat(bg: Color, radius: int = UiTheme.RADIUS, pad: float = 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(pad)
	return box

static func bordered(bg: Color, border: Color, width: int = UiTheme.BORDER, pad: float = 0.0) -> StyleBoxFlat:
	var box := flat(bg, UiTheme.RADIUS, pad)
	box.border_color = border
	box.set_border_width_all(width)
	return box

## Ana panel: ince çizgili yüzey.
static func board(bg: Color = UiTheme.PANEL) -> StyleBoxFlat:
	return bordered(bg, UiTheme.LINE, 1, UiTheme.PAD)

## Panel içindeki kart / satır.
static func card(bg: Color = UiTheme.ROW) -> StyleBoxFlat:
	return flat(bg, UiTheme.RADIUS, UiTheme.GAP_S)

## Oyuk: çubuk yuvası, yazı kutusu.
static func groove(bg: Color = UiTheme.SLOT) -> StyleBoxFlat:
	return flat(bg, UiTheme.RADIUS, 6)

## İçi boş seçim çerçevesi.
static func ring(color: Color, width: int = 2) -> StyleBoxFlat:
	var box := bordered(Color.TRANSPARENT, color, width)
	box.draw_center = false
	return box

## Tek kenarı çizgili bant (üst bar, nav, alt bar). side: SIDE_*.
static func band(side: Side, bg: Color = UiTheme.PANEL) -> StyleBoxFlat:
	var box := flat(bg, 0)
	box.border_color = UiTheme.LINE
	box.set_border_width(side, 1)
	return box

static func button_box(color: Color, state: String = "normal", border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var bg := color
	match state:
		"hover":
			bg = color.lightened(0.09) if color.a > 0.0 else UiTheme.ROW
		"pressed", "hover_pressed":
			bg = color.darkened(0.14) if color.a > 0.0 else UiTheme.SLOT
		"disabled":
			bg = Color(UiTheme.ROW, 0.5) if color.a > 0.0 else color
			border = Color(border, border.a * 0.4)
	var box := bordered(bg, border, 1 if border.a > 0.0 else 0)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	return box

# --- Düğmeler ------------------------------------------------------------------

## Verilen renkte düğme (parti / oy rengi gibi temada olmayan renkler için).
static func skin_color_button(button: Button, color: Color) -> void:
	for state in BUTTON_STATES:
		button.add_theme_stylebox_override(state, button_box(color, state))
	for key in FONT_KEYS + ICON_KEYS:
		button.add_theme_color_override(key, text_on(color))

static func skin_button(button: Button) -> void:
	for state in BUTTON_STATES:
		button.add_theme_stylebox_override(state, button_box(UiTheme.ROW, state, UiTheme.LINE_STRONG))
	for key in FONT_KEYS + ICON_KEYS:
		button.add_theme_color_override(key, UiTheme.TEXT)

## Sekme: seçili olan alttan vurgulu.
static func skin_tab(button: Button, active: bool) -> void:
	for state in BUTTON_STATES:
		var box := button_box(Color.TRANSPARENT, state if not active else "normal")
		box.set_corner_radius_all(0)
		box.border_color = UiTheme.ACCENT_TEXT if active else UiTheme.LINE
		box.border_width_bottom = 2 if active else 1
		box.content_margin_left = 6
		box.content_margin_right = 6
		button.add_theme_stylebox_override(state, box)
	for key in FONT_KEYS + ICON_KEYS:
		button.add_theme_color_override(key, UiTheme.TEXT if active else UiTheme.TEXT_MUTED)

static func skin_panel(panel: Control) -> void:
	panel.add_theme_stylebox_override("panel", board())

## Renkli zeminde okunan yazı rengi.
static func text_on(color: Color) -> Color:
	return UiTheme.BG if color.get_luminance() > 0.6 else UiTheme.ON_COLOR

## Koyu yüzeyde okunur kalsın diye parti rengi gerekirse açılır.
static func readable(color: Color) -> Color:
	var out := Color(color, 1.0)
	var guard := 0
	while out.get_luminance() < 0.32 and guard < 8:
		out = out.lightened(0.14)
		guard += 1
	return out

static func color_surface(color: Color) -> Panel:
	var rect := Panel.new()
	rect.add_theme_stylebox_override("panel", flat(color, 0))
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

# --- Merkezi tema ----------------------------------------------------------------

static var _installed := false

static func install_theme() -> void:
	if _installed:
		return
	var theme := load(THEME_PATH) as Theme
	if theme == null:
		return
	_installed = true
	theme.default_font = UiTheme.font()
	theme.default_font_size = UiTheme.FS_BODY
	_button_type(theme, &"Button", UiTheme.ROW, UiTheme.LINE_STRONG, UiTheme.TEXT)
	_variation(theme, PRIMARY, UiTheme.ACCENT, Color.TRANSPARENT, UiTheme.ON_COLOR)
	_variation(theme, POSITIVE, UiTheme.OK.darkened(0.18), Color.TRANSPARENT, UiTheme.ON_COLOR)
	_variation(theme, DANGER, UiTheme.BAD.darkened(0.12), Color.TRANSPARENT, UiTheme.ON_COLOR)
	_variation(theme, GHOST, Color.TRANSPARENT, Color.TRANSPARENT, UiTheme.TEXT_MUTED)
	_variation(theme, NAV, Color.TRANSPARENT, Color.TRANSPARENT, UiTheme.TEXT_MUTED)
	var nav := button_box(UiTheme.ROW)
	nav.set_corner_radius_all(0)
	nav.border_color = UiTheme.ACCENT_TEXT
	nav.border_width_left = 2
	for state in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, NAV, nav)
		theme.set_color("font_%s_color" % state, NAV, UiTheme.TEXT)
		theme.set_color("icon_%s_color" % state, NAV, UiTheme.TEXT)
	for cls in ["Label", "CheckButton", "CheckBox", "LineEdit"]:
		theme.set_color("font_color", cls, UiTheme.TEXT)
		theme.set_font_size("font_size", cls, UiTheme.FS_BODY)
	theme.set_color("default_color", "RichTextLabel", UiTheme.TEXT)
	theme.set_stylebox("panel", "Panel", board())
	theme.set_stylebox("panel", "PanelContainer", board())
	var tip := bordered(UiTheme.BG, UiTheme.LINE_STRONG, 1, 7)
	theme.set_stylebox("panel", "TooltipPanel", tip)
	theme.set_color("font_color", "TooltipLabel", UiTheme.TEXT)
	theme.set_font_size("font_size", "TooltipLabel", UiTheme.FS_SMALL)
	for cls in ["HSeparator", "VSeparator"]:
		var line := StyleBoxLine.new()
		line.color = UiTheme.LINE
		line.vertical = cls == "VSeparator"
		theme.set_stylebox("separator", cls, line)
	_field(theme)
	_scroll(theme)
	_slider(theme)
	_popup(theme)

static func _variation(theme: Theme, id: StringName, bg: Color, border: Color, ink: Color) -> void:
	theme.set_type_variation(id, &"Button")
	_button_type(theme, id, bg, border, ink)

static func _button_type(theme: Theme, id: StringName, bg: Color, border: Color, ink: Color) -> void:
	for state in BUTTON_STATES:
		theme.set_stylebox(state, id, button_box(bg, state, border))
	theme.set_stylebox("focus", id, ring(Color(UiTheme.ACCENT_TEXT, 0.7), 1))
	theme.set_font("font", id, UiTheme.font(true))
	theme.set_font_size("font_size", id, UiTheme.FS_BODY)
	for key in FONT_KEYS + ICON_KEYS:
		theme.set_color(key, id, ink)
	for key in ["font_hover_color", "icon_hover_color"]:
		theme.set_color(key, id, UiTheme.ON_COLOR)
	theme.set_color("font_disabled_color", id, UiTheme.TEXT_DIM)
	theme.set_color("icon_disabled_color", id, UiTheme.TEXT_DIM)

static func _field(theme: Theme) -> void:
	var field := bordered(UiTheme.BG, UiTheme.LINE_STRONG, 1, 6)
	field.content_margin_left = 10
	field.content_margin_right = 10
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("read_only", "LineEdit", field)
	var focus := field.duplicate() as StyleBoxFlat
	focus.border_color = UiTheme.ACCENT_TEXT
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_placeholder_color", "LineEdit", UiTheme.TEXT_DIM)
	theme.set_color("caret_color", "LineEdit", UiTheme.TEXT)
	theme.set_color("selection_color", "LineEdit", Color(UiTheme.ACCENT, 0.5))

static func _scroll(theme: Theme) -> void:
	for cls in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", cls, flat(Color.TRANSPARENT, 0, 3))
		theme.set_stylebox("grabber", cls, flat(UiTheme.SLOT, 2))
		for key in ["grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(key, cls, flat(UiTheme.LINE_STRONG, 2))

static func _slider(theme: Theme) -> void:
	var track := flat(UiTheme.SLOT, 2, 2)
	theme.set_stylebox("slider", "HSlider", track)
	for key in ["grabber_area", "grabber_area_highlight"]:
		theme.set_stylebox(key, "HSlider", flat(UiTheme.ACCENT, 2, 2))
	for key in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(key, "HSlider", knob_texture())

static func _popup(theme: Theme) -> void:
	theme.set_stylebox("panel", "PopupMenu", bordered(UiTheme.PANEL, UiTheme.LINE_STRONG, 1, 6))
	theme.set_stylebox("hover", "PopupMenu", flat(UiTheme.ROW_HOVER))
	theme.set_color("font_color", "PopupMenu", UiTheme.TEXT)
	theme.set_color("font_hover_color", "PopupMenu", UiTheme.ON_COLOR)

static var _knob: Texture2D

## Kaydırıcı topuzu: dar dikdörtgen.
static func knob_texture() -> Texture2D:
	if _knob == null:
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="10" height="18"><rect x="1" y="1" width="8" height="16" rx="2" fill="#%s"/></svg>' % UiTheme.TEXT.to_html(false)
		_knob = SvgRaster.crisp("knob", svg, 10.0, 18.0, 10.0)
	return _knob

# --- Simgeler ----------------------------------------------------------------------

const ACTION_ICON_PATH := "res://assets/icons/actions/%s.svg"

static func action_icon(icon_name: String, display: float = 24.0) -> Texture2D:
	var path := ACTION_ICON_PATH % icon_name
	if icon_name == "" or not FileAccess.file_exists(path):
		return null
	return SvgRaster.crisp_file(path, 48.0, display)

static func set_side_icon(button: Button, icon_name: String, size: int) -> void:
	var texture := action_icon(icon_name, size)
	if texture == null:
		return
	button.icon = texture
	button.add_theme_constant_override("icon_max_width", size)
	button.add_theme_constant_override("h_separation", 6)
