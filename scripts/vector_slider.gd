class_name VectorSlider
extends HSlider
## KAYDIRICI: ince ray, vurgu renginde dolgu, dikdörtgen topuz. Boş topuz
## dokusu yalnız tıklama hesabı için topuz genişliğini korur; tekerlek
## değeri değiştirmez (içinde olduğu panel kaysın).

const KNOB := 14.0
const TRACK_H := 4.0

static var _blank: ImageTexture
var _hover := false

func _init() -> void:
	scrollable = false
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = 26.0
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(int(KNOB), int(KNOB), false, Image.FORMAT_RGBA8))
	for icon in ["grabber", "grabber_highlight", "grabber_disabled", "tick"]:
		add_theme_icon_override(icon, _blank)
	for style in ["slider", "grabber_area", "grabber_area_highlight"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	value_changed.connect(func(_v): queue_redraw())
	changed.connect(queue_redraw)
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())

func _draw() -> void:
	var span := max_value - min_value
	var ratio := 0.0 if span <= 0.0 else clampf((value - min_value) / span, 0.0, 1.0)
	var y := size.y * 0.5
	var x := KNOB * 0.5 + ratio * (size.x - KNOB)
	draw_rect(Rect2(0, y - TRACK_H * 0.5, size.x, TRACK_H), UiTheme.SLOT)
	draw_rect(Rect2(0, y - TRACK_H * 0.5, x, TRACK_H), UiTheme.ACCENT if editable else UiTheme.LINE_STRONG)
	var face := UiTheme.TEXT if _hover and editable else UiTheme.TEXT_MUTED
	draw_style_box(UiSkin.flat(face if editable else UiTheme.LINE_STRONG, 2), Rect2(x - 5.0, y - 9.0, 10.0, 18.0))
